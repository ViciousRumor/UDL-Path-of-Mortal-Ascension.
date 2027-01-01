local _, ns = ...

-- Your own time (0.194.0): The Reaping, 30 minutes a member starts whenever they like, and Rested Souls, a warm first hour
-- after days away. Souls only. Every clock here is the server's, so moving the clock of the computer changes nothing.
-- PanelOwnTime.lua reads the game and calls this.
local low = ns.lowName

ns.addFeature({key = "reaping", name = "The Reaping", line = "Your own 30 minutes, any time. Beat your best score for Souls, once a day", group = "Guild life", trackers = {"reaping"}})
ns.addFeature({key = "restedsouls", name = "Rested Souls", line = "After 3 days or more away, your first hour back pays more Souls", group = "Guild life"})
ns.addFeature({key = "haul", name = "Tonight's haul", line = "Your Souls, best moment and closest goal, shown as you log out", group = "Guild life"})
ns.addAlert({key = "reaping", name = "The Reaping: your score at the end", feature = "reaping", group = "Guild life", sound = "legendary", cooldown = 0})
ns.addAlert({key = "reapask", name = "The Reaping: your group starts one", feature = "reaping", group = "Guild life", sound = "horn", cooldown = 0})
ns.BOX_SWITCH.reaping = "reaping"

-- The Reaping ------------------------------------------------------------------------------------------------------------------
ns.REAP_LENGTH = 1800
ns.REAP_JOIN = 120             -- seconds a group has to join the one that a member started
ns.REAP_TOP = 500              -- no score in the guild's list is higher than this
ns.addPveSet({key = "reap-quest", name = "The Reaping: a quest", line = "Points for a quest turned in. Each quest counts once a day", choices = {0, 1, 2, 3, 5}, default = 1, feature = "reaping"})
ns.addPveSet({key = "reap-kill", name = "The Reaping: an honorable kill", line = "Points for a kill with the enemy targeted", choices = {0, 1, 2, 3, 5}, default = 2, feature = "reaping"})
ns.addPveSet({key = "reap-rare", name = "The Reaping: a rare", line = "Points for a rare. Each rare counts once in a Reaping", choices = {0, 1, 2, 3, 5}, default = 3, feature = "reaping"})
ns.addPveSet({key = "reap-boss", name = "The Reaping: a dungeon boss", line = "Points for a dungeon boss. Each boss counts once in a Reaping", choices = {0, 1, 2, 3, 5}, default = 3, feature = "reaping"})
ns.addPveSet({key = "reap-same", name = "The Reaping: the same enemy", line = "How often one enemy player counts in a Reaping", choices = {1, 2, 3, 5}, default = 2, feature = "reaping"})
ns.addPveSet({key = "reap-souls", name = "The Reaping: Souls", line = "For beating your own best score", choices = {0, 2, 3, 5, 10}, default = 10, feature = "reaping"})
ns.addPveSet({key = "reap-day", name = "The Reaping: paid each day", line = "How often a new best pays one member in a day", choices = {1, 2, 3}, default = 1, feature = "reaping"})
ns.addPveSet({key = "reap-floor", name = "The Reaping: lowest score that pays", line = "A new best below this still counts, but pays nothing", choices = {1, 3, 5, 8, 10}, default = 5, feature = "reaping"})
ns.REAP_PAY = {key = "reaping", souls = "reap-souls", limit = "reap-day", per = "day"}

-- now: the one that runs. best: your best ever. week: this week's best. quests: those that counted today.
-- list: what guildmates share. sent: what the guild was told of you.
function ns.reaping(db)
    local b = ns.pvePart(db, "reaping")
    b.quests = type(b.quests) == "table" and b.quests or {}
    b.list = type(b.list) == "table" and b.list or {}
    return b
end
function ns.reapLive(db, now)
    local r = ns.reaping(db).now
    return r and now >= r.start and now < r.ends and r or nil
end
function ns.reapStart(db, now, start)
    local b = ns.reaping(db)
    assert(not b.now, "Your Reaping is running already")
    for id, day in pairs(b.quests) do if day ~= ns.dayKey(now) then b.quests[id] = nil end end
    start, b.day = start or now, ns.dayKey(now)
    b.now = {start = start, ends = start + ns.REAP_LENGTH, score = 0, n = {quest = 0, kill = 0, rare = 0, boss = 0}, ids = {}}
    return b.now
