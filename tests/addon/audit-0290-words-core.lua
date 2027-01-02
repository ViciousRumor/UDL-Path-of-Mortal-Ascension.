-- Regression tests for search normalization, text wording, UTF-8 bounds, and UI helpers (0.290.0).
-- Run from repository root: lua5.1 tests/addon/audit-0290-words-core.lua
-- Synthetic guild data only.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root")
local src = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(src:find("local vigil, morth, rumor = newClient", 1, true), "panel client factory missing")
local newClient = assert(loadstring(src:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, {}
local function check(cond, msg)
    if not cond then error(msg or "check failed", 2) end
end
local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write(string.format("[PASS] %s\n", name))
    else
        failed[#failed + 1] = {name = name, err = tostring(err)}
        io.write(string.format("[FAIL] %s -> %s\n", name, tostring(err)))
    end
    io.flush()
end

local function makeClient(name, now)
    local c = newClient(name)
    local t = now or 1765500000
    c.env.time = function() return t end
    c.env.GetServerTime = function() return t end
    c.env.GetTime = function() return 100 end
    return c
end

local function validUtf8(s)
    local i, len = 1, #s
    while i <= len do
        local b = s:byte(i)
        if b < 128 then
            i = i + 1
        elseif b >= 192 and b < 224 then
            local b2 = s:byte(i + 1)
            if not b2 or b2 < 128 or b2 > 191 then return false end
            i = i + 2
        elseif b >= 224 and b < 240 then
            local b2, b3 = s:byte(i + 1), s:byte(i + 2)
            if not b2 or b2 < 128 or b2 > 191 or not b3 or b3 < 128 or b3 > 191 then return false end
            i = i + 3
        elseif b >= 240 and b <= 247 then
            local b2, b3, b4 = s:byte(i + 1), s:byte(i + 2), s:byte(i + 3)
            if not b2 or b2 < 128 or b2 > 191 or not b3 or b3 < 128 or b3 > 191 or not b4 or b4 < 128 or b4 > 191 then return false end
            i = i + 4
        else
            return false
        end
    end
    return true
end

local function findWordLine(ns, term)
    for _, w in ipairs(ns.WORDS or {}) do
        if w[1] == term then return w end
    end
end

local function findGuideSection(guide, heading)
    for _, s in ipairs((guide and guide.sections) or {}) do
        if s.name == heading then return table.concat(s.lines, "\n") end
    end
    return ""
end

test("clock12_bare_and_dated_times", function()
    local c = makeClient("Rumor")
    local ns = c.ns
    check(ns.clock12("20:30") == "8:30 PM", "expected 8:30 PM, got " .. tostring(ns.clock12("20:30")))
    check(ns.clock12("08:15") == "8:15 AM", "expected 8:15 AM, got " .. tostring(ns.clock12("08:15")))
    check(ns.clock12("12:45") == "12:45 PM", "expected 12:45 PM, got " .. tostring(ns.clock12("12:45")))
    check(ns.clock12("00:05") == "12:05 AM", "expected 12:05 AM, got " .. tostring(ns.clock12("00:05")))
    check(ns.clock12("2026-12-01 20:30") == "8:30 PM", "expected 8:30 PM for full timestamp")
end)

test("hall_notices_preserve_repeated_days", function()
    local c = makeClient("Rumor")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    local today = G.today()
    local yesterday = ns.shiftDay(today, -1)
    db.guildNotices = {
        n1 = {id = "n1", author = "Grave", text = "Hold the gate.", postedAt = yesterday .. "T12:00:00Z"},
        n2 = {id = "n2", author = "Grave", text = "Hold the gate.", postedAt = today .. "T12:00:00Z"},
    }
    local rows = ns.guildNotices(db, today)
    check(#rows == 2, "expected both repeated notices, got " .. tostring(#rows))
    check(rows[1].id == "n2" and rows[1].postedAt:sub(1, 10) == today, "newest notice first")
    check(rows[2].id == "n1" and rows[2].postedAt:sub(1, 10) == yesterday, "older notice second with its own date")
end)

test("other_addons_sorted_alphabetically", function()
    local c = makeClient("Rumor")
    local ns, E = c.ns, c.env
    E.LibStub = nil
    E.QuestieLoader, E.AtlasLoot, E.Overlord = nil, nil, nil
    E.BountyHunter, E.WeakAuras, E.DBM, E.BigWigsLoader = nil, nil, nil, nil
    E.Auctionator, E.TomTom = nil, nil
    local list = ns.addonLines()
    check(#list >= 9, "expected all other addons")
    for i = 2, #list do
        local prev, curr = list[i - 1].name:lower(), list[i].name:lower()
        check(prev <= curr, "expected alphabetical order: " .. prev .. " before " .. curr)
    end
end)

test("boss_places_box_has_raids_and_dungeons_headings", function()
    local c = makeClient("Rumor")
    local G, pe = c.ns.panel, c.ns.panelEnv
    if not pe.frame:IsShown() then c.env.SlashCmdList.UDLBLACKLEDGER() end
    G.bbPlacesBox()
    local f = G.box
    check(f and f:IsShown(), "expected boss places box open")
    local seenRaids, seenDungeons, raidSeenBeforeDungeons = false, false, false
    local rows = f.spec.rows()
    for _, r in ipairs(rows) do
        if r.text == "Raids" then seenRaids = true end
        if r.text == "Dungeons" then
            seenDungeons = true
            if seenRaids then raidSeenBeforeDungeons = true end
        end
    end
    check(seenRaids and seenDungeons and raidSeenBeforeDungeons, "expected Raids heading before Dungeons heading")
end)

test("duty_steps_run_raid_step2_opens_calendar_and_explains_roles", function()
    local c = makeClient("Rumor")
    local ns, G = c.ns, c.ns.panel
    local job
    for _, j in ipairs(ns.DUTY_STEPS or {}) do
        if j.job == "Run a raid" then job = j; break end
    end
    check(job and job.steps and job.steps[2], "missing Run a raid step 2")
    local s = job.steps[2]
    check(s.opens == "Calendar" and G.whatDoKey(s.opens) == "calendar", "expected step 2 to open Calendar, got " .. tostring(s.opens))
    local lower = s.text:lower()
    check(lower:find("inner council", 1, true) ~= nil, "expected Inner Council mention in step 2")
    check(lower:find("knight", 1, true) ~= nil, "expected Knight mention in step 2")
    check(lower:find("calendar", 1, true) ~= nil, "expected Calendar mention in step 2")
end)

test("favor_help_lists_fixed_and_planned_targets", function()
    local c = makeClient("Rumor")
    local ns = c.ns
    local line = table.concat(ns.HELP.favor or {}, " ")
    check(line:find("350", 1, true) and line:find("500", 1, true) and line:find("100", 1, true), "expected planned targets")
    check(line:find("180", 1, true) and line:find("400", 1, true), "expected fixed Path targets 180 and 400")
end)

test("pve_guide_sacrifice_mentions_knight_or_council_requirement", function()
    local c = makeClient("Rumor")
    local text = findGuideSection(c.ns.pveGuide, "The sacrifice"):lower()
    check(text:find("knight", 1, true) and text:find("inner council", 1, true),
        "expected Knight or Inner Council requirement in The sacrifice")
end)

test("enemy_note_utf8_safe_truncation", function()
    local c = makeClient("Rumor")
    local ns, db = c.ns, c.ns.panelEnv.db
    local raw = string.rep("x", 119) .. "\195\169"
    ns.setEnemyNote(db, "Valken", raw)
    local saved = ns.enemyNote(db, "Valken")
    check(saved and #saved == 119 and validUtf8(saved), "expected valid UTF-8 note of 119 bytes, got " .. tostring(saved and #saved))
    local exact = string.rep("x", 118) .. "\195\169"
    ns.setEnemyNote(db, "Valken", exact)
    local savedExact = ns.enemyNote(db, "Valken")
    check(savedExact == exact and #savedExact == 120 and validUtf8(savedExact), "expected exact 120-byte UTF-8 note preserved")
end)

test("install_md_inbox_matches_sealed_import_rules", function()
    local f = assert(io.open("addon/INSTALL.md", "rb"), "missing addon/INSTALL.md")
    local doc = f:read("*a"):gsub("\r\n", "\n")
    f:close()
    local start = assert(doc:find("## Set up automatic imports on Windows", 1, true))
    local stop = doc:find("\n## ", start + 10, true) or #doc
    local section = doc:sub(start, stop):lower()
    check(section:find("sealed", 1, true) ~= nil, "expected INSTALL.md to explain current approvals arrive sealed in-game")
    check(not section:find("save a path draft, mentor note, approved council path or single deed judgment", 1, true),
        "expected old misleading instruction removed from INSTALL.md")
end)

test("raid_loot_timing_soft_reserve_and_layer_wording", function()
    local c = makeClient("Rumor")
    local ns = c.ns
    local lootWord = findWordLine(ns, "Raid loot rules")
    check(lootWord and not lootWord[2]:lower():find("before you sign up", 1, true),
        "Raid loot rules wording should not promise it always shows before sign-up")
    local pveBefore = findGuideSection(ns.pveGuide, "Before the pull")
    check(not pveBefore:lower():find("names its loot rule before you sign up", 1, true),
        "Before the pull should not promise loot rule always shows before sign-up")

    local srWord = findWordLine(ns, "Soft Reserve")
    check(srWord and srWord[2]:lower():find("if nobody", 1, true) ~= nil,
        "Soft Reserve wording should allow rolling when nobody reserved the item")

    local bringWord = findWordLine(ns, "Bring me there")
    check(bringWord and bringWord[2]:lower():find("may move", 1, true) ~= nil,
        "Bring me there should say may move, not guaranteed")
    local layerWord = findWordLine(ns, "Same layer?")
    check(layerWord and layerWord[2]:lower():find("may move", 1, true) ~= nil,
        "Same layer? should say may move, not guaranteed")
end)

test("search_matches_lowercase_accented_characters", function()
    local c = makeClient("Rumor")
    local ns = c.ns
    local items = {
        {text = "\195\137cho", kind = "Screen", key = "echo"},
        {text = "Two \195\137cho", kind = "Screen", key = "twoecho"},
    }
    local r1 = ns.findItems(items, "\195\169cho", 8)
    check(#r1 == 2, "expected lowercase accented query to match uppercase accented items, got " .. tostring(#r1))
end)

test("search_finds_accepted_dungeon_aliases_and_all_kos_names", function()
    local c = makeClient("Rumor")
    local ns, db = c.ns, c.ns.panelEnv.db
    local gw = ns.guildWar(db)
    local added = {}
    for i = 1, 405 do
        local name = string.format("Kosenemy%03d", i)
        gw.kos[name] = {at = 1766400000 + i, by = "Rumor", note = "test"}
        added[i] = name
    end
    local extra = ns.findExtra(db)
    local q1 = ns.findItems(extra, "The Deadmines", 20)
    local q2 = ns.findItems(extra, "The Temple of Atal'Hakkar", 20)
    local q3 = ns.findItems(extra, "Stockade", 20)
    check(#q1 == 1 and q1[1].key == "Deadmines", "expected The Deadmines to find Deadmines once")
    check(#q2 == 1 and q2[1].key == "Sunken Temple", "expected The Temple of Atal'Hakkar to find Sunken Temple once")
    check(#q3 == 1 and q3[1].key == "The Stockade", "expected Stockade to find The Stockade once")

    for _, name in ipairs(added) do
        local found = ns.findItems(extra, name, 20)
        check(#found == 1 and found[1].key == name, "expected Kill on Sight name searchable: " .. name)
    end
end)

test("words_question_mark_help_matches_ui_behavior", function()
    local c = makeClient("Rumor")
    local text = table.concat(c.ns.HELP.words or {}, " "):lower()
    check(not text:find("lists its names", 1, true), "expected outdated 'lists its names' removed from HELP.words")
    check(text:find("guide", 1, true) ~= nil, "expected HELP.words to mention opening a guide or summary")
end)

test("lfg_note_utf8_safe_truncation", function()
    local c = makeClient("Rumor")
    local ns = c.ns
    local json = ns.buildLfg("Alder", "Dungeon", string.rep("x", 79) .. "\195\169", 30)
    local rec = ns.decode(json)
    check(type(rec.note) == "string" and #rec.note == 79 and validUtf8(rec.note),
        "expected valid UTF-8 LFG note of 79 bytes, got " .. tostring(rec.note and #rec.note))
    local exact = string.rep("x", 78) .. "\195\169"
    local recExact = ns.decode(ns.buildLfg("Alder", "Dungeon", exact, 30))
    check(recExact.note == exact and #recExact.note == 80 and validUtf8(recExact.note),
        "expected exact 80-byte UTF-8 LFG note preserved")
end)

io.write(string.format("\nSummary: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then os.exit(1) end
