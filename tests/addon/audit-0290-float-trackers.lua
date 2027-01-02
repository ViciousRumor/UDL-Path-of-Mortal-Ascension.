-- Regression tests for floating trackers, layout placement, cards, wrapping, and proof stamp behavior.
-- Run from repository root: lua5.1 tests/addon/audit-0290-float-trackers.lua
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

local function makeClient(name, rankName)
    local c = newClient(name or "Rumor", rankName or "Squire")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    env.GetTime = env.time
    pe.GetTime = env.time
    ns.setFeature(db.ui, "starter", false)
    ns.setFeature(db.ui, "trackerlook", true)
    ns.setFeature(db.ui, "palettes", true)
    return c, env, ns, pe, G, db
end

local function seedPath(c, count)
    local ns, pe, db, G = c.ns, c.ns.panelEnv, c.ns.panelEnv.db, c.ns.panel
    local quests = {}
    local n = 0
    for id, q in pairs(ns.catalog or {}) do
        if type(id) == "string" and type(q) == "table" and q.name then
            quests[#quests + 1] = id
        end
    end
    table.sort(quests, function(a, b)
        local la, lb = #ns.catalog[a].name, #ns.catalog[b].name
        if la ~= lb then return la > lb end
        return a < b
    end)
    local chosen = {}
    for i = 1, math.min(count or 9, #quests) do
        chosen[i] = quests[i]
        n = n + 1
    end
    if pe.roster[pe.me] then pe.roster[pe.me].rank = "Squire" end
    db.udlRank = nil
    db.path = {id = "P-1", status = "Approved", rank = "Squire", approvedAt = c.env.time() - 3600, quests = chosen}
    db.judgments = {}
    db.credits = {}
    db.sentPetitions = {}
    db.ui.pathLines = n
    return chosen
end

-- 1. Minimized proof tracker expands for stamp capture without clearing minimized state.
test("minimized_proof_tracker_expands_for_stamp", function()
    local c, env, ns, pe, G, db = makeClient("Rumor", "Squire")
    local ui = G.trackerUi()
    ui.trackers.proof.minimized = true
    G.proof = {
        mode = "stamp",
        at = env.time(),
        info = {questName = "Test Quest", branch = "Mortal", character = "Rumor", rank = "Squire"},
    }
    G.drawTracker("proof")
    local f = assert(G.trackerFrames.proof, "proof tracker missing")
    check(f:IsShown(), "proof tracker must show for stamp")
    check(f:GetWidth() >= 160 and f:GetHeight() > 40, "proof stamp must expand beyond mini box, got " .. tostring(f:GetWidth()) .. "x" .. tostring(f:GetHeight()))
    check(f.title:IsShown(), "proof title must show during stamp")
    local sawTitle, sawQuest = false, false
    for _, fs in ipairs(f.lines or {}) do
        if fs:IsShown() then
            local txt = tostring(fs:GetText() or "")
            if txt:find("Proof for the Black Ledger", 1, true) then sawTitle = true end
            if txt:find("Test Quest", 1, true) then sawQuest = true end
        end
    end
    check(sawTitle and sawQuest, "proof stamp must show header and quest lines")
    check(ui.trackers.proof.minimized == true, "saved minimized setting must remain intact")
    G.proof = {
        mode = "saved",
        at = env.time(),
        until_ = env.time() + 30,
        rec = {file = "WoWScrnShot_test.jpg", at = env.time()},
        info = {questName = "Test Quest", branch = "Mortal", character = "Rumor", rank = "Squire"},
    }
    G.drawTracker("proof")
    check(f:GetWidth() < 100, "saved notice respects saved minimized state when not stamping")
end)

-- 2. Danger prefix survives card layout under all color-blind palettes.
test("card_layout_preserves_danger_prefix_for_palettes", function()
    local c, env, ns, pe, G, db = makeClient("Rumor", "Officer")
    ns.setFeature(db.ui, "partmerge", false)
    local ui = G.trackerUi()
    ui.trackers.wanted.shown = true
    ui.trackers.wanted.opts = {cards = true}
    ns.guildWar(db).kos.Aldric = {by = "Rumor", at = env.time(), note = ""}
    ns.noteWarEvent(db, {kind = "death", enemy = "Aldric", class = "ROGUE", zone = "Hillsbrad", at = env.time()}, "Vigil", env.time())
    for _, pal in ipairs({"redgreen", "blueyellow", "mono"}) do
        db.ui.palette = pal
        G.paletteSync()
        local f = G.trackerFrames.wanted
        if f then f.paintStamp = nil end
        G.drawTracker("wanted")
        f = assert(G.trackerFrames.wanted, "wanted frame missing")
        local txt = tostring(f.lines[1] and f.lines[1]:GetText() or "")
        check(txt:find("^! "), "danger card must keep '! ' prefix under palette " .. pal .. ", got: " .. txt)
    end
end)

-- 3. Most Wanted and Guild fights scroll cleanly and fit on screen at 200% scale.
test("wanted_and_fights_scroll_within_screen_bounds", function()
    local c, env, ns, pe, G, db = makeClient("Rumor", "Officer")
    local origW, origGetW, origGetH = env.UIParent.width, env.UIParent.GetWidth, env.UIParent.GetHeight
    local origMW, origFL, origFR = ns.mostWanted, G.fightList, ns.ferryList

    ns.mostWanted = function(_, _, _, n)
        local out = {}
        for i = 1, n do
            out[i] = {name = "Enemy" .. i, class = "ROGUE", killedUs = i, lastZone = "Ashenvale", tags = {}, kos = (i == 1)}
        end
        return out
    end
    G.fightList = function()
        local out = {}
        for i = 1, 14 do out[i] = {name = "Ally" .. i, enemies = 3} end
        return out
    end
    ns.ferryList = function()
        local out = {}
        for i = 1, 10 do out[i] = {name = "Ask" .. i} end
        return out
    end

    for _, dims in ipairs({{1920, 1080}, {1280, 720}}) do
        local sw, sh = dims[1], dims[2]
        rawset(env.UIParent, "GetWidth", function() return sw end)
        rawset(env.UIParent, "GetHeight", function() return sh end)

        ns.setFeature(db.ui, "partmerge", false)
        local ui = G.trackerUi()
        ui.wantedCount = 10
        ui.trackers.wanted.shown = true
        ui.trackers.wanted.opts = {width = 420, text = 20, scale = 2.0, cards = true}
        if G.trackerFrames.wanted then G.trackerFrames.wanted.paintStamp = nil end
        G.drawTracker("wanted")
        local wf = assert(G.trackerFrames.wanted, "wanted frame missing")
        check(wf.listArea ~= nil and wf.listBody ~= nil, "wanted tracker must have scroll listWindow")
        check(wf.listArea:IsShown(), "wanted listArea must be shown")
        check(wf.listBody:GetHeight() > wf.listArea:GetHeight(), "10 wanted cards must scroll inside listArea on " .. sw .. "x" .. sh)
        check(wf:GetHeight() * 2.0 <= sh, "scaled wanted height must fit screen " .. sh .. ", got " .. (wf:GetHeight() * 2.0))

        ns.setFeature(db.ui, "partmerge", true)
        ui.trackers.fights.shown = true
        ui.trackers.fights.opts = {width = 420, text = 20, scale = 2.0, cards = true}
        if G.trackerFrames.fights then G.trackerFrames.fights.paintStamp = nil end
        G.drawTracker("fights")
        local ff = assert(G.trackerFrames.fights, "fights frame missing")
        check(ff.listArea ~= nil and ff.listBody ~= nil, "fights tracker must have scroll listWindow")
        check(ff.listArea:IsShown(), "fights listArea must be shown")
        check(ff.listBody:GetHeight() > ff.listArea:GetHeight(), "merged fights list must scroll on " .. sw .. "x" .. sh)
        check(ff:GetHeight() * 2.0 <= sh, "scaled fights height must fit screen " .. sh .. ", got " .. (ff:GetHeight() * 2.0))
        local lb1 = ff.lineButtons and ff.lineButtons[1]
        check(lb1 and lb1:IsShown() and lb1.parentFrame == ff.listBody, "fights line button must scroll inside listBody")
    end

    rawset(env.UIParent, "GetWidth", origGetW)
    rawset(env.UIParent, "GetHeight", origGetH)
    ns.mostWanted, G.fightList, ns.ferryList = origMW, origFL, origFR
end)

-- 4. Lure tracker updates Snare guidance when the bite is active.
test("lure_tracker_snare_status_during_active_bite", function()
    local c, env, ns, pe, G, db = makeClient("Rumor", "Squire")
    ns.setFeature(db.ui, "lure", true)
    local b = ns.bondSample(db, env.time(), "You")
    G.bondSampleDb = db
    local ui = G.trackerUi()
    ui.trackers.lure.shown = true
    G.drawTracker("lure")
    local lf = assert(G.trackerFrames.lure, "lure frame missing")
    local joined = {}
    for _, fs in ipairs(lf.lines or {}) do
        if fs:IsShown() then joined[#joined + 1] = tostring(fs:GetText() or "") end
    end
    local all = table.concat(joined, "\n")
    check(not all:find("Wait for the bite", 1, true), "active bite must not tell Snare to wait for the bite: " .. all)
    check(all:find("Snare", 1, true) and all:find("bite", 1, true), "active bite must still state Snare bite status: " .. all)

    for _, l in pairs(b.lures) do l.bite = nil end
    lf.paintStamp = nil
    G.drawTracker("lure")
    local pre = {}
    for _, fs in ipairs(lf.lines or {}) do
        if fs:IsShown() then pre[#pre + 1] = tostring(fs:GetText() or "") end
    end
    check(table.concat(pre, "\n"):find("Wait for the bite", 1, true) ~= nil, "before bite Snare must see wait prompt")
    G.bondSampleDb = nil
end)

-- 5. Unpositioned trackers never stack on top of positioned or existing trackers.
test("auto_placed_trackers_do_not_stack_over_existing", function()
    local c, env, ns, pe, G, db = makeClient("Rumor", "Officer")
    local ui = G.trackerUi()
    for _, s in pairs(ui.trackers) do s.point, s.opts, s.minimized, s.shown = nil, nil, nil, false end
    for _, f in pairs(G.trackerFrames) do f:Hide(); f.freeAt = nil; f.placedAt = "" end

    -- Positioned tracker with explicit TOPRIGHT point (even without env.geometry).
    ui.trackers.daily.shown = true
    ui.trackers.daily.point = {"TOPRIGHT", "TOPRIGHT", -40, -200}
    G.drawTracker("daily")

    -- Newly shown unpositioned trackers must avoid (-40, -200) and each other.
    ui.trackers.goal.shown = true
    G.drawTracker("goal")
    local gf = assert(G.trackerFrames.goal, "goal tracker missing")
    check(gf.freeAt and not (gf.freeAt[1] == -40 and gf.freeAt[2] == -200),
        "unpositioned tracker must not stack over positioned daily at (-40, -200)")

    -- If a higher-slot tracker already sits at (-40, -200) and grows, a lower-slot unpositioned tracker
    -- redrawing singly must not jump onto the higher-slot tracker.
    ui.trackers.daily.shown = false
    ui.trackers.daily.point = nil
    G.drawTracker("daily")
    ui.trackers.goal.shown = false
    G.drawTracker("goal")

    ui.trackers.waiting.shown = true
    G.drawTracker("waiting")
    local wf = assert(G.trackerFrames.waiting, "waiting tracker missing")
    ui.trackers.goal.shown = true
    G.drawTracker("goal")
    check(wf.freeAt and gf.freeAt, "both auto-placed trackers need freeAt")
    check(not (wf.freeAt[1] == gf.freeAt[1] and wf.freeAt[2] == gf.freeAt[2]), "two auto-placed trackers cannot share coordinates")

    -- Grow waiting so goal's old spot is overlapped; redrawing goal alone must move it away from waiting.
    wf:SetHeight(400)
    G.drawTracker("goal")
    local overlapX = gf.freeAt[1] > wf.freeAt[1] - wf:GetWidth() - 8 and gf.freeAt[1] - gf:GetWidth() < wf.freeAt[1] + 8
    local overlapY = gf.freeAt[2] > wf.freeAt[2] - wf:GetHeight() - 8 and gf.freeAt[2] - gf:GetHeight() < wf.freeAt[2] + 8
    check(not (overlapX and overlapY), "lower-slot tracker must not jump onto higher-slot tracker when displaced")
end)

-- 6. Layout mode overflow cascades inside screen bounds with grabbable title bars.
test("layout_mode_overflow_cascades_in_bounds", function()
    local c, env, ns, pe, G, db = makeClient("Rumor", "Inner Council")
    local origGetW, origGetH = env.UIParent.GetWidth, env.UIParent.GetHeight
    local ui = G.trackerUi()

    local function verifyLayout(sw, sh, partmerge, opts)
        ns.setFeature(db.ui, "partmerge", partmerge)
        for _, s in pairs(ui.trackers) do s.point, s.opts, s.minimized, s.shown = nil, nil, nil, false end
        for _, f in pairs(G.trackerFrames) do f:Hide(); f.freeAt = nil; f.placedAt = "" end
        ui.trackerWidth = opts.width
        ui.trackerScale = opts.scale
        ui.trackerText = opts.text
        rawset(env.UIParent, "GetWidth", function() return sw end)
        rawset(env.UIParent, "GetHeight", function() return sh end)
        G.layoutStart()
        G.drawTrackers()

        local placed = {}
        for k, f in pairs(G.trackerFrames) do
            if f:IsShown() then
                local sc = tonumber(G.trackerOpt(ui, ui.trackers[k], "scale")) or 1
                local w = (tonumber(f:GetWidth()) or opts.width) * sc
                local h = (tonumber(f:GetHeight()) or 60) * sc
                local a = assert(f.freeAt, "shown layout tracker missing freeAt: " .. k)
                check(a[1] <= 0 and a[1] - w >= -sw,
                    ("tracker %s out of horizontal bounds on %dx%d: x=%s w=%s"):format(k, sw, sh, tostring(a[1]), tostring(w)))
                check(a[2] <= -20 and a[2] - h >= -sh,
                    ("tracker %s out of vertical bounds on %dx%d: y=%s h=%s"):format(k, sw, sh, tostring(a[2]), tostring(h)))
                for _, o in ipairs(placed) do
                    local sameX = math.abs(a[1] - o.x) < 16
                    local sameY = math.abs(a[2] - o.y) < 24
                    check(not (sameX and sameY),
                        ("title bars collide on %dx%d between %s (%s,%s) and %s (%s,%s)"):format(
                            sw, sh, k, tostring(a[1]), tostring(a[2]), o.k, tostring(o.x), tostring(o.y)))
                end
                placed[#placed + 1] = {k = k, x = a[1], y = a[2], w = w, h = h}
            end
        end
        check(#placed >= 35, "expected layout mode to show all trackers, got " .. #placed)
        G.layoutDone(true)
    end

    verifyLayout(1280, 720, false, {width = 230, scale = 1.0, text = 12})
    verifyLayout(1920, 1080, true, {width = 420, scale = 2.0, text = 20})
    rawset(env.UIParent, "GetWidth", origGetW)
    rawset(env.UIParent, "GetHeight", origGetH)
end)

-- 7. /bl trackers updates Next Step bar visibility to agree with minimap shortcut.
test("slash_trackers_syncs_next_step_bar", function()
    local c, env, ns, pe, G, db = makeClient("Rumor", "Squire")
    G.openWindow()
    G.setMinimized(true)
    G.miniRequested = nil
    local ui = G.trackerUi()
    ui.trackersOff = true
    G.piecesDraw()
    check(not G.miniBar:IsShown(), "miniBar must hide when trackersOff is true")

    env.SlashCmdList.UDLBLACKLEDGER("trackers")
    check(ui.trackersOff == false, "/bl trackers should clear trackersOff")
    check(G.miniBar:IsShown(), "/bl trackers must reshow Next Step bar when folded")

    env.SlashCmdList.UDLBLACKLEDGER("trackers")
    check(ui.trackersOff == true, "/bl trackers should toggle trackersOff back on")
    check(not G.miniBar:IsShown(), "/bl trackers must hide Next Step bar when toggling off")
end)

-- 8. Proof capture hides Layout Mode sample trackers and Layout Bar even when layoutOn is true.
test("proof_capture_hides_layout_trackers_and_bar", function()
    local c, env, ns, pe, G, db = makeClient("Rumor", "Squire")
    G.layoutStart()
    check(G.layoutBar and G.layoutBar:IsShown(), "layoutBar must be shown in Layout Mode")
    G.proof = {
        mode = "stamp",
        at = env.time(),
        info = {questName = "Layout Proof", branch = "Mortal", character = "Rumor", rank = "Squire"},
    }
    G.proofHiding = true
    G.drawTrackers()
    check(not G.layoutBar:IsShown(), "layoutBar must hide while proofHiding is active")
    local shownNonProof = 0
    for k, f in pairs(G.trackerFrames) do
        if k ~= "proof" and f:IsShown() then shownNonProof = shownNonProof + 1 end
    end
    check(shownNonProof == 0, "no layout sample trackers may show during proofHiding, got " .. shownNonProof)
    check(G.trackerFrames.proof and G.trackerFrames.proof:IsShown(), "proof tracker must remain shown")

    G.proof = nil
    G.proofHiding = nil
    G.drawTrackers()
    check(G.layoutBar:IsShown(), "layoutBar should restore after proofHiding ends while layoutOn is true")
    G.layoutDone(true)
end)

-- 9. Narrow My Path wrapping and smallest text size wrapping never overlap next row.
test("narrow_path_and_small_text_wrapping_no_overlap", function()
    local c, env, ns, pe, G, db = makeClient("Rumor", "Squire")
    G.openWindow()
    seedPath(c, 9)
    local ui = G.trackerUi()
    ui.trackers.path.shown = true
    ui.trackers.path.opts = {width = 160, text = 20, cards = false, lines = 10}
    G.drawTracker("path")
    local pf = assert(G.trackerFrames.path, "path tracker missing")

    -- Simulate font-metric wrapping height based on each FontString's width and font size.
    local function installWrapHeights(f)
        for _, fs in ipairs(f.lines or {}) do
            fs.GetStringHeight = function(self)
                local txt = tostring(self:GetText() or "")
                local w = math.max(20, tonumber(self:GetWidth()) or 100)
                local _, sz = self:GetFont()
                sz = tonumber(sz) or 12
                local perLine = math.max(1, math.floor(w / (sz * 0.55)))
                local nLines = math.max(1, math.ceil(#txt / perLine))
                return nLines * sz
            end
        end
    end
    installWrapHeights(pf)
    pf.paintStamp = nil
    G.drawTracker("path")

    local prevBot
    for i, fs in ipairs(pf.lines or {}) do
        if fs:IsShown() then
            local _, _, _, _, y = fs:GetPoint(1)
            local top = tonumber(y) or 0
            local h = tonumber(fs:GetStringHeight()) or 0
            if prevBot then
                check(top <= prevBot + 0.01, ("path row %d overlaps previous row: top=%s prevBot=%s"):format(i, tostring(top), tostring(prevBot)))
            end
            prevBot = top - h
        end
    end
    check(prevBot and (-prevBot) <= pf:GetHeight(), ("last path row overflows frame: need=%s frameH=%s"):format(tostring(-prevBot), tostring(pf:GetHeight())))

    -- Text size 9 two-line wrap (height = 18) on both carded and plain lines must not overlap.
    ui.trackers.wanted.shown = true
    ui.trackers.wanted.opts = {width = 160, text = 9, cards = true}
    ns.setFeature(db.ui, "partmerge", false)
    local origMW = ns.mostWanted
    ns.mostWanted = function()
        return {{name = "LongEnemyNameHere", class = "ROGUE", killedUs = 4, lastZone = "Hillsbrad", tags = {}}}
    end
    G.drawTracker("wanted")
    local wf = assert(G.trackerFrames.wanted, "wanted tracker missing")
    wf.lines[1].GetStringHeight = function() return 18 end
    wf.paintStamp = nil
    G.drawTracker("wanted")
    local _, _, _, _, ny = wf.lines[1]:GetPoint(1)
    local _, _, _, _, sy = wf.cards[1].sub:GetPoint(1)
    check((tonumber(sy) or 0) <= (tonumber(ny) or 0) - 18,
        ("sub line overlaps 2-line size-9 name: nameY=%s subY=%s"):format(tostring(ny), tostring(sy)))
    ns.mostWanted = origMW
end)

-- 10. Merged lines label, World PvP hidden parts normalization, War Camp Bring tip, Deadmines boss list.
test("merged_label_pvp_parts_warcamp_tip_and_deadmines_bosses", function()
    local c, env, ns, pe, G, db = makeClient("Rumor", "Officer")
    local ui = G.trackerUi()
    ns.setFeature(db.ui, "partmerge", true)
    local mergedLabel
    for _, line in ipairs(G.trackerOptionLines("pvp")) do
        if line:find("Lines per part", 1, true) then mergedLabel = line end
    end
    check(mergedLabel ~= nil, "merged tracker options must label lines per part without headings")

    ns.setFeature(db.ui, "partmerge", false)
    local plainLabel
    for _, line in ipairs(G.trackerOptionLines("pvp")) do
        if line:find("Lines at most", 1, true) then plainLabel = line end
    end
    check(plainLabel ~= nil, "unmerged tracker options should keep Lines at most")

    -- Repeated deaths to different killers normalize to a single Last slain by part.
    local pvpDef = G.TRACKER_BY.pvp
    local k1, n1 = ns.trackerLineKind(pvpDef, {"Last slain by Kaelor in Hillsbrad"}, 4)
    local k2, n2 = ns.trackerLineKind(pvpDef, {"Last slain by Vexor in Stranglethorn Vale"}, 4)
    check(k1 == "lastslain" and k1 == k2 and n1 == "Last slain by" and n2 == "Last slain by",
        "Last slain by lines must normalize to one kind, got " .. tostring(k1) .. " / " .. tostring(k2))

    -- Options menu dynamically accommodates >10 parts if present.
    ui.trackers.pvp.hide = {}
    for i = 1, 12 do ui.trackers.pvp.hide["extra" .. i] = "Extra Part " .. i end
    G.showTrackerOptions("pvp")
    local shownParts = 0
    for _, b in ipairs(G.trackerMenu.parts or {}) do if b:IsShown() then shownParts = shownParts + 1 end end
    check(shownParts >= 12, "options menu must show all parts beyond 10, got " .. shownParts)
    ui.trackers.pvp.hide = nil
    G.trackerMenu:Hide()

    -- War Camp Bring button tooltip does not mention capturing quest proof.
    ns.setFeature(db.ui, "warcamp", true)
    G.bfSample = {ui = db.ui, camp = {id = "c1", place = "Hillsbrad", at = env.time() + 600, pieces = {"Banner"}, bring = {}}}
    ui.trackers.warcamp.shown = true
    G.drawTracker("warcamp")
    local wc = assert(G.trackerFrames.warcamp, "warcamp frame missing")
    local tipShown
    env.GameTooltip = {
        SetOwner = function() end,
        SetText = function(_, t) tipShown = t end,
        AddLine = function() end,
        Show = function() end,
        Hide = function() end,
    }
    wc.lineButtons[1]:GetScript("OnEnter")(wc.lineButtons[1])
    check(tipShown and not tipShown:find("Proof", 1, true) and tipShown:find("War Camp", 1, true),
        "War Camp Bring tooltip must describe War Camp, got: " .. tostring(tipShown))
    G.bfSample = nil

    -- Deadmines boss list fits all 7 bosses (including Edwin VanCleef) when extra/waived are empty.
    local origDP = ns.dungeonProgress
    ns.dungeonProgress = function()
        return {
            place = "Deadmines", done = 0, total = 7, guildmates = 2, enoughGuild = true,
            hasMarker = true, markers = {"Alice"}, final = "Edwin VanCleef",
            missing = {"Rhahk'Zor", "Sneed", "Gilnid", "Mr. Smite", "Cookie", "Captain Greenskin", "Edwin VanCleef"},
            extra = {}, waived = {},
        }
    end
    local dLines = G.TRACKER_BY.dungeon.lines(db)
    local hasVanCleef = false
    for _, r in ipairs(dLines) do if tostring(r[1]):find("Edwin VanCleef", 1, true) then hasVanCleef = true end end
    check(#dLines == 10 and hasVanCleef, "Deadmines with 7 missing bosses must include Edwin VanCleef")

    ns.dungeonProgress = function()
        local missing = {}
        for i = 1, 12 do missing[i] = "Boss " .. i end
        return {
            place = "Blackrock Depths", done = 0, total = 12, guildmates = 2, enoughGuild = true,
            hasMarker = true, markers = {"Alice"}, final = "Emperor",
            missing = missing, extra = {}, waived = {},
        }
    end
    local bigLines = G.TRACKER_BY.dungeon.lines(db)
    check(tostring(bigLines[#bigLines][1]):find("more", 1, true) ~= nil, "truncated boss list must indicate remaining bosses")
    ns.dungeonProgress = origDP
end)

-- 11. Personal lock query and options toggle work while global tracker lock is active.
test("personal_lock_helper_and_options_under_global_lock", function()
    local c, env, ns, pe, G, db = makeClient("Rumor", "Squire")
    local ui = G.trackerUi()
    ui.trackerLocked = true
    check(G.trackerOpt(ui, ui.trackers.path, "locked") == true, "effective lock remains true under global lock")
    check(not G.trackerOpt(ui, ui.trackers.path, "locked", true), "personal lock starts false")

    G.showTrackerOptions("path")
    local m = assert(G.trackerMenu, "trackerMenu missing")
    local lockBtn
    for _, r in ipairs(m.rows or {}) do
        if r.GetText and tostring(r:GetText() or ""):find("Lock in place", 1, true) then lockBtn = r break end
    end
    check(lockBtn ~= nil, "Lock in place option missing")
    lockBtn:GetScript("OnClick")(lockBtn)
    check(ui.trackers.path.opts and ui.trackers.path.opts.locked == true, "personal lock toggles true under global lock")
    check(G.trackerOpt(ui, ui.trackers.path, "locked", true) == true, "personal query reads true")
    lockBtn:GetScript("OnClick")(lockBtn)
    check(ui.trackers.path.opts.locked == false, "personal lock toggles false under global lock")
    m:Hide()
end)

-- 12. Closing saved proof notice hides it, and stamp clock uses rec.at.
test("close_saved_proof_notice_and_stamp_uses_rec_at", function()
    local c, env, ns, pe, G, db = makeClient("Rumor", "Squire")
    local t1 = 1766879999
    local t2 = 1766880000
    G.proof = {
        mode = "stamp",
        at = t1,
        rec = {file = "WoWScrnShot_midnight.jpg", at = t2},
        info = {questName = "Midnight Quest", branch = "Mortal", character = "Rumor", rank = "Squire"},
    }
    local lines = G.TRACKER_BY.proof.lines()
    local expectedClock = env.date("%Y-%m-%d %H:%M:%S", t2)
    local matched = false
    for _, r in ipairs(lines) do if r[1] == expectedClock then matched = true end end
    check(matched, "stamp clock must match rec.at (" .. expectedClock .. ")")

    G.proof.mode = "saved"
    G.proof.until_ = env.time() + 30
    G.drawTracker("proof")
    local f = assert(G.trackerFrames.proof, "proof frame missing")
    check(f:IsShown(), "saved proof notice must show")
    f.closeButton:GetScript("OnClick")(f.closeButton)
    check(not f:IsShown() and G.proof == nil, "clicking X on saved proof notice must hide and dismiss it")
end)

-- 13. Hiding all My Path parts leaves no progress bar dangling outside the frame.
test("empty_hidden_path_collapses_without_stray_bar", function()
    local c, env, ns, pe, G, db = makeClient("Rumor", "Squire")
    G.openWindow()
    seedPath(c, 3)
    local ui = G.trackerUi()
    ui.trackers.path.shown = true
    ui.trackers.path.hide = {first = "The first line", list = "The list"}
    G.drawTracker("path")
    local pf = assert(G.trackerFrames.path, "path frame missing")
    check(not (pf.mWell and pf.mWell:IsShown()), "hidden My Path must not show mWell bar")
    check(not (pf.mFill and pf.mFill:IsShown()), "hidden My Path must not show mFill bar")
    check(pf:GetHeight() <= 32, "empty hidden My Path must stay compact, got " .. tostring(pf:GetHeight()))
end)

-- 14. Narrowest tracker keeps title on one line and shows full title on hover when cut.
test("narrow_tracker_title_single_line_and_hover_tooltip", function()
    local c, env, ns, pe, G, db = makeClient("Rumor", "Officer")
    ns.setFeature(db.ui, "iconlook", true)
    ns.setFeature(db.ui, "partmerge", false)
    local ui = G.trackerUi()
    ui.trackers.wanted.shown = true
    ui.trackers.wanted.opts = {width = 160, text = 12}
    ns.setIconChoice(ui, "tracker", "wanted", {icon = "raid1"})
    local wrapSet, maxSet = nil, nil
    local origCreate = env.CreateFrame
    local function wrapCreate(kind, name, parent, tmpl)
        local fr = origCreate(kind, name, parent, tmpl)
        if name == "UDLBlackLedgerTracker_wanted" then
            local origCFS = fr.CreateFontString
            fr.CreateFontString = function(self, ...)
                local fs = origCFS(self, ...)
                local oSWW, oSML = fs.SetWordWrap, fs.SetMaxLines
                rawset(fs, "SetWordWrap", function(s, v) wrapSet = v; if oSWW then return oSWW(s, v) end end)
                rawset(fs, "SetMaxLines", function(s, v) maxSet = v; if oSML then return oSML(s, v) end end)
                return fs
            end
        end
        return fr
    end
    env.CreateFrame = wrapCreate
    G.drawTracker("wanted")
    env.CreateFrame = origCreate
    local wf = assert(G.trackerFrames.wanted, "wanted frame missing")
    check(wrapSet == false, "tracker title must disable word wrap")
    check(maxSet == 1, "tracker title must cap to 1 line")

    rawset(wf.title, "GetUnboundedStringWidth", function(self) return #tostring(self:GetText() or "") * 8 end)
    G.drawTracker("wanted")
    local tipTitle, tipLines = nil, {}
    env.GameTooltip = {
        SetOwner = function() end,
        SetText = function(_, t) tipTitle = t end,
        AddLine = function(_, t) tipLines[#tipLines + 1] = t end,
        Show = function() end,
        Hide = function() end,
    }
    wf:GetScript("OnEnter")(wf)
    check(tipTitle and tipTitle:find("Most Wanted", 1, true), "hover tooltip must show full cut title, got: " .. tostring(tipTitle))
    rawset(wf.title, "GetUnboundedStringWidth", nil)
end)

-- 15. Narrow enemy card shrinks badge font to fit inside card and avoids detail overlap.
test("narrow_enemy_card_keeps_badge_inside_bounds_without_detail_overlap", function()
    local c, env, ns, pe, G, db = makeClient("Rumor", "Officer")
    ns.setFeature(db.ui, "partmerge", false)
    local ui = G.trackerUi()
    ui.trackers.wanted.shown = true
    ui.trackers.wanted.opts = {width = 160, text = 20, cards = true}
    local origMW = ns.mostWanted
    ns.mostWanted = function()
        return {{name = "1. Kael", class = "ROGUE", killedUs = 5, lastZone = "Hillsbrad", tags = {}, kos = true}}
    end
    G.drawTracker("wanted")
    local wf = assert(G.trackerFrames.wanted, "wanted frame missing")
    local chip = wf.cards[1].chip
    rawset(chip, "GetStringWidth", function(self)
        local _, sz = self:GetFont()
        return #tostring(self:GetText() or "") * (tonumber(sz) or 12) * 0.7
    end)
    -- Override card chip text via sample row with long badge label.
    local origLines = G.TRACKER_BY.wanted.lines
    G.TRACKER_BY.wanted.lines = function()
        return {{"1. Kael", "red", card = {name = "1. Kael", sub = "5 kills, Hillsbrad", class = "ROGUE", chip = "Bane of the Dead", red = true}}}
    end
    wf.paintStamp = nil
    G.drawTracker("wanted")
    local cardW = wf.cards[1].at:GetWidth()
    local chipPillW = chip:GetStringWidth() + 16
    check(chipPillW <= cardW - 8, ("chip pill (%s) must fit inside narrow card (%s)"):format(tostring(chipPillW), tostring(cardW)))
    check(chip:GetPoint(1) == "BOTTOMRIGHT", "long chip on narrow card must drop to BOTTOMRIGHT")

    -- At text size 9, short chip must still drop below when space before chip is < 40px.
    ui.trackers.wanted.opts = {width = 160, text = 9, cards = true}
    G.TRACKER_BY.wanted.lines = function()
        return {{"1. Kael", "red", card = {name = "1. Kael", sub = "5 kills, Hillsbrad", class = "ROGUE", chip = "Kill on Sight", red = true}}}
    end
    rawset(chip, "GetStringWidth", function() return 80 end)
    wf.paintStamp = nil
    G.drawTracker("wanted")
    check(chip:GetPoint(1) == "BOTTOMRIGHT", "chip leaving <40px on text size 9 card must drop to BOTTOMRIGHT")
    check(wf.cards[1].sub:GetWidth() >= 80, "detail line must have full card width when chip drops below")

    rawset(chip, "GetStringWidth", nil)
    G.TRACKER_BY.wanted.lines = origLines
    ns.mostWanted = origMW
end)

io.write(string.format("\naudit-0290-float-trackers: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then
    for _, f in ipairs(failed) do
        io.write(string.format("  FAIL %s: %s\n", f.name, f.err))
    end
    os.exit(1)
end
