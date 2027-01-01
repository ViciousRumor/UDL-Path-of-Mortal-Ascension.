local _, ns = ...

-- The Phylactery (0.191.0, owner request of December 24, 2026): a wager of your own Souls on one battleground, dungeon or
-- raid beside a guildmate. This file holds its rules and records. PanelPhyl.lua reads the game and calls it.
-- Nothing is sent inside an instance. Each addon keeps its own short log of who was in its group, who died and what fell.
-- After the run the holder asks the guildmate's addon, and only its word pays the bonus.

ns.PHYL_MAX = 20                -- Souls in one Phylactery
ns.PHYL_STAKES = {5, 10, 15, 20}
ns.PHYL_SHARE = 0.5             -- the bonus: this share of the stake
ns.PHYL_EVERY = 12 * 3600       -- one bonus in this time, for a player and all their characters
ns.PHYL_BELOW = 5               -- the end boss may be this many levels below you
ns.PHYL_ABOVE = 5               -- nobody in the group may be more than this many levels above the end boss
ns.PHYL_MATE_GAP = 60           -- a guildmate missing from the group this long did not stay
ns.PHYL_HIT = 10                -- you fought this many seconds ago at most when the boss fell
ns.PHYL_FIGHTS = 3              -- fights in a battleground that count as taking part
ns.PHYL_BACK = 600              -- a disconnect may last this long
ns.PHYL_RELOAD = 60             -- logging out in a fight: only a reload is back this soon
ns.PHYL_SETTLE = 30             -- after the first good word, others may still say you died
ns.PHYL_GIVE_UP = 86400         -- with no word for a day the stake returns
ns.PHYL_ASK = 60
ns.PHYL_SEEN = 2 * 86400        -- the group log is kept this long
ns.PHYL_NEAR = 120              -- seconds two addons may differ about one moment
ns.PHYL_AGAIN = 7200            -- a run left unfinished this lately cannot be picked up again

local function low(name) return ns.shortName(tostring(name or "")):lower() end
ns.PHYL_KINDS = {pvp = "battleground", party = "dungeon", raid = "raid"}

local BOOK = {"seen", "words", "paid", "payouts"}
function ns.phylactery(db)
    db.phylactery = type(db.phylactery) == "table" and db.phylactery or {}
    local p = db.phylactery
    for _, k in ipairs(BOOK) do p[k] = type(p[k]) == "table" and p[k] or {} end
    p.won, p.broken, p.lostSouls = tonumber(p.won) or 0, tonumber(p.broken) or 0, tonumber(p.lostSouls) or 0
    -- The old kind, a pot carried for a multiplier, is gone.
    p.on, p.called, p.banked, p.shattered, p.best = nil, nil, nil, nil, nil
    return p                    -- now, last, paidAt
end
function ns.phylBonus(stake) return math.floor((tonumber(stake) or 0) * ns.PHYL_SHARE) end

-- When the next one may be made: 12 hours after the last bonus of any character of yours. account: the shared save.
function ns.phylNextAt(db, account, main)
    local p = ns.phylactery(db)
    local at = math.max(tonumber(p.paidAt) or 0, tonumber(account and account.phylPaid) or 0, tonumber(p.paid[low(main)]) or 0)
    return at > 0 and at + ns.PHYL_EVERY or 0
end

