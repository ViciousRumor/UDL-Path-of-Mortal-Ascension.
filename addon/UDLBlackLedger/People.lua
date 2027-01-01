local addonName, ns = ...
-- The Black Ledger: people and leadership (0.237.0, ideas 231, 232, 238, 239, 240, 247).
-- Skill tags, vouched roles, the book of rulings, duty steps, a private concern line, and what brought a Recruit.
-- New member records here are kept by the member's permanent player ID, with the name for display only.
-- Shared data is a claim, never proof. No Favor and no Souls. Nothing here promotes, verifies or punishes.

local DAY = 86400
local low = ns.lowName
local takeWaitingConcernClose

-- Permanent player IDs ------------------------------------------------------------------------------------------
-- Each addon says its own ID on its own records. An ID belongs to the first member who claims it and follows that
-- member through a rename. A character with no readable ID (practice, tests) gets one made from its name.
function ns.nameId(name) return "n:" .. low(ns.shortName(tostring(name or ""))) end
function ns.idOk(pid) return type(pid) == "string" and #pid >= 3 and #pid <= 48 and pid:match("^[%w%-:' \128-\255]+$") ~= nil end
function ns.idBook(db)
    local b = ns.pvePart(db, "ids")
    b.byId = type(b.byId) == "table" and b.byId or {}
    b.byName = type(b.byName) == "table" and b.byName or {}
    return b
