-- Regression checks for Gatekeeper proposals with typos/namesakes/two-word display names
-- and Interested two-word/UTF-8 names and friend-link claim timestamps.
-- Run with Lua 5.1 from the repository root: exits 0 on pass, 1 on fail.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "newClient cut point missing")
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, {}
local function check(ok, msg)
    if not ok then error(tostring(msg or "check failed"), 2) end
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

local function makeForeverRoster(client, meFirst, rows)
    local env = client.env
    local savedNum = env.GetNumGuildMembers
    local savedInfo = env.GetGuildRosterInfo
    local savedLast = env.GetGuildRosterLastOnline
    env.GetNumGuildMembers = function() return #rows, #rows end
    env.GetGuildRosterInfo = function(i)
        local r = rows[i]
        if not r then return nil end
        return r.full, r.rankName, r.rankIndex, r.level or 60, r.class or "Warrior",
            r.zone or "Undercity", r.note or "", r.officerNote or "",
            r.online ~= false, 0, (r.classFile or r.class or "WARRIOR"):upper()
    end
    env.GetGuildRosterLastOnline = function(i)
        local r = rows[i]
        if not r or r.online ~= false then return 0, 0, 0, 0 end
        return 0, 0, r.daysAway or 1, 0
    end
    local roster = client.ns.readRoster(meFirst)
    env.GetNumGuildMembers = savedNum
    env.GetGuildRosterInfo = savedInfo
    env.GetGuildRosterLastOnline = savedLast
    return roster
end

local function setupTalkClient(who, clockStart, extraRoster)
    local c = newClient(who)
    local ns, G, env, db, pe = c.ns, c.ns.panel, c.env, c.ns.panelEnv.db, c.ns.panelEnv
    for _, f in ipairs(ns.FEATURES) do
        local k = f.key
        ns.setFeature(db.ui, k, k ~= "stream" and k ~= "streamer" and k ~= "starter" and k ~= "merges")
    end
    db.ui.tourDone, db.ui.tourOffered, db.ui.setupAsk, db.ui.shareAsk = true, true, nil, nil
    local now = clockStart or 1765400000
    env.time = function() return now end
    env.GetServerTime = function() return now end
    pe.GetTime = function() return now end
    if extraRoster then
        pe.roster = extraRoster
    end
    local origCreateFrame = env.CreateFrame
    env.CreateFrame = function(kind, name, parent, template)
        local w = origCreateFrame(kind, name, parent, template)
        if kind == "EditBox" then
            function w:SetMaxLetters(n) rawset(self, "_maxLetters", n) end
            function w:GetMaxLetters() return rawget(self, "_maxLetters") end
        end
        return w
    end
    G.nav = G.nav or {tab = "home"}
    pe.courier = {
        broadcast = function() end,
        post = function() end,
    }
    return c, ns, G, env, db, pe, function(t) now = t end
end

-- 1. Misspelled Officer name in Gatekeeper box must error and never propose clearing the Gatekeeper.
test("gatekeeper_propose_typo_never_clears_seat", function()
    local c = newClient("Rumor")
    local ns, G, env, db, pe = c.ns, c.ns.panel, c.env, c.ns.panelEnv.db, c.ns.panelEnv
    local now = env.time()
    local prop = ns.buildGatekeeper("Rumor", "Hollow", now)
    for _, who in ipairs({"Rumor", "Hollow", "Grave"}) do
        local s = ns.buildSeal(prop, {"Rumor", "Hollow", "Grave"})
        ns.receiveSeal(db, ns.decode(s), who, "Rumor", pe.roster)
    end
    check(ns.gatekeeperName(db, pe.roster) == "Hollow", "precondition: Hollow holds Gatekeeper")

    G.openView("watch")
    G.gateBox:SetText("Holloww")
    env.sent = {}
    local ok, err = pcall(G.gatekeeperPropose)
    check(not ok, "misspelled Officer name must raise an error, not propose clearing Gatekeeper")
    check(tostring(err):find("not on the guild roster", 1, true) ~= nil,
        "unexpected error for misspelled Officer: " .. tostring(err))
    for _, e in pairs(db.seals or {}) do
        if e.schema == "udl.gatekeeper" and not e.done then
            local inner = ns.decode(e.json)
            check(inner.name ~= "", "misspelled Officer created an empty Gatekeeper clear proposal")
        end
    end
end)

