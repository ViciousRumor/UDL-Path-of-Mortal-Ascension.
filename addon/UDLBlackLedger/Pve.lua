local _, ns = ...

-- What every part of the PvE build shares (0.181.0): the headings its switches stand under, the switches and amounts
-- Inner Council sets for the guild, one book for its records, and one way to check, keep and send them again.

ns.PVE_HEADS = {"Raid night", "Bosses", "Dungeons and groups", "Quests and unlocks", "World and leveling", "Events and lore"}
ns.PVE_HEAD_ICONS = {["Raid night"] = "INV_Misc_Head_Dragon_01", Bosses = "INV_Misc_Bone_HumanSkull_01", ["Dungeons and groups"] = "INV_Misc_Key_14",
    ["Quests and unlocks"] = "INV_Misc_Note_01", ["World and leveling"] = "INV_Misc_Map_01", ["Events and lore"] = "INV_Misc_Book_09"}
-- The switches under a heading, in order.
function ns.headFeatures(head)
    local out = {}
    for _, f in ipairs(ns.FEATURES) do if f.head == head then out[#out+1] = f end end
    return out
end
-- The switch each box belongs to, by the box's key. With several, the box stays while one of them is on.
ns.BOX_SWITCH = {
    warbandChoice = "premades", friendLink = "recruittalk",
    dailyGroups = "", homeStory = "", -- Home links do not have a separate switch.
    changeMember = "", -- Member Record is always available.
    evidencemore = "deedpage",
    zonerares = "chartworld", cupoff = "duels", startrun = "startrun", matchrecap = "matchrecap", sendword = "watchword", decreepost = "decreepost",
    raidrule = "raidloot", raidaddon = "raidloot", reserve = "raidloot", reserves = "raidloot", raidlead = "raidloot", raiditem = "raidloot", raidvote = "raidloot", raidpoints = "raidloot", raidbook = "raidloot",
    raidsize = "raidplan", raidplan = "raidplan", raidjobs = "raidplan", raidnote = "raidplan", raidnight = "raidplan", raidagain = "raidplan", ulday = "raidplan", ulready = "raidplan", ulgroups = "raidplan",
    raidbring = "learnrun", buddyask = "learnrun", learnrun = "learnrun", bossplan = "flaskcalls bossjobs resist", bossresist = "resist", bossjobs = "bossjobs", raidend = "lastpull",
    bossnotes = "bossnotes", bossquiz = "bossquiz", bossplaces = "briefings", tonight = "tonightpick", rolecall = "rolecall", goodpair = "rolecall", staygo = "grouppace", wordthanks = "wordthanks",
    wantedgear = "wantedgear", whouse = "wantedgear", ulnight = "attunements", ulnights = "attunements", ulquest = "tiercrew", ulhelp = "tiercrew", ulhelped = "tiercrew", ultier = "tiercrew",
    ulcrew = "tiercrew", ulgroup = "tiercrew", ulrun = "spelunker", ulspelunk = "spelunker", ulhead = "headturn", uldrive = "repdrive", zonedone = "chartworld", zonepick = "zoneweek",
    boundask = "boundfive", boundpick = "boundfive", boundsample = "boundfive", contestwhat = "contest", bingo = "bingo", firstline = "risencourt", firstcut = "risencourt", phylactery = "phylactery",
}

local function low(name) return ns.shortName(tostring(name or "")):lower() end
ns.lowName = low

-- A record as text: fields in a fixed order, so equal records are equal texts.
function ns.toJson(v)
    local t = type(v)
    if t == "string" then return ns.quote(v) end
    if t == "number" then
        -- A nonfinite value can format as an ordinary count on Windows.
        assert(v - v == 0, "Number out of range")
        return v == math.floor(v) and ("%.0f"):format(v) or ("%.2f"):format(v)
    end
    if t ~= "table" then return v == nil and "null" or tostring(v) end
    local out = {}
    if v[1] ~= nil or next(v) == nil then
        for _, x in ipairs(v) do out[#out+1] = ns.toJson(x) end
        return "[" .. table.concat(out, ",") .. "]"
    end
    local keys = {}
    for k in pairs(v) do keys[#keys+1] = k end
    table.sort(keys, function(a, b)
        if (a == "schema") ~= (b == "schema") then return a == "schema" end
        return tostring(a) < tostring(b)
    end)
    for _, k in ipairs(keys) do out[#out+1] = ns.quote(tostring(k)) .. ":" .. ns.toJson(v[k]) end
    return "{" .. table.concat(out, ",") .. "}"
end

-- The book, kept with the character. A switch that is off never empties it.
function ns.pve(db)
    db.pve = type(db.pve) == "table" and db.pve or {}
    return db.pve
end
function ns.pvePart(db, key)
    local p = ns.pve(db)
    p[key] = type(p[key]) == "table" and p[key] or {}
    return p[key]
end

-- Records. def: feature, council (Inner Council only), keep (seconds its maker sends it again to those who come online),
-- id(record), take(db, record, ctx) -> key and what, or nil and why. heard: the panel function told of it.
ns.PVE_RECORDS = {}
function ns.addPveRecord(schema, def) ns.PVE_RECORDS[schema] = def; return def end
-- 0.252.0: one member fills a book only so far. The newest stay, so every addon keeps the same ones in any order.
-- rows: {{at, key, drop = function}}
function ns.newestStay(rows, most)
    if #rows <= most then return end
    table.sort(rows, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.key < b.key end)
    for i = most + 1, #rows do rows[i].drop() end
end
-- What one member may fill by event or boss. part: the book. by: the entry's own "by". under: the list inside that holds the
-- member's entry, "" for the entry itself. One bound for each, far above what a member does in the time it is kept.
ns.PVE_MOST = {
    ["udl.raid-plan"] = {part = "plans", by = true, most = 200}, ["udl.raid-jobs"] = {part = "jobs", by = true, most = 200},
    ["udl.raid-night"] = {part = "nights", by = true, most = 200}, ["udl.raid-again"] = {part = "again", by = true, most = 200},
    ["udl.boss-flask"] = {part = "flasks", by = true, most = 200}, ["udl.boss-resist"] = {part = "resists", by = true, most = 200},
    ["udl.raid-end"] = {part = "ends", by = true, most = 200}, ["udl.boss-jobs"] = {part = "bossjobs", by = true, most = 1500},
    ["udl.raid-out"] = {part = "outs", under = "", most = 200}, ["udl.raid-note"] = {part = "notes", under = "", most = 200},
    ["udl.raid-help"] = {part = "helpers", under = "", most = 200}, ["udl.raid-reserve"] = {part = "reserves", under = "", most = 400},
    ["udl.resist-mine"] = {part = "resisttold", under = "who", most = 200}, ["udl.boss-deaths"] = {part = "bossdeaths", under = "who", hide = true, most = 400},
    ["udl.buddy-ask"] = {part = "pupils", who = true, most = 200},
    ["udl.quest-help"] = {part = "helpasks", who = true, most = 50}, ["udl.day-ready"] = {part = "dayready", under = "", most = 100},
    ["udl.raid-rule"] = {part = "rules", by = true, most = 200}, ["udl.zone-rares"] = {part = "rarelist", by = true, most = 200},
    ["udl.unlock"] = {part = "unlocks", by = true, most = 300}, ["udl.day-one"] = {part = "dayone", by = true, most = 200},
}
function ns.pveTrim(db, schema, who)
    local def, rows, me = ns.PVE_MOST[schema], {}, ns.lowName(who)
    if not def then return end
    local all = ns.pvePart(db, def.part)
    for k, x in pairs(all) do
        if type(x) == "table" and def.under then
            local list, mine = def.under == "" and x or x[def.under], def.hide and ns.hideName(who) or me
            local e = type(list) == "table" and list[mine]
            if e then rows[#rows+1] = {at = tonumber(e.at) or 0, key = tostring(k), drop = function() list[mine] = nil; if not next(list) then all[k] = nil end end} end
        elseif type(x) == "table" and ns.lowName((def.who and x.who or x.by) or "") == me then
            rows[#rows+1] = {at = tonumber(x.at) or 0, key = tostring(k), drop = function() all[k] = nil end}
        end
    end
    ns.newestStay(rows, def.most)
end
function ns.receivePve(db, json, record, sender, me, roster, now)
    local def = ns.PVE_RECORDS[record.schema]
    if record.version ~= 1 or not ns.sameName(record.by, sender) then return nil, "not the sender's own record" end
    local at, member = tonumber(record.at), roster[sender]
    if not at or at <= 0 or at > now + 600 then return nil, "invalid time" end
    if not member then return nil, "not a guild member" end
    if def.council and member.rank ~= "Inner Council" then return nil, "only Inner Council does this" end
    local who = ns.shortName(sender)
    local key, what, reply = def.take(db, record, {who = who, me = me, roster = roster, now = now, rank = member.rank, own = ns.sameName(who, me), json = json})
    if not key then return nil, what or "not kept", reply end
    if what ~= "known" then ns.pveTrim(db, record.schema, who) end
    return "pve", {schema = record.schema, key = key, what = what, who = who, own = ns.sameName(who, me), record = record, heard = def.heard}
end
-- What this character made and still sends to those who come online.
function ns.pveKeep(db, json, record, now)
    local def = ns.PVE_RECORDS[record.schema]
    if not def.keep then return nil end
    local id = record.schema .. "|" .. tostring(def.id and def.id(record) or record.at)
    ns.pvePart(db, "mine")[id] = {json = json, to = now + def.keep, at = record.at, feature = def.feature}
    return id
end
-- on(feature, id): whether a record of this feature still goes out. id ends with "|" and what the record is about.
-- member: this character is no Officer now, so what only Inner Council sends stays here. Nobody would take it.
function ns.myPve(db, now, on, member)
    if ns.trimReserveReports then ns.trimReserveReports(db, now) end
    local mine, out = ns.pvePart(db, "mine"), {}
    for id, m in pairs(mine) do
        if type(id) ~= "string" or type(m) ~= "table" or type(m.to) ~= "number" or type(m.json) ~= "string" then
            mine[id] = nil
        else
            local def = ns.PVE_RECORDS[id:match("^[^|]+")]
            if m.to < now then mine[id] = nil
            elseif not (member and def and def.council) and (not (on and m.feature) or on(m.feature, id))
                and (not def or not def.resend or def.resend(m.json)) then out[#out+1] = m end
        end
    end
    table.sort(out, function(a, b) local aa, ba = tonumber(a.at) or 0, tonumber(b.at) or 0; if aa ~= ba then return aa < ba end return a.json < b.json end)
    for i, m in ipairs(out) do out[i] = m.json end
    return out
end

-- 0.252.0: what an Officer set still counts after they stepped down or left, but nobody takes it from them any more. One
-- current Officer passes it on (udl.pve-relay), with the time it was set and the name of who set it.
function ns.onCouncil(roster, name)
    for n, m in pairs(roster) do if low(n) == low(name) and m.rank == "Inner Council" then return true end end
    return false
end
local function oneName(v)
    return type(v) == "string" and #v <= 40
        and (v:find("^[^%s%c|%-]+$") ~= nil or v:find("^[^%s%c|%-]+ [^%s%c|%-]+$") ~= nil)
end
ns.oneName = oneName
local function moment(v, now) return type(v) == "number" and v == math.floor(v) and v >= 0 and v <= now + 600 end
-- Records that may be passed on: schema -> function(db) giving a list of them, as they were sent.
ns.PVE_PASSED = {}
ns.PVE_PASS_MOST = 100
-- Those of writers who are no Officer now, the newest first: {mark, r}. The mark is six letters for one record at one time.
function ns.pveFormer(db, roster, now)
    local out = {}
    for schema, list in pairs(ns.PVE_PASSED) do
        local def = ns.PVE_RECORDS[schema]
        for _, r in ipairs(list(db)) do
            if oneName(r.by) and moment(r.at, now) and now - r.at < def.keep and not ns.onCouncil(roster, r.by) then
                r.schema, r.version = schema, 1
                out[#out+1] = {r = r, id = schema .. "|" .. tostring(def.id(r)) .. "|" .. ("%.0f"):format(r.at)}
            end
        end
    end
    table.sort(out, function(a, b) if a.r.at ~= b.r.at then return a.r.at > b.r.at end return a.id < b.id end)
    for i = #out, 1, -1 do if i > ns.PVE_PASS_MOST then out[i] = nil else out[i].mark = ns.fingerprint(out[i].id):sub(3, 8) end end
    return out
end
-- What an ask says is there already. The m in front keeps it a word: digits with an e in them would read as a number.
function ns.pveMarks(db, roster, now)
    local out = {"m"}
    for _, x in ipairs(ns.pveFormer(db, roster, now)) do out[#out+1] = x.mark end
    return table.concat(out)
end
-- What to pass on to a member who sent these marks. nil marks: an older version, which could not take it.
function ns.pveToPass(db, roster, now, marks)
    local has, out = {}, {}
    if type(marks) ~= "string" or marks:sub(1, 1) ~= "m" then return out end
    for mark in marks:sub(2):gmatch("%x%x%x%x%x%x") do has[mark] = true end
    for _, x in ipairs(ns.pveFormer(db, roster, now)) do if not has[x.mark] then out[#out+1] = x.r end end
    return out
end
ns.addPveRecord("udl.pve-relay", {label = "Loot book", council = true, heard = "pveRelayHeard", take = function(db, r, ctx)
    if type(r.list) ~= "table" then return nil, "invalid list" end
    local heard = {}
    for i = 1, math.min(#r.list, ns.PVE_PASS_MOST) do
        local x = r.list[i]
        local schema = type(x) == "table" and type(x.schema) == "string" and ns.PVE_PASSED[x.schema] and x.schema
        -- An Officer sends their own, so no other Officer speaks for them.
        if schema and oneName(x.by) and moment(x.at, ctx.now) and not ns.onCouncil(ctx.roster, x.by) then
            local def, own = ns.PVE_RECORDS[schema], ns.sameName(x.by, ctx.me)
            local key, what = def.take(db, x, {who = x.by, me = ctx.me, roster = ctx.roster, now = ctx.now, rank = "Inner Council", own = own, via = ctx.who})
            if key then heard[#heard+1] = {schema = schema, key = key, what = what, who = x.by, own = own, record = x, heard = def.heard, via = ctx.who} end
        end
    end
    return "relay", heard
end})

-- What Inner Council sets for the guild: amounts, and the switches of what runs for everyone.
ns.PVE_SETS, ns.PVE_SET_BY = {}, {}
function ns.addPveSet(def)   -- key, name, line, choices, default, feature. names: value -> the word shown for it (0.252.0)
    ns.PVE_SETS[#ns.PVE_SETS+1] = def
    ns.PVE_SET_BY[def.key] = def
    return def
end
-- 0.254.0 (owner, Decide 216): an Oracle stake, a Draft pick or a Soft Reserve that arrives long after its closing time is
-- refused, whatever time it names. An edited addon could name an earlier time. The hours are Inner Council's to set.
ns.addPveSet({key = "lategrace", name = "Late records: hours allowed", line = "A stake, Draft pick or reserve that arrives later than this after closing is refused",
    choices = {6, 12, 24, 48, 72, 168}, default = 24})
-- 0.255.0 (owner, Decide 218): one answer for the whole guild. Each addon counts a war for itself, so a switch of each
-- member's own would give two members two different scores and two different winners.
ns.addPveSet({key = "warbg", name = "Wars: battleground kills", line = "Count battleground kills and deaths for wars and the Black List",
    choices = {0, 1}, default = 0, names = {[0] = "Off", [1] = "On"}})
function ns.lateGrace()
    local d = ns.pveDb and ns.pveDb()
    return ns.pveNum(d, "lategrace") * 3600
end
-- When this addon was running: {from, to} in server time, the newest last. Marked once a minute.
-- A record can only be called late by an addon that was there to hear it in time. One that was away takes it as before,
-- so nobody is refused for a break.
function ns.onMark(db, now)
    local p = ns.pve(db)
    p.on = type(p.on) == "table" and p.on or {}
    local last = p.on[#p.on]
    if type(last) == "table" and now >= (tonumber(last[2]) or 0) and now - (tonumber(last[2]) or 0) <= 300 then last[2] = now
    elseif type(last) ~= "table" or now > (tonumber(last[2]) or 0) then
        p.on[#p.on+1] = {now, now}
        while #p.on > 80 do table.remove(p.on, 1) end
    end
end
function ns.wasOn(db, from, to)
    local on = type(db) == "table" and type(db.pve) == "table" and type(db.pve.on) == "table" and db.pve.on or {}
    for _, s in ipairs(on) do
        if type(s) == "table" and (tonumber(s[1]) or 0) <= to and (tonumber(s[2]) or 0) >= from then return true end
    end
    return false
end
-- closed: when it had to be made. now: when it arrived here.
function ns.tooLate(db, closed, now)
    local grace = ns.lateGrace()
    return now > closed + grace and ns.wasOn(db, closed, closed + grace)
end
function ns.pveSay(key, v)
    local def = ns.PVE_SET_BY[key]
    return def.names and def.names[v] or (def.words or "%s"):format(tostring(v))
end
local function guildFeature(key)
    local f = type(key) == "string" and ns.FEATURE_BY[key:match("^guild:(.+)$") or ""]
    return f and f.guild and f or nil
end
-- 0.268.0 (owner, Decide 289): an amount or limit is held to the choices the Settings screen offers for it.
-- One Officer's record made by hand once set 9999 Souls a day.
function ns.pveChoice(key, v)
    local def = type(key) == "string" and ns.PVE_SET_BY[key]
    for _, c in ipairs(def and def.choices or {}) do if c == v then return true end end
    return false
end
ns.addPveRecord("udl.pve-set", {council = true, keep = 3650 * 86400, heard = "pveSetHeard", id = function(r) return r.key end, take = function(db, r, ctx)
    if ns.PVP_RECRUIT_BY and ns.PVP_RECRUIT_BY[r.key] and not ns.archLich(ctx.roster, ctx.who) then return nil, "Only the Arch Lich sets PvP recruiting" end
    local v = tonumber(r.value)
    -- 0.267.0: a whole number. A record made by hand once set 2.5 times a day.
    if not (v and v >= 0 and v <= 10000 and v == math.floor(v) and (guildFeature(r.key) and v <= 1 or ns.PVE_SET_BY[r.key or ""])) then return nil, "unknown setting" end
    local def = ns.PVE_SET_BY[r.key]
    if def and def.names and not def.words and not def.names[v] then return nil, "unknown setting" end
    -- 0.268.0 (Decide 289): one of the choices on the screen, also when another Officer passes it on.
    if not guildFeature(r.key) and not ns.pveChoice(r.key, v) then return nil, "not a choice of this setting" end
    local set = ns.pvePart(db, "set")
    local old = type(set[r.key]) == "table" and set[r.key] or nil
    local oldAt = old and tonumber(old.at)
    if old and oldAt and (oldAt > r.at or oldAt == r.at and (old.v == v or type(old.by) == "string" and old.by:lower() < ctx.who:lower())) then return r.key, "known" end
    if r.key == "soulsweek" or r.key == "soulsday" then
        ns.keepSoulLimit(db, r.at)
    end
    set[r.key] = {v = v, by = ctx.who, at = r.at}
    ns.evTurn = ns.evTurn + 1
    return r.key, (old and old.v or not guildFeature(r.key) and ns.PVE_SET_BY[r.key].default or 1) ~= v and "new" or "known"
end})
-- Older copies may hold an amount the current screen does not offer.
ns.PVE_RECORDS["udl.pve-set"].resend = function(json)
    local ok, r = pcall(ns.decode, json)
    if not ok or type(r) ~= "table" or r.schema ~= "udl.pve-set" then return false end
    local v = tonumber(r.value)
    if guildFeature(r.key) then return v == 0 or v == 1 end
    return ns.pveChoice(r.key, v)
end
ns.PVE_PASSED["udl.pve-set"] = function(db)
    local out = {}
    -- 0.268.0 (Decide 289): an amount outside the choices is not passed on. Nobody would take it.
    for key, s in pairs(ns.pvePart(db, "set")) do
        if type(s) == "table" and (guildFeature(key) or ns.pveChoice(key, s.v)) then out[#out+1] = {key = key, value = s.v, by = s.by, at = s.at} end
    end
    return out
end
function ns.pveNum(db, key)
    local s = db and type(db.pve) == "table" and type(db.pve.set) == "table" and db.pve.set[key]
    local v = type(s) == "table" and tonumber(s.v)
    if v and ns.pveChoice(key, v) then return v end
    return ns.PVE_SET_BY[key].default
end
-- A switch Inner Council turned off for the guild: {v, by, at}, or nil. ns.pveDb: the ledger in use, set by the panel.
function ns.guildOff(key)
    local def = ns.FEATURE_BY[key]
    if not (def and def.guild and ns.pveDb) then return nil end
    local d = ns.pveDb()
    local s = d and type(d.pve) == "table" and type(d.pve.set) == "table" and d.pve.set["guild:" .. key]
    return type(s) == "table" and s.v == 0 and s or nil
end

-- Souls and prestige marks -------------------------------------------------------------------------------------------
-- Each reward has an amount and a limit, both in ns.PVE_SETS, so Inner Council may change them.
-- limit: key of the amount that says how many times. per: "day" or "week". id: a thing that pays once in that time.
function ns.pvePay(db, def, now, id)
    local paid = ns.pvePart(db, "paid")
    local period = def.per == "week" and "w" .. ns.resetWeekStart(now) or "d" .. ns.dayKey(now)
    local p = paid[def.key]
    if not p or p.period ~= period then p = {period = period, n = 0, ids = {}}; paid[def.key] = p end
    if id and p.ids[id] then return 0 end
    if def.limit and p.n >= ns.pveNum(db, def.limit) then return 0 end
    local souls = ns.pveNum(db, def.souls)
    if souls <= 0 then
        if def.countZero then
            p.n = p.n + 1
            if id then p.ids[id] = true end
        end
        return 0
    end
    p.n = p.n + 1
    if id then p.ids[id] = true end
    return souls
end
function ns.pvePaid(db, def, now)
    local p = ns.pvePart(db, "paid")[def.key]
    local period = def.per == "week" and "w" .. ns.resetWeekStart(now) or "d" .. ns.dayKey(now)
    return p and p.period == period and p.n or 0
end

-- An item from a link or from typed words: its number when the link has one, and its name.
function ns.itemFrom(text)
    text = tostring(text or "")
    local id, name = ns.itemId(text:match("|?Hitem:(%d+)")), text:match("%[(.-)%]")
    name = name or text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    name = name:gsub("^%s+", ""):gsub("%s+$", ""):gsub("[|\n]", "")
    if name == "" then return nil end
    return name:sub(1, 60), id
end
-- An item's number, or nil for anything the game cannot have.
function ns.itemId(v)
    local n = tonumber(v)
    return n and n >= 1 and n <= 2147483647 and n % 1 == 0 and n or nil
end
-- The numbers of a link: digits between colons, none longer than the game writes, and the item's own number first.
function ns.itemTailOk(tail)
    if type(tail) ~= "string" or #tail > 180 or not ns.itemId(tail:match("^%d+")) then return false end
    for v in (tail .. ":"):gmatch("([^:]*):") do if #v > 11 or not v:find("^%-?%d*$") then return false end end
    return true
end
-- The numbers behind an item link, when they say more than the item itself: a random ending, an enchant or a bonus.
function ns.itemTail(text)
    local tail = tostring(text or ""):match("|?Hitem:([%d:%-]+)")
    if not ns.itemTailOk(tail) then return nil end
    local i = 0
    for v in (tail .. ":"):gmatch("([^:]*):") do
        i = i + 1
        -- 1 the item, 9 the reader's level, 10 the reader's specialization
        if i ~= 1 and i ~= 9 and i ~= 10 and v ~= "" and v ~= "0" then return tail end
    end
end
-- Where an item goes: the slots it can replace. any: only when something of that kind is worn there now.
ns.ITEM_SLOTS = {
    INVTYPE_HEAD = {1}, INVTYPE_NECK = {2}, INVTYPE_SHOULDER = {3}, INVTYPE_BODY = {4}, INVTYPE_CHEST = {5}, INVTYPE_ROBE = {5},
    INVTYPE_WAIST = {6}, INVTYPE_LEGS = {7}, INVTYPE_FEET = {8}, INVTYPE_WRIST = {9}, INVTYPE_HAND = {10}, INVTYPE_FINGER = {11, 12},
    INVTYPE_TRINKET = {13, 14}, INVTYPE_CLOAK = {15}, INVTYPE_WEAPON = {16, 17}, INVTYPE_WEAPONMAINHAND = {16}, INVTYPE_2HWEAPON = {16, 17},
    INVTYPE_WEAPONOFFHAND = {17}, INVTYPE_SHIELD = {17}, INVTYPE_HOLDABLE = {17}, INVTYPE_RANGED = {18}, INVTYPE_RANGEDRIGHT = {18},
    INVTYPE_THROWN = {18}, INVTYPE_RELIC = {18}, INVTYPE_TABARD = {19}}
-- worn(slot) gives the kind of the item worn there, or nil for an empty slot. Gives the slots to show beside the item.
function ns.itemReplaces(kind, worn)
    local slots = ns.ITEM_SLOTS[kind]
    if not slots then return nil end
    local main, off = worn(16), worn(17)
    if kind == "INVTYPE_WEAPON" then
        -- A one-handed weapon takes the off hand only from another weapon, never from a shield.
        return (off == "INVTYPE_WEAPON" or off == "INVTYPE_WEAPONOFFHAND") and {16, 17} or {16}
    elseif slots[1] == 17 then return not off and main == "INVTYPE_2HWEAPON" and {16} or {17}   -- a two-handed weapon has to go
    end
    local out = {}
    for _, s in ipairs(slots) do if worn(s) then out[#out+1] = s end end
    return #out > 0 and out or {slots[1]}
end
-- Where the tooltips of an item stand beside a box, as {left, top} for each. size: {wide, tall} for each, the item first.
-- All right of the box, else left, under or over it, else on both sides, else in one column. w, h: the screen.
function ns.itemSpots(l, r, t, b, size, w, h)
    local out, wide, tall, col, sum = {}, 0, 0, 0, 0
    for _, s in ipairs(size) do wide, tall, col, sum = wide + s[1] + 4, math.max(tall, s[2]), math.max(col, s[1] + 4), sum + s[2] + 4 end
    local function line(x, y, from, to)
        for i = from or 1, to or #size do out[i] = {x, y}; x = x + size[i][1] + 4 end
        return out
    end
    local top, x = math.min(h, math.max(t, tall)), math.max(0, math.min(l, w - wide))
    if r + 4 + wide <= w then return line(r + 4, top) end
    if l - wide >= 0 then return line(l - wide, top) end
    if b - 4 - tall >= 0 then return line(x, b - 4) end
    if t + 4 + tall <= h then return line(x, t + 4 + tall) end
    local first = size[1][1] + 4
    local rest = wide - first
    if #size > 1 and r + 4 + first <= w and l - rest >= 0 then line(r + 4, top, 1, 1) return line(l - rest, top, 2) end
    if #size > 1 and l - first >= 0 and r + 4 + rest <= w then line(l - first, top, 1, 1) return line(r + 4, top, 2) end
    local side = r + 4 + col <= w and r + 4 or l - col >= 0 and l - col
    if side and sum <= h then
        local y = math.min(h, math.max(t, sum))
        for i, s in ipairs(size) do out[i] = {side, y}; y = y - s[2] - 4 end
        return out
    end
    -- No free place: at the edge of the screen with more room, so the least of the box is covered.
    return line(x, b > h - t and tall or h)
end
function ns.sameItem(aName, aId, bName, bId)
    if aId and bId then return aId == bId end
    return tostring(aName or ""):lower() == tostring(bName or ""):lower()
end
function ns.plural(n, one, many) return n .. " " .. (n == 1 and one or many or one .. "s") end

-- Shield of the Fallen (Valor.lua, 0.195.0).
ns.addPveSet({key = "shieldsouls", name = "Shield of the Fallen: Souls", line = "For avenging one guildmate", choices = {0, 2, 3, 5, 10, 20}, default = 5, feature = "shield"})
ns.addPveSet({key = "shieldmore", name = "Shield of the Fallen: each more", line = "For each other guildmate that enemy killed", choices = {0, 1, 2, 3, 5, 10}, default = 5, feature = "shield"})
ns.addPveSet({key = "shieldmost", name = "Shield of the Fallen: at most", line = "The most one kill pays", choices = {5, 10, 15, 20, 30}, default = 15, feature = "shield"})
ns.addPveSet({key = "shieldminutes", name = "Shield of the Fallen: minutes", line = "Time to avenge. Each new kill by that enemy starts it again", choices = {2, 5, 10, 15}, default = 10, feature = "shield"})
ns.addPveSet({key = "shieldfallen", name = "Shield of the Fallen: the fallen", line = "For a member who was avenged, once a day", choices = {0, 1, 2, 3, 5}, default = 2, feature = "shield"})
