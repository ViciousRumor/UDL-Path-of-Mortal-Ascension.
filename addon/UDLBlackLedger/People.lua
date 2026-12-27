local addonName, ns = ...
-- The Black Ledger: people and leadership (0.237.0, ideas 231, 232, 238, 239, 240, 247).
-- Skill tags, vouched roles, the book of rulings, duty steps, a private concern line, and what brought a Recruit.
-- New member records here are kept by the member's permanent player ID, with the name for display only.
-- Shared data is a claim, never proof. No Favor and no Souls. Nothing here promotes, verifies or punishes.

local DAY = 86400
local low = ns.lowName

-- Permanent player IDs ------------------------------------------------------------------------------------------
-- Each addon says its own ID on its own records. An ID belongs to the first member who claims it and follows that
-- member through a rename. A character with no readable ID (practice, tests) gets one made from its name.
function ns.nameId(name) return "n:" .. low(ns.shortName(tostring(name or ""))) end
function ns.idOk(pid) return type(pid) == "string" and #pid >= 3 and #pid <= 48 and pid:match("^[%w%-:' ]+$") ~= nil end
function ns.idBook(db)
    local b = ns.pvePart(db, "ids")
    b.byId = type(b.byId) == "table" and b.byId or {}
    b.byName = type(b.byName) == "table" and b.byName or {}
    return b
end
-- Moves what is kept under one ID to another: a member first known by name, whose real ID is heard later.
function ns.idMove(db, old, new)
    if old == new then return end
    for _, part in ipairs({"skills", "vouches", "brought"}) do
        local p = ns.pvePart(db, part)
        if p[old] ~= nil and p[new] == nil then p[new] = p[old] end
        p[old] = nil
    end
end
function ns.idBind(db, pid, who, roster)
    if not ns.idOk(pid) then return nil, "invalid ID" end
    who = ns.shortName(who)
    if pid:sub(1, 2) == "n:" and pid ~= ns.nameId(who) then return nil, "that ID is another member's name" end
    local b = ns.idBook(db)
    local owner = b.byId[pid]
    if owner and low(owner) ~= low(who) and roster and roster[owner] then return nil, "that ID belongs to another member" end
    if owner and low(owner) ~= low(who) then b.byName[low(owner)] = nil end
    local had = b.byName[low(who)]
    if had and had ~= pid then
        -- A real ID never gives way to one made from a name.
        if pid:sub(1, 2) == "n:" then return had end
        b.byId[had] = nil
        ns.idMove(db, had, pid)
    end
    ns.idMove(db, ns.nameId(who), pid)
    b.byId[pid], b.byName[low(who)] = who, pid
    return pid
end
-- The ID a name is known by, or the one made from the name.
function ns.idOf(db, name) return ns.idBook(db).byName[low(ns.shortName(tostring(name or "")))] or ns.nameId(name) end
-- The name an ID goes by today.
function ns.nameOfId(db, pid) return ns.idBook(db).byId[pid] or (type(pid) == "string" and pid:match("^n:(.+)$")) or nil end

-- 231 Skill tags ------------------------------------------------------------------------------------------------
ns.SKILL_TAGS = {"Tanking", "Healing", "My class", "PvP", "A profession", "Roleplay"}
ns.addFeature({key = "skilltags", name = "Skill tags", line = "Pick what you can teach and want to learn. The roster shows matches", group = "Guild"})
local function tagSet(list)
    local set, n = {}, 0
    if type(list) ~= "table" then return nil end
    for _, t in ipairs(list) do
        local ok = false
        for _, known in ipairs(ns.SKILL_TAGS) do if known == t then ok = true end end
        if not ok then return nil end
        if not set[t] then set[t] = true; n = n + 1 end
    end
    if n > #ns.SKILL_TAGS then return nil end
    return set
end
ns.addPveRecord("udl.skills", {feature = "skilltags", keep = 30 * DAY, heard = "peopleHeard", label = "Skill tags",
    id = function() return "mine" end, take = function(db, r, ctx)
    local teach, learn = tagSet(r.teach), tagSet(r.learn)
    if not (teach and learn) then return nil, "invalid tags" end
    local pid, why = ns.idBind(db, r.pid, ctx.who, ctx.roster)
    if not pid then return nil, why end
    local all = ns.pvePart(db, "skills")
    if all[pid] and all[pid].at >= r.at then return pid, "known" end
    all[pid] = {name = ctx.who, teach = teach, learn = learn, at = r.at}
    return pid, "skills"
end})
function ns.skillsOf(db, name)
    local e = ns.pvePart(db, "skills")[ns.idOf(db, name)]
    return e or {teach = {}, learn = {}}