-- 2. Ambiguous namesake in Gatekeeper box must error clearly and never clear the seat.
test("gatekeeper_propose_ambiguous_name_errors", function()
    local c = newClient("Rumor", "Inner Council", {})
    local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
    local db = pe.db
    local ro = makeForeverRoster(c, "Rumor", {
        {full = "Rumor Graveborn-Forever", rankName = "Arch Lich", rankIndex = 0, online = true},
        {full = "Aldric Stone-Forever", rankName = "Officer", rankIndex = 1, online = true},
        {full = "Aldric Vance-Forever", rankName = "Initiate", rankIndex = 5, online = true},
        {full = "Bryn Vale-Forever", rankName = "Officer", rankIndex = 1, online = true},
    })
    pe.roster = ro
    local now = c.env.time()
    local prop = ns.buildGatekeeper("Rumor", "Bryn Vale", now)
    for _, who in ipairs({"Rumor", "Aldric Stone", "Bryn Vale"}) do
        local s = ns.buildSeal(prop, {"Rumor", "Aldric Stone", "Bryn Vale"})
        ns.receiveSeal(db, ns.decode(s), who, "Rumor", ro)
    end

    G.openView("watch")
    G.gateBox:SetText("Aldric")
    local ok, err = pcall(G.gatekeeperPropose)
    check(not ok, "ambiguous first name must be rejected")
    check(tostring(err):find("full name", 1, true) ~= nil or tostring(err):find("not on the guild roster", 1, true) ~= nil,
        "expected unclear/full name error, got: " .. tostring(err))
    for _, e in pairs(db.seals or {}) do
        if e.schema == "udl.gatekeeper" and not e.done then
            check(ns.decode(e.json).name ~= "", "ambiguous name must not propose clearing Gatekeeper")
        end
    end
end)