end
-- One deed. It is kept with the character at once, so a reload in the middle neither loses it nor counts it again.
function ns.reapDeed(db, kind, id, now)
    local b, r = ns.reaping(db), ns.reapLive(db, now)
    if not r or id == nil or tostring(id) == "" then return 0 end
    local points = ns.pveNum(db, "reap-" .. kind)
    if points <= 0 then return 0 end
    if kind == "quest" then
        -- A repeatable quest is one quest, however often it is turned in and however many times you start again.
        local key, day = tostring(id), ns.dayKey(now)
        if b.quests[key] == day then return 0 end
        b.quests[key] = day
    else
        -- A rare that is a boss too is one deed. A dungeon entered again brings back no points for the same boss.
        local key = (kind == "kill" and "foe|" or "npc|") .. low(id)
        local n = r.ids[key] or 0
        if n >= (kind == "kill" and ns.pveNum(db, "reap-same") or 1) then return 0 end
        r.ids[key] = n + 1
    end
    r.score, r.n[kind] = r.score + points, r.n[kind] + 1
    return points
end
-- The end, by the clock or by the member. The first score sets the best and pays nothing. pays: Souls are on.
function ns.reapEnd(db, now, pays)
    local b = ns.reaping(db)
    local r = b.now
    if not r then return nil end
    b.now = nil
    local out = {score = r.score, n = r.n, old = b.best, start = r.start, souls = 0}
    if r.score <= 0 then return out end
    local week = ns.weekKey(now)
    if ns.weekKey(math.min(now, r.ends)) == week and not (b.week and b.week.week == week and b.week.score >= r.score) then b.week = {week = week, score = r.score} end
    if not b.best then out.first, b.best = true, r.score
    elseif r.score > b.best then
        out.beat, b.best = true, r.score
        if pays and r.score >= ns.pveNum(db, "reap-floor") then out.souls = ns.pvePay(db, ns.REAP_PAY, now) end
    end
    return out
end
function ns.reapWeek(db, now)
    local w = ns.reaping(db).week
    return w and w.week == ns.weekKey(now) and w.score or 0
end
function ns.reapWords(o)
    local text = "The Reaping is over: " .. ns.plural(o.score, "point")
    if o.score <= 0 then return "The Reaping is over. Nothing counted" .. (o.old and ", and your best stands" or "") end
    if o.first then return text .. ". This is your best to beat" end
    if not o.beat then return ("%s. Your best is %d"):format(text, o.old) end
    return text .. ", a new best" .. (o.souls > 0 and (". %s for you"):format(ns.plural(o.souls, "Soul")) or "")
end
-- What to reach for the Souls, or nil when a new best pays nothing now.
function ns.reapGoal(db, now)
    local best, souls = ns.reaping(db).best, ns.pveNum(db, "reap-souls")
    if not best or souls <= 0 or ns.pvePaid(db, ns.REAP_PAY, now) >= ns.pveNum(db, "reap-day") then return nil, souls end
    return math.max(best + 1, ns.pveNum(db, "reap-floor")), souls
end

