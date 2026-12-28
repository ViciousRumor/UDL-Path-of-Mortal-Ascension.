local _, ns = ...

-- Balanced rewards (0.197.0): what one kill and one dungeon run may pay, and the amounts that stand on no other page.
-- One deed pays its largest bonus once. Bonuses that arrive later, by a message or a sacrifice, pay the difference.
ns.KILL_SAME = 60            -- seconds: the same enemy again this soon is the same kill, seen by two clocks
ns.KILL_KEEP = 86400         -- a bounty may be offered to Myrkul hours after the kill
ns.RUN_FIRST_MORE = 5        -- Souls for each newcomer after the first

-- What a bonus of n Souls still pays for a kill of this enemy. Shield of the Fallen, the automatic bounty and the vow share it.
function ns.killBest(db, enemy, at, n)
    local s = ns.souls(db)
    s.best = type(s.best) == "table" and s.best or {}
    local list, key, mine = s.best, ns.lowName(enemy), nil
    for i = #list, 1, -1 do
        local x = list[i]
        if math.abs(at - x.at) > ns.KILL_KEEP then table.remove(list, i)
        elseif x.who == key and math.abs(at - x.at) <= ns.KILL_SAME then mine = x end
    end
    if n <= 0 then return 0 end
    if not mine then mine = {who = key, at = at, paid = 0}; list[#list+1] = mine end
    local more = math.max(0, n - mine.paid)
    mine.paid = mine.paid + more
    return more
end

-- Newcomers: the first run, a learning run and a helping hand. The largest of the three counts, up to the most a run pays.
-- peek: only say what it would pay.
function ns.runBest(db, start, kind, n, peek)
    local r = ns.pvePart(db, "runbest")
    local by = r.start == start and r.by or {}
    local top, now = ns.pveNum(db, "newcomermost"), 0
    for _, v in pairs(by) do now = math.max(now, v) end
    local after = math.max(now, (by[kind] or 0) + math.max(0, n))
    local pays = math.min(top, after) - math.min(top, now)
    if not peek then
        r.start, r.by = start, by
        by[kind] = (by[kind] or 0) + math.max(0, n)
    end
    return pays
end

-- PvP cards: what the hand pays, up to the most a hand may.
function ns.vowWorth(db, h, now) return math.min(ns.pveNum(db, "cardsmost"), ns.vowPay(h, now)) end

local function set(key, name, line, choices, default, feature)
    ns.addPveSet({key = key, name = name, line = line, choices = choices, default = default, feature = feature})
end
set("soulsday", "Souls: most in a day", "From everything together. 0 is no limit", {0, 25, 50, 75, 100, 150}, 50, "souls")
set("soulsweek", "Souls: most in a week", "From everything together, Monday to Sunday. 0 is no weekly limit", {0, 100, 175, 250, 350, 525, 700, 1050}, 0, "souls")
set("killsday", "Souls: most from kills", "From the souls of enemies in a day. 0 is no limit", {0, 10, 15, 25, 40, 50}, 25, "souls")
set("bonusday", "Souls: most from kill bonuses", "Black List, Hunted, Shield and bounty in a day. 0 is no limit", {0, 5, 10, 15, 25, 40}, 15, "souls")
set("runsday", "Souls: most from dungeons", "Bone Deck, medals, quiz and helping in a day. 0 is no limit", {0, 10, 15, 25, 40, 50}, 25, "souls")
set("blacksouls", "Black List: Souls", "For a kill, once a day for each enemy", {0, 5, 10, 20, 30, 50}, 10, "blacklist")
set("crownday", "Crown of Bones: Souls a day", "One for each active minute in danger", {0, 5, 10, 15, 30, 60}, 15, "crown")
set("cardsmost", "PvP cards: at most", "The most one hand pays", {5, 10, 20, 30, 50}, 20, "pvpcards")
set("cardsday", "PvP cards: paid hands a day", "More hands count for the record", {0, 1, 2, 3}, 1, "pvpcards")
set("escortsouls", "Escort: Souls", "For each guildmate brought there safely", {0, 2, 3, 5, 10, 15}, 5, "escorts")
set("escortday", "Escort: times a day", "How often a member is paid", {1, 2, 3, 5}, 2, "escorts")
set("capsouls", "Past the cap: Souls", "For a battleground beside a member who needs rank points", {0, 2, 3, 5, 10}, 5, "pastcap")
set("deckday", "Bone Deck: paid hands a day", "At your level and with a guildmate", {0, 1, 2, 3, 5}, 3, "bonedeck")
set("newcomermost", "Helping newcomers: at most", "First run, Learning run and Helping hand in one run", {5, 10, 15, 20, 30}, 20, "firstrun")