-- 3. Officer proposing self by full two-word display name or short name seals canonical two-word display name,
--    surviving when a namesake joins; empty box still clears when set and non-Officers are still rejected.
test("gatekeeper_propose_own_twoword_display_and_canonical_seal", function()
    local c = newClient("Aldric", "Inner Council", {})
    local ns, G, env, pe = c.ns, c.ns.panel, c.env, c.ns.panelEnv
    local db = pe.db
    local ro = makeForeverRoster(c, "Aldric", {
        {full = "Aldric Stone", rankName = "Officer", rankIndex = 1, online = true, class = "Warrior", classFile = "WARRIOR"},
        {full = "Bryn Vale", rankName = "Officer", rankIndex = 1, online = true, class = "Priest", classFile = "PRIEST"},
        {full = "Rumor Thorn", rankName = "Arch Lich", rankIndex = 0, online = true, class = "Warlock", classFile = "WARLOCK"},
        {full = "Vigil Ash", rankName = "Knight", rankIndex = 2, online = true, class = "Rogue", classFile = "ROGUE"},
    })
    pe.roster = ro
    check(ro["Aldric"] and ro["Aldric"].self and ro["Aldric"].display == "Aldric Stone", "setup self row")

    G.openView("watch")
    G.gateBox:SetText("Aldric Stone")
    local okFull, msgFull = pcall(G.gatekeeperPropose)
    check(okFull, "typing own two-word display name must succeed: " .. tostring(msgFull))
    local proposedFull
    for _, s in pairs(db.seals or {}) do
        if s.schema == "udl.gatekeeper" and s.json then proposedFull = ns.decode(s.json).name end
    end
    check(proposedFull == "Aldric Stone", "expected canonical 'Aldric Stone', got " .. tostring(proposedFull))

    -- Short name when unambiguous also seals canonical display name.
    db.seals = {}
    G.gateBox:SetText("Aldric")
    local okShort, msgShort = pcall(G.gatekeeperPropose)
    check(okShort, "typing unambiguous short name must succeed: " .. tostring(msgShort))
    local proposedShort
    for _, s in pairs(db.seals or {}) do
        if s.schema == "udl.gatekeeper" and s.json then proposedShort = ns.decode(s.json).name end
    end
    check(proposedShort == "Aldric Stone", "short name must seal canonical 'Aldric Stone', got " .. tostring(proposedShort))

    -- Non-Officer (Arch Lich / Knight) cannot hold the Gatekeeper seat.
    G.gateBox:SetText("Rumor Thorn")
    local okArch, errArch = pcall(G.gatekeeperPropose)
    check(not okArch and tostring(errArch):find("Officer", 1, true) ~= nil, "Arch Lich is not an Officer")
    G.gateBox:SetText("Vigil Ash")
    local okKnight, errKnight = pcall(G.gatekeeperPropose)
    check(not okKnight and tostring(errKnight):find("Officer", 1, true) ~= nil, "Knight is not an Officer")

    -- Seal it, test clearing with empty box, and verify Gatekeeper seat survives when a namesake joins.
    local gkJson = ns.buildGatekeeper("Aldric", proposedShort, env.time())
    for _, who in ipairs({"Rumor Thorn", "Aldric", "Bryn Vale"}) do
        local s = ns.buildSeal(gkJson, {"Rumor Thorn", "Aldric", "Bryn Vale"})
        ns.receiveSeal(db, ns.decode(s), who, "Aldric", ro)
    end
    check(ns.gatekeeperName(db, ro) == "Aldric", "Gatekeeper active before namesake joins")

    db.seals = {}
    G.gateBox:SetText("")
    local okClear, msgClear = pcall(G.gatekeeperPropose)
    check(okClear, "clearing active Gatekeeper with empty box must work: " .. tostring(msgClear))

    ro["Aldric Vance"] = {full = "Aldric Vance", display = "Aldric Vance", rank = "Initiate", online = true}
    check(ns.gatekeeperName(db, ro) == "Aldric", "canonical display name keeps Gatekeeper seat when namesake joins")
end)

