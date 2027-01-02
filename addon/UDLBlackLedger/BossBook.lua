local _, ns = ...

-- What the guild knows about a boss (0.184.0): one line from each member who killed it, what kills members there, and a
-- short quiz made from the boss cards. All of it stands on the boss cards of Dungeons and raids. Built on Pve.lua.
local low, plain = ns.lowName, ns.plainName

ns.NOTE_CHARS = 110
ns.NOTES_SHOWN = 3
ns.DEATH_CAUSES = 8            -- causes kept for each member on each boss
ns.QUIZ_LENGTH = 3
ns.addPveSet({key = "quizsouls", name = "Boss quiz: Souls", line = "For three right answers, once for each boss", choices = {0, 1, 2, 3, 5}, default = 2, feature = "bossquiz"})
ns.addPveSet({key = "quizday", name = "Boss quiz: paid each day", line = "How many quizzes pay one member in a day", choices = {1, 3, 5, 10}, default = 3, feature = "bossquiz"})
ns.QUIZ_PAY = {key = "quiz", souls = "quizsouls", limit = "quizday", per = "day"}

local function clean(x, n) return tostring(x or ""):gsub("[%c|]", " "):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, n or 60) end
local function names(r) return type(r.dungeon) == "string" and type(r.boss) == "string" and plain(r.dungeon) ~= "" and plain(r.boss) ~= "" and #r.dungeon <= 60 and #r.boss <= 60 end
function ns.bossKey(dungeon, boss) return plain(ns.briefingDungeon(dungeon) or dungeon) .. "|" .. plain(boss) end

-- The game may put The before a name, and a boss may be two or three units. ---------------------------------------------------
local oldPlace, oldMatch = ns.briefingDungeon, ns.briefingMatch
function ns.briefingDungeon(place) return oldPlace(place) or place and oldPlace((tostring(place):gsub("^[Tt]he ", ""))) or nil end
function ns.briefingMatch(db, dungeon, unitName)
    local boss = oldMatch(db, dungeon, unitName)
    if boss then return boss end
    for unit, b in pairs((ns.BRIEFINGS[dungeon] or {}).units or {}) do if plain(unit) == plain(unitName) then return b end end
end

-- Your own kills ---------------------------------------------------------------------------------------------------------
function ns.bossKillAdd(db, dungeon, boss, now)
    local all, key = ns.pvePart(db, "bosskills"), ns.bossKey(dungeon, boss)
    all[key] = {n = ns.bossKills(db, dungeon, boss) + 1, at = now, boss = clean(boss), dungeon = clean(dungeon)}
    return all[key].n
end
function ns.bossKills(db, dungeon, boss)
    local x, n = ns.pvePart(db, "bosskills")[ns.bossKey(dungeon, boss)], 0
    if x then return x.n end
    -- Runs from before this version count too.
    for _, r in ipairs(ns.runs(db).list) do
        if ns.samePlace(ns.briefingDungeon(r.place) or r.place, ns.briefingDungeon(dungeon) or dungeon) then for _, b in ipairs(r.bosses) do if plain(b) == plain(boss) then n = n + 1 end end end
    end
    return n
end

-- The notebook -------------------------------------------------------------------------------------------------------------
local function page(db, dungeon, boss, who)
    local all, key = ns.pvePart(db, "notebook"), ns.bossKey(dungeon, boss)
    all[key] = all[key] or {dungeon = clean(dungeon), boss = clean(boss), lines = {}}
    local lines = all[key].lines
    lines[low(who)] = lines[low(who)] or {by = ns.shortName(who), at = 0, text = "", agree = {}}
    return lines[low(who)], key
