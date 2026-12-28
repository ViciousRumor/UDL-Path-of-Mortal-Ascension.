local _, ns = ...

-- Battleground jobs (0.150.0, owner request of December 21, 2026). Before the queue the warband's leader gives each member a
-- job from a short list for that battleground, or types one. They are sent before the match, because guild messages wait
-- inside. Afterward the leader may tick who did theirs: only that member and the leader see it, and nothing depends on it.
ns.JOBS = {
    ["Any"] = {"Attack", "Defend", "Scout", "Heal the main group", "Stay with the leader"},
    ["Warsong Gulch"] = {"Carry the flag", "Guard our flag", "Escort the carrier", "Return our flag", "Hold midfield", "Heal the carrier"},
    ["Arathi Basin"] = {"Take the Blacksmith", "Take the Lumber Mill", "Take the Gold Mine", "Take the Farm", "Take the Stables", "Defend our bases", "Heal the main group"},
    ["Alterac Valley"] = {"Rush the general", "Burn towers and bunkers", "Take graveyards", "Defend our base", "Hold the middle", "Heal the main group"},
}
ns.JOB_LETTERS = 40
ns.JOB_LISTS = 10          -- saved lists for each member

local short = ns.shortName
local function low(name) return short(tostring(name or "")):lower() end
local function clean(text) return (tostring(text or ""):gsub("[~;|%c]", ""):gsub("^%s+", ""):gsub("%s+$", "")) end
function ns.jobsFor(bg) return ns.JOBS[bg] or ns.JOBS.Any end
function ns.jobOf(w, name) return w and type(w.jobs) == "table" and w.jobs[low(name)] or nil end
-- The leader gives a job. An empty text takes it back.
function ns.giveJob(w, me, name, text)
    assert(ns.sameName(w.leader, me), "Only the warband's leader gives jobs")
    local found
    for _, m in ipairs(w.members) do if ns.sameName(m.name, name) then found = m.name end end
    assert(found, tostring(name) .. " is not in this warband")
    text = clean(text)
    assert(#text <= ns.JOB_LETTERS, "A job is " .. ns.JOB_LETTERS .. " letters at most")
    w.jobs = type(w.jobs) == "table" and w.jobs or {}
    w.jobs[low(found)] = text ~= "" and text or nil
    w.jobsSent = nil
    return found, w.jobs[low(found)]
end
-- Every member's name and job, in the order they joined.
function ns.jobRows(w)
    local out = {}
    for _, m in ipairs(w.members) do out[#out+1] = {name = m.name, job = ns.jobOf(w, m.name), did = w.did and w.did[low(m.name)] or nil} end
    return out
end
function ns.jobCount(w) local n = 0 for _, r in ipairs(ns.jobRows(w)) do if r.job then n = n + 1 end end return n end
-- Who was in when the jobs were sent, to notice a later member.
function ns.jobKey(w)
    local parts = {}
    for _, r in ipairs(ns.jobRows(w)) do parts[#parts+1] = low(r.name) .. "=" .. (r.job or "") end
    table.sort(parts)
    return table.concat(parts, ";")
end

function ns.buildJobs(me, w, now)
    local parts = {}
    for _, r in ipairs(ns.jobRows(w)) do if r.job then parts[#parts+1] = r.name .. "~" .. r.job end end
    return '{"schema":"udl.warband-jobs","version":1,"id":' .. ns.quote(w.id) .. ',"by":' .. ns.quote(me) .. ',"jobs":' .. ns.quote(table.concat(parts, ";")) .. ',"at":' .. math.floor(now) .. "}"
end
function ns.buildDid(me, w, name, did, now)
    return '{"schema":"udl.warband-did","version":1,"id":' .. ns.quote(w.id) .. ',"by":' .. ns.quote(me) .. ',"to":' .. ns.quote(name) .. ',"did":' .. (did and 1 or 0) .. ',"at":' .. math.floor(now) .. "}"
end
-- Returns "warband-jobs" and your job or "", or "warband-did" and true or false.
function ns.receiveJobs(db, record, sender, me, roster)
    if not roster[sender] or not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    local w = ns.warbands(db)[record.id]
    if not w then return nil, "no such warband" end
    if not ns.sameName(w.leader, sender) then return nil, "only the leader gives jobs" end
    local at = tonumber(record.at) or 0
    if record.schema == "udl.warband-did" then
        if not ns.sameName(record.to, me) then return nil, "not for this character" end
        if at < (w.didAt or 0) then return nil, "older" end
        w.did, w.didAt = {[low(me)] = tonumber(record.did) == 1 or nil}, at
        return "warband-did", w.did[low(me)] == true
    end
    if at < (w.jobsAt or 0) then return nil, "older" end
    w.jobs, w.jobsAt, w.did, w.played = {}, at, nil, nil
    for part in tostring(record.jobs or ""):gmatch("[^;]+") do
        local name, job = part:match("^(.-)~(.+)$")
        if name then w.jobs[low(name)] = clean(job):sub(1, ns.JOB_LETTERS) end
    end
    return "warband-jobs", ns.jobOf(w, me) or ""
end

-- Saved lists, for this member alone.
function ns.jobLists(db)
    db.jobLists = type(db.jobLists) == "table" and db.jobLists or {}
    return db.jobLists
end
function ns.saveJobs(db, w, name)
    name = clean(name)
    assert(name ~= "" and #name <= 30, "Name the list, up to 30 letters")
    assert(ns.jobCount(w) > 0, "Give a job first")
    local lists, at = ns.jobLists(db), nil
    for i, l in ipairs(lists) do if l.name:lower() == name:lower() then at = i end end
    assert(at or #lists < ns.JOB_LISTS, "You have " .. ns.JOB_LISTS .. " lists. Remove one first")
    local l = {name = name, bg = w.bg, jobs = {}}
    for _, r in ipairs(ns.jobRows(w)) do if r.job then l.jobs[#l.jobs+1] = {who = r.name, job = r.job} end end
    lists[at or #lists + 1] = l
    return l
end
-- Those named on the list get their old job. The jobs left go to the members left, in order.
function ns.useJobs(w, me, l)
    local left, had = {}, {}
    for _, m in ipairs(w.members) do ns.giveJob(w, me, m.name, "") end
    for _, j in ipairs(l.jobs) do
        local hit
        for _, m in ipairs(w.members) do if ns.sameName(m.name, j.who) and not had[low(m.name)] then hit = m.name end end
        if hit then ns.giveJob(w, me, hit, j.job); had[low(hit)] = true else left[#left+1] = j.job end
    end
    for _, m in ipairs(w.members) do
        if not had[low(m.name)] and #left > 0 then ns.giveJob(w, me, m.name, table.remove(left, 1)) end
    end
    return ns.jobCount(w), #left
end
ns.PRACTICE_JOBS = {"give", "after", "told", "mine"}