-- 4. Interested accepts valid two-word player names across manual Add, PvP shortlist Add, and Good company claim.
test("talk_accepts_twoword_names_across_all_paths", function()
    local foreverRoster = {
        Rumor = {rank = "Inner Council", seat = "Arch Lich", rankName = "Arch Lich", rankIndex = 0, level = 60, class = "Warlock", online = true, self = true, display = "Rumor Graveborn"},
        ["Vigil Ashgrave"] = {rank = "Squire", rankName = "Squire", rankIndex = 4, level = 60, class = "Rogue", online = true},
        ["Morth Ironbone"] = {rank = "Knight", rankName = "Knight", rankIndex = 2, level = 60, class = "Warrior", online = true},
    }
    local t0 = 1765400000
    local _, ns, G, env, db = setupTalkClient("Rumor", t0, foreverRoster)

    -- 4a: Manual add with accented two-word name
    local okManual, errManual = pcall(G.talkAdd, "K\195\169ra Vale", "by hand")
    check(okManual, "manual talkAdd failed for two-word accented name: " .. tostring(errManual))
    check(G.talkGet("K\195\169ra Vale") ~= nil, "manual two-word name must be retrievable via talkGet")

    -- 4b: PvP shortlist add for two-word name
    G.pveSet("pvprecruit", 1); G.pveSet("pvpsee", 2); G.pveSet("pvpadd", 2); G.pveSet("pvpkb", 3); G.pveSet("pvphk", 10)
    env.GetRealmName = function() return "Forever" end
    env.GetNormalizedRealmName = function() return "Forever" end
    local policy = G.pvpRecruitAccess()
    G.pvpCollect({
        localRealm = "Forever",
        {name = "Rumor", full = "Rumor Graveborn-Forever", faction = 1, kb = 1, hk = 1},
        {name = "Astrid Snow", full = "Astrid Snow-Forever", faction = 1, kb = 5, hk = 15},
    }, policy)
    G.openView("recruitment")
    G.recruitTab = "interested"
    G.talkShow("Inner Council", 500)
    local p = G.pvpPane
    p.review:GetScript("OnClick")(p.review)
    local okPvp, errPvp = pcall(G.pvpChoose, p, "add")
    check(okPvp, "PvP shortlist Add failed for two-word name: " .. tostring(errPvp))
    check(G.talkGet("Astrid Snow") ~= nil, "PvP two-word name must be saved on Interested")

    -- 4c: Good company two-word entry can be claimed via talkDo("take")
    local gs1 = ns.buildGoodStranger("Morth Ironbone", {name = "Dana Gold", class = "Mage", level = 40, title = "Scarlet Monastery"}, t0)
    local gs2 = ns.buildGoodStranger("Vigil Ashgrave", {name = "Dana Gold", class = "Mage", level = 40, title = "Scarlet Monastery"}, t0 + 1)
    ns.receive(db, gs1, "Morth Ironbone", "Rumor", foreverRoster)
    ns.receive(db, gs2, "Vigil Ashgrave", "Rumor", foreverRoster)
    check(G.talkGet("Dana Gold") ~= nil, "Good company two-word entry must exist")
    G.talkPick = "Dana Gold"
    local okClaim, errClaim = pcall(G.talkDo, "take")
    check(okClaim, "claiming Good company two-word player failed: " .. tostring(errClaim))
    check(G.talkGet("Dana Gold").recruiter == "Rumor", "recruiter must be recorded on two-word claim")

    -- 4d: Wire validation strips realm and rejects invalid names (3+ words, digits, punctuation, control, pipe, >48 bytes)
    local okWire, resWire = ns.receiveInterested(db, ns.decode(ns.buildInterested({
        by = "Rumor", name = "Bram Hollow-Forever", status = "New", added = t0, changed = t0,
    })), "Rumor", "Rumor", foreverRoster, t0)
    check(okWire == "interested" and resWire.e.name == "Bram Hollow", "wire two-word name with realm must normalize cleanly")
    for _, bad in ipairs({"", "   ", "One Two Three", "Name1", "Bad_Name", "Bad!Name", "Bad\nName", "Bad|Name"}) do
        local r, why = ns.receiveInterested(db, ns.decode(ns.buildInterested({
            by = "Rumor", name = bad, status = "New", added = t0, changed = t0,
        })), "Rumor", "Rumor", foreverRoster, t0)
        check(not r and why == "no name", "expected invalid name rejected for " .. string.format("%q", bad))
    end
end)