end
ns.NOTE_MOST = 200   -- bosses one member writes about
ns.addPveRecord("udl.boss-note", {feature = "bossnotes", keep = 180 * 86400, heard = "bbHeard", id = function(r) return ns.bossKey(r.dungeon, r.boss) end, take = function(db, r, ctx)
    if not (names(r) and type(r.text) == "string" and #r.text <= ns.NOTE_CHARS) then return nil, "invalid note" end
    local x, key = page(db, r.dungeon, r.boss, ctx.who)
    local text = clean(r.text, ns.NOTE_CHARS)
    if r.at < x.at or r.at == x.at and text == x.text then return key, "known" end
    if r.at == x.at then x.agree = {} end   -- changed within one second: nobody has agreed with the new words
    x.text, x.at = text, r.at
    local all, rows, me = ns.pvePart(db, "notebook"), {}, low(ctx.who)
    for k, p in pairs(all) do
        local mine = p.lines[me]
        if mine and mine.at > 0 then rows[#rows+1] = {at = mine.at, key = k, drop = function() p.lines[me] = nil; if not next(p.lines) then all[k] = nil end end} end
    end
    ns.newestStay(rows, ns.NOTE_MOST)
    return key, "new"
end})
ns.AGREE_MOST = 1000   -- lines one member agrees with
ns.addPveRecord("udl.boss-agree", {feature = "bossnotes", keep = 90 * 86400, heard = "bbHeard", id = function(r) return ns.bossKey(r.dungeon, r.boss) .. "|" .. low(r.who) end, take = function(db, r, ctx)
    if not (names(r) and type(r.who) == "string" and tonumber(r.of)) then return nil, "invalid record" end
    if ns.sameName(r.who, ctx.who) then return nil, "nobody agrees with their own line" end
    local x, key = page(db, r.dungeon, r.boss, r.who)
    local old = x.agree[low(ctx.who)]
    if old and old.at >= r.at then return key, "known" end
    local mine = low(ctx.who)
    x.agree[mine] = {of = tonumber(r.of), on = r.on == true or nil, at = r.at}
    local all, rows = ns.pvePart(db, "notebook"), {}
    for k, p in pairs(all) do for by, line in pairs(p.lines) do
        if line.agree[mine] then rows[#rows+1] = {at = line.agree[mine].at, key = k .. "|" .. by, drop = function()
            line.agree[mine] = nil
            if line.at == 0 and not line.gone and not next(line.agree) then p.lines[by] = nil; if not next(p.lines) then all[k] = nil end end
        end} end
    end end
    ns.newestStay(rows, ns.AGREE_MOST)
    return key, "new"
end})
ns.addPveRecord("udl.boss-noteoff", {feature = "bossnotes", council = true, keep = 180 * 86400, heard = "bbHeard", id = function(r) return ns.bossKey(r.dungeon, r.boss) .. "|" .. low(r.who) end, take = function(db, r)
    if not (names(r) and type(r.who) == "string" and tonumber(r.of)) then return nil, "invalid record" end
    local x, key = page(db, r.dungeon, r.boss, r.who)
    x.gone = math.max(x.gone or 0, tonumber(r.of))
    local all, rows = ns.pvePart(db, "notebook"), {}
    for k, p in pairs(all) do
        for by, line in pairs(p.lines) do
            if line.at == 0 and line.gone and not next(line.agree) then
                rows[#rows + 1] = {at = line.gone, key = k .. "|" .. by, drop = function()
                    p.lines[by] = nil
                    if not next(p.lines) then all[k] = nil end
                end}
            end
        end
    end
    ns.newestStay(rows, ns.NOTE_MOST)
    return key, "new"
end})
-- The lines of a boss, the most agreed first: {by, text, at, n, mine, agreed}.
function ns.bossNotes(db, dungeon, boss, me)
    local p, out = ns.pvePart(db, "notebook")[ns.bossKey(dungeon, boss)], {}
    for _, x in pairs(p and p.lines or {}) do
        if x.text ~= "" and x.at > (x.gone or 0) then
            local n = 0
            for _, a in pairs(x.agree) do if a.on and a.of == x.at then n = n + 1 end end
            local mineToo = x.agree[low(me)]
            out[#out+1] = {by = x.by, text = x.text, at = x.at, n = n, mine = ns.sameName(x.by, me), agreed = mineToo ~= nil and mineToo.on and mineToo.of == x.at or false}
        end
    end
    table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end if a.at ~= b.at then return a.at < b.at end return a.by < b.by end)
    return out
end

-- What kills us ------------------------------------------------------------------------------------------------------------
-- A member's name is not kept with the causes: a number made from it lets a member's newer count replace the older one.
function ns.hideName(name)
    local h = 5381
    for i = 1, #low(name) do h = (h * 33 + low(name):byte(i)) % 4294967296 end
    return ("%.0f"):format(h)
end
-- The cause in the game's death recap: the hit that killed, and the time of the last hit. entries: in any order, told by their time.
function ns.recapCause(entries, readable, at)
    readable = readable or function() return true end
    local last, best
    for _, e in ipairs(type(entries) == "table" and entries or {}) do
        if type(e) == "table" and readable(e.event) and type(e.event) == "string" and e.event:find("DAMAGE", 1, true) then
            local t, over = readable(e.timestamp) and tonumber(e.timestamp) or 0, readable(e.overkill) and tonumber(e.overkill) or -1
            if not last or t > last then last, best = t, e end
            if over and over >= 0 and t >= last then best = e end
        end
    end
    if not best then return nil end
    if at and last > 1e9 and last < at - (ns.RECAP_FRESH or 30) then return nil end
    if best.event:find("^SWING") then return "Melee hits", last end
    if best.event:find("^ENVIRONMENTAL") then
        local kind = readable(best.environmentalType) and tostring(best.environmentalType or "") or ""
        return kind ~= "" and clean(kind:sub(1, 1):upper() .. kind:sub(2):lower(), 40) or "The surroundings", last
    end
    if not readable(best.spellName) or type(best.spellName) ~= "string" or best.spellName == "" then return nil end
    return clean(best.spellName, 40), last
end
function ns.deathAdd(db, dungeon, boss, cause)
    local all, key = ns.pvePart(db, "mydeaths"), ns.bossKey(dungeon, boss)
    local x = all[key] or {dungeon = clean(dungeon), boss = clean(boss), causes = {}}
    all[key] = x
    x.causes[cause] = math.min(999, (x.causes[cause] or 0) + 1)
    local order = {}
    for c in pairs(x.causes) do order[#order+1] = c end
    table.sort(order, function(a, b) if x.causes[a] ~= x.causes[b] then return x.causes[a] > x.causes[b] end return a < b end)
    for i = ns.DEATH_CAUSES + 1, #order do if order[i] ~= cause then x.causes[order[i]] = nil end end
    x.dirty = true
    return x, key
end
ns.addPveRecord("udl.boss-deaths", {feature = "whatkills", keep = 120 * 86400, heard = "bbHeard", id = function(r) return ns.bossKey(r.dungeon, r.boss) end, take = function(db, r, ctx)
    if not (names(r) and type(r.causes) == "table") then return nil, "invalid record" end
    local causes, n = {}, 0
    for c, k in pairs(r.causes) do
        k = tonumber(k)
        if type(c) ~= "string" or #c > 40 or not k or k < 1 or k > 999 then return nil, "invalid record" end
        n = n + 1
        causes[clean(c, 40)] = math.floor(k)
    end
    if n > ns.DEATH_CAUSES + 1 then return nil, "invalid record" end
    local all, key, id = ns.pvePart(db, "bossdeaths"), ns.bossKey(r.dungeon, r.boss), ns.hideName(ctx.who)
    all[key] = all[key] or {who = {}}
    local old = all[key].who[id]
    if old and old.at >= r.at then return key, "known" end
    all[key].who[id] = {causes = causes, at = r.at}
    return key, "new"
end})
-- The guild's causes on a boss, the most deaths first: {{cause, n}}, and all deaths counted.
function ns.deathCauses(db, dungeon, boss)
    local p, sum, out, total = ns.pvePart(db, "bossdeaths")[ns.bossKey(dungeon, boss)], {}, {}, 0
    for _, x in pairs(p and p.who or {}) do for c, n in pairs(x.causes) do sum[c] = (sum[c] or 0) + n; total = total + n end end
    for c, n in pairs(sum) do out[#out+1] = {c, n} end
    table.sort(out, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    return out, total
end
function ns.deathLine(db, dungeon, boss)
    local list, out = ns.deathCauses(db, dungeon, boss), {}
    for i, x in ipairs(list) do if i <= 3 then out[i] = x[1] .. " " .. x[2] end end
    return #out > 0 and table.concat(out, ", ") or nil
end
-- The top answers of What went wrong on this boss, counted by this addon.
function ns.wrongAdd(db, dungeon, boss, answer)
    local all, key = ns.pvePart(db, "wrong"), ns.bossKey(dungeon, boss)
    all[key] = all[key] or {}
    all[key][answer] = (all[key][answer] or 0) + 1
end
function ns.wrongTop(db, dungeon, boss)
    local best, n
    for a, k in pairs(ns.pvePart(db, "wrong")[ns.bossKey(dungeon, boss)] or {}) do if not n or k > n or k == n and a < best then best, n = a, k end end
    return best, n
end

-- The quiz -------------------------------------------------------------------------------------------------------------------
-- Only bosses whose dungeon has no unconfirmed mark, and only what their cards say. A line that names its boss is left out.
local function names2(boss)
    local out = {}
    for w in tostring(boss):gmatch("[%a']+") do if #w > 3 then out[#out+1] = plain(w) end end
    return #out > 0 and out or {plain(boss)}
end
function ns.quizLines(db, dungeon, boss)
    local d, out, parts = ns.BRIEFINGS[dungeon], {}, names2(boss)
    if not d or d.mark or (d.unsure or {})[boss] then return out end
    for _, l in ipairs((ns.briefing(db, dungeon, boss))) do
        local named = false
        for _, w in ipairs(parts) do if plain(l):find(w, 1, true) then named = true end end
        if not named then out[#out+1] = l end
    end
    return out
end
-- Three questions: {text, options = {three}, right = which}. nil when the card has nothing to ask about.
function ns.bossQuiz(db, dungeon, boss, rnd)
    rnd = rnd or math.random
    local mine = ns.quizLines(db, dungeon, boss)
    if #mine == 0 then return nil end
    local places, bosses, far, lines, own = {}, {}, {}, {}, {}
    for _, l in ipairs((ns.briefing(db, dungeon, boss))) do own[plain(l)] = true end
    local here = {}
    for _, b in ipairs(ns.briefingBosses(db, dungeon)) do here[plain(b)] = true end
    for name, d in pairs(ns.BRIEFINGS) do
        if not d.mark then
            -- A boss that stands in two places, and a line that stands on two cards, would have two right answers.
            if name ~= dungeon and not ns.briefingMatch(db, name, boss) then places[#places+1] = name end
            for _, b in ipairs(ns.briefingBosses(db, name)) do
                local twin = (d.unsure or {})[b] ~= nil
                for _, l in ipairs((ns.briefing(db, name, b))) do twin = twin or own[plain(l)] end
                if plain(b) ~= plain(boss) and not twin then
                    local list = name == dungeon and bosses or not here[plain(b)] and far
                    if list then list[#list+1] = b end
                    for _, l in ipairs(ns.quizLines(db, name, b)) do if not own[plain(l)] then lines[#lines+1] = l end end
                end
            end
        end
    end
    local out, asked = {}, {}
    local function ask(text, right, from)
        local used, options = {[right] = true}, {right}
        for _ = 1, 2 do
            local left = {}
            for _, x in ipairs(from) do if not used[x] then left[#left+1] = x end end
            if #left == 0 then return end
            table.sort(left)
            local x = left[rnd(1, #left)]
            used[x] = true
            options[#options+1] = x
        end
        local at = rnd(1, 3)
        options[1], options[at] = options[at], options[1]
        out[#out+1] = {text = text, options = options, right = at}
    end
    local first = mine[rnd(1, #mine)]
    asked[first] = true
    ask("What does the card of " .. boss .. " say?", first, lines)
    local second
    for _, l in ipairs(mine) do if not asked[l] then second = second or l end end
    local pool = #bosses >= 2 and bosses or far
    if second then ask("Whose card says: " .. second, boss, pool)
    elseif #bosses > 0 then ask("Who else stands in " .. dungeon .. "?", bosses[rnd(1, #bosses)], far) end
    ask("Where do you meet " .. boss .. "?", dungeon, places)
    return #out == ns.QUIZ_LENGTH and out or nil
end
function ns.quizReady(db, dungeon, boss) return #ns.quizLines(db, dungeon, boss) > 0 end
function ns.quizDone(db, dungeon, boss) return ns.pvePart(db, "quiz")[ns.bossKey(dungeon, boss)] ~= nil end

ns.PRACTICE_BOSSBOOK = {"kill", "agree", "deaths", "quiz"}

ns.addFeature({key = "bossnotes", name = "Boss notebook", line = "One tip from each member after a kill. The best three show on the boss card", group = "PvE", head = "Bosses"})
ns.addFeature({key = "whatkills", name = "What kills us", line = "What killed members on each boss, from their own death recap. No names", group = "PvE", head = "Bosses"})
ns.addFeature({key = "bossquiz", name = "Boss quiz", line = "Three questions from the boss cards. Souls once for each boss, a few a day", group = "PvE", head = "Bosses"})
ns.addAlert({key = "bossnote", name = "Your first kill of a boss, with its note box", feature = "bossnotes", group = "PvE", sound = "rush", cooldown = 0})