-- Make one. mates: the guildmates in your group whose addon can vouch. id: any text of your own.
function ns.phylMake(db, stake, mates, now, id, nextAt)
    local p, s = ns.phylactery(db), ns.souls(db)
    stake = math.floor(tonumber(stake) or 0)
    assert(not p.now, "You already have a Phylactery")
    assert(now >= (nextAt or 0), ("Your next Phylactery is ready in %s"):format(ns.phylClock((nextAt or 0) - now)))
    assert(stake >= ns.PHYL_STAKES[1] and stake <= ns.PHYL_MAX, ("Put in %d to %d Souls"):format(ns.PHYL_STAKES[1], ns.PHYL_MAX))
    assert(s.held >= stake, ("You have %s"):format(ns.plural(s.held, "Soul")))
    assert(#mates > 0, "Group with a guildmate who runs the Black Ledger first")
    ns.spendSouls(s, stake)
    p.now = {id = id, stake = stake, made = now, state = "ready", mates = {}, gone = {}, fights = 0, bosses = 0}
    for _, m in ipairs(mates) do p.now.mates[low(m)] = ns.shortName(m) end
    return p.now
end
function ns.phylClock(secs)
    secs = math.max(0, math.ceil(secs))
    if secs >= 3600 then return ("%d h %d min"):format(math.floor(secs / 3600), math.floor(secs % 3600 / 60)) end
    return ("%d min"):format(math.max(1, math.ceil(secs / 60)))
end

-- Whether it may count here. spot: {kind, place, level, started, bosses, lastRun = {place, finished, at}}. nil and why.
function ns.phylFits(spot, now)
    if not ns.PHYL_KINDS[spot.kind or ""] then return nil, "It counts in battlegrounds, dungeons and raids" end
    if spot.kind == "pvp" then
        if spot.started then return nil, "This battleground had already started" end
        return true
    end
    if (spot.bosses or 0) > 0 then return nil, "A boss is already dead here" end
    if spot.kind == "party" then
        local range = ns.DUNGEON_LEVELS[ns.placeKey(spot.place)]
        if not (range and ns.DUNGEON_BOSSES[ns.placeKey(spot.place)]) then return nil, "This dungeon's end boss is not known yet" end
        if (tonumber(spot.level) or 0) - range[2] > ns.PHYL_BELOW then return nil, ("Its end boss is more than %d levels below you"):format(ns.PHYL_BELOW) end
        local last = spot.lastRun
        if last and ns.placeKey(last.place) == ns.placeKey(spot.place) and not last.finished and now - last.at < ns.PHYL_AGAIN then
            return nil, "You left a run here unfinished"
        end
    end
    return true
end
-- It is bound to this place now. until then nothing can break it.
function ns.phylBind(n, spot, now)
    n.state, n.kind, n.place, n.entered = "in", spot.kind, spot.place, now
    n.fights, n.bosses, n.gone, n.none, n.begun, n.pulled, n.first, n.why = 0, 0, {}, nil, nil, nil, nil, nil
    return n
end

-- Who stayed. here: the guildmates in the group now. A short gap is a loading screen or a disconnect.
function ns.phylMates(n, here, now)
    local have, left = {}, 0
    for _, m in ipairs(here) do have[low(m)] = true end
    for k in pairs(n.mates) do
        if have[k] then n.gone[k] = nil else n.gone[k] = n.gone[k] or now end
        if n.gone[k] and now - n.gone[k] >= ns.PHYL_MATE_GAP then n.mates[k], n.gone[k] = nil, nil else left = left + 1 end
    end
    return left
end
-- How many bosses must fall while you hold it: two, or one where the wing has only one.
function ns.phylNeeds(place, boss)
    local def = ns.DUNGEON_BOSSES[ns.placeKey(place)]
    for _, w in ipairs(def and def.wings or {}) do if w.final == boss then return math.min(2, #w.bosses) end end
    return math.min(2, def and #def.bosses or 2)
end

-- The end. broke: the stake is gone. back: it returns with no bonus. Each leaves p.last for the screen.
function ns.phylBreak(db, why, now)
    local p = ns.phylactery(db)
    local n = p.now
    if not n then return nil end
    p.now, p.broken, p.lostSouls = nil, p.broken + 1, p.lostSouls + n.stake
    p.last = {how = "broke", stake = n.stake, why = why, at = now, id = n.id}
    return p.last
end
function ns.phylReturn(db, why, now)
    local p = ns.phylactery(db)
    local n = p.now
    if not n then return nil end
    p.now = nil
    ns.returnSouls(ns.souls(db), n.stake)
    p.last = {how = "back", stake = n.stake, why = why, at = now, id = n.id}
    return p.last
end
-- Leaving the place it is bound to. A dungeon before its end boss, a battleground that began, a raid with a boss pulled.
function ns.phylLeave(db, now)
    local n = ns.phylactery(db).now
    if not n or n.state ~= "in" then return nil end
    if n.kind == "party" then return ns.phylBreak(db, "you left before the end boss died", now) end
    if n.kind == "pvp" and n.begun then return ns.phylBreak(db, "you left a battleground that had begun", now) end
    if n.kind == "raid" and n.pulled then return ns.phylBreak(db, "you left the raid after the first pull", now) end
    return ns.phylReturn(db, "you left before it began", now)
end
-- The boss fell or the match ended. me: {dead, afk, fought}. Returns "won", or the record of a stake that broke or returned.
function ns.phylFinish(db, what, me, now)
    local n = ns.phylactery(db).now
    if not n or n.state ~= "in" then return nil end
    if me.dead then return ns.phylBreak(db, "you died", now) end
    local why
    if n.kind == "pvp" then
        if not n.begun then why = "its start was not seen" elseif n.fights < ns.PHYL_FIGHTS then why = "you took too little part" end
    else
        if n.kind == "party" and n.bosses < ns.phylNeeds(n.place, what) then why = "the bosses before were already dead" end
        if not me.fought then why = "you were not in the fight" end
    end
    if me.afk then why = "you were away" end
    if n.none then why = n.none end
    if not next(n.mates) then why = "no guildmate stayed from start to finish" end
    if why then return ns.phylReturn(db, why, now) end
    n.state, n.finish, n.boss, n.words = "done", now, n.kind ~= "pvp" and what or nil, {}
    return "won"
end

-- The group log ----------------------------------------------------------------------------------------------------------------
-- Kept by every member's addon for its own groups, so a guildmate's word rests on what their own game showed.
-- fresh: a new match in the same battleground.
function ns.phylLog(db, place, kind, now, fresh)
    local seen = ns.phylactery(db).seen
    local r = seen[1]
    if not (r and r.place == place and r.kind == kind and now - r.to <= ns.PHYL_BACK and not (fresh and (r.began or r.over))) then
        r = {place = place, kind = kind, at = now, to = now, with = {}, bosses = {}}
        table.insert(seen, 1, r)
        for i = #seen, 1, -1 do if i > 12 or now - seen[i].to > ns.PHYL_SEEN then table.remove(seen, i) end end
    end
    r.to = now
    return r
end
-- people: {{name, dead}} in the group now.
function ns.phylLogGroup(r, people, now)
    r.to = math.max(r.to or 0, now)
    for _, m in ipairs(people) do
        local k = low(m.name)
        local w = r.with[k] or {from = now}
        r.with[k], w.to = w, now
        if m.dead then
            w.died = now
            w.deaths = type(w.deaths) == "table" and w.deaths or {}
            if w.deaths[#w.deaths] ~= now then w.deaths[#w.deaths+1] = now end
        end
    end
end
-- What this addon saw of a guildmate's run: "ok", "died" or "no". a: what they asked.
function ns.phylWitness(db, a, who, main, now)
    local made, first, finish = tonumber(a.made), tonumber(a.first), tonumber(a.finish)
    if not (made and first and finish) or finish > now + ns.PHYL_NEAR or finish < first - 5 then return "no" end
    local paid = tonumber(ns.phylactery(db).paid[low(main)])
    if paid and finish - paid < ns.PHYL_EVERY - 600 and paid < finish then return "no" end
    for _, r in ipairs(ns.phylactery(db).seen) do
        if r.place == a.place and r.kind == a.kind and r.at <= finish and r.to >= finish - ns.PHYL_NEAR then
            local w = r.with[low(who)]
            if not w then return "no" end
            if w.died and w.died >= first - 5 and w.died <= finish + 2 then return "died" end
            if type(w.deaths) == "table" then
                for _, dt in ipairs(w.deaths) do if dt >= first - 5 and dt <= finish + 2 then return "died" end end
            end
            if w.from > first + ns.PHYL_NEAR or w.to < finish - ns.PHYL_NEAR then return "no" end
            if a.kind == "pvp" then
                if not (r.over and math.abs(r.over - finish) <= ns.PHYL_NEAR and r.began and made <= r.began + ns.PHYL_NEAR) then return "no" end
            else
                local at = r.bosses[a.boss or ""]
                if not (at and math.abs(at - finish) <= ns.PHYL_NEAR) then return "no" end
                for _, t in pairs(r.bosses) do if t < made - ns.PHYL_NEAR then return "no" end end
            end
            return "ok"
        end
    end
    return "no"
end
-- What to do with the words that came: "wait", "pay", "broke" or "back".
function ns.phylSettle(n, now)
    local ok, asked, said = nil, 0, 0
    for k in pairs(n.mates) do
        asked = asked + 1
        local w = n.words[k]
        if w then
            said = said + 1
            if w.word == "died" then return "broke" end
            if w.word == "ok" then ok = math.min(ok or w.at, w.at) end
        end
    end
    if ok and (said == asked or now - ok >= ns.PHYL_SETTLE) then return "pay" end
    if not ok and said == asked or now - n.finish >= ns.PHYL_GIVE_UP then return "back" end
    return "wait"
end

-- Records ----------------------------------------------------------------------------------------------------------------------
-- ask: the holder's run. word: a guildmate's answer, heard by all. paid: the bonus, so every addon can check it.
ns.PHYL_WORDS = {ok = true, died = true, no = true}
ns.PHYL_MOST = 200            -- words kept of one member
ns.addPveRecord("udl.phyl", {feature = "phylactery", keep = ns.PHYL_SEEN, heard = "phylHeard", id = function(r) return r.what .. tostring(r.id) .. tostring(r.to or "") end,
    take = function(db, r, ctx)
        local id, p = tostring(r.id or ""):sub(1, 60), ns.phylactery(db)
        if id == "" then return nil, "no such Phylactery" end
        for _, k in ipairs({"words", "payouts"}) do for i, x in pairs(p[k]) do if ctx.now - x.at > 14 * 86400 then p[k][i] = nil end end end
        if r.what == "ask" then
            if not (ns.PHYL_KINDS[r.kind or ""] and type(r.place) == "string" and tonumber(r.made) and tonumber(r.first) and tonumber(r.finish)) then return nil, "not a run" end
            return id, "ask"
        elseif r.what == "word" then
            if not ns.PHYL_WORDS[r.word or ""] or low(r.to) == low(ctx.who) then return nil, "no such word" end
            local w = p.words[id] or {at = ctx.now, by = {}}
            p.words[id] = w
            -- 0.253.0: each word names its own runner, so nobody turns another's word away from them.
            w.tos = w.tos or {}
            for by in pairs(w.by) do w.tos[by] = w.tos[by] or w.to end
            local mine = low(ctx.who)
            w.to = w.to or low(r.to); w.tos[mine], w.by[mine] = low(r.to), r.word
            local rows = {}
            for i, x in pairs(p.words) do
                if x.by[mine] then rows[#rows+1] = {at = x.at, key = i, drop = function() x.by[mine] = nil; if not next(x.by) then p.words[i] = nil end end} end
            end
            ns.newestStay(rows, ns.PHYL_MOST)
            if p.now and p.now.id == id and p.now.state == "done" and ns.sameName(r.to, ctx.me) and p.now.mates[low(ctx.who)] then
                p.now.words[low(ctx.who)] = {word = r.word, at = ctx.now}
            end
            return id, "word"
        elseif r.what == "paid" then
            local n = math.max(0, math.min(ns.phylBonus(ns.PHYL_MAX), math.floor(tonumber(r.bonus) or 0)))
            if p.payouts[id] then return id, "known" end
            local withName
            if type(r.with) == "string" and r.with ~= "" then
                local cand = r.with:sub(1, 40)
                local m, mKey
                if ns.rosterEntry then m, mKey = ns.rosterEntry(ctx.roster, cand)
                elseif ctx.roster and ctx.roster[cand] then m, mKey = ctx.roster[cand], cand end
                if m then withName = ns.shortName(mKey or cand) end
            end
            p.payouts[id] = {who = ctx.who, bonus = n, at = r.at, with = withName}
            local rows = {}
            for i, x in pairs(p.payouts) do
                if type(x) == "table" and ns.sameName(x.who, ctx.who) then
                    rows[#rows + 1] = {at = tonumber(x.at) or 0, key = i, drop = function() p.payouts[i] = nil end}
                end
            end
            ns.newestStay(rows, ns.PHYL_PAYOUTS_MOST)
            local main = low(ns.mainOf(db, ctx.who))
            p.paid[main] = math.max(tonumber(p.paid[main]) or 0, r.at)
            return id, "paid"
        end
        return nil, "no such record"
    end})
ns.PHYL_PAYOUTS_MOST = 60
local function payoutUnproven(p, tallyMembers, id, x, now, roster)
    if type(x) ~= "table" or not x.who or now - (tonumber(x.at) or 0) <= 600 then return false end
    local whoLow = low(x.who)
    local w, good = p.words[id], false
    for by, word in pairs(w and w.by or {}) do
        if word == "ok" and by ~= whoLow and (w.tos and w.tos[by] or w.to) == whoLow then good = true; break end
    end
    if good then return false end
    local withName = x.with
    if withName and roster and next(roster) ~= nil then
        local m = ns.rosterEntry and ns.rosterEntry(roster, withName) or roster[withName]
        if not m then withName = nil end
    end
    local mate = withName and tallyMembers[low(withName)]
    local silent = withName and ns.sameName(withName, x.who) == false and not (mate and mate.at > x.at + 600)
    if silent and now - x.at < 7 * 86400 then return false end
    return true
end
function ns.phylUnprovenAll(db, now, roster)
    local p, out = ns.phylactery(db), {}
    local tallyMembers = ns.tallyBook(db).members
    for id, x in pairs(p.payouts) do
        if type(x) ~= "table" or now - (tonumber(x.at) or 0) > 14 * 86400 then
            p.payouts[id] = nil
        elseif payoutUnproven(p, tallyMembers, id, x, now, roster) then
            local k = low(x.who)
            out[k] = (out[k] or 0) + (tonumber(x.bonus) or 0)
        end
    end
    return out
end
-- The bonus Souls of a member that no guildmate's addon confirmed. They do not count on the leaderboard.
-- The guildmate named in the payout gets the time to come online: their word is sent again when they do.
function ns.phylUnproven(db, who, now, roster)
    local p, n = ns.phylactery(db), 0
    local tallyMembers = ns.tallyBook(db).members
    for id, x in pairs(p.payouts) do
        if type(x) == "table" and ns.sameName(x.who, who) and payoutUnproven(p, tallyMembers, id, x, now, roster) then
            n = n + (tonumber(x.bonus) or 0)
        end
    end
    return n
end
function ns.phylPay(db, account, main, now)
    local p = ns.phylactery(db)
    local n = p.now
    if not n or n.state ~= "done" then return nil end
    if now < ns.phylNextAt(db, account, main) then return ns.phylReturn(db, "your last bonus was less than 12 hours ago", now) end
    local s, want = ns.souls(db), ns.phylBonus(n.stake)
    local off = type(db.ui) == "table" and db.ui.soulsOff == true
    p.now, p.won, p.paidAt = nil, p.won + 1, now
    p.paid[low(main)] = now
    if account then account.phylPaid = now end
    ns.returnSouls(s, n.stake)
    local bonus = off and 0 or (ns.unrested and ns.unrested(ns.earnSouls, s, want, now) or ns.earnSouls(s, want, now))
    local owed = want > bonus and ns.soulsOwe(s, "phyl|" .. tostring(n.id), want - bonus, "Phylactery", "unrested") or 0
    p.last = {how = "paid", stake = n.stake, bonus = bonus, owed = owed > 0 and owed or nil, off = off or nil, at = now, id = n.id}
    for k, w in pairs(n.words) do if w.word == "ok" then p.last.with = n.mates[k] end end
    return p.last
end
function ns.phylLastLine(l)
    if l.how == "paid" then
        if l.off and (tonumber(l.bonus) or 0) == 0 and (tonumber(l.owed) or 0) > 0 then
            return ("%d Souls back. %d more wait until Souls are back on"):format(l.stake, l.owed)
        end
        local tail = (tonumber(l.owed) or 0) > 0 and (". %d more wait for a day with room"):format(l.owed) or ""
        return ("%d Souls back and %d more%s"):format(l.stake, l.bonus, tail)
    end
    if l.how == "broke" then return ("It broke: %s. %d Souls lost"):format(l.why, l.stake) end
    return ("%d Souls back, no bonus: %s"):format(l.stake, l.why)
end
-- The rules, as the popup shows them.
ns.PHYL_RULES = {
    {"Pays your stake back plus up to half more, rounded down"},
    {"Battleground: when it finishes. Make this before it starts", "good"},
    {"Dungeon: when the end boss dies. Make this before the first boss", "good"},
    {"Raid: when a boss dies. Make this before the first boss", "good"},
    {"A dungeon's end boss may be at most 5 levels below you", "good"},
    {"You must be alive, there and fighting, with a guildmate from start to finish", "good"},
    {"You lose it if you die, leave early or turn the Black Ledger off", "bad"},
    {"Only the stake back if no guildmate's addon confirms it", "warn"},
    {"Only the stake back if someone is more than 5 levels above the dungeon", "warn"},
    {"One bonus every 12 hours for all your characters", "warn"},
}
ns.PRACTICE_PHYL = {"make", "enter", "win", "paid", "break"}