end
-- Moves what is kept under one ID to another: a member first known by name, whose real ID is heard later.
function ns.idMove(db, old, new)
    if old == new then return end
    for _, part in ipairs({"skills", "brought"}) do
        local p = ns.pvePart(db, part)
        if p[old] ~= nil and p[new] == nil then p[new] = p[old] end
        p[old] = nil
    end
    local vouches = ns.pvePart(db, "vouches")
    if type(vouches[old]) == "table" then
        if type(vouches[new]) ~= "table" then
            vouches[new] = vouches[old]
        else
            for slot, by in pairs(vouches[old]) do
                if type(by) == "table" then
                    vouches[new][slot] = type(vouches[new][slot]) == "table" and vouches[new][slot] or {}
                    for vpid, entry in pairs(by) do
                        local cur = vouches[new][slot][vpid]
                        if not cur or (tonumber(entry.at) or 0) > (tonumber(cur.at) or 0) then
                            vouches[new][slot][vpid] = entry
                        end
                    end
                end
            end
        end
        vouches[old] = nil
    end
    for _, slots in pairs(vouches) do
        if type(slots) == "table" then
            for _, by in pairs(slots) do
                if type(by) == "table" and by[old] ~= nil then
                    local cur = by[new]
                    if not cur or (tonumber(by[old].at) or 0) > (tonumber(cur.at) or 0) then
                        by[new] = by[old]
                    end
                    by[old] = nil
                end
            end
        end
    end
    local concerns = ns.pvePart(db, "concerns")
    local movedConcerns = {}
    for k, c in pairs(concerns) do
        if type(c) == "table" and c.pid == old then
            movedConcerns[#movedConcerns + 1] = {oldKey = k, newKey = new .. "#" .. tostring(c.id or ""), entry = c}
        end
    end
    for _, m in ipairs(movedConcerns) do
        m.entry.pid = new
        if concerns[m.newKey] == nil then
            concerns[m.newKey] = m.entry
        elseif m.entry.closed and not concerns[m.newKey].closed then
            concerns[m.newKey].closed = m.entry.closed
            concerns[m.newKey].closedBy = m.entry.closedBy
        end
        concerns[m.oldKey] = nil
    end
    if type(db.waitingConcernCloses) == "table" then
        local movedCloses = {}
        for k, w in pairs(db.waitingConcernCloses) do
            if type(w) == "table" and w.pid == old then
                movedCloses[#movedCloses + 1] = {oldKey = k, newKey = new .. "#" .. tostring(w.id or ""), entry = w}
            end
        end
        for _, m in ipairs(movedCloses) do
            m.entry.pid = new
            if db.waitingConcernCloses[m.newKey] == nil then db.waitingConcernCloses[m.newKey] = m.entry end
            db.waitingConcernCloses[m.oldKey] = nil
            local target = concerns[m.newKey]
            if type(target) == "table" then
                target.closed = target.closed or m.entry.at
                target.closedBy = target.closedBy or m.entry.sender
                db.waitingConcernCloses[m.newKey] = nil
            end
        end
        if takeWaitingConcernClose then
            local now = time and time() or 0
            for _, m in ipairs(movedConcerns) do
                local c = concerns[m.newKey]
                if type(c) == "table" and not c.closed and type(c.id) == "string" then
                    local w = takeWaitingConcernClose(db, new, c.from or ns.nameOfId(db, new), c.id, now)
                    if w then
                        c.closed = c.closed or w.at
                        c.closedBy = c.closedBy or w.sender
                    end
                end
            end
        end
        if type(db.waitingConcernCloses) == "table" and not next(db.waitingConcernCloses) then
            db.waitingConcernCloses = nil
        end
    end
end
function ns.idBind(db, pid, who, roster)
    if not ns.idOk(pid) then return nil, "invalid ID" end
    who = ns.shortName(who)
    if pid:sub(1, 2) == "n:" and pid ~= ns.nameId(who) then return nil, "that ID is another member's name" end
    local b = ns.idBook(db)
    local g = db.gatekeeper
    if type(g) == "table" and g.pid == pid and g.name and low(g.name) ~= low(who) then
        return nil, "that ID belongs to the Gatekeeper"
    end
    local owner = b.byId[pid]
    local ownerM = owner and roster and (ns.rosterEntry and ns.rosterEntry(roster, owner) or roster[owner])
    if owner and low(owner) ~= low(who) and ownerM then return nil, "that ID belongs to another member" end
    local had = b.byName[low(who)]
    if had and had ~= pid then
        -- A real ID never gives way to one made from a name, nor rotates to another real ID.
        if pid:sub(1, 2) == "n:" then return had end
        if had:sub(1, 2) ~= "n:" then return nil, "member already has a permanent ID" end
    end
    if owner and low(owner) ~= low(who) then b.byName[low(owner)] = nil end
    if had and had ~= pid then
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
    local myM = roster and (ns.rosterEntry and ns.rosterEntry(roster, me) or roster[me])
    local theirM = roster and (ns.rosterEntry and ns.rosterEntry(roster, name) or roster[name])
    local same = myM and theirM and myM.class and myM.class == theirM.class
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
local function validVouchPlace(place)
    if ns.DUNGEON_BOSSES and ns.DUNGEON_BOSSES[place] then return true end
    if ns.dungeonName and ns.dungeonName(place) then return true end
    for _, kind in ipairs({"Dungeon", "Raid"}) do
        for _, p in ipairs(ns.EVENT_PLACES and ns.EVENT_PLACES[kind] or {}) do
            if p.name and p.name:lower() == place:lower() then return true end
        end
    end
    return false
end
ns.addPveRecord("udl.vouch", {feature = "vouches", keep = 90 * DAY, heard = "peopleHeard", label = "Vouch",
    id = function(r) return low(tostring(r.forName)) .. "|" .. tostring(r.role) .. "|" .. tostring(r.place) end, take = function(db, r, ctx)
    if not ns.VOUCH_ROLES[r.role] or type(r.place) ~= "string" then return nil, "invalid vouch" end
    local place = r.place:gsub("^%s+", ""):gsub("%s+$", "")
    if place == "" or #place > 48 or place:find("[%c|]") or not validVouchPlace(place) then return nil, "invalid vouch" end
    local fm, fkey
    if type(r.forName) == "string" then
        fm = ctx.roster[r.forName]
        if fm then fkey = r.forName elseif ns.rosterEntry then fm, fkey = ns.rosterEntry(ctx.roster, r.forName) end
    end
    if not fm then return nil, "not a guild member" end
    local forName = fkey or r.forName
    if low(forName) == low(ctx.who) or (ns.mainOf and ns.sameName(ns.mainOf(db, forName), ns.mainOf(db, ctx.who))) then
        return nil, "nobody vouches for themselves"
    end
    local pid, why = ns.idBind(db, r.pid, ctx.who, ctx.roster)
    if not pid then return nil, why end
    local key = ns.idOf(db, forName)
    local all = ns.pvePart(db, "vouches")
    all[key] = type(all[key]) == "table" and all[key] or {}
    local slot = r.role .. "|" .. place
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
    local targetMain = ns.mainOf and low(ns.mainOf(db, name)) or low(name)
    for slot, by in pairs(ns.pvePart(db, "vouches")[ns.idOf(db, name)] or {}) do
        local n, seenMain = 0, {}
        for _, v in pairs(by) do
            if not v.off then
                local m = ns.mainOf and low(ns.mainOf(db, v.name)) or low(v.name)
                if m ~= targetMain and not seenMain[m] then
                    seenMain[m] = true
                    n = n + 1
                end
            end
        end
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
local function utf8Lower(s)
    return (tostring(s or ""):lower():gsub("\195([\128-\150\152-\158])", function(b)
        return "\195" .. string.char(b:byte(1) + 32)
    end))
end
local function utf8Len(s)
    return (select(2, s:gsub("[^\128-\191]", "")))
end
-- A member's name in a text, as a whole word. Names under 3 letters are not looked for.
function ns.namesIn(text, roster)
    local hay = " " .. utf8Lower(text):gsub("[^%w'\128-\255]", " ") .. " "
    local function matches(cand)
        if type(cand) ~= "string" or cand == "" then return false end
        local n = utf8Lower(cand):gsub("[^%w'\128-\255]", " "):gsub("^%s+", ""):gsub("%s+$", "")
        if utf8Len(n) < 3 then return false end
        return hay:find(" " .. n:gsub("%p", "%%%0") .. " ", 1) ~= nil
    end
    for name, m in pairs(roster or {}) do
        local full = ns.shortName(name)
        local first = ns.characterName and ns.characterName(full) or full:match("^(%S+)")
        if matches(full) or (first and first ~= full and matches(first)) then return full end
        if type(m) == "table" and type(m.display) == "string" and m.display ~= "" then
            local disp = ns.shortName(m.display)
            local dfirst = ns.characterName and ns.characterName(disp) or disp:match("^(%S+)")
            if matches(disp) or (dfirst and dfirst ~= disp and matches(dfirst)) then return full end
        end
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
local function isOfficer(roster, name)
    if type(roster) ~= "table" or type(name) ~= "string" or name == "" then return false end
    local m, _, ambig
    if ns.rosterEntry then
        m, _, ambig = ns.rosterEntry(roster, name)
        if ambig then return false end
    else
        m = roster[name]
        if not m then
            local want = low(name)
            for rname, row in pairs(roster) do if low(rname) == want then m = row; break end end
        end
    end
    return type(m) == "table" and not m.duplicate and m.rank == "Inner Council" and m.seat == "Officer"
end
function ns.checkPeopleRecord(db, r, roster)
    if r.version ~= 1 or type(r.id) ~= "string" or #r.id > 24 or type(r.at) ~= "number" then return nil, "invalid record" end
    if r.schema == "udl.ruling" then
        if not (clean(r.title, 60) == r.title and clean(r.text, 240) == r.text and clean(r.reason, 240) == r.reason) then return nil, "invalid ruling" end
        if r.discipline and ns.namesIn(r.title .. " " .. r.text .. " " .. r.reason, roster) then return nil, "a discipline ruling never names a member" end
    else
        if type(r.name) ~= "string" then return nil, "invalid record" end
        if r.name ~= "" and not isOfficer(roster, r.name) then return nil, "only an Officer can hold the Gatekeeper seat" end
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
local function trimPeopleVotes(db, now)
    local votes, done = db.peopleVotes, {}
    if type(votes) ~= "table" then return end
    local cutoff = now - 30 * 86400
    for k, v in pairs(votes) do
        if type(v) ~= "table" then
            votes[k] = nil
        elseif v.done then
            done[#done + 1] = {k = k, at = tonumber(v.at) or 0}
        elseif (tonumber(v.at) or 0) < cutoff then
            votes[k] = nil
        end
    end
    local limit = ns.RULING_KEEP + 2
    if #done > limit then
        table.sort(done, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.k < b.k end)
        for i = limit + 1, #done do votes[done[i].k] = nil end
    end
end
function ns.receivePeopleRecord(db, json, record, sender, me, roster, sealed, now)
    now = now or time()
    ns.rulings(db)
    local key = ns.fingerprint(ns.minify(json))
    if sealed then
        local kind, reason = adoptPeople(db, record, roster)
        if not kind then return nil, reason end
        db.peopleVotes[key] = {json = ns.minify(json), sealers = {}, at = now, done = true}
        trimPeopleVotes(db, now)
        return "people-sealed", ns.minify(json)
    end
    local seat = roster[sender] and roster[sender].rank == "Inner Council" and roster[sender].seat
    if seat ~= "Arch Lich" and seat ~= "Officer" then return nil, "sender is not the Arch Lich or an Officer" end
    local vote = db.peopleVotes[key] or {json = ns.minify(json), sealers = {}, at = now}
    if vote.json ~= ns.minify(json) then return nil, "conflicting record" end
    if vote.done then return "people-known", record.id end
    vote.sealers[tostring(sender)] = seat
    db.peopleVotes[key] = vote
    trimPeopleVotes(db, now)
    if not ns.sealsComplete(vote, roster) then return "people-vote", key end
    vote.done = true
    trimPeopleVotes(db, now)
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
local function duplicateMatch(roster, name)
    local want = low(name)
    local first = want:match("^%s*([^%s]+)")
    for rname, row in pairs(roster) do
        if type(row) == "table" and row.duplicate then
            local rk = low(rname)
            local rd = type(row.display) == "string" and low(row.display) or ""
            if rk == want or rd == want or (first and not want:find("%s") and (rk:match("^%s*([^%s]+)") == first or rd:match("^%s*([^%s]+)") == first)) then
                return true
            end
        end
    end
    return false
end
function ns.gatekeeperName(db, roster)
    local g = db.gatekeeper
    if not (type(g) == "table" and type(g.name) == "string" and g.name ~= "") or g.revoked then return nil end
    if type(roster) ~= "table" or not next(roster) then return nil end
    local m, rname, ambig
    if ns.rosterEntry then
        m, rname, ambig = ns.rosterEntry(roster, g.name)
    else
        for k, row in pairs(roster) do
            if low(k) == low(g.name) then m, rname = row, k; break end
        end
    end
    -- Temporarily unclear (shared first name or duplicate conflict): private concerns go to Inner Council alone,
    -- and the seat is not revoked for good.
    if ambig or (type(m) == "table" and m.duplicate) or (not m and duplicateMatch(roster, g.name)) then
        return nil
    end
    if type(m) == "table" and m.rank == "Inner Council" and m.seat == "Officer" then
        return rname
    end
    g.revoked = true
    return nil
end
function ns.gatekeeperClearable(db, roster)
    if ns.gatekeeperName(db, roster) then return true end
    local g = db.gatekeeper
    if not (type(g) == "table" and type(g.name) == "string" and g.name ~= "") then return false end
    if g.revoked then return true end
    if type(roster) == "table" and next(roster) ~= nil then
        local m, _, ambig = ns.rosterEntry and ns.rosterEntry(roster, g.name)
        if ambig or (not m and duplicateMatch(roster, g.name)) then return true end
        if type(m) == "table" then return m.duplicate or not (m.rank == "Inner Council" and m.seat == "Officer") end
        return true
    end
    return false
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
ns.WAITING_CONCERN_DAYS = 14
ns.WAITING_CONCERN_MOST = 40
ns.WAITING_CONCERN_PER_SENDER = 5
ns.WAITING_CONCERN_MAX_BYTES = 16000

local function pruneWaitingConcernCloses(db, now)
    local q = db.waitingConcernCloses
    if type(q) ~= "table" then return nil end
    local cutoff = now - ns.WAITING_CONCERN_DAYS * DAY
    for k, w in pairs(q) do
        local ts = type(w) == "table" and (tonumber(w.queuedAt) or tonumber(w.at)) or 0
        if type(w) ~= "table" or type(w.id) ~= "string" or type(w.sender) ~= "string" or ts < cutoff then
            q[k] = nil
        end
    end
    if not next(q) then db.waitingConcernCloses = nil; return nil end
    return q
end

local function queueWaitingConcernClose(db, r, ctx, at)
    if type(ctx.json) == "string" and #ctx.json > ns.WAITING_CONCERN_MAX_BYTES then
        return nil, "concern close too large"
    end
    pruneWaitingConcernCloses(db, ctx.now)
    db.waitingConcernCloses = type(db.waitingConcernCloses) == "table" and db.waitingConcernCloses or {}
    local q = db.waitingConcernCloses
    local pid = type(r.pid) == "string" and r.pid or ""
    local key = pid .. "#" .. r.id
    local forName = type(r.forName) == "string" and r.forName ~= "" and r.forName or nil
    if q[key] then
        if at < (tonumber(q[key].at) or at) then q[key].at = at end
        if forName and not q[key].forName then q[key].forName = forName end
        return r.id, "close-waiting"
    end
    local senderLow = low(ctx.who)
    local bySender, allRows = {}, {}
    for k, w in pairs(q) do
        local ts = tonumber(w.queuedAt) or tonumber(w.at) or 0
        allRows[#allRows + 1] = {k = k, ts = ts}
        if low(w.sender) == senderLow then bySender[#bySender + 1] = {k = k, ts = ts} end
    end
    table.sort(bySender, function(a, b) return a.ts < b.ts end)
    while #bySender >= ns.WAITING_CONCERN_PER_SENDER do
        local drop = table.remove(bySender, 1)
        q[drop.k] = nil
    end
    allRows = {}
    for k, w in pairs(q) do
        allRows[#allRows + 1] = {k = k, ts = tonumber(w.queuedAt) or tonumber(w.at) or 0}
    end
    table.sort(allRows, function(a, b) return a.ts < b.ts end)
    while #allRows >= ns.WAITING_CONCERN_MOST do
        local drop = table.remove(allRows, 1)
        q[drop.k] = nil
    end
    q[key] = {id = r.id, pid = pid ~= "" and pid or nil, forName = forName, sender = ctx.who, at = at, queuedAt = ctx.now}
    return r.id, "close-waiting"
end

local function concernPidMatches(db, c, rPid, rForName)
    if type(rPid) ~= "string" or rPid == "" then return true end
    if c.pid == rPid then return true end
    local owner = c.from or ns.nameOfId(db, c.pid)
    if not owner or owner == "" then return false end
    local rOwner = ns.nameOfId(db, rPid)
    if rOwner and low(owner) == low(rOwner) then return true end
    if ns.idOf(db, owner) == rPid or ns.nameId(owner) == rPid then return true end
    if type(rForName) == "string" and rForName ~= "" and low(owner) == low(rForName) then return true end
    return false
end

takeWaitingConcernClose = function(db, pid, who, id, now)
    local q = pruneWaitingConcernCloses(db, now)
    if not q then return nil end
    local fallbackPid = who and ns.nameId and ns.nameId(who) or nil
    local whoLow = who and low(who) or nil
    local best, dropKeys = nil, {}
    for k, w in pairs(q) do
        local match = false
        if w.id == id then
            if not w.pid or w.pid == "" or w.pid == pid or (fallbackPid and w.pid == fallbackPid) then
                match = true
            elseif whoLow then
                local wOwner = ns.nameOfId(db, w.pid)
                if (wOwner and low(wOwner) == whoLow) or (type(w.forName) == "string" and w.forName ~= "" and low(w.forName) == whoLow) then
                    match = true
                end
            end
        end
        if match then
            dropKeys[#dropKeys + 1] = k
            if not best or (tonumber(w.at) or 0) < (tonumber(best.at) or 0) then best = w end
        end
    end
    for _, k in ipairs(dropKeys) do q[k] = nil end
    if not next(q) then db.waitingConcernCloses = nil end
    return best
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
        local waitingClose = takeWaitingConcernClose(db, pid, ctx.who, r.id, ctx.now)
        if waitingClose then
            all[key] = {pid = pid, id = r.id, from = ctx.who, text = text, at = math.min(r.at, ctx.now),
                closed = waitingClose.at, closedBy = waitingClose.sender}
            return key, "concern-closed"
        end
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
ns.addPveRecord("udl.concern-close", {feature = "concerns", heard = "concernHeard", label = "Concern closed", take = function(db, r, ctx)
    if type(r.id) ~= "string" or not r.id:match("^[%w]+$") or #r.id > 24 then return nil, "invalid concern" end
    if r.pid ~= nil and not (ns.idOk and ns.idOk(r.pid)) then return nil, "invalid concern" end
    if r.forName ~= nil and (type(r.forName) ~= "string" or #r.forName > 60) then return nil, "invalid concern" end
    local sender = ctx.roster and (ns.rosterEntry and ns.rosterEntry(ctx.roster, ctx.who) or ctx.roster[ctx.who])
    if not (sender and sender.rank == "Inner Council") then return nil, "only Inner Council closes a concern" end
    local at = math.min(r.at, ctx.now)
    local hit = false
    local all = ns.pvePart(db, "concerns")
    local direct = type(r.pid) == "string" and all[r.pid .. "#" .. r.id]
    if direct then
        direct.closed, direct.closedBy = direct.closed or at, direct.closedBy or ctx.who
        hit = true
    else
        for _, c in pairs(all) do
            if type(c) == "table" and c.id == r.id and concernPidMatches(db, c, r.pid, r.forName) then
                c.closed, c.closedBy = c.closed or at, c.closedBy or ctx.who
                hit = true
            end
        end
    end
    local out = ns.pvePart(db, "concernsOut")
    local mine = out[r.id]
    if mine then
        mine.closed = mine.closed or at
        mine.received = mine.received or mine.closed
        hit = true
    end
    if not hit then
        local meName
        for name in pairs(ctx.roster or {}) do if low(name) == low(ctx.me) then meName = name; break end end
        if meName and ns.concernReader(db, ctx.roster, meName) then
            return queueWaitingConcernClose(db, r, ctx, at)
        end
        return nil, "no such concern"
    end
    return r.id, "closed"
end})
-- The sender's own list, newest first.
function ns.concernsOut(db)
    local out = {}
    for id, c in pairs(ns.pvePart(db, "concernsOut")) do out[#out + 1] = {id = id, text = c.text, at = c.at, sent = c.sent, received = c.received, closed = c.closed} end
    table.sort(out, function(a, b) return a.at > b.at end)
    return out
end
function ns.concernsIn(db, includeClosed)
    local out = {}
    for key, c in pairs(ns.pvePart(db, "concerns")) do
        if includeClosed or not c.closed then
            out[#out + 1] = {key = key, id = c.id, pid = c.pid, from = ns.nameOfId(db, c.pid) or c.from, text = c.text, at = c.at, closed = c.closed}
        end
    end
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
    local fm, fkey
    if type(r.forName) == "string" then
        fm = ctx.roster[r.forName]
        if fm then fkey = r.forName elseif ns.rosterEntry then fm, fkey = ns.rosterEntry(ctx.roster, r.forName) end
    end
    if not source or not fm then return nil, "invalid record" end
    local forName = fkey or r.forName
    if not ns.BROUGHT_RANKS[ctx.rank] then return nil, "Knights and above only" end
    local mine
    for name, m in pairs(ctx.roster) do if low(name) == low(ctx.me) then mine = m end end
    if not (mine and ns.BROUGHT_RANKS[mine.rank]) then return nil, "kept by Knights and above only" end
    local pid, why = ns.idBind(db, r.pid, ctx.who, ctx.roster)
    if not pid then return nil, why end
    local all = ns.pvePart(db, "brought")
    local key = ns.idOf(db, forName)
    local old = all[key]
    if old and old.at >= r.at then return key, "known" end
    all[key] = {name = ns.shortName(forName), source = source, at = r.at, by = pid, joined = old and old.joined or math.min(r.at, ctx.now)}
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

-- 0.257.0: four controls the designer's pictures show (owner: "Build them") ----------------------------------------
-- A. A day on a Recruit activity. It informs and reminds once. Nothing counts it, and nothing closes after it.
-- The handbook names no time for a Recruit activity, so none is set unless the Knight picks one.
ns.addFeature({key = "activitydue", name = "Activity day", line = "A Knight may name a day for a Recruit activity. It reminds once and never counts", group = "Guild"})
-- "YYYY-MM-DD" of a day that exists.
function ns.dayOk(day)
    if type(day) ~= "string" then return false end
    local y, m, d = day:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    y, m, d = tonumber(y), tonumber(m), tonumber(d)
    if not y or m < 1 or m > 12 or d < 1 or d > 31 then return false end
    local y2, m2, d2 = ns.addDays(y, m, d, 0)
    return y2 == y and m2 == m and d2 == d
end
-- A day in a few words: "Fri, 1 Jan".
function ns.dayWords(day)
    if not ns.dayOk(day) then return nil end
    local y, m, d = day:match("^(%d+)%-(%d+)%-(%d+)$")
    y, m, d = tonumber(y), tonumber(m), tonumber(d)
    return ns.DAY_NAMES[ns.weekday(y, m, d) + 1]:sub(1, 3) .. ", " .. ns.displayDate(day)
end
-- The day a Recruit activity may name: from the day before it was given (clocks differ) to a year on.
function ns.dueFits(due, assignedAt)
    local given = tostring(assignedAt or ""):sub(1, 10)
    if not (ns.dayOk(due) and ns.dayOk(given)) then return false end
    return due >= ns.shiftDay(given, -1) and due <= ns.shiftDay(given, 366)
end
-- Whether to remind now: the day before or the day itself, once, and only while nothing was reported.
-- After the day nothing is said at all.
function ns.dueRemind(a, today)
    if type(a) ~= "table" or not ns.dayOk(a.due) or a.report or a.ack or a.dueTold then return false end
    return today == a.due or today == ns.shiftDay(a.due, -1)
end

-- B. The figures on top of a Member Record: only numbers this Black Ledger holds about that member.
-- Favor shown is Favor that Inner Council already authorized with a credit. Nothing here awards any.
ns.addFeature({key = "recordfigures", name = "Member Record figures", line = "Up to four numbers this Black Ledger holds, on top of a Member Record", group = "Guild"})
ns.FIGURE_REPORT_RANKS = {Recruit = true, Initiate = true, Squire = true}
-- viewer: the rank of who looks. Judgments and Favor credits reach Inner Council alone, so a Knight sees neither.
-- Returns a list of {number, words}. A number this Black Ledger does not hold is left out, never shown as 0.
function ns.memberFigures(db, roster, character, viewer, today)
    local out, who = {}, nil
    for name in pairs(roster or {}) do if ns.sameName(name, character) or low(name) == low(tostring(character or "")) then who = name end end
    if not who or (viewer ~= "Inner Council" and viewer ~= "Knight") then return out end
    local rank = roster[who].rank
    local onPath = rank == "Initiate" or rank == "Squire"
    local mine = {}
    for _, entry in pairs(db.petitions or {}) do
        if type(entry) == "table" and ns.sameName(entry.character, who) and entry.rank == rank and ns.catalog[entry.questId or ""] then mine[#mine + 1] = entry end
    end
    if onPath and viewer == "Inner Council" then
        local draftId, draft = ns.approvedPlan(db, who, rank)
        local keptM = db.members and (db.members[low(who)] or db.members[tostring(character or ""):lower()])
        if draftId then
            local picks, favor, verified, paid, told = type(draft) == "table" and draft.mandatoryPicks == true, 0, 0, {}, {}
            for _, entry in ipairs(mine) do
                if ns.deedCounts(entry, who, rank, draftId, draft, keptM and keptM.resetAt) then
                    if entry.status == "Verified" and not told[entry.questId] then told[entry.questId] = true; verified = verified + 1 end
                    if entry.credit and not paid[entry.questId] then paid[entry.questId] = true; favor = favor + ns.questFavor(entry.questId, picks) end
                end
            end
            local epic = db.epics and db.epics[draftId]
            if rank == "Squire" and type(epic) == "table" and epic.credit then favor = favor + 100 end
            out[#out + 1] = {favor, "Favor authorized"}
            out[#out + 1] = {verified, verified == 1 and "deed verified" or "deeds verified"}
        end
    elseif onPath then
        local seen, n = {}, 0
        for _, entry in ipairs(mine) do if not seen[entry.questId] then seen[entry.questId] = true; n = n + 1 end end
        out[#out + 1] = {n, n == 1 and "deed sent in" or "deeds sent in"}
    end
    if ns.FIGURE_REPORT_RANKS[rank] then
        local n = 0
        for _, c in pairs(db.chronicles or {}) do if type(c) == "table" and c.json and ns.sameName(c.character, who) then n = n + 1 end end
        out[#out + 1] = {n, n == 1 and "report kept here" or "reports kept here"}
    end
    local kept = db.members and (db.members[low(who)] or db.members[tostring(character or ""):lower()])
    if type(kept) == "table" and kept.rank == rank and ns.dayOk(kept.entry) and ns.dayOk(today) and kept.entry <= today then
        local days = math.floor((ns.whenToMinutes(today .. " 00:00") - ns.whenToMinutes(kept.entry .. " 00:00")) / 1440 + .5)
        out[#out + 1] = {days, (days == 1 and "day as " or "days as ") .. ns.rankShown(rank, roster[who].seat)}   -- 0.268.0 (Decide 285)
    end
    return out
end

-- C. Mentor Evaluation: the handbook's scale is 0 to 10, and the slider keeps it. The saved entry is what a typed box gives.
ns.addFeature({key = "evalsliders", name = "Evaluation sliders", line = "Mentor Evaluation scores are set with sliders, 0 to 10 as the handbook says", group = "Guild"})
ns.EVAL_KEYS = {}
for _, c in ipairs(ns.EVAL_CRITERIA or {}) do ns.EVAL_KEYS[c.key] = true end
-- A score as the form keeps it: a whole number from 0 to 10, or nil.
function ns.evalScore(v)
    local n = tonumber(v)
    if not n or n ~= math.floor(n) or n < 0 or n > 10 then return nil end
    return n
end

-- D. Watch: a short word from Inner Council to a member listed there. Whispered to that member alone, on a click.
ns.WORD_TEXT = 200    -- letters in one word
ns.WORD_KEEP = 5      -- words of one sender a member keeps, the newest
ns.WORD_DAYS = 30     -- days a word stays on My guild record
ns.addFeature({key = "watchword", name = "Send a word", line = "Inner Council can send a short private word to a member listed on Watch", group = "Guild"})
ns.addPveRecord("udl.word", {feature = "watchword", council = true, heard = "wordHeard", label = "A word", take = function(db, r, ctx)
    if ctx.own then return nil, "your own word" end
    if not ns.featureOn(db.ui, "watchword") then return nil, "switched off" end
    local text = clean(r.text, ns.WORD_TEXT)
    if type(r.id) ~= "string" or not r.id:match("^[%w]+$") or #r.id > 24 or not text then return nil, "invalid word" end
    if type(r.to) ~= "string" or not (ns.sameName(r.to, ctx.me) or low(r.to) == low(ctx.me)) then return nil, "not for this member" end
    local all = ns.pvePart(db, "words")
    local key = low(ctx.who) .. "#" .. r.id
    if all[key] then return key, "known" end
    all[key] = {from = ctx.who, text = text, at = math.min(r.at, ctx.now)}
    local rows = {}
    for k, w in pairs(all) do
        if type(w) ~= "table" or (tonumber(w.at) or 0) + ns.WORD_DAYS * DAY < ctx.now then all[k] = nil
        elseif low(tostring(w.from)) == low(ctx.who) then rows[#rows + 1] = {at = w.at, key = k, drop = function() all[k] = nil end} end
    end
    ns.newestStay(rows, ns.WORD_KEEP)
    if not all[key] then return key, "known" end
    return key, "word"
end})
-- The words a member keeps, newest first.
function ns.wordsIn(db, now)
    local out = {}
    for key, w in pairs(ns.pvePart(db, "words")) do
        if type(w) == "table" and type(w.text) == "string" and (tonumber(w.at) or 0) + ns.WORD_DAYS * DAY >= now then out[#out + 1] = {key = key, from = w.from, text = w.text, at = w.at} end
    end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.key < b.key end)
    return out
end
