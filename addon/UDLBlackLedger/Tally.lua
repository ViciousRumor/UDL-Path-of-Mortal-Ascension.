local _, ns = ...

-- Favor and Souls by member (0.154.0, owner request of December 22, 2026). Each member's own Black Ledger tells the guild its
-- own totals: the Favor Inner Council has authorized so far, and the Souls carried and banked. It only shows them. Nothing
-- here awards Favor or Souls. Inner Council and Mentors see everyone. Others see the members who share with the whole guild.
ns.TALLY_TRACK = 9           -- members you may follow on the tracker
ns.TALLY_GAP = 300           -- seconds between two tellings while nothing but numbers moved

local short = ns.shortName
local function low(name) return short(tostring(name or "")):lower() end
local function count(n) return math.max(0, math.min(9999999, math.floor(tonumber(n) or 0))) end
function ns.tallyBook(db)
    db.tally = type(db.tally) == "table" and db.tally or {}
    local b = db.tally
    b.members = type(b.members) == "table" and b.members or {}   -- [member] = {name, favor, target, pot, banked, private, at}
    b.track = type(b.track) == "table" and b.track or {}         -- names you follow, in order
    return b
end
-- Your own totals now. favor is nil without a Path: Recruits, Knights and Inner Council gather none.
function ns.tallyMine(db, me)
    local ok, f = pcall(ns.favorSummary, db)
    local s = ns.souls(db)
    f = ok and f or nil
    return {name = short(me), favor = f and f.oathFavor, target = f and f.target.oathFavor, pot = s.pot, banked = s.banked}
end
function ns.buildTotals(me, t, private, now)
    return '{"schema":"udl.totals","version":1,"by":' .. ns.quote(me) .. ',"favor":' .. (t.favor and count(t.favor) or -1) .. ',"target":' .. count(t.target)
        .. ',"pot":' .. count(t.pot) .. ',"banked":' .. count(t.banked) .. ',"private":' .. (private and 1 or 0) .. ',"at":' .. math.floor(now) .. "}"
end
-- Whether this member sees everyone: Inner Council, and a Mentor.
function ns.tallySeesAll(rank, mentors) return rank == "Inner Council" or mentors == true end
-- Private totals are dropped by everyone else's Black Ledger as they arrive.
function ns.receiveTotals(db, record, sender, me, roster, now, seesAll)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    if ns.sameName(sender, me) then return nil, "your own" end
    local at, list, k = tonumber(record.at) or 0, ns.tallyBook(db).members, low(sender)
    if at > now + 300 then return nil, "dated ahead" end
    if list[k] and at < list[k].at then return nil, "older" end
    if tonumber(record.private) == 1 and not seesAll then
        list[k] = {name = short(sender), private = true, at = at}
        return "totals", short(sender)
    end
    local favor = tonumber(record.favor) or -1
    list[k] = {name = short(sender), favor = favor >= 0 and count(favor) or nil, target = favor >= 0 and count(record.target) or nil, pot = count(record.pot),
        banked = count(record.banked), private = tonumber(record.private) == 1 or nil, at = at}
    return "totals", short(sender)
end
-- What is known of a member, or nil and why. seesAll again here, for a rank may change after it arrived.
function ns.tallyOf(db, name, me, seesAll)
    if ns.sameName(short(name), short(me)) then return ns.tallyMine(db, me) end
    local m = ns.tallyBook(db).members[low(name)]
    if not m then return nil, "not shared" end
    if m.private and not (seesAll and m.pot) then return nil, "private" end
    return m
end
function ns.tallyFavor(t) return not t.favor and "No Favor" or t.target and t.target > 0 and ("%d of %d Favor"):format(t.favor, t.target) or t.favor .. " Favor" end
function ns.tallySouls(t) return (t.pot + t.banked) .. " Souls" .. (t.banked > 0 and (", %d banked"):format(t.banked) or "") end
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
    local function key(x) return x.t and x.t.favor or -1, x.t and x.t.pot + x.t.banked or -1 end
    table.sort(out, function(a, b)
        local af, as = key(a); local bf, bs = key(b)
        if af ~= bf then return af > bf end
        if as ~= bs then return as > bs end
        return a.name < b.name
    end)
    return out
end
ns.PRACTICE_TALLY = {"follow", "all", "private"}