-- 5. Interested UTF-8 accented names keep full bytes up to 48 without mid-codepoint truncation,
--    and EditBox allows up to 48 bytes/letters.
test("talk_utf8_names_not_truncated_and_maxletters_48", function()
    local t0 = 1765400000
    local _, ns, G, env, db = setupTalkClient("Rumor", t0)
    G.openView("recruitment")
    G.recruitTab = "interested"
    G.talkShow("Inner Council", 500)

    check((G.talkPane.name:GetMaxLetters() or 0) >= 48,
        "Interested name EditBox MaxLetters must be >= 48, got " .. tostring(G.talkPane.name:GetMaxLetters()))

    local name26 = string.rep("\195\169", 13) -- 13 UTF-8 e-acute characters = 26 bytes
    G.talkPane.name:SetText(name26)
    G.talkPane.add:GetScript("OnClick")(G.talkPane.add)
    local stored = G.talkGet(G.talkPick)
    check(stored ~= nil, "talkGet(talkPick) must find newly added 26-byte UTF-8 name")
    check(#stored.name == #name26 and stored.name == name26,
        string.format("expected %d-byte UTF-8 name preserved, got %d bytes", #name26, #(stored and stored.name or "")))

    local name48 = string.rep("\195\169", 24) -- 24 UTF-8 e-acute characters = 48 bytes
    local ok48, err48 = pcall(G.talkAdd, name48, "by hand")
    check(ok48 and G.talkGet(name48) ~= nil and #G.talkGet(name48).name == 48,
        "48-byte UTF-8 name must succeed intact: " .. tostring(err48))

    local name50 = string.rep("\195\169", 25) -- 50 bytes > 48
    local ok50 = pcall(G.talkAdd, name50, "by hand")
    check(not ok50, "over-48-byte UTF-8 name must be rejected rather than chopped mid-codepoint")
end)

-- 6. Link friend succeeds when the second friend was added after the first friend was claimed,
--    and claim propagation respects e.added while still honoring earlier competing claims.
test("talk_link_friend_after_claim_succeeds_and_honors_earlier_claim", function()
    local t0 = 1765400030
    local _, ns, G, env, db, _, setNow = setupTalkClient("Rumor", t0)
    G.talkAdd("Gala", "by hand")
    setNow(1765400039)
    G.talkPick = "Gala"
    G.talkDo("take")

    setNow(1765400048)
    G.talkAdd("Glen", "by hand")

    setNow(1765400049)
    G.talkPick = "Gala"
    G.talkDo("link")
    local okLink, errLink = pcall(G.talkSelect, "Glen")
    check(okLink, "linking friend added after initial claim failed: " .. tostring(errLink))
    local gala, glen = G.talkGet("Gala"), G.talkGet("Glen")
    check(gala.friends ~= "" and gala.friends == glen.friends, "both friends must share group id")
    check(glen.recruiter == "Rumor", "friend must inherit recruiter")
    check(glen.claimed >= glen.added and glen.claimed <= glen.changed,
        string.format("friend claim time invalid: added=%d claimed=%d changed=%d", glen.added, glen.claimed, glen.changed))

    -- Releasing one linked friend clears claim on the linked partner cleanly.
    setNow(1765400055)
    G.talkPick = "Gala"
    local okRel, errRel = pcall(G.talkDo, "take")
    check(okRel, "releasing linked friend failed: " .. tostring(errRel))
    check(G.talkGet("Gala").recruiter == "" and G.talkGet("Gala").claimed == 0, "Gala released")
    check(G.talkGet("Glen").recruiter == "" and G.talkGet("Glen").claimed == 0, "Glen released with Gala")

    -- Earlier competing recruiter on target still prevents linking.
    local _, ns2, G2, _, db2, pe2, setNow2 = setupTalkClient("Rumor", t0)
    setNow2(t0 + 1)
    G2.talkAdd("Talia", "by hand")
    local morthClaim = ns2.buildInterested({
        by = "Morth", name = "Talia", status = "New", recruiter = "Morth",
        added = t0 + 1, claimed = t0 + 5, changed = t0 + 5,
    })
    check(ns2.receiveInterested(db2, ns2.decode(morthClaim), "Morth", "Rumor", pe2.roster, t0 + 5) == "interested")
    setNow2(t0 + 10)
    G2.talkAdd("Vera", "by hand")
    setNow2(t0 + 12)
    G2.talkPick = "Vera"
    G2.talkDo("take")
    setNow2(t0 + 15)
    G2.talkDo("link")
    G2.talkSelect("Talia")
    for _, row in ipairs(G2.box and G2.box.rows or {}) do
        for _, b in ipairs(row.btn or {}) do
            if b:IsShown() and b:GetText() == "Replace and link" then
                b.scripts.OnClick(b)
            end
        end
    end
    check(G2.talkGet("Talia").recruiter == "Morth", "earlier recruiter Morth must keep Talia")
    check(G2.talkGet("Talia").friends == "" and G2.talkGet("Vera").friends == "",
        "friends must not be linked when earlier recruiter holds target")
end)

io.write(string.format("\naudit-0290-names-people-talk: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then os.exit(1) end
