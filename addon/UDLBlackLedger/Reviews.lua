-- The Black Ledger: Death Review and class matchup notes (0.85.0).
-- A member asks their Mentor or any Knight to review a death. Only the two of them see it.
-- Matchup notes: guild-wide kills and deaths against each enemy class, split by our own classes, and one-line tips.
local _, ns = ...

ns.ENEMY_CLASSES = {"Warrior", "Paladin", "Hunter", "Rogue", "Priest", "Shaman", "Mage", "Warlock", "Druid"}
ns.TIP_MAX, ns.PINS_MAX = 120, 5

local function short(name) return ns.shortName(tostring(name or "")) end
local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function field(x) return type(x) == "string" and x or (type(x) == "number" and tostring(x) or "") end
local function reviewer(rank) return rank == "Knight" or rank == "Inner Council" end

function ns.reviews(db)
    db.reviews = type(db.reviews) == "table" and db.reviews or {}
    local r = db.reviews
    r.mine = type(r.mine) == "table" and r.mine or {}       -- reviews you asked for
    r.inbox = type(r.inbox) == "table" and r.inbox or {}     -- reviews asked of you
    r.given = tonumber(r.given) or 0
    return r
end

-- Death Review --------------------------------------------------------------------------------------------------------
-- d: a death from the war record {at, killer, class, zone, level, tags}, plus what you were fighting and who was near.
function ns.buildReviewAsk(me, to, d, question, now)
    to, question = short(to), trim(question)
    assert(to ~= "", "Pick a Knight or Inner Council member")
    assert(question ~= "" and #question <= 200, "Ask your question, up to 200 letters")
    local id = ("RV-%s-%d"):format(short(me):lower(), now)
    return '{"schema":"udl.review-ask","version":1,"id":' .. ns.quote(id) .. ',"by":' .. ns.quote(me) .. ',"to":' .. ns.quote(to)
        .. ',"question":' .. ns.quote(question) .. ',"killer":' .. ns.quote(d.killer or "") .. ',"class":' .. ns.quote(d.class or "")
        .. ',"level":' .. ns.quote(tostring(d.level or "")) .. ',"tags":' .. ns.quote(type(d.tags) == "table" and table.concat(d.tags, ",") or tostring(d.tags or ""))
        .. ',"fighting":' .. ns.quote(d.fighting or "") .. ',"zone":' .. ns.quote(d.zone or "") .. ',"nearby":' .. ns.quote(d.nearby or "")
        .. ',"diedAt":' .. math.floor(tonumber(d.at) or now) .. ',"at":' .. math.floor(now) .. "}"
end
function ns.buildReviewAnswer(me, ask, text, tip, now)
    text = trim(text)
    assert(text ~= "" and #text <= 400, "Write the review, up to 400 letters")
    tip = trim(tip)
    assert(#tip <= ns.TIP_MAX, "A tip is up to 120 letters")
    return '{"schema":"udl.review-answer","version":1,"id":' .. ns.quote(ask.id) .. ',"by":' .. ns.quote(me) .. ',"to":' .. ns.quote(ask.by)
        .. ',"text":' .. ns.quote(text) .. ',"tip":' .. ns.quote(tip) .. ',"class":' .. ns.quote(ask.class or "") .. ',"at":' .. math.floor(now) .. "}"
end
-- 0.252.0: what one member may fill. The newest stay.
ns.REVIEWS_MOST, ns.TIPS_MOST = 200, 300
function ns.receiveReview(db, record, sender, me, roster)
    local r = ns.reviews(db)
    if not roster[sender] or not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    if not ns.sameName(record.to, me) then return nil, "not for this character" end
    if type(record.id) ~= "string" then return nil, "invalid review" end
    if record.schema == "udl.review-ask" then
        local myMember = ns.rosterEntry and ns.rosterEntry(roster, me) or (roster and roster[me])
        if not reviewer(myMember and myMember.rank) then return nil, "only Knights and Inner Council review deaths" end
        -- 0.253.0: a request stays with the member who sent it.
        if r.inbox[record.id] and not ns.sameName(r.inbox[record.id].by, sender) then return nil, "that request belongs to another member" end
        local keep = {}
        for k, v in pairs(record) do keep[k] = v end
        keep.by = short(sender)
        for _, k in ipairs({"killer", "class", "level", "zone", "tags", "fighting", "nearby", "question"}) do
            keep[k] = field(record[k])
        end
        r.inbox[record.id] = keep
        local rows = {}
        for id, x in pairs(r.inbox) do
            if ns.sameName(x.by, sender) then rows[#rows+1] = {at = tonumber(x.at) or 0, key = id, drop = function() r.inbox[id] = nil end} end
        end
        ns.newestStay(rows, ns.REVIEWS_MOST)
        return "review-ask", record.id
    end
    local ask = r.mine[record.id]
    if not ask then return nil, "no such request" end
    if not ns.sameName(ask.to, sender) then return nil, "only the reviewer answers" end
    if type(record.text) ~= "string" then return nil, "invalid answer" end
    local text = trim(record.text)
    if text == "" or #text > 400 then return nil, "invalid answer" end
    if record.tip ~= nil and type(record.tip) ~= "string" then return nil, "invalid answer" end
    local tip = record.tip and trim(record.tip) or ""
    if #tip > ns.TIP_MAX then return nil, "invalid answer" end
    ask.answer, ask.tip, ask.answeredAt = text, tip, tonumber(record.at)
    return "review-answer", record.id
end
function ns.reviewLines(v)
    local out = {}
    local killer, class, level, zone = field(v.killer), field(v.class), field(v.level), field(v.zone)
    local tags, fighting, nearby, question = field(v.tags), field(v.fighting), field(v.nearby), field(v.question)
    out[#out+1] = ("Killed by %s%s%s in %s"):format(killer ~= "" and killer or "an unseen enemy", class ~= "" and (", " .. class) or "",
        level ~= "" and (" level " .. level) or "", zone ~= "" and zone or "an unknown zone")
    if tags ~= "" then out[#out+1] = "Tags: " .. tags end
    if fighting ~= "" then out[#out+1] = "Fighting: " .. fighting end
    if nearby ~= "" then out[#out+1] = "Guildmates near: " .. nearby end
    out[#out+1] = "Question: " .. question
    return out
end

-- Matchups ------------------------------------------------------------------------------------------------------------
function ns.matchups(db)
    db.matchups = type(db.matchups) == "table" and db.matchups or {}
    return db.matchups
end
local function normClass(class)
    local t = trim(class)
    if t == "" then return "" end
    local lo = t:lower()
    for _, c in ipairs(ns.ENEMY_CLASSES) do if c:lower() == lo then return c end end
    return t:sub(1, 1):upper() .. t:sub(2):lower()
end
-- Called for each guild kill and death report, with our member's class when the roster knows it.
function ns.matchupNote(db, record, ourClass)
    local enemy = normClass(record.class)
    if enemy == "" then return end
    local m = ns.matchups(db)
    m[enemy] = type(m[enemy]) == "table" and m[enemy] or {}
    local ours = trim(ourClass) ~= "" and normClass(ourClass) or "Unknown"
    local c = m[enemy][ours] or {k = 0, d = 0}
    if record.kind == "kill" then c.k = c.k + 1 elseif record.kind == "death" then c.d = c.d + 1 else return end
    m[enemy][ours] = c
end
function ns.matchupLines(db, class)
    local want = normClass(class)
    local lo = want:lower()
    local merged = {}
    for ek, tbl in pairs(ns.matchups(db)) do
        if type(tbl) == "table" and trim(ek):lower() == lo then
            for ours, c in pairs(tbl) do
                if type(c) == "table" then
                    local oc = normClass(ours)
                    if oc == "" then oc = "Unknown" end
                    local dst = merged[oc] or {k = 0, d = 0}
                    dst.k = dst.k + (tonumber(c.k) or 0)
                    dst.d = dst.d + (tonumber(c.d) or 0)
                    merged[oc] = dst
                end
            end
        end
    end
    local out, k, d = {}, 0, 0
    local list = {}
    for ours, c in pairs(merged) do k, d = k + c.k, d + c.d; list[#list+1] = {name = ours, k = c.k, d = c.d} end
    table.sort(list, function(a, b) if a.k + a.d ~= b.k + b.d then return a.k + a.d > b.k + b.d end return a.name < b.name end)
    out[1] = ("Against %ss: the guild killed %d, died %d"):format(want ~= "" and want or class, k, d)
    for i, c in ipairs(list) do
        if i > 6 then break end
        out[#out+1] = ("  Our %ss: %s, %s"):format(c.name, ns.plural(c.k, "kill"), ns.plural(c.d, "death"))
    end
    return out
end

-- Tips: one line, any member posts, members mark helpful, Knights pin up to 5 per class.
function ns.tips(db, class)
    db.tips = type(db.tips) == "table" and db.tips or {}
    if class then db.tips[class] = type(db.tips[class]) == "table" and db.tips[class] or {}; return db.tips[class] end
    return db.tips
end
function ns.buildTip(me, class, text, now)
    text = trim(text)
    assert(ns.matchupClass(class), "Pick an enemy class")
    assert(text ~= "" and #text <= ns.TIP_MAX, "A tip is one line, up to 120 letters")
    return '{"schema":"udl.tip","version":1,"id":' .. ns.quote(("TP-%s-%d"):format(short(me):lower(), now)) .. ',"by":' .. ns.quote(me)
        .. ',"class":' .. ns.quote(class) .. ',"text":' .. ns.quote(text) .. ',"at":' .. math.floor(now) .. "}"
end
function ns.buildTipMark(me, class, id, kind, now)
    return '{"schema":"udl.tip-mark","version":1,"by":' .. ns.quote(me) .. ',"class":' .. ns.quote(class) .. ',"id":' .. ns.quote(id)
        .. ',"kind":' .. ns.quote(kind) .. (now and ',"at":' .. math.floor(now) or "") .. "}"
end
function ns.matchupClass(class)
    for _, c in ipairs(ns.ENEMY_CLASSES) do if c == class then return c end end
    return nil
end
function ns.receiveTip(db, record, sender, roster, now)
    local member = roster[sender]
    if not member or not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    local class = ns.matchupClass(record.class)
    if not class then return nil, "not a class" end
    local list = ns.tips(db, class)
    if record.schema == "udl.tip" then
        local text = trim(record.text)
        if text == "" or #text > ns.TIP_MAX or type(record.id) ~= "string" then return nil, "invalid tip" end
        local tipAt = math.min(now + 600, tonumber(record.at) or now)
        list[record.id] = list[record.id] or {by = short(sender), text = text, at = tipAt, helpful = {}}
        local rows = {}
        for _, l in pairs(ns.tips(db)) do for id, t in pairs(l) do
            if ns.sameName(t.by, sender) then rows[#rows+1] = {at = tonumber(t.at) or 0, key = id, drop = function() l[id] = nil end} end
        end end
        ns.newestStay(rows, ns.TIPS_MOST)
        return "tip", record.id
    end
    local t = list[record.id]
    if not t then return nil, "no such tip" end
    if record.kind == "helpful" then
        if ns.sameName(t.by, sender) then return nil, "not your own tip" end
        t.helpful[short(sender)] = true
        return "tip-mark", record.id
    elseif record.kind == "pin" or record.kind == "unpin" then
        if not reviewer(member.rank) then return nil, "Knights and Inner Council pin tips" end
        local markAt = math.min(now + 600, tonumber(record.at) or now)
        if t.pinAt and markAt < t.pinAt then return "tip-mark", record.id end
        if record.kind == "pin" then
            local n = 0
            for _, other in pairs(list) do if other.pinned then n = n + 1 end end
            if n >= ns.PINS_MAX and not t.pinned then return nil, "5 tips are pinned for this class" end
            t.pinned, t.pinAt = short(sender), markAt
        else t.pinned, t.pinAt = nil, markAt end
        return "tip-mark", record.id
    end
    return nil, "invalid mark"
end
-- Pinned first, then most helpful, then newest.
function ns.tipList(db, class)
    local out = {}
    for id, t in pairs(ns.tips(db, class)) do
        local n = 0
        for _ in pairs(t.helpful) do n = n + 1 end
        out[#out+1] = {id = id, by = t.by, text = t.text, at = t.at, pinned = t.pinned, helpful = n}
    end
    table.sort(out, function(a, b)
        if (a.pinned and 1 or 0) ~= (b.pinned and 1 or 0) then return a.pinned ~= nil end
        if a.helpful ~= b.helpful then return a.helpful > b.helpful end
        return a.at > b.at
    end)
    return out
end
function ns.topTip(db, class)
    local list = class and ns.tipList(db, class) or {}
    return list[1]
end
