local _, ns = ...

-- Raid planning (0.182.0): a raid of the right size with dungeon groups for the rest, who sat out before, four jobs a
-- leader hands out, what a raid left standing, what a member missed, and a buddy for a first raider. Nothing here awards
-- anything or invites anyone by itself. Built on Pve.lua.
local low = ns.lowName

ns.RAID_NEED = {[5] = {1, 1}, [10] = {2, 2}, [15] = {2, 3}, [20] = {2, 5}, [40] = {4, 10}}   -- tanks and healers: a first guess the leader may change
ns.RAID_SMALL = .6              -- fewer than this share of the places: too small for the raid
ns.PLAN_KEEP = 60 * 86400       -- plans, nights and who sat out are remembered this long
ns.PLAN_GROUPS = 4              -- dungeon groups at most
ns.RAID_JOBS = {{key = "invites", name = "Invites", line = "invite those coming and find fill-ins"}, {key = "pulls", name = "Pulls", line = "call the ready check and the pull"},
    {key = "loot", name = "Loot", line = "put items up and write down a Soft Reserve"}, {key = "notes", name = "Notes", line = "write what was learned, for those who missed it"}}
ns.RAID_JOB_BY = {}
for _, j in ipairs(ns.RAID_JOBS) do ns.RAID_JOB_BY[j.key] = j end

local function clean(x, n) return tostring(x or ""):gsub("[%c|]", " "):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, n or 60) end
local function names(list, most, long)
    if list == nil then return {} end
    if type(list) ~= "table" or #list > most then return nil end
    local out = {}
    for i, x in ipairs(list) do if type(x) ~= "string" then return nil end out[i] = clean(x, long) end
    return out
end
local function has(list, name) for i, n in ipairs(list or {}) do if ns.sameName(n, name) then return i end end end

-- The organizer: from the Calendar, else from the loot rule Inner Council picked for it. nil when neither is here.
function ns.raidOrg(db, event)
    local e, r = db.events and db.events[event], ns.raidRule(db, event)
    return e and e.organizer or r and r.org or nil
end
-- Who may lead a raid's plan: its organizer or Inner Council.
function ns.raidLeadOf(db, event, who, rank)
    if rank == "Inner Council" then return true end
    local org = ns.raidOrg(db, event)
    return org ~= nil and ns.sameName(org, who)
end
local function newer(old, r, ctx) return not old or r.at > old.at or r.at == old.at and ctx.who:lower() < tostring(old.by):lower() end
local function base(r) return type(r.event) == "string" and r.event ~= "" and #r.event <= 90 and type(r.title) == "string" and type(r.place) == "string" and ns.validWhen(r.starts) end
local function trim(list, now) for k, x in pairs(list) do if now - (x.at or 0) > ns.PLAN_KEEP then list[k] = nil end end end