end
local function tagList(set)
    local out = {}
    for _, t in ipairs(ns.SKILL_TAGS) do if set[t] then out[#out + 1] = t end end
    return out
end
ns.tagList = tagList
-- What one member and I can do for each other. "My class" matches only within the same class.
function ns.skillMatch(db, me, name, roster)
    if low(me) == low(name) then return {}, {} end
    local mine, theirs = ns.skillsOf(db, me), ns.skillsOf(db, name)
    local same = roster and roster[me] and roster[name] and roster[me].class and roster[me].class == roster[name].class
    local teachMe, learnFromMe = {}, {}
    for _, t in ipairs(ns.SKILL_TAGS) do
        if t ~= "My class" or same then
            if theirs.teach[t] and mine.learn[t] then teachMe[#teachMe + 1] = t end
            if mine.teach[t] and theirs.learn[t] then learnFromMe[#learnFromMe + 1] = t end
        end
    end
    return teachMe, learnFromMe
end
function ns.skillLines(db, me, name, roster)
    local e, out = ns.skillsOf(db, name), {}
    local teach, learn = tagList(e.teach), tagList(e.learn)
    if #teach > 0 then out[#out + 1] = "Can teach: " .. table.concat(teach, ", ") end
    if #learn > 0 then out[#out + 1] = "Wants to learn: " .. table.concat(learn, ", ") end
    local a, b = ns.skillMatch(db, me, name, roster)
    if #a > 0 then out[#out + 1] = "Match: can teach you " .. table.concat(a, ", ") end
    if #b > 0 then out[#out + 1] = "Match: wants to learn " .. table.concat(b, ", ") .. " from you" end
    return out
end
-- How many members on the roster match me either way.
function ns.skillMatchCount(db, me, roster)
    local n = 0
    for name in pairs(roster or {}) do
        local a, b = ns.skillMatch(db, me, name, roster)
        if #a > 0 or #b > 0 then n = n + 1 end
    end
    return n
end

-- 232 Vouched roles ---------------------------------------------------------------------------------------------
ns.VOUCH_ROLES = {tank = "tank", heal = "heal"}
ns.VOUCH_NEED = 2
ns.VOUCH_MOST = 300           -- vouches kept of one member
ns.addFeature({key = "vouches", name = "Vouched roles", line = "Two guildmates who finished a dungeon with you can vouch you can tank or heal it", group = "Guild"})
-- The dungeons this character finished with a member: its own run list, a boss down, the member in the group.
function ns.ranWith(db, name)
    local out, seen = {}, {}
    for _, r in ipairs(db.runs and db.runs.list or {}) do
        if type(r) == "table" and type(r.place) == "string" and type(r.with) == "table" and type(r.bosses) == "table" and #r.bosses > 0 then
            for _, n in ipairs(r.with) do
                if ns.sameName(n, name) and not seen[r.place] then seen[r.place] = true; out[#out + 1] = r.place end
            end
        end
    end
    table.sort(out)
    return out
end
ns.addPveRecord("udl.vouch", {feature = "vouches", keep = 90 * DAY, heard = "peopleHeard", label = "Vouch",
    id = function(r) return low(tostring(r.forName)) .. "|" .. tostring(r.role) .. "|" .. tostring(r.place) end, take = function(db, r, ctx)
    if not ns.VOUCH_ROLES[r.role] or type(r.place) ~= "string" or r.place == "" or #r.place > 48 or r.place:find("[%c|]") then return nil, "invalid vouch" end
    if type(r.forName) ~= "string" or not ctx.roster[r.forName] then return nil, "not a guild member" end
    if low(r.forName) == low(ctx.who) then return nil, "nobody vouches for themselves" end
    local pid, why = ns.idBind(db, r.pid, ctx.who, ctx.roster)
    if not pid then return nil, why end
    local key = ns.idOf(db, r.forName)
    local all = ns.pvePart(db, "vouches")
    all[key] = type(all[key]) == "table" and all[key] or {}
    local slot = r.role .. "|" .. r.place
    all[key][slot] = type(all[key][slot]) == "table" and all[key][slot] or {}
    local old = all[key][slot][pid]
    if old and old.at >= r.at then return key, "known" end
    all[key][slot][pid] = {name = ctx.who, at = r.at, off = r.on ~= true or nil}
    local rows = {}
    for who, slots in pairs(all) do for s, by in pairs(slots) do
        if by[pid] then rows[#rows+1] = {at = by[pid].at, key = who .. "|" .. s, drop = function()
            by[pid] = nil
            if not next(by) then slots[s] = nil; if not next(slots) then all[who] = nil end end
        end} end
    end end
    ns.newestStay(rows, ns.VOUCH_MOST)
    return key, r.on == true and "vouch" or "vouch-back"
end})
-- Each role and place a member is vouched for, with how many vouch.
function ns.vouchesFor(db, name)
    local out = {}
    for slot, by in pairs(ns.pvePart(db, "vouches")[ns.idOf(db, name)] or {}) do
        local n = 0
        for _, v in pairs(by) do if not v.off then n = n + 1 end end
        local role, place = slot:match("^(%a+)|(.+)$")
        if n > 0 and role then out[#out + 1] = {role = role, place = place, n = n, vouched = n >= ns.VOUCH_NEED} end
    end
    table.sort(out, function(a, b) if a.place ~= b.place then return a.place < b.place end return a.role < b.role end)
    return out
end
function ns.myVouch(db, me, name, role, place)
    local by = (ns.pvePart(db, "vouches")[ns.idOf(db, name)] or {})[role .. "|" .. place]
    local v = by and by[ns.idOf(db, me)]
    return v ~= nil and not v.off
end
-- One line for the roster and Looking for group: only what two or more vouch for.
function ns.vouchLine(db, name)
    local parts = {}
    for _, v in ipairs(ns.vouchesFor(db, name)) do
        if v.vouched then parts[#parts + 1] = (v.role == "tank" and "tank " or "heal ") .. v.place .. " (" .. v.n .. ")" end
    end
    if #parts == 0 then return nil end
    return "Vouched: " .. table.concat(parts, ", ")
end

-- 238 Book of rulings, and who the Gatekeeper is (240). Both need three seals. -----------------------------------
ns.RULING_KEEP = 30
ns.addFeature({key = "rulings", name = "Book of rulings", line = "Inner Council's rulings with the reason for each, in the Handbook", group = "Guild"})
local function clean(t, most)
    if type(t) ~= "string" then return nil end
    t = t:gsub("[%c|]", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if t == "" or #t > most then return nil end
    return t
end
ns.cleanLine = clean
-- A member's name in a text, as a whole word. Names under 3 letters are not looked for.
function ns.namesIn(text, roster)
    local hay = " " .. tostring(text):lower():gsub("[^%w']", " ") .. " "
    for name in pairs(roster or {}) do
        local n = low(ns.shortName(name))
        if #n >= 3 and hay:find(" " .. n:gsub("%p", "%%%0") .. " ", 1) then return ns.shortName(name) end
    end
    return nil
end
function ns.buildRuling(by, title, text, reason, discipline, now, roster)
    title, text, reason = clean(title, 60), clean(text, 240), clean(reason, 240)
    assert(title, "Give the ruling a title, up to 60 letters")
    assert(text, "Write the ruling, up to 240 letters")
    assert(reason, "Give the reason, up to 240 letters")
    if discipline then
        local who = ns.namesIn(title .. " " .. text .. " " .. reason, roster)
        assert(not who, "A discipline ruling never names a member. Take out " .. tostring(who))
    end
    return ns.toJson({schema = "udl.ruling", version = 1, id = ("r%d"):format(now), by = by, title = title, text = text, reason = reason,
        discipline = discipline and true or false, at = math.floor(now)})
end
function ns.buildGatekeeper(by, name, now)
    return ns.toJson({schema = "udl.gatekeeper", version = 1, id = ("g%d"):format(now), by = by, name = tostring(name or ""), at = math.floor(now)})
end
ns.PEOPLE_SEALED = {["udl.ruling"] = true, ["udl.gatekeeper"] = true}
function ns.rulings(db)
    db.rulings = type(db.rulings) == "table" and db.rulings or {}
    db.peopleVotes = type(db.peopleVotes) == "table" and db.peopleVotes or {}
    return db.rulings
end
function ns.checkPeopleRecord(db, r, roster)
    if r.version ~= 1 or type(r.id) ~= "string" or #r.id > 24 or type(r.at) ~= "number" then return nil, "invalid record" end
    if r.schema == "udl.ruling" then
        if not (clean(r.title, 60) == r.title and clean(r.text, 240) == r.text and clean(r.reason, 240) == r.reason) then return nil, "invalid ruling" end
        if r.discipline and ns.namesIn(r.title .. " " .. r.text .. " " .. r.reason, roster) then return nil, "a discipline ruling never names a member" end
    else
        if type(r.name) ~= "string" or (r.name ~= "" and not (roster and roster[r.name])) then return nil, "not a guild member" end
    end
    return true
end
local function adoptPeople(db, r, roster)
    local ok, why = ns.checkPeopleRecord(db, r, roster)
    if not ok then return nil, why end
    if r.schema == "udl.ruling" then
        local all = ns.rulings(db)
        if all[r.id] then return "ruling-known", r.id end
        all[r.id] = {id = r.id, title = r.title, text = r.text, reason = r.reason, discipline = r.discipline == true, at = r.at}
        -- The newest stay. An older ruling makes room.
        local ids = {}
        for id in pairs(all) do ids[#ids + 1] = id end
        table.sort(ids, function(a, b) return all[a].at > all[b].at end)
        for i = ns.RULING_KEEP + 1, #ids do all[ids[i]] = nil end
        return "ruling", r.id
    end
    if db.gatekeeper and db.gatekeeper.at >= r.at then return "gatekeeper-known", r.id end
    db.gatekeeper = {name = r.name ~= "" and r.name or nil, pid = r.name ~= "" and ns.idOf(db, r.name) or nil, at = r.at}
    return "gatekeeper", r.name
end
function ns.receivePeopleRecord(db, json, record, sender, me, roster, sealed, now)
    now = now or time()
    ns.rulings(db)
    local key = ns.fingerprint(ns.minify(json))
    if sealed then
        local kind, reason = adoptPeople(db, record, roster)
        if not kind then return nil, reason end
        db.peopleVotes[key] = {json = ns.minify(json), sealers = {}, at = now, done = true}
        return "people-sealed", ns.minify(json)
    end
    local seat = roster[sender] and roster[sender].rank == "Inner Council" and roster[sender].seat
    if seat ~= "Arch Lich" and seat ~= "Officer" then return nil, "sender is not the Arch Lich or an Officer" end
    local vote = db.peopleVotes[key] or {json = ns.minify(json), sealers = {}, at = now}
    if vote.json ~= ns.minify(json) then return nil, "conflicting record" end
    if vote.done then return "people-known", record.id end
    vote.sealers[tostring(sender)] = seat
    db.peopleVotes[key] = vote
    if not ns.sealsComplete(vote) then return "people-vote", key end
    vote.done = true
    return adoptPeople(db, record, roster)
end
-- What an Inner Council member says again to those who come online: the sealed rulings and the Gatekeeper.
function ns.myPeopleRecords(db)
    ns.rulings(db)
    local out = {}
    for _, v in pairs(db.peopleVotes) do if v.done and type(v.json) == "string" then out[#out + 1] = v end end
    table.sort(out, function(a, b) return (a.at or 0) > (b.at or 0) end)
    for i, v in ipairs(out) do out[i] = v.json end
    for i = ns.RULING_KEEP + 2, #out do out[i] = nil end
    return out
end
-- The rulings, newest first, with a search word or none.
function ns.rulingList(db, word)
    local out = {}
    word = word and word ~= "" and tostring(word):lower() or nil
    for _, r in pairs(ns.rulings(db)) do
        if not word or (r.title .. " " .. r.text .. " " .. r.reason):lower():find(word, 1, true) then out[#out + 1] = r end
    end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.id < b.id end)
    return out
end
function ns.gatekeeperName(db, roster)
    local g = db.gatekeeper
    if not (g and g.name) then return nil end
    local name = (g.pid and ns.nameOfId(db, g.pid)) or g.name
    for rname in pairs(roster or {}) do if low(rname) == low(name) then return rname end end
    return nil
end

-- 239 Duty steps ------------------------------------------------------------------------------------------------
-- The text is the owner's to approve. Each job: {job = "...", ranks = {...}, steps = {{text = "...", opens = "Screen"}}}.
-- 0.256.0 (Decide 259): the owner approved the draft in docs/drafts/duty-steps.md. Its lines stand here word for word.
ns.DUTY_STEPS = {
    {job = "Judge a deed", ranks = {"Inner Council"}, steps = {
        {text = "Open the deed and read the member's note.", opens = "Deeds"},
        {text = "Look at each screenshot and the game log lines beside it.", opens = "Deeds"},
        {text = "Check the deed against the quest's own words, not against other members.", opens = "Deeds"},
        {text = "Choose Verified, Revision asked or Rejected, and write one line why.", opens = "Deeds"},
        {text = "A verified deed waits for three seals before Favor is authorized.", opens = "Seals"},
    }},
    {job = "Examine evidence", ranks = {"Knight"}, steps = {
        {text = "Open the deed a member sent.", opens = "Examinations"},
        {text = "Compare the screenshots with what the quest asks.", opens = "Examinations"},
        {text = "Write what is there and what is missing, in one line each.", opens = "Examinations"},
        {text = "Recommend. Inner Council judges, you do not.", opens = "Examinations"},
    }},
    {job = "Lead a Blooding", ranks = {"Knight"}, steps = {
        {text = "Post the Blooding with a day and a place.", opens = "The Blooding"},
        {text = "Before you ride, tell the Recruits the one rule: stay together.", opens = "The Blooding"},
        {text = "Mark each Recruit who came.", opens = "The Blooding"},
        {text = "Afterwards, say one thing each Recruit did well.", opens = "The Blooding"},
    }},
    {job = "Seal a Path", ranks = {"Inner Council"}, steps = {
        {text = "Open the Path the member sent.", opens = "Path approvals"},
        {text = "Check the Mandatory picks and the Favor it adds up to.", opens = "Path approvals"},
        {text = "Approve it, or return it with one line on what to change.", opens = "Path approvals"},
        {text = "An approved Path needs three seals. Add yours.", opens = "Seals"},
    }},
    {job = "Run a raid", ranks = {"Knight", "Inner Council"}, steps = {
        {text = "Post the raid with the day, the time and the roles you need.", opens = "Calendar"},
        {text = "Set the loot rule before the first pull and say it in raid chat.", opens = "Dungeons and raids"},
        {text = "Check who is ready before each boss.", opens = "Dungeons and raids"},
        {text = "After the raid, thank the group and note what went wrong.", opens = "Dungeons and raids"},
    }},
}
ns.DUTY_MOST = 5
ns.addFeature({key = "dutysteps", name = "Duty steps", line = "Step lists for Knight and Council jobs, in the Handbook and What do I do", group = "Guild"})
function ns.dutyJobs(rank)
    local out = {}
    for _, j in ipairs(ns.DUTY_STEPS) do
        local mine = false
        for _, r in ipairs(j.ranks or {}) do if r == rank then mine = true end end
        if mine and type(j.steps) == "table" and #j.steps > 0 then out[#out + 1] = j end
    end
    return out
end

-- 240 Raise a concern -------------------------------------------------------------------------------------------
-- A private line to the Gatekeeper and Inner Council. It is whispered to them alone and kept only by them.
ns.CONCERN_TEXT = 200
ns.CONCERN_OPEN = 5
ns.addFeature({key = "concerns", name = "Raise a concern", line = "A private line to the Gatekeeper and Inner Council, on My guild record", group = "Guild"})
function ns.concernReaders(db, roster, onlineOnly)
    local out, gate = {}, ns.gatekeeperName(db, roster)
    for name, m in pairs(roster or {}) do
        if (m.rank == "Inner Council" or (gate and low(name) == low(gate))) and (m.online or not onlineOnly) then out[name] = true end
    end
    return out
end
function ns.concernReader(db, roster, name)
    return ns.concernReaders(db, roster)[name] == true
end
ns.addPveRecord("udl.concern", {feature = "concerns", heard = "concernHeard", label = "Concern", take = function(db, r, ctx)
    local text = clean(r.text, ns.CONCERN_TEXT)
    if type(r.id) ~= "string" or not r.id:match("^[%w]+$") or #r.id > 24 or not text then return nil, "invalid concern" end
    if ctx.own then return nil, "your own concern" end
    local mine
    for name in pairs(ctx.roster) do if low(name) == low(ctx.me) then mine = name end end
    if not (mine and ns.concernReader(db, ctx.roster, mine)) then return nil, "not for this member" end
    local pid, why = ns.idBind(db, r.pid, ctx.who, ctx.roster)
    if not pid then return nil, why end
    local all = ns.pvePart(db, "concerns")
    local key = pid .. "#" .. r.id
    if not all[key] then
        local n = 0
        for k, c in pairs(all) do
            if c.at + 90 * DAY < ctx.now then all[k] = nil elseif c.pid == pid and not c.closed then n = n + 1 end
        end
        if n >= ns.CONCERN_OPEN then return nil, "five open concerns at most" end
        all[key] = {pid = pid, id = r.id, from = ctx.who, text = text, at = math.min(r.at, ctx.now)}
    end
    return key, "concern"
end})
ns.addPveRecord("udl.concern-ack", {feature = "concerns", heard = "concernHeard", label = "Concern received", take = function(db, r, ctx)
    local out = ns.pvePart(db, "concernsOut")
    local c = type(r.id) == "string" and out[r.id]
    if not c then return nil, "no such concern" end
    if not ns.concernReader(db, ctx.roster, ctx.who) and not (ctx.roster[ctx.who] and ctx.roster[ctx.who].rank == "Inner Council") then return nil, "not a reader" end
    c.received = c.received or math.min(r.at, ctx.now)
    return r.id, "received"
end})
-- The sender's own list, newest first.
function ns.concernsOut(db)
    local out = {}
    for id, c in pairs(ns.pvePart(db, "concernsOut")) do out[#out + 1] = {id = id, text = c.text, at = c.at, sent = c.sent, received = c.received} end
    table.sort(out, function(a, b) return a.at > b.at end)
    return out
end
function ns.concernsIn(db)
    local out = {}
    for key, c in pairs(ns.pvePart(db, "concerns")) do out[#out + 1] = {key = key, pid = c.pid, from = ns.nameOfId(db, c.pid) or c.from, text = c.text, at = c.at} end
    table.sort(out, function(a, b) return a.at > b.at end)
    return out
end

-- 247 What brought them -----------------------------------------------------------------------------------------
ns.BROUGHT_STAY = 30
ns.BROUGHT_RANKS = {Knight = true, ["Inner Council"] = true}
ns.addFeature({key = "brought", name = "What brought them", line = "Recruitment counts, per line and event, how many joined and stayed 30 days", group = "Guild"})
ns.addPveRecord("udl.brought", {feature = "brought", keep = 120 * DAY, heard = "peopleHeard", label = "What brought them",
    id = function(r) return low(tostring(r.forName)) end, take = function(db, r, ctx)
    local source = clean(r.source, 40)
    if not source or type(r.forName) ~= "string" or not ctx.roster[r.forName] then return nil, "invalid record" end
    if not ns.BROUGHT_RANKS[ctx.rank] then return nil, "Knights and above only" end
    local mine
    for name, m in pairs(ctx.roster) do if low(name) == low(ctx.me) then mine = m end end
    if not (mine and ns.BROUGHT_RANKS[mine.rank]) then return nil, "kept by Knights and above only" end
    local pid, why = ns.idBind(db, r.pid, ctx.who, ctx.roster)
    if not pid then return nil, why end
    local all = ns.pvePart(db, "brought")
    local key = ns.idOf(db, r.forName)
    local old = all[key]
    if old and old.at >= r.at then return key, "known" end
    all[key] = {name = ns.shortName(r.forName), source = source, at = r.at, by = pid, joined = old and old.joined or math.min(r.at, ctx.now)}
    return key, "brought"
end})
-- Per line and event: how many joined, and how many of those are still in the guild 30 days on. Counts only.
function ns.broughtCounts(db, roster, now)
    local by, order = {}, {}
    for key, e in pairs(ns.pvePart(db, "brought")) do
        local c = by[e.source]
        if not c then c = {source = e.source, joined = 0, stayed = 0, due = 0}; by[e.source] = c; order[#order + 1] = c end
        c.joined = c.joined + 1
        if e.joined + ns.BROUGHT_STAY * DAY <= now then
            c.due = c.due + 1
            local name = ns.nameOfId(db, key) or e.name
            local here = false
            for rname in pairs(roster or {}) do if low(rname) == low(name) then here = true end end
            if here then c.stayed = c.stayed + 1 end
        end
    end
    table.sort(order, function(a, b) if a.joined ~= b.joined then return a.joined > b.joined end return a.source < b.source end)
    return order
end
function ns.broughtOf(db, name)
    local e = ns.pvePart(db, "brought")[ns.idOf(db, name)]
    return e and e.source or nil
end
