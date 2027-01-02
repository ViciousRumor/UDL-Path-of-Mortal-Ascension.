-- The Black Ledger: War Seasons, prestige marks and the season ceremony (0.84.0).
-- A season is four game weeks (ns.season in Wars.lua). Marks are earned titles and portrait frames. Glory only:
-- marks never count as Favor.
local _, ns = ...

ns.TIER_NAMES = {"Bronze", "Silver", "Gold"}
-- kind: tiers (a running count with Bronze, Silver and Gold steps), each (one each time), once (one ever),
-- season (once per season, carrying the season's name).
ns.MARKS = {
    {key = "executioner", name = "Executioner", how = "Slay a Black List name", kind = "each"},
    {key = "warbringer", name = "Warbringer", how = "5 kills in a war UDL wins", kind = "each"},
    {key = "landholder", name = "Landholder", how = "Fight on a ground UDL holds", kind = "tiers", tiers = {1, 5, 15}, season = true},
    {key = "shield", name = "Shield of the Fallen", how = "Avenge a guildmate within 2 minutes", kind = "tiers", tiers = {5, 25, 100}},
    {key = "giant", name = "Giant Slayer", how = "Slay an enemy 5 or more levels above you", kind = "tiers", tiers = {5, 25, 100}},
    {key = "chosen", name = "Myrkul's Chosen", how = "Reach the top Bloodrush step", kind = "season"},
    {key = "soulreaper", name = "Soulreaper", how = "Take a Legendary soul", kind = "season"},
    {key = "bloodsworn", name = "Bloodsworn", how = "Complete the Blooding", kind = "once"},
    {key = "shepherd", name = "Shepherd", how = "Lead or help with a Blooding", kind = "tiers", tiers = {1, 5, 15}},
    {key = "passage", name = "Safe Passage", how = "Escort guildmates to safety", kind = "tiers", tiers = {3, 10, 30}},
    {key = "duelist", name = "Duelist", how = "Fight practice duels with guildmates", kind = "tiers", tiers = {25, 100, 250}},
    {key = "champion", name = "Champion", how = "Win a guild tournament", kind = "each"},
    {key = "nemesis", name = "Nemesis Breaker", how = "End a Warlord or the Bane of the Dead", kind = "each"},
    {key = "crownbearer", name = "Crownbearer", how = "Hold the Crown of Bones for 24 hours in all", kind = "once"},
    {key = "restless", name = "Restless Dead", how = "100 Wraith sightings that led to kills", kind = "once"},
    {key = "unbroken", name = "Unbroken", how = "Keep a Blood Pact for 8 weeks", kind = "once"},
    {key = "keeper", name = "Keeper of the Veil", how = "75 saves as a Warden of the Veil", kind = "once"},
    {key = "spider", name = "Spider of the Dead", how = "Take part in 25 Clean Lures", kind = "once"},
    {key = "ritechampion", name = "Rite Champion", how = "Be in the best party of a Weekly Rite", kind = "each"},
    {key = "chain", name = "Unbroken Chain", how = "Clear a dungeon with 5 Bone Cards kept and no deaths", kind = "once"},
    {key = "omenreader", name = "Reader of Omens", how = "Stand in a forecast Bloodtide on 10 nights", kind = "once"},
    {key = "devoted", name = "Myrkul's Devoted", how = "Keep a whisper every day for 30 days", kind = "once"},
    {key = "seer", name = "Seer of Bones", how = "Answer 10 prophecies of the Oracle rightly", kind = "once"},
    {key = "draftchampion", name = "Draft Champion", how = "Win a week of Myrkul's Draft", kind = "each"},
    {key = "cityraider", name = "City Raider", how = "Raid an Alliance capital: 10 guildmates, 10 enemies, 2 hours", kind = "each"},
    {key = "courtraiser", name = "Raiser of the Court", how = "Help raise every boss of a dungeon for the Risen Court", kind = "each"},
    {key = "veteran", name = "Season Veteran", how = "Fight in all 4 weeks of a season", kind = "season"},
}
ns.MARK_BY = {}
for _, m in ipairs(ns.MARKS) do ns.MARK_BY[m.key] = m end
-- 0.180.0: the frames these marks unlock are in CityRaid.lua.

-- Marks ------------------------------------------------------------------------------------------------------------
function ns.marks(db)
    local m = type(db.marks) == "table" and db.marks or {}
    db.marks = m
    m.counts = type(m.counts) == "table" and m.counts or {}
    m.seasons = type(m.seasons) == "table" and m.seasons or {}
    m.names = type(m.names) == "table" and m.names or {}
    m.fought = type(m.fought) == "table" and m.fought or {}
    -- 0.83.0 kept the Executioner as a time: it counts as one.
    if type(m.executioner) == "number" then m.counts.executioner = math.max(1, m.counts.executioner or 0); m.executioner = nil end
    return m
end
function ns.markTier(def, n)
    if def.kind ~= "tiers" then return n > 0 and 1 or 0 end
    local t = 0
    for i, need in ipairs(def.tiers) do if n >= need then t = i end end
    return t
end
-- Earn one. subject keeps Executioner to once per name. Returns the line to show when something new was earned.
function ns.earnMark(db, key, now, subject)
    local def = ns.MARK_BY[key]
    if not def then return nil end
    local m = ns.marks(db)
    local season = ns.season(now).n
    m.seasons[season] = type(m.seasons[season]) == "table" and m.seasons[season] or {}
    if subject then
        local id = key .. "|" .. tostring(subject):lower()
        if m.names[id] then return nil end
        m.names[id] = now
    end
    if def.kind == "once" and (m.counts[key] or 0) > 0 then return nil end
    if def.kind == "season" and (m.seasons[season][key] or 0) > 0 then return nil end
    local before = ns.markTier(def, m.counts[key] or 0)
    m.counts[key] = (m.counts[key] or 0) + 1
    m.seasons[season][key] = (m.seasons[season][key] or 0) + 1
    local after = ns.markTier(def, m.counts[key])
    if def.kind == "tiers" then
        if after > before then return ("%s %s"):format(ns.TIER_NAMES[after], def.name) end
        return nil
    end
    return def.name
end
-- The marks this member holds, as titles they may pick.
function ns.markTitles(db, seasonName)
    local m, out = ns.marks(db), {}
    for _, def in ipairs(ns.MARKS) do
        local n = m.counts[def.key] or 0
        local tier = ns.markTier(def, n)
        if tier > 0 then
            out[#out+1] = def.kind == "tiers" and (ns.TIER_NAMES[tier] .. " " .. def.name) or def.name
        end
        -- Seasonal marks carry the season's name, like Landholder of the Crimson Harvest.
        if def.kind == "season" or def.season then
            for sn, earned in pairs(m.seasons) do
                local info = type(db.seasons) == "table" and db.seasons[sn]
                local name = info and info.name and tostring(info.name):match("^Season of the (.+)$")
                if name and (earned[def.key] or 0) > 0 then out[#out+1] = def.name .. " of the " .. name end
            end
        end
    end
    return out
end
function ns.seasonMarkTitles(db, season)
    local m = ns.marks(db)
    local earned = type(m.seasons) == "table" and m.seasons[season]
    if type(earned) ~= "table" then return {} end
    local out = {}
    local info = type(db.seasons) == "table" and db.seasons[season]
    local name = info and info.name and tostring(info.name):match("^Season of the (.+)$")
    for _, def in ipairs(ns.MARKS) do
        if (earned[def.key] or 0) > 0 then
            if (def.kind == "season" or def.season) and name then
                out[#out + 1] = def.name .. " of the " .. name
            else
                out[#out + 1] = def.name
            end
        end
    end
    return out
end
function ns.markLines(db, season)
    local m, out = ns.marks(db), {}
    local here = m.seasons[season] or {}
    for _, def in ipairs(ns.MARKS) do
        local n = m.counts[def.key] or 0
        if n > 0 then
            local tier = ns.markTier(def, n)
            local tierText = def.kind == "tiers" and (tier > 0 and (ns.TIER_NAMES[tier] .. ", ") or "") or ""
            out[#out+1] = ("%s: %s%d%s"):format(def.name, tierText, n, (here[def.key] or 0) > 0 and (", " .. here[def.key] .. " this season") or "")
        end
    end
    return out
end
-- Season Veteran: a week of the season in which the member fought.
function ns.noteFought(db, now)
    local m = ns.marks(db)
    local s = ns.season(now)
    m.fought[s.n] = type(m.fought[s.n]) == "table" and m.fought[s.n] or {}
    m.fought[s.n][tostring(ns.resetWeekStart(now))] = true
end

-- Titles: the one a member picks, shared with the guild for tooltips.
-- frame (0.180.0): the key of the portrait frame they picked, "" for none.
function ns.buildTitle(me, title, frame)
    return '{"schema":"udl.title","version":1,"by":' .. ns.quote(me) .. ',"title":' .. ns.quote(title or "")
        .. (frame and ',"frame":' .. ns.quote(frame) or "") .. "}"
end
-- A title must read as a mark, with an optional tier and season name. Nothing else can be shown.
-- Decide 364. Titles without shared evidence still belong to the member.
local function titleMark(title)
    local rest, tier = title, nil
    for i, t in ipairs(ns.TIER_NAMES) do
        if title:sub(1, #t + 1) == t .. " " then rest, tier = title:sub(#t + 2), i; break end
    end
    for _, def in ipairs(ns.MARKS) do
        if not tier or def.kind == "tiers" then
            if rest == def.name then return def, tier end
            local prefix = def.name .. " of the "
            if not tier and (def.season or def.kind == "season") and rest:sub(1, #prefix) == prefix and #rest > #prefix then
                return def, nil, "Season of the " .. rest:sub(#prefix + 1)
            end
        end
    end
end
-- Five earned titles kept durably once confirmed by the same proof as today.
local DURABLE_TITLES = {
    ["Draft Champion"] = true, ["Unbroken Chain"] = true, ["Rite Champion"] = true,
    ["Unbroken"] = true, ["Crownbearer"] = true,
}
function ns.noteEarnedTitle(db, name, plain)
    if not (type(db) == "table" and type(name) == "string" and name ~= "" and DURABLE_TITLES[plain]) then return end
    local key = ns.shortName(name):lower()
    db.earnedTitles = type(db.earnedTitles) == "table" and db.earnedTitles or {}
    db.earnedTitles[key] = type(db.earnedTitles[key]) == "table" and db.earnedTitles[key] or {}
    db.earnedTitles[key][plain] = true
end
function ns.hasEarnedTitle(db, name, plain)
    local t = type(db) == "table" and type(db.earnedTitles) == "table" and db.earnedTitles[ns.shortName(name):lower()]
    return type(t) == "table" and t[plain] == true
end
-- Snapshot any currently confirmed holders of the five durable titles before rolling caches prune.
function ns.syncEarnedTitles(db, now)
    if type(db) ~= "table" then return end
    now = now or time()
    for _, d in pairs(db.games and db.games.draft or {}) do
        if type(d) == "table" and d.final and d.final.champion then ns.noteEarnedTitle(db, d.final.champion, "Draft Champion") end
    end
    local seenWeek, curWeek = {}, ns.riteWeek and ns.riteWeek(now) or 0
    for _, rec in ipairs(db.rites and db.rites.guild or {}) do
        if rec.cards and rec.kept and ns.riteMarkWorthy and ns.riteMarkWorthy(rec) then
            if rec.leader then ns.noteEarnedTitle(db, rec.leader, "Unbroken Chain") end
            for _, member in ipairs(rec.with or {}) do ns.noteEarnedTitle(db, member, "Unbroken Chain") end
        end
        if rec.week and rec.week < curWeek and not seenWeek[rec.week] and ns.riteChampion then
            seenWeek[rec.week] = true
            local best = ns.riteChampion(db, rec.week)
            if best then
                if best.leader then ns.noteEarnedTitle(db, best.leader, "Rite Champion") end
                for _, member in ipairs(best.with or {}) do ns.noteEarnedTitle(db, member, "Rite Champion") end
            end
        end
    end
    for _, p in pairs(db.bonds and db.bonds.pairs or {}) do
        if type(p) == "table" and ns.pactLevel and ns.PACT_LEVELS and ns.pactLevel(p, now) >= #ns.PACT_LEVELS then
            if p.a then ns.noteEarnedTitle(db, p.a, "Unbroken") end
            if p.b then ns.noteEarnedTitle(db, p.b, "Unbroken") end
        end
    end
    local c = db.crown
    if type(c) == "table" and ns.CROWN_MARK then
        local secs = {}
        for _, r in ipairs(c.reigns or {}) do
            if r.name then
                local k = ns.shortName(r.name):lower()
                secs[k] = (secs[k] or 0) + math.max(0, (r.to or 0) - (r.from or 0))
            end
        end
        if c.holder and c.since then
            local k = ns.shortName(c.holder):lower()
            secs[k] = (secs[k] or 0) + math.max(0, now - c.since)
        end
        for k, s in pairs(secs) do if s >= ns.CROWN_MARK * 60 then ns.noteEarnedTitle(db, k, "Crownbearer") end end
    end
end
-- A late record can confirm it without another message from the member.
function ns.titleConfirmed(db, name, title, now)
    local function mine(n) return n and ns.sameName(n, name) end
    local def, tier, season = titleMark(title)
    if not def then return false end
    local plain, who = def.name, ns.shortName(name)
    if DURABLE_TITLES[plain] and ns.hasEarnedTitle(db, who, plain) then return true end
    local function keep(ok)
        if ok and DURABLE_TITLES[plain] then ns.noteEarnedTitle(db, who, plain) end
        return ok
    end
    if plain == "Executioner" then
        for _, s in pairs(db.seasons or {}) do
            if type(s) == "table" and s.executioners and s.executioners[who] then return true end
        end
    elseif plain == "Keeper of the Veil" then
        local w = db.bonds and db.bonds.wardens and db.bonds.wardens[who:lower()]
        return w and ns.wardenRank(w.saves or 0) >= #ns.WARDEN_RANKS or false
    elseif plain == "Seer of Bones" then
        local r = db.games and db.games.seer and db.games.seer[who]
        return r and (r.right or 0) >= ns.SEER_MARK or false
    elseif plain == "Unbroken" then
        local p = db.bonds and ns.pactOf(db, who)
        return keep(p and ns.pactLevel(p, now) >= #ns.PACT_LEVELS or false)
    elseif plain == "Unbroken Chain" then
        for _, rec in ipairs(db.rites and db.rites.guild or {}) do
            if rec.cards and rec.kept and ns.riteMarkWorthy(rec) then
                if mine(rec.leader) then return keep(true) end
                for _, member in ipairs(rec.with or {}) do if mine(member) then return keep(true) end end
            end
        end
    elseif plain == "Landholder" then
        local g, count = db.grounds or {}, 0
        for key, held in pairs(g.held or {}) do
            local week = g.weeks and g.weeks[key]
            local info = season and db.seasons and tonumber(key) and db.seasons[ns.season(tonumber(key)).n]
            if week and (not season or info and info.name == season) then
                for _, zone in ipairs(held) do
                    local z = week.zones[zone]
                    if z and (z.fighters[who] or (z.presence[who] or 0) > 0) then count = count + 1 end
                end
            end
        end
        return count >= def.tiers[tier or 1]
    elseif plain == "Spider of the Dead" then
        local b = db.bonds
        local saved = b and type(b.cleanCounts) == "table" and tonumber(b.cleanCounts[who:lower()]) or 0
        if saved >= ns.LURE_MARK then return true end
        local count = 0
        for _, lure in pairs(b and b.lures or {}) do
            for _, r in ipairs(lure.reports or {}) do
                if r.grade == "Clean" then
                    for _, n in ipairs(r.members or {}) do if mine(n) then count = count + 1; break end end
                end
            end
        end
        return count >= ns.LURE_MARK
    elseif plain == "Crownbearer" then
        local c, seconds = db.crown or {}, 0
        for _, r in ipairs(c.reigns or {}) do
            if mine(r.name) then seconds = seconds + math.max(0, r.to - r.from) end
        end
        if mine(c.holder) and c.since then seconds = seconds + math.max(0, now - c.since) end
        return keep(seconds >= ns.CROWN_MARK * 60)
    elseif plain == "Raiser of the Court" then
        for _, p in ipairs(ns.courtPlaces()) do if ns.courtMine(db, p, name) then return true end end
    elseif plain == "Warbringer" then
        for _, w in ipairs(db.warHistory or {}) do
            if w.outcome == "Victory" and w.members and (w.members[ns.shortName(name)] or 0) >= 5 then return true end
        end
    elseif plain == "Champion" then
        for _, t in pairs(db.tourneys or {}) do if t.state == "Done" and mine(t.champion) then return true end end
    elseif plain == "Draft Champion" then
        for _, d in pairs(db.games and db.games.draft or {}) do if d.final and mine(d.final.champion) then return keep(true) end end
    elseif plain == "Rite Champion" then
        local seen, week = {}, ns.riteWeek(now)
        for _, rec in ipairs(db.rites and db.rites.guild or {}) do
            if rec.week and rec.week < week and not seen[rec.week] then
                seen[rec.week] = true
                local best = ns.riteChampion(db, rec.week)
                if best then
                    if mine(best.leader) then return keep(true) end
                    for _, n in ipairs(best.with or {}) do if mine(n) then return keep(true) end end
                end
            end
        end
    elseif plain == "Bloodsworn" or plain == "Shepherd" then
        local seen, count = {}, 0
        for _, b in pairs(db.bloodings or {}) do
            for _, r in ipairs(b.recruits) do
                if not seen[r] and ns.blooded(b, r) then
                    if plain == "Bloodsworn" and mine(r) then return true end
                    if mine(b.knight) or mine(b.shepherd) then seen[r], count = true, count + 1 end
                end
            end
        end
        return plain == "Shepherd" and count >= def.tiers[tier or 1]
    elseif plain == "Nemesis Breaker" then
        for _, skull in ipairs(db.hunted and db.hunted.skulls or {}) do
            if (skull.tierAtEnd or 0) >= 4 and mine(skull.final) then return true end
        end
    else
        return true
    end
    return false
end
function ns.validTitle(title)
    return title == "" or titleMark(title) ~= nil
end
function ns.receiveTitle(db, record, sender, roster)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member sets only their own title" end
    local t = tostring(record.title or ""):sub(1, 60)
    if not ns.validTitle(t) then return nil, "not a mark" end
    db.titles = type(db.titles) == "table" and db.titles or {}
    db.titles[ns.shortName(sender)] = t ~= "" and t or nil
    if type(record.frame) == "string" then
        db.frames = type(db.frames) == "table" and db.frames or {}
        db.frames[ns.shortName(sender)] = ns.FRAME_BY[record.frame] and record.frame or nil
    end
    return "title", ns.shortName(sender)
end

-- Seasons ----------------------------------------------------------------------------------------------------------
ns.SEASON_GOALS = {grounds = "Grounds held", wars = "Wars won", blacklist = "Black List names slain", kills = "Guild kills"}
function ns.seasons(db)
    db.seasons = type(db.seasons) == "table" and db.seasons or {}
    return db.seasons
end
function ns.seasonInfo(db, n)
    local all = ns.seasons(db)
    all[n] = type(all[n]) == "table" and all[n] or {}
    local s = all[n]
    s.name = s.name or ("Season " .. n)
    s.blSlain = type(s.blSlain) == "table" and s.blSlain or {}
    s.kills = tonumber(s.kills) or 0
    return s
end
-- One seat names the season and sets its goal, for the running Grand Campaign.
function ns.buildSeasonSet(by, n, name, goal, count, now)
    name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    assert(name ~= "" and #name <= 40, "Name the season, up to 40 letters")
    assert(ns.SEASON_GOALS[goal], "Pick a goal")
    count = math.floor(tonumber(count) or 0)
    assert(count >= 1 and count <= 1000, "A goal from 1 to 1000")
    return '{"schema":"udl.season-set","version":1,"by":' .. ns.quote(by) .. ',"season":' .. math.floor(n) .. ',"name":' .. ns.quote(name)
        .. ',"goal":' .. ns.quote(goal) .. ',"count":' .. count .. ',"at":' .. math.floor(now) .. "}"
end
function ns.receiveSeasonSet(db, record, sender, roster, now)
    local seat = roster[sender] and roster[sender].rank == "Inner Council" and roster[sender].seat
    if seat ~= "Arch Lich" and seat ~= "Officer" then return nil, "only the Arch Lich or an Officer sets the season" end
    if not ns.sameName(record.by, sender) then return nil, "a seat speaks only for themselves" end
    local cur = ns.season(now).n
    local n = tonumber(record.season)
    if not n or n ~= math.floor(n) or n < cur or n > cur + 10 then return nil, "that season is over" end
    if not ns.SEASON_GOALS[record.goal] then return nil, "invalid goal" end
    if type(record.name) ~= "string" then return nil, "invalid season name" end
    local sname = record.name:gsub("^%s+", ""):gsub("%s+$", "")
    if sname == "" or #sname > 40 then return nil, "invalid season name" end
    local count = tonumber(record.count)
    if not count or count ~= math.floor(count) or count < 1 or count > 1000 then return nil, "invalid goal count" end
    local at = tonumber(record.at) or now
    if at > now + 600 then return nil, "dated ahead" end
    local s = ns.seasonInfo(db, n)
    if (s.setAt or 0) > at then return nil, "a later setting stands" end
    s.name = sname
    s.goal, s.count, s.setBy, s.setAt = record.goal, count, ns.shortName(sender), at
    return "season-set", n
end
-- The guild's record for a season, from what the addon already keeps.
function ns.seasonRecord(db, n)
    local s = ns.seasonInfo(db, n)
    local range = {start = ns.SEASON_ONE + (n - 1) * 4 * ns.WEEK}
    range.ends = range.start + 4 * ns.WEEK
    local r = {won = 0, lost = 0, truces = 0, grounds = 0, blacklist = 0, kills = s.kills}
    for _, h in ipairs(db.warHistory or {}) do
        local ended = type(h) == "table" and tonumber(h.endedAt)
        if ended and ended >= range.start and ended < range.ends then
            if h.outcome == "Victory" then r.won = r.won + 1 elseif h.outcome == "Truce" then r.truces = r.truces + 1 else r.lost = r.lost + 1 end
        end
    end
    r.grounds = ns.heldInRange and ns.heldInRange(db, range.start, range.ends) or 0
    for _ in pairs(s.blSlain) do r.blacklist = r.blacklist + 1 end
    return r, range
end
function ns.seasonProgress(db, n)
    local s = ns.seasonInfo(db, n)
    if not s.goal then return nil end
    local r = ns.seasonRecord(db, n)
    local have = ({grounds = r.grounds, wars = r.won, blacklist = r.blacklist, kills = r.kills})[s.goal] or 0
    return have, s.count
end
-- Called for each guild kill report: the season's guild kills and Black List names slain.
function ns.seasonNoteEvent(db, record, now, sender)
    if record.kind ~= "kill" then return end
    local s = ns.seasonInfo(db, ns.season(now).n)
    local enemy = ns.shortName(tostring(record.enemy or "")):lower()
    local who = ns.shortName(tostring(sender or record.by or "")):lower()
    local zone = tostring(record.zone or ""):lower()
    local dup = false
    if ns.oneDeath and enemy ~= "" and who ~= "" then
        s.slain = type(s.slain) == "table" and s.slain or {}
        local key = enemy .. "|" .. zone
        local last = s.slain[key]
        if last and ns.oneDeath(last.at, last.by, who, now) then
            last.by[who] = true
            dup = true
        else
            for k, item in pairs(s.slain) do
                if now < item.at or now - item.at > ns.HUNTED_ONE_DEATH then s.slain[k] = nil end
            end
            s.slain[key] = {at = now, by = {[who] = true}}
        end
    end
    if not dup then s.kills = s.kills + 1 end
    -- 0.255.0 (owner, Decide 218): a Black List name slain in a battleground counts only for a member who counts those.
    if ns.onBlacklist and ns.onBlacklist(db, record.enemy, now) and not (ns.warBgOut and ns.warBgOut(db, record)) then
        s.blSlain[enemy] = true
        if sender then
            s.executioners = s.executioners or {}
            s.executioners[ns.shortName(sender)] = true
        end
    end
end

-- The ceremony: drafted when a season ends, for one seat to edit and post as a Guild Notice.
function ns.ceremonyText(db, n, marks, who)
    local s = ns.seasonInfo(db, n)
    local r = ns.seasonRecord(db, n)
    local lines = {("%s is ended."):format(s.name)}
    lines[#lines+1] = ("Wars won: %d. Truces: %d. Stalemates: %d."):format(r.won, r.truces, r.lost)
    lines[#lines+1] = ("Grounds held: %d. Black List names slain: %d. Guild kills: %d."):format(r.grounds, r.blacklist, r.kills)
    if s.goal then
        local have, need = ns.seasonProgress(db, n)
        lines[#lines+1] = ("Our goal, %s %d: %s."):format(ns.SEASON_GOALS[s.goal]:lower(), need, have >= need and "met" or ("not met, " .. have))
    end
    if type(s.champions) == "table" and #s.champions > 0 then lines[#lines+1] = "Tournament champions: " .. table.concat(s.champions, ", ") .. "." end
    local seasonMarks = marks
    if seasonMarks == nil then seasonMarks = ns.seasonMarkTitles(db, n) end
    if seasonMarks and #seasonMarks > 0 then
        local label = type(who) == "string" and who ~= "" and ("Marks earned by " .. ns.shortName(who) .. ": ") or "Personal marks earned: "
        lines[#lines+1] = label .. table.concat(seasonMarks, ", ") .. "."
    end
    lines[#lines+1] = "Myrkul keeps the count. The next season begins."
    return table.concat(lines, "\n")
end
-- At a season's end: Season Veteran for the member's own record, then keep the season closed.
function ns.seasonClose(db, now)
    local cur = ns.season(now).n
    local m = ns.marks(db)
    local closed = {}
    for n, s in pairs(ns.seasons(db)) do
        if type(n) == "number" and n < cur and not s.closed then
            s.closed = true
            local weeks = 0
            for _ in pairs(m.fought[n] or {}) do weeks = weeks + 1 end
            if weeks >= 4 then
                m.seasons[n] = m.seasons[n] or {}
                if (m.seasons[n].veteran or 0) == 0 then m.seasons[n].veteran = 1; m.counts.veteran = (m.counts.veteran or 0) + 1 end
            end
            closed[#closed+1] = n
        end
    end
    table.sort(closed)
    return closed
end