-- The plan ---------------------------------------------------------------------------------------------------------------
-- list: {{name, role, at, owed, will}}. Returns {raid = names, groups = {names}, bench = names}. Those who sat out before
-- come first, then who signed up first. Those willing to sit out come last. A dungeon group always has a tank and a healer.
function ns.sizeRaid(list, size, guests)
    local order, total = {}, {Tank = 0, Healer = 0, Damage = 0}
    for i, m in ipairs(list) do order[i] = m; total[m.role] = (total[m.role] or 0) + 1 end
    table.sort(order, function(a, b)
        if (a.will and 1 or 0) ~= (b.will and 1 or 0) then return not a.will end
        if (a.owed or 0) ~= (b.owed or 0) then return (a.owed or 0) > (b.owed or 0) end
        if (a.at or "") ~= (b.at or "") then return (a.at or "") < (b.at or "") end
        return a.name < b.name
    end)
    -- Guests already hold seats and fill roles, but are never candidates
    -- for a dungeon group or the bench.
    local takenSeats = guests and #guests or 0
    local small = #order + takenSeats < math.ceil(size * ns.RAID_SMALL)
    local need = small and {0, 0} or ns.RAID_NEED[size] or {math.max(1, math.floor(size / 10)), math.max(1, math.floor(size / 4))}
    if takenSeats > 0 then
        need = {need[1], need[2]}
        for _, guest in ipairs(guests) do
            local role = guest.role == "Tank" and 1 or guest.role == "Healer" and 2
            if role then need[role] = math.max(0, need[role] - 1) end
        end
    end
    local seats = small and 0 or math.min(math.max(0, size - takenSeats), #order)
    local g = math.max(0, math.min(math.floor((#order - seats) / 5), total.Tank - need[1], total.Healer - need[2], ns.PLAN_GROUPS))
    local most, count, taken = {Tank = total.Tank - g, Healer = total.Healer - g}, {Tank = 0, Healer = 0, Damage = 0}, {}
    local plan = {raid = {}, groups = {}, bench = {}}
    local function take(list2, m) taken[m] = true; list2[#list2+1] = m.name end
    if seats > 0 then
        for _, m in ipairs(order) do
            local n = m.role == "Tank" and need[1] or m.role == "Healer" and need[2] or 0
            if count[m.role] < n and #plan.raid < seats then count[m.role] = count[m.role] + 1; take(plan.raid, m) end
        end
        for _, m in ipairs(order) do
            if #plan.raid < seats and not taken[m] and count[m.role] < (most[m.role] or 1000) then count[m.role] = count[m.role] + 1; take(plan.raid, m) end
        end
    end
    for i = 1, g do
        plan.groups[i] = {}
        for _, role in ipairs({"Tank", "Healer"}) do
            for _, m in ipairs(order) do if not taken[m] and m.role == role then take(plan.groups[i], m) break end end
        end
    end
    for _, only in ipairs({true, false}) do
        for i = 1, g do
            for _, m in ipairs(order) do
                if #plan.groups[i] < 5 and not taken[m] and (m.role == "Damage" or not only) then take(plan.groups[i], m) end
            end
        end
    end
    for _, m in ipairs(order) do if not taken[m] then plan.bench[#plan.bench+1] = m.name end end
    return plan
end
-- "over": more came than there are places. "small": too few for the raid. nil: it fits.
function ns.raidFit(n, size) if n > size then return "over" elseif n > 0 and n < math.ceil(size * ns.RAID_SMALL) then return "small" end end

ns.PLAN_BENCH = 80
ns.addPveRecord("udl.raid-plan", {feature = "raidplan", keep = ns.PLAN_KEEP, heard = "rpPlanHeard", id = function(r) return r.event end, take = function(db, r, ctx)
    local raid, bench, will = names(r.raid, 60, 40), names(r.bench, ns.PLAN_BENCH, 40), names(r.will, ns.PLAN_BENCH, 40)
    local size = tonumber(r.size)
    if not (base(r) and raid and bench and will and size and size >= 1 and size <= 40 and size == math.floor(size) and (r.groups == nil or type(r.groups) == "table" and #r.groups <= ns.PLAN_GROUPS)) then return nil, "invalid raid plan" end
    local groups = {}
    for i, g in ipairs(r.groups or {}) do groups[i] = names(g, 5, 40); if not groups[i] then return nil, "invalid raid plan" end end
    if not ns.raidLeadOf(db, r.event, ctx.who, ctx.rank, r.org) then return nil, "only the raid's organizer or Inner Council plans it" end
    local plans = ns.pvePart(db, "plans")
    trim(plans, ctx.now)
    if not newer(plans[r.event], r, ctx) then return r.event, "known" end
    plans[r.event] = {event = r.event, title = clean(r.title), place = clean(r.place), starts = r.starts, size = size, raid = raid, groups = groups, bench = bench, will = will,
        by = ctx.who, at = r.at, auto = r.auto == true or nil}
    return r.event, "new"
end})
function ns.raidPlan(db, event) return ns.pvePart(db, "plans")[event] end
function ns.planLine(p)
    local out = {}
    if #p.raid > 0 then out[1] = "raid of " .. #p.raid end
    if #p.groups > 0 then out[#out+1] = ns.plural(#p.groups, "dungeon group") end
    if #p.bench > 0 then out[#out+1] = #p.bench .. (#p.bench == 1 and " sits out" or " sit out") end
    return #out > 0 and table.concat(out, ", ") or "nobody yet"
end
-- Where a member stands in a plan: "raid", 1 to 4 for a dungeon group, "bench", or nil.
function ns.planPlace(p, name)
    if not p then return nil end
    if has(p.raid, name) then return "raid" end
    for i, g in ipairs(p.groups) do if has(g, name) then return i end end
    return has(p.bench, name) and "bench" or nil
end

-- 0.253.0: raids that were called off. The Calendar forgets them a day later, and nobody sat out or missed an item there.
ns.CALLED_OFF_MOST = 100   -- for each organizer
function ns.raidCalledOff(db, e)
    if e.kind ~= "Raid" then return end
    local all, rows = ns.pvePart(db, "calledoff"), {}
    all[e.id] = {by = e.organizer, starts = e.startsAt}
    for id, x in pairs(all) do if ns.sameName(x.by, e.organizer) then rows[#rows+1] = {at = x.starts, key = id, drop = function() all[id] = nil end} end end
    ns.newestStay(rows, ns.CALLED_OFF_MOST)
end
function ns.raidWasOff(db, event)
    local e = db.events and db.events[event]
    return e ~= nil and e.cancelled == true or ns.pvePart(db, "calledoff")[event] ~= nil
end
function ns.planWill(p, name) return has(p.will, name) ~= nil end   -- who offered to sit out

-- Fair bench: how often this member signed up and got no place since they last had one, before a day. A dungeon group counts
-- one, sitting out counts two, and choosing to sit out counts nothing.
function ns.benchOwed(db, name, before)
    if type(before) ~= "string" then return 0 end
    local list, owed = {}, 0
    for _, p in pairs(ns.pvePart(db, "plans")) do if type(p) == "table" and type(p.starts) == "string" and p.starts < before and not ns.raidWasOff(db, p.event) then list[#list+1] = p end end
    table.sort(list, function(a, b)
        if a.starts ~= b.starts then return a.starts > b.starts end
        return tostring(a.event or "") > tostring(b.event or "")
    end)
    for _, p in ipairs(list) do
        local at = ns.planPlace(p, name)
        if at == "raid" then break end
        if at and not (has(p.will, name) or ns.willSit(db, p.event, name)) then owed = owed + (at == "bench" and 2 or 1) end
    end
    return owed
end
ns.addPveRecord("udl.raid-out", {feature = "raidplan", keep = ns.PLAN_KEEP, heard = "rpHeard", id = function(r) return r.event end, take = function(db, r, ctx)
    if type(r.event) ~= "string" or r.event == "" or #r.event > 90 then return nil, "invalid record" end
    local all = ns.pvePart(db, "outs")
    for k, list in pairs(all) do trim(list, ctx.now); if not next(list) then all[k] = nil end end
    all[r.event] = all[r.event] or {}
    if not newer(all[r.event][low(ctx.who)], r, ctx) then return r.event, "known" end
    all[r.event][low(ctx.who)] = {out = r.out == true, by = ctx.who, at = r.at}
    return r.event, "new"
end})
function ns.willSit(db, event, name) local x = (ns.pvePart(db, "outs")[event] or {})[low(name)]; return x ~= nil and x.out end
-- Those who are coming, as sizeRaid reads them.
function ns.signList(db, event)
    local out = {}
    for _, s in pairs(db.signups and db.signups[event.id] or {}) do
        if s.status == "Coming" then out[#out+1] = {name = s.character, role = s.role, at = s.since or s.signedAt, owed = ns.benchOwed(db, s.character, event.startsAt), will = ns.willSit(db, event.id, s.character)} end
    end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.name < b.name end)
    return out
end
-- With a plan, a place in the raid is what the plan says. Those who signed up later take what is left.
local roster0 = ns.eventRoster
function ns.eventRoster(db, event)
    local r = roster0(db, event)
    local p = db.pve and db.ui and event.id and ns.featureOn(db.ui, "raidplan") and ns.raidPlan(db, event.id)
    local dungeonOnly = p and #p.raid == 0 and #p.groups > 0
    if not p or (#p.raid == 0 and not dungeonOnly) then return r end
    -- Guests may arrive after the plan, or a leader may have an older
    -- addon. Keep the guest seats even when the plan names too many members.
    local guests = r.guests or {}
    local guestSeats = math.min(#guests, event.size)
    local seats, used = math.max(0, event.size - guestSeats), 0
    r.roles, r.waiting = {Tank = 0, Healer = 0, Damage = 0}, 0
    for i, g in ipairs(guests) do
        g.waiting = i > guestSeats or nil
        if g.waiting then r.waiting = r.waiting + 1
        else r.roles[g.role] = r.roles[g.role] + 1 end
    end
    for _, s in ipairs(r.coming) do
        local place = ns.planPlace(p, s.character)
        local inPlan = dungeonOnly and type(place) == "number" or not dungeonOnly and place == "raid"
        s.waiting = used >= seats or not inPlan
        if not s.waiting then used = used + 1 end
    end
    for _, s in ipairs(r.coming) do
        if not dungeonOnly and s.waiting and used < seats and ns.planPlace(p, s.character) == nil then used, s.waiting = used + 1, false end
        if s.waiting then r.waiting = r.waiting + 1 else r.roles[s.role] = r.roles[s.role] + 1 end
    end
    if #guests > 0 then r.members = used end
    r.confirmed = used + guestSeats
    return r
end

-- Shared lead ------------------------------------------------------------------------------------------------------------
ns.addPveRecord("udl.raid-jobs", {feature = "raidplan", keep = 14 * 86400, heard = "rpJobsHeard", id = function(r) return r.event end, take = function(db, r, ctx)
    if not (base(r) and type(r.jobs) == "table") then return nil, "invalid raid jobs" end
    local knownOrg = ns.raidOrg(db, r.event)
    local mayLead = ns.raidLeadOf(db, r.event, ctx.who, ctx.rank) or (not knownOrg and r.org ~= nil and ns.sameName(r.org, ctx.who))
    if not mayLead then return nil, "only the raid's organizer or Inner Council hands out jobs" end
    local all = ns.pvePart(db, "jobs")
    trim(all, ctx.now)
    -- 0.252.0: while nobody knows who the organizer is, a member's word is kept as a claim, five raids for each member. It
    -- counts once the raid or its loot rule is here and names that member.
    local claim = ctx.rank ~= "Inner Council" and not ns.raidOrg(db, r.event)
    if claim then
        local claims = ns.pvePart(db, "jobclaims")
        all = claims[low(ctx.who)] or {}
        claims[low(ctx.who)] = all
        trim(all, ctx.now)
    end
    if not newer(all[r.event], r, ctx) then return r.event, "known" end
    local list = {}
    for k, name in pairs(r.jobs) do if ns.RAID_JOB_BY[k] and type(name) == "string" and name ~= "" then list[k] = clean(name, 40) end end
    all[r.event] = {list = list, by = ctx.who, at = r.at}
    if not claim then return r.event, "new" end
    local n, oldest = 0, nil
    for k, x in pairs(all) do n = n + 1; if not oldest or x.at < all[oldest].at or x.at == all[oldest].at and k < oldest then oldest = k end end
    if n > 5 then all[oldest] = nil end
    return r.event, "claim"
end})
function ns.raidJobs(db, event)
    local j, org = ns.pvePart(db, "jobs")[event], ns.raidOrg(db, event)
    local c = org and (ns.pvePart(db, "jobclaims")[low(org)] or {})[event]
    if c and (not j or c.at > j.at) then j = c end
    return j and j.list or {}
end
function ns.raidJob(db, event, name, job) local who = ns.raidJobs(db, event)[job]; return who ~= nil and ns.sameName(who, name) end
function ns.jobsLine(db, event)
    local jobs, out = ns.raidJobs(db, event), {}
    for _, j in ipairs(ns.RAID_JOBS) do if jobs[j.key] then out[#out+1] = j.name .. ": " .. jobs[j.key] end end
    return #out > 0 and table.concat(out, ", ") or nil
end
-- What was learned: one line from each writer, the newest from each.
ns.addPveRecord("udl.raid-note", {feature = "raidplan", keep = ns.PLAN_KEEP, heard = "rpHeard", id = function(r) return r.event end, take = function(db, r, ctx)
    if not (base(r) and type(r.text) == "string" and clean(r.text, 110) ~= "") then return nil, "invalid raid note" end
    if not (ns.raidLeadOf(db, r.event, ctx.who, ctx.rank, r.org) or ns.raidJob(db, r.event, ctx.who, "notes")) then return nil, "only the one with the notes job, the organizer or Inner Council writes notes" end
    local all = ns.pvePart(db, "notes")
    for k, list in pairs(all) do trim(list, ctx.now); if not next(list) then all[k] = nil end end
    all[r.event] = all[r.event] or {}
    if not newer(all[r.event][low(ctx.who)], r, ctx) then return r.event, "known" end
    all[r.event][low(ctx.who)] = {text = clean(r.text, 110), by = ctx.who, at = r.at, place = clean(r.place), starts = r.starts}
    return r.event, "new"
end})
function ns.raidNotes(db, event)
    local out = {}
    for _, x in pairs(ns.pvePart(db, "notes")[event] or {}) do out[#out+1] = x end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.by < b.by end)
    return out
end

-- The night: what fell and what still stands. reset: server seconds, when the leader's game says it. -----------------------
ns.addPveRecord("udl.raid-night", {feature = "raidplan", keep = ns.PLAN_KEEP, heard = "rpHeard", id = function(r) return r.event end, take = function(db, r, ctx)
    local down, left, who = names(r.down, 30, 60), names(r.left, 30, 60), names(r.who, 80, 40)
    if not (base(r) and down and left and who) then return nil, "invalid raid night" end
    if not ns.raidLeadOf(db, r.event, ctx.who, ctx.rank, r.org) then return nil, "only the raid's organizer or Inner Council writes the night" end
    local all = ns.pvePart(db, "nights")
    trim(all, ctx.now)
    if not newer(all[r.event], r, ctx) then return r.event, "known" end
    all[r.event] = {event = r.event, title = clean(r.title), place = clean(r.place), starts = r.starts, size = tonumber(r.size), down = down, left = left, who = who, reset = tonumber(r.reset), by = ctx.who, at = r.at}
    return r.event, "new"
end})
function ns.raidNight(db, event) return ns.pvePart(db, "nights")[event] end
ns.addPveRecord("udl.raid-again", {feature = "raidplan", keep = 14 * 86400, heard = "rpAgainHeard", id = function(r) return r.event end, take = function(db, r, ctx)
    local left, who = names(r.left, 30, 60), names(r.who, 80, 40)
    if not (base(r) and type(r.of) == "string" and r.of ~= "" and #r.of <= 90 and left and who) then return nil, "invalid second night" end
    if not ns.raidLeadOf(db, r.event, ctx.who, ctx.rank, r.org) then return nil, "only the raid's organizer or Inner Council plans a second night" end
    local all = ns.pvePart(db, "again")
    trim(all, ctx.now)
    if not newer(all[r.event], r, ctx) then return r.event, "known" end
    all[r.event] = {of = r.of, left = left, who = who, title = clean(r.title), place = clean(r.place), starts = r.starts, by = ctx.who, at = r.at}
    return r.event, "new"
end})
-- Raids with bosses left, before their reset: soonest first. planned: the second night already on the Calendar.
function ns.nightsLeft(db, now, realmNow)
    local out = {}
    for id, x in pairs(ns.pvePart(db, "nights")) do
        local fresh = x.reset and x.reset > now or not x.reset and now - x.at < 7 * 86400
        if #x.left > 0 and fresh then
            local retired, planned = false, nil
            for to, a in pairs(ns.pvePart(db, "again")) do
                local e = db.events and db.events[to]
                if a.of == id and not (e and e.cancelled) then
                    if ns.raidNight(db, to) then retired = true break end
                    if a.starts >= realmNow then planned = a.starts end
                end
            end
            if not retired then out[#out+1] = {night = x, planned = planned} end
        end
    end
    table.sort(out, function(a, b)
        local ra, rb = a.night.reset or math.huge, b.night.reset or math.huge
        if ra ~= rb then return ra < rb end
        return a.night.event < b.night.event
    end)
    return out
end
function ns.nightLine(x, now)
    return ("%s left: %s%s"):format(ns.plural(#x.left, "boss", "bosses"), table.concat(x.left, ", "), x.reset and x.reset > now and ". Resets in " .. ns.spanDays(x.reset - now) or "")
end

-- What you missed: at most three lines about the raids between two logins. Never why anyone was away. ----------------------
ns.MISSED_AWAY = 86400   -- seconds between two logins before anything can be missed
function ns.missedLines(db, me, since, realmNow)
    local order, by, out, learned = {}, {}, {}, nil
    for _, x in pairs(ns.pvePart(db, "nights")) do
        if x.at > since and #x.down > 0 and not has(x.who, me) then
            if not by[x.place] then by[x.place] = {}; order[#order+1] = x.place end
            for _, b in ipairs(x.down) do if not has(by[x.place], b) then table.insert(by[x.place], b) end end
        end
    end
    table.sort(order)
    if #order == 1 and #table.concat(by[order[1]], ", ") <= 70 then out[1] = ("Bosses down: %s in %s"):format(table.concat(by[order[1]], ", "), order[1])
    elseif #order > 0 then
        local parts = {}
        for i, p in ipairs(order) do parts[i] = ("%d in %s"):format(#by[p], p) end
        out[1] = "Bosses down: " .. table.concat(parts, ", ")
    end
    for event, list in pairs(ns.pvePart(db, "notes")) do
        local night = ns.raidNight(db, event)
        if not (night and has(night.who, me)) then
            for _, x in pairs(list) do if x.at > since and (not learned or x.at > learned.at) then learned = x end end
        end
    end
    if learned then out[#out+1] = ("Learned: %s (%s)"):format(learned.text, learned.place) end
    if #out == 0 then return out end
    for _, e in ipairs(ns.upcomingEvents(db, realmNow)) do
        if e.kind == "Raid" and not e.cancelled and e.startsAt > realmNow then
            out[#out+1] = ("Next raid: %s, %s"):format(e.title, e.startsAt)
            break
        end
    end
    return out
end

-- Raid buddy ---------------------------------------------------------------------------------------------------------------
ns.RAID_BRING = {"Repaired gear and some free bag space", "Food, water and the reagents your class uses", "Any key or attunement the raid needs. Keys and attunements shows yours",
    "Read the raid's loot rule on the event", "Be at the door a little before the start"}
function ns.raidedBefore(db, me)
    local said = ns.pvePart(db, "buddy").raided   -- what the member said themselves
    if said ~= nil then return said end
    for _, r in ipairs(ns.runs(db).list) do if r.kind == "raid" then return true end end
    for _, x in pairs(ns.pvePart(db, "nights")) do if has(x.who, me) then return true end end
    return false
end
ns.addPveRecord("udl.raid-help", {feature = "learnrun", keep = 14 * 86400, heard = "rpHeard", id = function(r) return r.event end, take = function(db, r, ctx)
    if type(r.event) ~= "string" or r.event == "" or #r.event > 90 then return nil, "invalid record" end
    local all = ns.pvePart(db, "helpers")
    for k, list in pairs(all) do trim(list, ctx.now); if not next(list) then all[k] = nil end end
    all[r.event] = all[r.event] or {}
    if not newer(all[r.event][low(ctx.who)], r, ctx) then return r.event, "known" end
    all[r.event][low(ctx.who)] = {yes = r.yes == true, by = ctx.who, at = r.at}
    return r.event, "new"
end})
function ns.raidHelpers(db, event)
    local out = {}
    for _, x in pairs(ns.pvePart(db, "helpers")[event] or {}) do if x.yes then out[#out+1] = x.by end end
    table.sort(out)
    return out
end
-- What passes between the two alone. mine: whom I asked. pupils: who asked me.
ns.addPveRecord("udl.buddy-ask", {feature = "learnrun", heard = "rbAskHeard", take = function(db, r, ctx)
    if not (type(r.event) == "string" and r.event ~= "" and #r.event <= 90 and type(r.title) == "string" and clean(r.title) ~= "" and ns.validWhen(r.starts)) then return nil, "invalid record" end
    local p = ns.pvePart(db, "pupils")
    p[r.event .. "|" .. low(ctx.who)] = {who = ctx.who, event = r.event, title = clean(r.title), starts = r.starts, at = r.at}
    return r.event .. "|" .. low(ctx.who), "new"
end})
ns.addPveRecord("udl.buddy-answer", {feature = "learnrun", heard = "rbAnswerHeard", take = function(db, r, ctx)
    if type(r.event) ~= "string" or r.event == "" or #r.event > 90 then return nil, "invalid record" end
    local mine, pupil = ns.pvePart(db, "buddy")[r.event], ns.pvePart(db, "pupils")[r.event .. "|" .. low(ctx.who)]
    if type(mine) == "table" and ns.sameName(mine.who, ctx.who) then
        mine.state = r.yes == true and "yes" or "no"
        if mine.state == "no" then mine.no = mine.no or {}; mine.no[low(ctx.who)] = true end
        return r.event, "answer"
    end
    if pupil and r.yes ~= true then ns.pvePart(db, "pupils")[r.event .. "|" .. low(ctx.who)] = nil; return r.event, "over" end
    return nil, "nobody asked"
end})
-- The volunteer to ask next: not me, and not one who said no.
function ns.buddyNext(db, event, me)
    local mine = ns.pvePart(db, "buddy")[event]
    for _, n in ipairs(ns.raidHelpers(db, event)) do
        if not ns.sameName(n, me) and not (type(mine) == "table" and mine.no and mine.no[low(n)]) then return n end
    end
end

ns.PRACTICE_RAIDPLAN = {"signup", "size", "jobs", "job", "night", "again"}
ns.PRACTICE_BUDDY = {"first", "yes", "help"}

ns.addFeature({key = "raidplan", name = "Raid planner", line = "For raid events: who fits tonight, a fair bench and shared lead", group = "PvE", head = "Raid night", guild = true})
ns.addFeature({key = "missed", name = "What you missed", line = "At login after a day away: bosses down, what was learned and the next raid", group = "PvE", head = "Raid night"})
ns.addFeature({key = "learnrun", name = "Learning run", line = "On your first raid, one volunteer to ask and a short list of what to bring", group = "PvE", head = "Dungeons and groups"})
ns.addAlert({key = "raidplace", name = "Your place in a raid is set", feature = "raidplan", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "raidjob", name = "A raid's leader gives you a job", feature = "raidplan", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "raidagain", name = "A second night with the same members, with its box", feature = "raidplan", group = "PvE", sound = "horn", cooldown = 0})
ns.addAlert({key = "missed", name = "What you missed, with its window at login", feature = "missed", group = "PvE", cooldown = 0})
ns.addAlert({key = "raidbuddy", name = "A first raider asks for you, with its box, or your buddy answers", feature = "learnrun", group = "PvE", sound = "rush", cooldown = 0})
table.insert(ns.EVENT_PARTS, "rpEventRows")
table.insert(ns.EVENT_PARTS, "rbEventRows")