-- What a member who chose to appear on the Leaderboard shares: this week's best. 0 takes it back.
ns.addPveRecord("udl.reap", {feature = "reaping", keep = 7 * 86400, heard = "reapNews", id = function() return "week" end, take = function(db, r, ctx)
    local score = tonumber(r.score)
    if not (score and score == math.floor(score) and score >= 0 and score <= ns.REAP_TOP) then return nil, "invalid score" end
    if r.week ~= ns.weekKey(ctx.now) then return nil, "not this week" end
    local list = ns.reaping(db).list
    for k, x in pairs(list) do if x.week ~= r.week then list[k] = nil end end
    local old = list[low(ctx.who)]
    if old and (old.at > r.at or (old.at == r.at and (old.score == 0 or (score > 0 and old.score >= score)))) then return r.week, "known" end
    list[low(ctx.who)] = {by = ctx.who, week = r.week, score = score, at = r.at}
    return r.week, old and old.score == score and "known" or "new"
end})
function ns.reapBoard(db, now)
    local out, week = {}, ns.weekKey(now)
    for _, x in pairs(ns.reaping(db).list) do if x.week == week and x.score > 0 then out[#out+1] = x end end
    table.sort(out, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.by < b.by end)
    return out
end
-- The word a group hears: when it began, in server seconds.
function ns.reapText(start) return ("RG:%d"):format(start) end
function ns.reapRead(text) return tonumber(tostring(text):match("^RG:(%d+)$")) end

-- Rested Souls -----------------------------------------------------------------------------------------------------------------
ns.addPveSet({key = "rest-days", name = "Rested Souls: days away", line = "How long a character must be away", choices = {2, 3, 5, 7, 14}, default = 3, feature = "restedsouls"})
ns.addPveSet({key = "rest-hours", name = "Rested Souls: hours", line = "How long it lasts after the login", choices = {1, 2, 3}, default = 1, feature = "restedsouls"})
ns.addPveSet({key = "rest-souls", name = "Rested Souls: each time", line = "More Souls each time Souls are paid", choices = {0, 1, 2, 3}, default = 1, feature = "restedsouls"})
ns.addPveSet({key = "rest-most", name = "Rested Souls: at most", line = "More Souls in all for one return", choices = {5, 10, 15, 20}, default = 10, feature = "restedsouls"})

function ns.rested(db) return ns.pvePart(db, "rested") end
function ns.restSeen(db, now) ns.rested(db).seen = now end
-- Once at each login. older: the login splash's own stamp, for a character this version has not seen yet.
function ns.restLogin(db, now, older)
    local r = ns.rested(db)
    local last = tonumber(r.seen) or tonumber(older)
    r.seen = now
    if not last or now - last < ns.pveNum(db, "rest-days") * 86400 then return false end
    r.from, r.till, r.got, r.last = now, now + ns.pveNum(db, "rest-hours") * 3600, 0, nil
    return true
end
-- How many more Souls it can still pay, and the seconds left.
function ns.restLeft(db, now)
    local r = ns.rested(db)
    if not (r.till and now >= r.from and now < r.till) then return 0, 0 end
    return ns.pveNum(db, "rest-souls") > 0 and math.max(0, ns.pveNum(db, "rest-most") - (r.got or 0)) or 0, r.till - now
end
-- One payment more. The parts of one deed are paid in the same second and count as one payment.
function ns.restOffer(db, now)
    local r, left = ns.rested(db), ns.restLeft(db, now)
    if left <= 0 or r.last == now then return 0 end
    return math.min(left, ns.pveNum(db, "rest-souls"))
end
function ns.restTake(db, now, actual)
    actual = math.floor(tonumber(actual) or 0)
    if actual <= 0 then return 0 end
    local r = ns.rested(db)
    r.got, r.last = (r.got or 0) + actual, now
    return actual
end
function ns.restPay(db, now)
    local n = ns.restOffer(db, now)
    return n > 0 and ns.restTake(db, now, n) or 0
end
-- Every Soul a member earns goes through ns.earnSouls: the kills, G.addSouls and the few that pay by themselves. A stake
-- that comes back goes through ns.returnSouls, so it never counts. What a wager wins is paid inside ns.unrested.
-- ns.restBook, set by the panel, gives the ledger in use and the server's time while the switch is on.
local earn = ns.earnSouls
function ns.earnSouls(s, n, now)
    local got = earn(s, n, now)
    if got > 0 and not ns.restHold and ns.restBook then
        local db, at = ns.restBook()
        if db and db.souls == s then
            local want = ns.restOffer(db, at)
            if want > 0 then
                local extra = earn(s, want, now)
                if extra > 0 then ns.restTake(db, at, extra) end
            end
        end
    end
    return got
end
local function done(was, ok, ...)
    ns.restHold = was
    if not ok then error((...), 0) end
    return ...
end
function ns.unrested(fn, ...)
    local was = ns.restHold
    ns.restHold = true
    return done(was, pcall(fn, ...))
end

ns.PRACTICE_REAPING = {"ask", "score", "first", "beat", "board"}
ns.PRACTICE_RESTED = {"back", "paid", "over"}

-- Tonight's haul (0.250.0) -------------------------------------------------------------------------------------------------------
-- What one evening brought: read from the records other parts keep. It pays nothing and nothing is sent.
ns.HAUL_GAP = 600      -- seconds away that end an evening. A reload or a short break goes on with the same one.
ns.PRACTICE_HAUL = {"earn", "leave", "back"}
function ns.haul(db) return ns.pvePart(db, "haul") end
function ns.haulStart(db, now)
    local h = ns.haul(db)
    h.from, h.base, h.seen, h.told, h.top = now, ns.souls(db).earned, now, nil, nil
    return h
end
-- Called while the game runs. The first call after a longer absence closes the last evening and starts a new one.
function ns.haulSeen(db, now)
    local h = ns.haul(db)
    if h.from and math.abs(now - (tonumber(h.seen) or 0)) <= ns.HAUL_GAP then
        h.seen = now
        ns.haulTop(db, h)
        return h
    end
    if h.from then
        -- An evening with nothing leaves the one before it, which may still wait for a splash.
        local was = ns.haulOf(db, h.from, h.base, h.seen, h.top)
        if was.souls > 0 or was.best then h.last = not h.told and was or nil end
    end
    return ns.haulStart(db, now)
end
-- An Epic or Legendary soul comes before any other kill, also when the day's Souls were already full. Then the most Souls.
local function rare(r) local i = (ns.SOUL_TIER_BY[r.tier] or {}).index or 1 return i >= 4 and i or 0 end
local function better(a, b)
    if not b then return rare(a) > 0 or (tonumber(a.gain) or 0) > 0 end
    if rare(a) ~= rare(b) then return rare(a) > rare(b) end
    return (tonumber(a.gain) or 0) > (tonumber(b.gain) or 0)
end
-- The list of recent souls is short, so the best kill of the evening is kept on its own.
function ns.haulTop(db, h)
    local first = ns.souls(db).recent[1]
    if not first or first == ns.haulLook then return end
    ns.haulLook = first
    for _, r in ipairs(ns.souls(db).recent) do
        if (tonumber(r.at) or 0) >= h.from and (tonumber(r.at) or 0) <= h.seen and better(r, h.top) then h.top = {at = r.at, enemy = r.enemy, tier = r.tier, gain = r.gain} end
    end
end
-- The best moment, in this order: an Epic or Legendary soul, a level, a boss, a battleground won, then the best kill.
function ns.haulBest(db, from, to, kill)
    for _, r in ipairs(ns.souls(db).recent) do
        local at = tonumber(r.at) or 0
        if at >= from and at <= to and better(r, kill) then kill = r end
    end
    local slain = kill and tostring(kill.enemy or "An enemy") .. " slain"
    if kill and rare(kill) > 0 then return ("%s, %s soul"):format(slain, kill.tier == "epic" and "an Epic" or "a Legendary") end
    slain = slain and ("%s for %s"):format(slain, ns.plural(kill.gain, "Soul"))
    local level, boss, won
    for _, e in ipairs(db.log or {}) do
        if type(e.t) == "number" and e.t >= from and e.t <= to then
            local d = type(e.data) == "table" and e.data or {}
            if e.kind == "level" and tonumber(d.level) then level = math.max(level or 0, tonumber(d.level))
            elseif e.kind == "boss" and d.name then boss = tostring(d.name)
            elseif e.kind == "battleground" and d.won then won = tostring(e.detail or ""):match("^Battleground finished: (.-) %(won%)") or won end
        end
    end
    return level and "You reached level " .. level or boss and boss .. " defeated" or won and won .. " won" or slain
end
function ns.haulOf(db, from, base, to, top)
    return {from = from, to = to, souls = math.max(0, ns.souls(db).earned - (tonumber(base) or 0)), best = ns.haulBest(db, from, to, top)}
end
-- The goal closest to done. goals: {{name, have, need, view}}. One not begun or already done is left out.
function ns.haulGoal(goals)
    local best
    for _, g in ipairs(goals) do
        local have, need = tonumber(g.have), tonumber(g.need)
        if have and need and have > 0 and have < need and (not best or have / need > best.have / best.need) then best = g end
    end
    return best
end
-- The next step of each prestige mark that has steps.
function ns.haulMarks(db)
    local out, m = {}, ns.marks(db)
    for _, def in ipairs(ns.MARKS) do
        local n = m.counts[def.key] or 0
        local tier = def.kind == "tiers" and ns.markTier(def, n) + 1
        if tier and def.tiers[tier] then out[#out+1] = {name = ns.TIER_NAMES[tier] .. " " .. def.name, have = n, need = def.tiers[tier], view = "season"} end
    end
    return out
end
