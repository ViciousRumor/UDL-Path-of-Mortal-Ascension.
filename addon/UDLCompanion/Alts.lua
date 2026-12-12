-- Your characters, after Altoholic: what each character on this account has and where it stands,
-- kept as you play each one. It stays on this account (saved with the addon's account data); the
-- Companion uses it only on your own screens: item counts on your other characters in tooltips,
-- shopping lists and My gear, and your other characters' professions on the Crafters page.
local _, ns = ...

ns.STANDING = {"Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted"}
ns.ITEM_PLACES = {"bags", "bank", "mail", "equipped"}

function ns.formatMoney(copper)
    copper = math.floor(tonumber(copper) or 0)
    local g, s, c = math.floor(copper / 10000), math.floor(copper % 10000 / 100), copper % 100
    if g > 0 then
        local digits = tostring(g):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
        return ("%sg %ds %dc"):format(digits, s, c)
    end
    if s > 0 then return ("%ds %dc"):format(s, c) end
    return c .. "c"
end

function ns.formatDuration(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    local d, h, m = math.floor(seconds / 86400), math.floor(seconds % 86400 / 3600), math.floor(seconds % 3600 / 60)
    if d > 0 then return ("%dd %dh"):format(d, h) end
    if h > 0 then return ("%dh %dm"):format(h, m) end
    return ("%dm"):format(m)
end

function ns.restPercent(rest, xpMax)
    if not rest or not xpMax or xpMax <= 0 then return 0 end
    return math.min(150, math.floor(rest / xpMax * 100 + 0.5))
end

-- env: now()
function ns.newAltStore(db, env)
    local alts = {}
    db.chars = db.chars or {}
    db.itemNames = db.itemNames or {}

    function alts.key(name, realm) return tostring(name) .. "-" .. tostring(realm or "?") end

    function alts.char(key)
        local c = db.chars[key]
        if not c then
            local name, realm = key:match("^(.-)%-(.*)$")
            c = {key = key, name = name or key, realm = realm or "?", items = {}, itemsAt = {}, professions = {},
                cooldowns = {}, reps = {}, lockouts = {}}
            db.chars[key] = c
        end
        return c
    end

    function alts.update(key, fields)
        local c = alts.char(key)
        for k, v in pairs(fields) do c[k] = v end
        return c
    end

    function alts.noteName(id, name)
        if id and name and name ~= "" then db.itemNames[id] = name end
    end

    -- Items in one place: list of {id, count, name}. Replaces what was there.
    function alts.setItems(key, place, list)
        local c = alts.char(key)
        local counts = {}
        for _, it in ipairs(list) do
            if it.id then
                counts[it.id] = (counts[it.id] or 0) + (it.count or 1)
                alts.noteName(it.id, it.name)
            end
        end
        c.items[place] = counts
        c.itemsAt[place] = env.now()
        return counts
    end

    -- Where an item is, on every character: list of {key, name, class, places = {bags=n...}, total}.
    function alts.counts(itemID)
        local out = {}
        for key, c in pairs(db.chars) do
            local places, total = {}, 0
            for _, place in ipairs(ns.ITEM_PLACES) do
                local n = c.items[place] and c.items[place][itemID]
                if n and n > 0 then places[place] = n; total = total + n end
            end
            if total > 0 then out[#out + 1] = {key = key, name = c.name, class = c.class, places = places, total = total} end
        end
        table.sort(out, function(a, b) if a.total ~= b.total then return a.total > b.total end return a.name < b.name end)
        return out
    end

    -- How many your other characters hold (not this one).
    function alts.countOthers(itemID, meKey)
        local total, list = 0, {}
        for _, e in ipairs(alts.counts(itemID)) do
            if e.key ~= meKey then total = total + e.total; list[#list + 1] = e end
        end
        return total, list
    end

    -- Search items by name across every character. Returns up to max results {id, name, total, holders}.
    function alts.search(query, max)
        query = tostring(query or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        if query == "" then return {} end
        local found = {}
        for id, name in pairs(db.itemNames) do
            if name:lower():find(query, 1, true) then
                local holders = alts.counts(id)
                if #holders > 0 then
                    local total = 0
                    for _, h in ipairs(holders) do total = total + h.total end
                    found[#found + 1] = {id = id, name = name, total = total, holders = holders}
                end
            end
        end
        table.sort(found, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.id < b.id end)
        local out = {}
        for i = 1, math.min(#found, max or 60) do out[i] = found[i] end
        return out, #found
    end

    function alts.list()
        local out = {}
        for _, c in pairs(db.chars) do out[#out + 1] = c end
        table.sort(out, function(a, b)
            if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
            return a.name < b.name
        end)
        return out
    end

    function alts.totals()
        local gold, played, n = 0, 0, 0
        for _, c in pairs(db.chars) do
            gold, played, n = gold + (c.gold or 0), played + (c.played or 0), n + 1
        end
        return gold, played, n
    end

    function alts.forget(key) db.chars[key] = nil end

    -- Lockouts not yet reset, soonest reset first.
    function alts.lockouts(c, now)
        local out = {}
        for _, l in ipairs(c.lockouts or {}) do if (l.resetAt or 0) > now then out[#out + 1] = l end end
        table.sort(out, function(a, b) return a.resetAt < b.resetAt end)
        return out
    end

    -- Crafting cooldowns: {name, readyAt, ready}.
    function alts.cooldowns(c, now)
        local out = {}
        for name, readyAt in pairs(c.cooldowns or {}) do out[#out + 1] = {name = name, readyAt = readyAt, ready = readyAt <= now} end
        table.sort(out, function(a, b) return a.readyAt < b.readyAt end)
        return out
    end

    -- Mail about to come back or be lost: characters whose mail expires within `within` seconds.
    function alts.mailWarnings(now, within)
        local out = {}
        for _, c in pairs(db.chars) do
            if c.mailExpires and c.mailExpires - now <= within then out[#out + 1] = {name = c.name, inSeconds = c.mailExpires - now} end
        end
        table.sort(out, function(a, b) return a.inSeconds < b.inSeconds end)
        return out
    end

    -- Reputation across characters: list of {name, byChar = {key = rep}}, factions any character knows.
    function alts.repMatrix(filter)
        filter = tostring(filter or ""):lower()
        local byFaction = {}
        for key, c in pairs(db.chars) do
            for faction, rep in pairs(c.reps or {}) do
                if filter == "" or faction:lower():find(filter, 1, true) then
                    byFaction[faction] = byFaction[faction] or {}
                    byFaction[faction][key] = rep
                end
            end
        end
        local out = {}
        for faction, byChar in pairs(byFaction) do out[#out + 1] = {name = faction, byChar = byChar} end
        table.sort(out, function(a, b) return a.name < b.name end)
        return out
    end

    return alts
end
