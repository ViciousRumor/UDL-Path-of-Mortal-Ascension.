-- General features, wording, quiet rules, and layout audit
local _orig_exit = os.exit
local _total_failures = 0
local function _run_section(name, fn)
    local section_failed = false
    os.exit = function(code) if code and code ~= 0 then section_failed = true end end
    local ok, err = pcall(fn)
    os.exit = _orig_exit
    if not ok then
        section_failed = true
        io.write("SECTION ERROR [" .. name .. "]: " .. tostring(err) .. "\n")
    end
    if section_failed then _total_failures = _total_failures + 1 end
end

_run_section("coreui", function()
-- Verification suite for core UI, trackers, commands, keys, quiet notices, and layout.
-- Runs from any repository root using relative paths only. Strictly ASCII, synthetic names only.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root")
local src = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(src:find("local vigil, morth, rumor = newClient", 1, true), "cannot locate newClient")
local newClient = assert(loadstring(src:sub(1, cut - 1) .. "return newClient"))()

local passed, failed, failures = 0, 0, {}
local function run(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
    else
        failed = failed + 1
        failures[#failures + 1] = name .. ": " .. tostring(err)
    end
end

local function expect(cond, msg)
    if not cond then error(msg or "assertion failed", 2) end
end

local function enableAll(ns, ui)
    for _, f in ipairs(ns.FEATURES) do
        local k = f.key
        ns.setFeature(ui, k, k ~= "stream" and k ~= "streamer" and k ~= "starter" and k ~= "merges")
    end
    ui.tourDone, ui.tourOffered, ui.setupAsk, ui.shareAsk = true, true, nil, nil
end

local function makeClient(name)
    local c = newClient(name or "Rumor")
    local ns, G, env, db = c.ns, c.ns.panel, c.env, c.ns.panelEnv.db
    enableAll(ns, db.ui)
    G.nav = G.nav or {tab = "home"}
    return c, ns, G, env, db
end

-- 1. Winged dungeon quest lookup falls back to base dungeon name.
run("before_you_go_winged_dungeon_quests", function()
    local c, ns, G, env, db = makeClient("Rumor")
    env.C_Map = env.C_Map or {}
    local origArea = env.C_Map.GetAreaInfo
    env.C_Map.GetAreaInfo = function(id)
        if id == 796 then return "Scarlet Monastery" end
        return origArea and origArea(id) or nil
    end
    env.C_QuestLog = env.C_QuestLog or {}
    env.C_QuestLog.IsQuestFlaggedCompleted = function() return false end
    env.QuestieLoader = {
        ImportModule = function(_, name)
            if name == "QuestieDB" then
                return {
                    QuestPointers = {[1053] = true},
                    QueryQuestSingle = function(id, field)
                        if id == 1053 and field == "zoneOrSort" then return 796 end
                        if id == 1053 and field == "name" then return "In the Name of the Light" end
                        if id == 1053 and field == "questLevel" then return 39 end
                        if id == 1053 and field == "requiredLevel" then return 30 end
                        if id == 1053 and field == "requiredRaces" then return 0 end
                    end,
                    QueryNPCSingle = function() return nil end,
                }
            elseif name == "ZoneDB" then
                return {GetUiMapIdByAreaId = function() return 1420 end}
            end
        end
    }
    G.questieMods, G.questieIndex = nil, nil
    local lacking = G.questsLacking("Scarlet Monastery: Library")
    expect(type(lacking) == "table" and #lacking >= 1, "expected missing quests for winged dungeon")
end)

-- 2. Shopping list enforces total 30-item cap including defaults and reports full.
run("shopping_list_capacity_and_full_error", function()
    local c, ns, G, env, db = makeClient("Rumor")
    env.UnitPowerType = function() return 0 end
    local ui = db.ui
    local base = #ns.shoppingList(ui, true)
    expect(base > 0, "expected default shopping items")
    for i = 1, ns.SHOPPING_MAX - base do
        local added = ns.shoppingAdd(ui, "Test Supply " .. i, true)
        expect(added ~= nil, "expected room for item " .. i)
    end
    local extra, why = ns.shoppingAdd(ui, "Overflow Supply", true)
    expect(extra == nil and why == "full", "expected full rejection at cap")
    local ok, err = pcall(G.ezCmd, "shop", "add Overflow Supply")
    expect(not ok and tostring(err):lower():find("full", 1, true), "expected full error message from shop add")
end)

-- 3. Round-trip escort counts travel; standing still does not; journey rules preserved.
run("round_trip_escort_counts_travel", function()
    local c = newClient("Morth")
    local ns, env, db = c.ns, c.env, c.ns.panelEnv.db
    local now = env.time()
    local roster = {
        Morth = {rank = "Knight", level = 60},
        Bone = {rank = "Recruit", level = 15},
    }
    env.game.zone = "Undercity"
    env.game.party = {"Bone"}
    local ask = ns.buildEscort("Bone", "Silverpine Forest", "Undercity", 15, now)
    local kind, id = ns.receive(db, ask, "Bone", "Morth", roster, now)
    expect(kind == "escort", "expected escort received via ns.receive")
    local take = ns.buildEscortMove("Morth", id, "take")
    local tk = ns.receive(db, take, "Morth", "Morth", roster, now + 10)
    expect(tk == "escort-move", "expected escort take")

    env.game.zone = "Silverpine Forest"
    c.event("ZONE_CHANGED_NEW_AREA")
    env.game.zone = "Undercity"
    c.event("ZONE_CHANGED_NEW_AREA")

    local arr = ns.buildEscortMove("Bone", id, "arrived", {"Morth"}, 0)
    local origTime = env.time
    env.time = function() return now + 300 end
    local dk = ns.receive(db, arr, "Bone", "Morth", roster, now + 300)
    expect(dk == "escort-done", "expected escort done")
    local e = ns.escorts(db)[id]
    expect(not e.noTravel, "round-trip escort should not be flagged noTravel")
    expect(e.credited and #e.credited == 1, "round-trip escort should credit Morth")

    -- Standing still must still be rejected with noTravel.
    db.escortPairs = {}
    env.time = function() return now + 1000 end
    local ask2 = ns.buildEscort("Bone", "Silverpine Forest", "Undercity", 15, now + 1000)
    local _, id2 = ns.receive(db, ask2, "Bone", "Morth", roster, now + 1000)
    ns.receive(db, ns.buildEscortMove("Morth", id2, "take"), "Morth", "Morth", roster, now + 1010)
    env.time = function() return now + 1300 end
    ns.receive(db, ns.buildEscortMove("Bone", id2, "arrived", {"Morth"}, 0), "Bone", "Morth", roster, now + 1300)
    env.time = origTime
    local e2 = ns.escorts(db)[id2]
    expect(e2 and e2.noTravel == true, "standing still escort must still fail noTravel (state=" .. tostring(e2 and e2.state) .. ", noTravel=" .. tostring(e2 and e2.noTravel) .. ", outOfGroup=" .. tostring(e2 and e2.outOfGroup) .. ", credited=" .. tostring(e2 and #(e2.credited or {})) .. ", moved=" .. tostring(e2 and e2.moved and e2.moved.Morth) .. ")")

    -- Same-place escort and minimum duration preserved.
    expect(not ns.escortJourney({from = "Orgrimmar", to = "orgrimmar"}), "same from/to must not count")
    expect(ns.ESCORT_MIN_SECONDS == 180, "minimum escort duration must remain 180s")
end)

-- 4. Blacklist-in-guild lookup is case-insensitive.
run("blacklist_in_guild_case_insensitive", function()
    local c, ns, G, env, db = makeClient("Rumor")
    local now = env.time()
    local sKey = tostring(ns.season(now).n)
    db.blacklist = {
        [sKey] = {{name = "Duskrend", reason = "Camped low levels", by = "Rumor", at = now, season = ns.season(now).n}},
    }
    db.guildWar = {enemies = {duskrend = {guild = "Iron Crown"}}}
    local list = ns.blacklistInGuild(db, "Iron Crown", now)
    expect(#list == 1 and list[1] == "Duskrend", "expected case-insensitive guildWar lookup")
    db.guildWar.enemies = {}
    db.war = {enemies = {DUSKREND = {guild = "Iron Crown"}}}
    local list2 = ns.blacklistInGuild(db, "Iron Crown", now)
    expect(#list2 == 1 and list2[1] == "Duskrend", "expected case-insensitive personal war lookup")
end)

-- 5. Slash commands and War Room keybind respect feature switches.
run("slash_and_keybind_respect_feature_switches", function()
    local c, ns, G, env, db = makeClient("Rumor")
    local ui = db.ui
    ui.features = ui.features or {}
    local cases = {
        {"pace", "grouppace"},
        {"wipe", "whatwrong"},
        {"chronicle", "warchronicle"},
        {"mark", "platemarks"},
        {"ready", "readycheck"},
        {"keys repair", "repairwarn"},
        {"setup", "setup"},
        {"look", "skins"},
        {"alert", "alertlook"},
        {"rare", "rarecalls"},
        {"replay", "replay"},
    }
    local printed = {}
    local origPrint = env.print
    env.print = function(...)
        local parts = {}
        for i = 1, select("#", ...) do parts[i] = tostring(select(i, ...)) end
        printed[#printed + 1] = table.concat(parts, " ")
        if origPrint then return origPrint(...) end
    end
    for _, item in ipairs(cases) do
        ns.setFeature(ui, item[2], false)
        env.UDLBlackLedgerFrame:Hide()
        local before = #printed
        env.SlashCmdList.UDLBLACKLEDGER(item[1])
        local chunk = {}
        for i = before + 1, #printed do chunk[#chunk + 1] = printed[i] end
        local said = table.concat(chunk, "\n"):lower()
        expect(said:find("off", 1, true), "expected disabled notice for /bl " .. item[1] .. ", got: " .. said)
        expect(not env.UDLBlackLedgerFrame:IsShown(), "window should not open for disabled /bl " .. item[1])
        ns.setFeature(ui, item[2], true)
    end
    ns.setFeature(ui, "warroom", false)
    env.UDLBlackLedgerFrame:Hide()
    local before = #printed
    env.UDLBlackLedger_OpenWarRoom()
    local chunk = {}
    for i = before + 1, #printed do chunk[#chunk + 1] = printed[i] end
    expect(not env.UDLBlackLedgerFrame:IsShown(), "War Room keybind should not open window when feature is off")
    expect(table.concat(chunk, "\n"):lower():find("off", 1, true), "War Room keybind should print disabled notice")
end)

-- 6. Keybindings do nothing outside the guild.
run("keybinds_respect_guild_lock", function()
    local c, ns, G, env, db = makeClient("Rumor")
    env.GetGuildInfo = function() return "Other Guild", "Member", 4 end
    env.UDLBlackLedgerFrame:Hide()
    local ui = db.ui
    local beforeProfile = ui.profile
    local beforeDnd = ui.dndUntil
    env.UDLBlackLedger_ToggleTrackers()
    env.UDLBlackLedger_OpenPvp()
    env.UDLBlackLedger_NextProfile()
    env.UDLBlackLedger_DoNotDisturb()
    env.UDLBlackLedger_Streamer()
    env.UDLBlackLedger_LureBite()
    env.UDLBlackLedger_WraithWord()
    env.UDLBlackLedger_Layout()
    env.UDLBlackLedger_OpenWarRoom()
    env.UDLBlackLedger_LeadCall(1)
    env.UDLBlackLedger_Hold()
    env.UDLBlackLedger_Pin(1)
    expect(not env.UDLBlackLedgerFrame:IsShown(), "keybinds must not open frame outside guild")
    expect(not G.layoutOn, "layout keybind must not start layout mode outside guild")
    expect(ui.profile == beforeProfile, "profile keybind must not change profile outside guild")
    expect(ui.dndUntil == beforeDnd, "dnd keybind must not toggle dnd outside guild")
end)

-- 7. Switching fonts to Game preserves ui.textSize on detailTexts.
run("game_font_preserves_detailtexts_size", function()
    local c, ns, G, env, db = makeClient("Rumor")
    local ui = db.ui
    G.openWindow()
    ui.textSize = 22
    ui.fonts = "Website"; G.appliedText = nil; G.layout()
    ui.fonts = "Game"; G.appliedText = nil; G.layout()
    local _, sz = c.ns.panelEnv.detailTexts[1]:GetFont()
    expect(sz == 22, "expected detailTexts font size to remain 22 under Game font, got: " .. tostring(sz))
end)

-- 8. Guild Map sharing switches have vertical clearance at text sizes 9, 12, 15, 22.
run("guildmap_sharing_switches_clear_at_all_sizes", function()
    local c, ns, G, env, db = makeClient("Rumor")
    local ui = db.ui
    for _, sz in ipairs({9, 12, 15, 22}) do
        ui.textSize = sz
        G.appliedText = nil
        G.openView("guildmap")
        local view = c.ns.panelEnv.views.guildmap
        local ys = {}
        for _, child in ipairs({view:GetChildren()}) do
            if child:GetObjectType() == "Button" and child:IsShown() then
                local txt = tostring(child:GetText() or "")
                if txt == "On" or txt == "Off" or txt == "Ask" then
                    local _, _, _, _, y = child:GetPoint(1)
                    if type(y) == "number" then ys[#ys + 1] = y end
                end
            end
        end
        expect(#ys >= 2, "expected at least 2 sharing switches on guildmap")
        table.sort(ys, function(a, b) return a > b end)
        local gap = math.abs(ys[1] - ys[2])
        expect(gap >= 30, "sharing switches overlap at text size " .. sz .. " (row step " .. tostring(gap) .. ")")
    end
end)

-- 9. Layout mode respects combat lockdown, hideInCombat, and layout switch.
run("layout_mode_respects_combat_and_switch", function()
    local c, ns, G, env, db = makeClient("Rumor")
    local ui = db.ui
    ui.hideInCombat = true
    G.openWindow()
    expect(env.UDLBlackLedgerFrame:IsShown(), "window should open before layout mode")

    env.InCombatLockdown = function() return true end
    G.inCombat = true
    G.layoutStart()
    expect(not G.layoutOn, "layout mode must not open during combat")

    env.InCombatLockdown = function() return false end
    G.inCombat = false
    G.layoutStart()
    expect(G.layoutOn == true, "layout mode should open outside combat")
    ui.trackers.daily = ui.trackers.daily or {}
    ui.trackers.daily.point = {"TOPLEFT", "TOPLEFT", 123, -145}

    env.InCombatLockdown = function() return true end
    G.onCombat(true)
    expect(not G.layoutOn, "layout mode must close when combat starts")
    expect(not env.UDLBlackLedgerFrame:IsShown(), "main window must stay hidden during combat when hideInCombat is true")
    expect(ui.trackers.daily.point[3] == 123, "placed tracker position must be kept")

    env.InCombatLockdown = function() return false end
    G.onCombat(false)
    expect(env.UDLBlackLedgerFrame:IsShown(), "window should reopen after combat ends")
end)

-- 10. Place bounty validates revenge gold (rejects > 100000 and fractions; accepts valid integer).
run("place_bounty_validates_revenge_gold", function()
    local c, ns, G, env, db = makeClient("Rumor")
    local base = {placer = "Rumor", target = "Duskrend", gold = 50, reason = "Ambush", days = 7, today = "2026-12-31", clock = env.time(), victim = "Vigil"}
    local function tryRev(val)
        local t = {}
        for k, v in pairs(base) do t[k] = v end
        t.revenge = val
        return pcall(ns.buildBounty, t)
    end
    expect(not tryRev(100001), "revenge > 100000 must fail")
    expect(not tryRev(12.5), "fractional revenge must fail")
    expect(not tryRev(-5), "negative revenge must fail")
    expect(not tryRev("abc"), "non-numeric revenge must fail")
    local ok, json = tryRev(25)
    expect(ok and type(json) == "string", "valid integer revenge must pass")
    local dec = ns.decode(json)
    expect(dec.revenge == 25, "decoded revenge must equal 25")
end)

-- 11. Run timing uses server clock so skewed PCs still confirm each other, keeping peer compat.
run("run_start_uses_server_clock_for_confirmation", function()
    local c, ns, G, env, db = makeClient("Rumor")
    local pcNow = env.time()
    local srvNow = pcNow + 7200
    env.GetServerTime = function() return srvNow end
    env.IsInInstance = function() return true, "party" end
    env.GetInstanceInfo = function() return "Scholomance", "party", 1, "Normal", 5, 0, false, 289 end
    G.onZone()
    local active = ns.runs(db).active
    expect(active ~= nil, "expected active run")
    expect(active.start == srvNow, "runStart must use server clock, not skewed PC clock")
    srvNow = srvNow + 900
    env.IsInInstance = function() return false, "none" end
    G.finishRun()
    local rec = db.runs.list[1]
    expect(rec and rec.ended == srvNow, "runEnd must use server clock")
    local peerJson = ns.buildRun("Vigil", {place = "Scholomance", kind = "party", start = srvNow - 890, ended = srvNow - 10, minutes = 15, bosses = {}, with = {"Rumor", "Vigil"}, deaths = 0}, srvNow - 10)
    local roster = {Rumor = {rank = "Knight"}, Vigil = {rank = "Recruit"}}
    local kind = ns.receive(db, peerJson, "Vigil", "Rumor", roster, srvNow)
    expect(kind == "run" or kind == "run-confirmed" or kind == "run-waiting", "peer run record should be accepted via ns.receive, got: " .. tostring(kind))
end)

-- 12. Toggle-button hover help uses current caption first and scopes colliding keys.
run("toggle_button_hover_help_and_scoped_keys", function()
    local c, ns = makeClient("Rumor")
    local intelTip = ns.buttonHelp("intel", "Place a mark", "Placing: on")
    expect(intelTip and intelTip:lower():find("stops placing", 1, true), "expected current caption tip for Placing: on, got: " .. tostring(intelTip))
    local bountyTip = ns.buttonHelp("bounties", "Placing: Knights", "Placing: Knights")
    expect(bountyTip and bountyTip:lower():find("ranks", 1, true), "expected bounties Placing tip, got: " .. tostring(bountyTip))
    local lfgTip = ns.buttonHelp("lfg", "For: Dungeons", "For: Dungeons")
    expect(lfgTip and lfgTip:lower():find("up for", 1, true), "expected lfg For tip")
    local bgTip = ns.buttonHelp("battlegrounds", "For: Warsong Gulch", "For: Warsong Gulch")
    expect(bgTip and bgTip:lower():find("battleground", 1, true), "expected battlegrounds For tip")
end)

-- 13. Gatekeeper hover tip says Officer.
run("gatekeeper_hover_tip_says_officer", function()
    local c, ns = makeClient("Rumor")
    local tip = ns.buttonHelp("council", "Name Gatekeeper", "Name Gatekeeper")
    expect(tip and tip:find("Officer", 1, true), "expected Gatekeeper tip to say Officer, got: " .. tostring(tip))
end)

-- 14. Shopping add/remove extracts plain item name from Shift-clicked item link.
run("shop_add_extracts_item_link_name", function()
    local c, ns, G, env, db = makeClient("Rumor")
    local ui = db.ui
    local link = "|cff1eff00|Hitem:13444::::::::60:::::::|h[Major Mana Potion]|h|r"
    local added = ns.shoppingAdd(ui, link, false)
    expect(added == "Major Mana Potion", "expected clean item name, got: " .. tostring(added))
    local removed = ns.shoppingRemove(ui, link)
    expect(removed == "Major Mana Potion", "expected clean item removal, got: " .. tostring(removed))
end)

-- 15. Questie retries ZoneDB when initially nil.
run("questie_retries_zonedb_when_nil", function()
    local c, ns, G, env = makeClient("Rumor")
    local ready = false
    env.QuestieLoader = {
        ImportModule = function(_, name)
            if name == "QuestieDB" then
                return {QuestPointers = {}, QueryQuestSingle = function() end, QueryNPCSingle = function() end}
            elseif name == "ZoneDB" then
                if not ready then error("ZoneDB not ready") end
                return {GetUiMapIdByAreaId = function() return 1411 end}
            end
        end
    }
    G.questieMods = nil
    local q1 = G.questie()
    expect(q1 ~= nil and q1.z == nil, "first call should return questie with z == nil")
    ready = true
    local q2 = G.questie()
    expect(q2 ~= nil and type(q2.z) == "table", "second call must retry and populate ZoneDB")
end)

-- 16. Shopping subcommands respect the shopping feature switch.
run("shop_subcommands_respect_shopping_switch", function()
    local c, ns, G, env, db = makeClient("Rumor")
    local ui = db.ui
    ns.setFeature(ui, "shopping", false)
    local printed = {}
    local origPrint = env.print
    env.print = function(...)
        local parts = {}
        for i = 1, select("#", ...) do parts[i] = tostring(select(i, ...)) end
        printed[#printed + 1] = table.concat(parts, " ")
        if origPrint then return origPrint(...) end
    end
    for _, sub in ipairs({"add Elixir of Brute Force", "remove Heavy Runecloth Bandage", "reset"}) do
        local ok = pcall(G.ezCmd, "shop", sub)
        expect(not ok, "G.ezCmd shop " .. sub .. " must fail when shopping is off")
        local before = #printed
        env.SlashCmdList.UDLBLACKLEDGER("shop " .. sub)
        local chunk = {}
        for i = before + 1, #printed do chunk[#chunk + 1] = printed[i] end
        expect(table.concat(chunk, "\n"):lower():find("off", 1, true), "/bl shop " .. sub .. " must report off")
    end
end)

-- 17. Shopping remove rejects unknown items without polluting shopOff.
run("shop_remove_rejects_unknown_item", function()
    local c, ns, G, env, db = makeClient("Rumor")
    local ui = db.ui
    local gone, why = ns.shoppingRemove(ui, "Nonexistent Relic")
    expect(gone == nil and why == "missing", "expected unknown item removal to return nil, missing")
    expect(not (ui.shopOff and ui.shopOff["nonexistent relic"]), "shopOff must not be polluted by unknown items")
end)

-- 18. Notice respects ui.sounds == false, hushedSounds, and records kind for custom sounds.
run("notice_respects_sound_off_and_quiet_for_custom_sound", function()
    local c, ns, G, env, db = makeClient("Rumor")
    local ui = db.ui
    local played = 0
    local origPlay = G.playSound
    G.playSound = function(...) played = played + 1; return origPlay(...) end
    ui.looks = {guild = {snd = "horn"}, records = {snd = "horn"}}
    ui.sounds = false
    G.notice("guild", "Test line")
    expect(played == 0, "custom sound must not play when ui.sounds is false")

    ui.sounds = true
    ui.dndSounds = false
    ui.dndUntil = env.time() + 3600
    G.notice("guild", "Test line quiet")
    expect(played == 0, "custom sound must not play when hushedSounds is true")

    ui.dndUntil = nil
    G.notice("records", "Test record")
    expect(played == 0, "custom sound must not play for records notices")
end)

-- 19. applyFonts updates G.box.title via G.headFont.
run("apply_fonts_updates_box_title", function()
    local c, ns, G, env = makeClient("Rumor")
    local called = false
    G.box = {title = env.UDLBlackLedgerFrame:CreateFontString(nil, "OVERLAY", "UDLFontNormal")}
    local orig = G.headFont
    G.headFont = function(fs)
        if fs == G.box.title then called = true end
        if orig then return orig(fs) end
    end
    G.appliedText = nil
    G.applyFonts()
    expect(called, "G.applyFonts must refresh G.box.title")
end)

-- 20. lookRedraw refreshes shown menuPiece, box, and spFrame.
run("look_redraw_refreshes_floating_frames", function()
    local c, ns, G, env = makeClient("Rumor")
    local hits = {menu = 0, box = 0, sp = 0}
    local mf = env.CreateFrame("Frame", nil, env.UIParent)
    mf.panel = {fit = function() hits.menu = hits.menu + 1 end, show = function() end}
    mf:Show()
    G.menuPiece = mf
    local bf = env.CreateFrame("Frame", nil, env.UIParent)
    bf.bg = bf:CreateTexture(nil, "BACKGROUND")
    bf:Show()
    G.box = bf
    local sf = env.CreateFrame("Frame", nil, env.UIParent)
    sf.bg = sf:CreateTexture(nil, "BACKGROUND")
    sf:Show()
    G.spFrame = sf
    local origLookPanel = G.lookPanel
    G.lookPanel = function(f, bg)
        if f == bf then hits.box = hits.box + 1 end
        if f == sf then hits.sp = hits.sp + 1 end
        if origLookPanel then return origLookPanel(f, bg) end
    end
    G.lookRedraw()
    expect(hits.menu >= 1 and hits.box >= 1 and hits.sp >= 1, "lookRedraw must refresh menuPiece, box, and spFrame")
end)

-- 21. Alert options title fits inside popup at text sizes 9, 12, 15, 22.
run("alert_options_title_fits_at_all_sizes", function()
    local c, ns, G, env, db = makeClient("Rumor")
    local ui = db.ui
    for _, sz in ipairs({9, 12, 15, 22}) do
        ui.textSize = sz
        G.appliedText = nil
        G.applyFonts()
        for _, key in ipairs({"wraithwalk", "wraithdebt"}) do
            if ns.ALERT_BY[key] then
                local m = G.showAlertOptions(key)
                expect(m ~= nil, "alert options frame should open for " .. key)
                local w = m:GetWidth()
                expect(w >= 360 and w <= 520, "alert popup width out of bounds: " .. tostring(w))
                expect(m.title:GetNumPoints() >= 2, "alert title must be bounded on both left and right")
            end
        end
    end
end)

-- 22. Icon picker status clears cells and keeps required phrase at text sizes 9, 12, 15, 22.
run("icon_picker_status_clears_cells_at_all_sizes", function()
    local c, ns, G, env, db = makeClient("Rumor")
    local ui = db.ui
    for _, sz in ipairs({9, 12, 15, 22}) do
        ui.textSize = sz
        G.appliedText = nil
        G.applyFonts()
        G.pickIcon("tracker", "daily")
        local p = G.iconPicker
        expect(p ~= nil, "icon picker should exist")
        p.box:SetText("DefinitelyNotASpellOrItem999")
        p.use:GetScript("OnClick")(p.use)
        local txt = p.now:GetText()
        expect(txt:find("knows no spell", 1, true), "icon picker error must keep 'knows no spell', got: " .. tostring(txt))
        expect(#txt <= 32, "icon picker error must be short enough to stay on one line, got: " .. tostring(txt))
        local _, _, _, _, cy = p.cells[1]:GetPoint(1)
        expect((cy or 0) <= -50, "icon picker cells must sit at y <= -50 for clearance")
    end
end)

-- 23. useProfile shuts PvE overlays even when main window is closed.
run("use_profile_shuts_pve_when_window_closed", function()
    local c, ns, G, env, db = makeClient("Rumor")
    env.UDLBlackLedgerFrame:Hide()
    local shutCalled = false
    local orig = G.pveShut
    G.pveShut = function() shutCalled = true; if orig then return orig() end end
    local ui = db.ui
    db.ui.profilesShared = false
    ui.profiles = {{key = "custom1", name = "CustomOne", custom = true, setup = ns.setupRecord and ns.setupRecord(ui) or {features = {}, hidden = {}, trackers = {}}}}
    G.useProfile("custom1")
    expect(shutCalled, "G.useProfile with setup must call G.pveShut even when window is closed")
end)

-- 24. setupAsk / resetSetup defers during combat and opens after combat ends.
run("setup_ask_defers_during_combat_and_opens_after", function()
    local c, ns, G, env, db = makeClient("Rumor")
    env.InCombatLockdown = function() return true end
    G.inCombat = true
    local msg = G.resetSetup()
    expect(msg:lower():find("combat", 1, true), "resetSetup during combat should mention deferral")
    expect(not (G.setupFrame and G.setupFrame:IsShown()), "setup frame must not open during combat")
    expect(db.ui.setupAsk == true, "setupAsk flag must remain true while deferred")
    env.InCombatLockdown = function() return false end
    G.onCombat(false)
    expect(G.setupFrame and G.setupFrame:IsShown(), "setup frame must open once combat ends")
end)

-- 25. combatHidden clears on manual openWindow and respects hideInCombat turned off mid-fight.
run("combat_hidden_clears_on_open_and_respects_hide_toggle", function()
    local c, ns, G, env, db = makeClient("Rumor")
    local ui = db.ui
    ui.hideInCombat = true
    G.openWindow()
    env.InCombatLockdown = function() return true end
    G.onCombat(true)
    expect(G.combatHidden == true and not env.UDLBlackLedgerFrame:IsShown(), "window should hide on combat start")
    ui.hideInCombat = false
    env.InCombatLockdown = function() return false end
    G.onCombat(false)
    expect(not env.UDLBlackLedgerFrame:IsShown(), "window must not auto-reopen if hideInCombat was turned off")
    ui.hideInCombat = true
    G.combatHidden = true
    G.openWindow()
    expect(G.combatHidden == false, "openWindow must clear combatHidden")
end)

-- 26. Intel pin button uses 'Pin mode' / 'Pin mode: on' and has hover help.
run("intel_pin_button_label_and_tooltip", function()
    local c, ns, G = makeClient("Rumor")
    G.pinMode = false
    G.refreshIntel()
    expect(G.pinButton:GetText() == "Pin mode", "expected 'Pin mode', got: " .. tostring(G.pinButton:GetText()))
    G.pinMode = true
    G.refreshIntel()
    expect(G.pinButton:GetText() == "Pin mode: on", "expected 'Pin mode: on', got: " .. tostring(G.pinButton:GetText()))
    expect(ns.buttonHelp("intel", "Pin mode", "Pin mode") ~= nil, "expected hover help for Pin mode")
    expect(ns.buttonHelp("intel", "Pin mode", "Pin mode: on"):lower():find("stops placing", 1, true), "expected hover help for Pin mode: on")
end)

-- 27. War goal blacklist strips angle brackets around guild name.
run("war_goal_blacklist_strips_angle_brackets", function()
    local c, ns, G, env = makeClient("Rumor")
    G.warGoal = "kills"
    G.warGuild:SetText("<Iron Crown>")
    local goalBtn
    for _, child in ipairs({c.ns.panelEnv.views.wars:GetChildren()}) do
        if child:GetObjectType() == "Button" and tostring(child:GetText()):find("^Goal:") then
            goalBtn = child; break
        end
    end
    expect(goalBtn ~= nil, "expected Goal button on wars view")
    goalBtn:GetScript("OnClick")(goalBtn)
    local msg = c.ns.panelEnv.status and c.ns.panelEnv.status:GetText() or ""
    expect(msg:find("<Iron Crown>", 1, true), "expected single-bracketed guild name in status, got: " .. tostring(msg))
    expect(not msg:find("<<", 1, true) and not msg:find(">>", 1, true), "must not double-wrap guild brackets: " .. tostring(msg))
end)

-- 28. Tracker name says 'Alliance leaders'.
run("tracker_name_says_alliance_leaders", function()
    local c, ns, G = makeClient("Rumor")
    local label
    for _, pair in ipairs(G.TRACKER_NAMES) do
        if pair[1] == "leaders" then label = pair[2]; break end
    end
    expect(label == "Alliance leaders", "expected 'Alliance leaders', got: " .. tostring(label))
end)

-- 29. ezCheckLines distinguishes WeakAuras not installed, feature off, hook not ready, and ready.
run("ez_check_lines_weakauras_states", function()
    local c, ns, G, env, db = makeClient("Rumor")
    local ui = db.ui

    env.WeakAuras = nil
    local out1 = {}; G.ezCheckLines(out1)
    expect(out1[1]:find("not installed", 1, true), "expected not installed line")

    env.WeakAuras = {}
    ns.setFeature(ui, "weakauras", false)
    local out2 = {}; G.ezCheckLines(out2)
    expect(out2[1]:lower():find("off", 1, true), "expected feature off line, got: " .. tostring(out2[1]))

    ns.setFeature(ui, "weakauras", true)
    local out3 = {}; G.ezCheckLines(out3)
    expect(out3[1]:lower():find("not ready", 1, true), "expected hook not ready line, got: " .. tostring(out3[1]))

    env.WeakAuras = {ScanEvents = function() end}
    local out4 = {}; G.ezCheckLines(out4)
    expect(out4[1]:find("UDL_BLACKLEDGER_ALERT", 1, true), "expected ready line, got: " .. tostring(out4[1]))
end)

-- 30. footGrid skips buttons with udlNoFit == true across text sizes 9, 12, 15, 22.
run("foot_grid_skips_no_fit_buttons", function()
    local c, ns, G, env, db = makeClient("Rumor")
    local ui = db.ui
    for _, sz in ipairs({9, 12, 15, 22}) do
        ui.textSize = sz
        local fixed = env.CreateFrame("Button", nil, env.UDLBlackLedgerFrame)
        fixed:SetText("Keep")
        fixed:SetSize(88, 22)
        fixed.udlFit = {10, 10, 88, "BOTTOMLEFT"}
        fixed.udlNoFit = true
        local normal = env.CreateFrame("Button", nil, env.UDLBlackLedgerFrame)
        normal:SetText("Flow")
        normal:SetSize(88, 22)
        normal.udlFit = {110, 10, 88, "BOTTOMLEFT"}
        local moved = {}
        local row = {fixed, normal, y = 10, corner = "BOTTOMLEFT"}
        G.footGrid({row}, 500, 25, function(x) moved[x] = true end, function() return 0 end, {})
        expect(not moved[fixed], "footGrid must skip udlNoFit button at text size " .. sz)
        expect(moved[normal], "footGrid must still place normal button at text size " .. sz)
    end
end)

-- 31. Locked miniBar OnDragStart + OnDragStop does not overwrite miniPoint.
run("locked_minibar_drag_stop_preserves_position", function()
    local c, ns, G, env, db = makeClient("Rumor")
    local ui = db.ui
    ui.miniPoint = {"CENTER", "CENTER", 42, -84}
    ui.pieces = ui.pieces or {}
    ui.pieces.pill = {locked = true}
    G.miniBar:ClearAllPoints()
    G.miniBar:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 500, -500)
    G.miniBar:GetScript("OnDragStart")(G.miniBar)
    G.miniBar:GetScript("OnDragStop")(G.miniBar)
    expect(ui.miniPoint[3] == 42 and ui.miniPoint[4] == -84, "locked miniBar must not overwrite miniPoint on OnDragStop")
end)

-- 32. 'Use on all trackers' does not copy hideInstance onto G.INSTANCE_OK trackers.
run("use_on_all_trackers_preserves_instance_ok", function()
    local c, ns, G, env, db = makeClient("Rumor")
    G.drawTrackers()
    local ui = G.trackerUi()
    ui.trackers.daily = ui.trackers.daily or {}
    ui.trackers.daily.opts = {hideInstance = true}
    ui.trackers.run = ui.trackers.run or {}
    ui.trackers.run.opts = {hideInstance = false}
    G.showTrackerOptions("daily")
    local m = G.trackerMenu
    expect(m and m.all, "expected tracker options menu and Use on all trackers button")
    m.all:GetScript("OnClick")(m.all)
    expect(G.trackerOpt(ui, ui.trackers.run, "hideInstance") == false, "INSTANCE_OK tracker must not inherit hideInstance = true")
end)

-- 33. Older 0.285.0-shaped saved data and reload compatibility.
run("reload_and_old_save_compat", function()
    local oldDB = {
        version = "0.285.0",
        ui = {
            textSize = 12,
            fonts = "Game",
            sounds = false,
            notices = {},
            trackers = {daily = {on = true}},
            pins = {},
            hidden = {},
            order = {},
        },
        escorts = {},
        bounties = {},
        blacklist = {},
    }
    local c1 = newClient("Rumor")
    local db = c1.ns.panelEnv.db
    -- Simulate an older 0.285.0-shaped save missing newer UI/escort/shop fields.
    db.version = "0.285.0"
    db.ui.fonts = "Game"
    db.ui.textSize = 12
    db.ui.sounds = false
    db.ui.shopAdd = nil
    db.ui.shopOff = nil
    db.ui.hideInCombat = nil
    db.ui.dndSounds = nil
    db.ui.miniPoint = nil
    db.escortPairs = nil
    c1.ns.panel.defaults()
    c1.ns.panel.nav = {tab = "home"}
    expect(db.ui.fonts == "Game", "old save fonts setting preserved")
    c1.ns.panel.openWindow()
    expect(c1.env.UDLBlackLedgerFrame:IsShown(), "window opens cleanly on old save")
    -- Simulated reload pass over the same DB.
    c1.ns.panel.defaults()
    c1.ns.panel.appliedText = nil
    c1.ns.panel.applyFonts()
    c1.ns.panel.layout()
    expect(c1.env.UDLBlackLedgerFrame:IsShown(), "window stays healthy after reload")
end)

print(("check.lua: %d passed, %d failed (of %d)"):format(passed, failed, passed + failed))
for _, msg in ipairs(failures) do print("FAIL: " .. msg) end
os.exit(failed == 0 and 0 or 1)
end)

_run_section("panels", function()
-- 2 verification suite (20 checks + reload / old-save / peer-compat / text-size layout).
-- Portable: uses relative paths only. Run from copy-4de54dc6 (must FAIL, exit 1)
-- or from the patched clone repo root (must PASS, exit 0).

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root containing tests/addon/panel.lua")
local src = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(src:find("local vigil, morth, rumor = newClient", 1, true), "cannot locate newClient cut")
local newClient = assert(loadstring(src:sub(1, cut - 1) .. "\nreturn newClient"))()

local passed, failed = 0, 0
local function check(ok, msg)
    if not ok then error(msg or "assertion failed", 2) end
end
local function run(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write("[PASS] " .. name .. "\n")
    else
        failed = failed + 1
        io.write("[FAIL] " .. name .. " -> " .. tostring(err) .. "\n")
    end
end
local function readSource(path)
    local f = assert(io.open(path, "rb"), "cannot open " .. path)
    local data = f:read("*a")
    f:close()
    return data
end

-- 1. Souls Roll tie-breaker Pass checks sender, not receiver
run("souls_roll_tie_pass_checks_sender", function()
    local c = newClient("Rumor")
    local ns, G, pe, env = c.ns, c.ns.panel, c.ns.panelEnv, c.env
    local db, now = pe.db, env.time()
    ns.setFeature(db.ui, "raidloot", true)
    local day = tostring(G.realmNow()):sub(1, 10)
    local ev = {id = "EV-tie-1", organizer = "Rumor", kind = "Raid", place = "Molten Core", title = "MC", size = 40, startsAt = day .. " 20:00"}
    local ej = ns.buildEvent(ev)
    assert(ns.receive(db, ej, "Rumor", "Rumor", pe.roster, now))
    ns.pvePart(db, "rules")[ev.id] = {event = ev.id, rule = "souls", edge = 0, tie = "roll", lead = "Rumor", at = now}

    local origThere = G.rlThere
    G.rlThere = function() return {"Rumor", "Vigil", "Morth", "Hollow"} end
    local tok = ns.raidToken(ev.id)
    G.rlNew(tok, "souls", "Corrupted Ashbringer", 22691, ev.id, "Rumor")
    G.rl.price = 100
    G.rl.paid.vigil, G.rl.need.vigil, G.rl.rolls.vigil = true, true, 80
    G.rl.paid.morth, G.rl.need.morth, G.rl.rolls.morth = true, true, 80
    local _, tie = G.rlRows()
    check(tie, "expected tie between Vigil and Morth")

    -- Vigil (in tie) sends Pass while Rumor (Loot Master, not in tie) receives it
    G.rlGroupHeard(ns.raidItemText("need", tok, false), "Vigil")
    check(G.rl.need.vigil == false, "Loot Master dropped tied sender Vigil's Pass")

    -- Non-tied member Hollow sends Pass: must be ignored once paid+rolled
    G.rl.paid.hollow, G.rl.need.hollow, G.rl.rolls.hollow = true, true, 50
    G.rlGroupHeard(ns.raidItemText("need", tok, false), "Hollow")
    G.rlThere = origThere
    check(G.rl.need.hollow == true, "non-tied member Hollow should not pass after rolling")
end)

-- 2. DKP More button and G.rlGive capped at 10,000
run("dkp_more_button_and_rlgive_cap_10000", function()
    local c = newClient("Rumor")
    local ns, G, pe, env = c.ns, c.ns.panel, c.ns.panelEnv, c.env
    local db, now = pe.db, env.time()
    ns.setFeature(db.ui, "raidloot", true)
    local day = tostring(G.realmNow()):sub(1, 10)
    local ev = {id = "EV-dkp-1", organizer = "Rumor", kind = "Raid", place = "Blackwing Lair", title = "BWL", size = 40, startsAt = day .. " 20:00"}
    assert(ns.receive(db, ns.buildEvent(ev), "Rumor", "Rumor", pe.roster, now))
    ns.pvePart(db, "rules")[ev.id] = {event = ev.id, rule = "dkp", edge = 0, tie = "roll", lead = "Rumor", at = now}

    G.rlNew(ns.raidToken(ev.id), "dkp", "Ashkandi", 19364, ev.id, "Rumor")
    G.rl.price = 10000
    G.rlLeadBox(ev.id)
    local rows = G.box.spec.rows()
    local moreFn
    for _, row in ipairs(rows) do
        for _, b in ipairs(row.buttons or {}) do
            if b[1] == "More" then moreFn = b[2] end
        end
    end
    check(moreFn ~= nil, "More button not found in rlLeadBox")
    moreFn()
    check(G.rl.price == 10000, "More button exceeded 10,000 DKP cap: " .. tostring(G.rl.price))

    G.rl.price = 10005
    local okGive = pcall(G.rlGive, "Vigil", "Won")
    check(not okGive, "G.rlGive accepted price above 10,000")
    if G.box then G.box:Hide() end
end)

-- 3. ns.lastPull warns inside final minutes
run("last_pull_warns_inside_final_minutes", function()
    local c = newClient("Rumor")
    local ns = c.ns
    check(ns.lastPull(4, 300, 180) == "last", "ns.lastPull(4, 300, 180) should return 'last'")
    check(ns.lastPull(1, 300, 180) == "last", "ns.lastPull(1, 300, 180) should return 'last'")
    check(ns.lastPull(0, 300, 180) == "over", "ns.lastPull(0, 300, 180) should return 'over'")
    check(ns.lastPull(30, 300, 180) == nil, "ns.lastPull(30, 300, 180) should return nil")
end)

-- 4. practiceCourt steps 1-4 succeed for Bonewick and all practice cast
run("practice_court_all_steps_for_bonewick", function()
    local c = newClient("Rumor")
    local G = c.ns.panel
    if not G.practiceShown() then G.practiceSwitch() end
    check(G.startPractice("Bonewick"), "startPractice Bonewick failed")
    for i = 1, 4 do
        local ok, msg = G.practiceCourt()
        check(ok and not tostring(msg):find("practice kill is gone", 1, true),
            "practiceCourt step " .. i .. " failed: " .. tostring(msg))
    end
    G.endPractice()
end)

-- 5. G.pveShut closes Layout Mode when layout switch goes off
run("pve_shut_closes_layout_mode", function()
    local c = newClient("Vigil")
    local ns, G, ui = c.ns, c.ns.panel, c.ns.panelEnv.db.ui
    if not c.env.UDLBlackLedgerFrame.shown then c.env.SlashCmdList.UDLBLACKLEDGER("") end
    ns.setFeature(ui, "layout", true)
    G.pveShut()
    G.layoutStart()
    check(G.layoutOn == true, "Layout Mode did not start")
    ns.setFeature(ui, "layout", false)
    G.pveShut()
    check(not G.layoutOn, "G.pveShut left Layout Mode active after layout switch went off")
end)

-- 6. G.rlGroupHeard settles db.raidHold on won/over even when raidloot is disabled
run("raid_hold_settles_when_raidloot_disabled", function()
    local c = newClient("Vigil")
    local ns, G, pe, env = c.ns, c.ns.panel, c.ns.panelEnv, c.env
    local db = pe.db
    local s = ns.souls(db)
    s.held = 50
    local tok = 123456
    db.raidHold = {token = tok, item = "Ashkandi", price = 100, lead = "Rumor", at = env.time()}
    ns.setFeature(db.ui, "raidloot", false)
    G.rlGroupHeard(ns.raidItemText("won", tok, "Morth"), "Rumor")
    check(db.raidHold == nil and s.held == 150, "raidHold did not refund when raidloot was off")

    -- Reload compatibility check
    local packed = ns.packRecords(db)
    local copy = ns.mendSaved(ns.unpackRecords(packed))
    check(copy.raidHold == nil, "cleared raidHold should stay nil after reload")
end)

-- 7. G.wraithSee / G.wraithBegin / G.cityLines use server clock matching ns.receiveWar
run("wraith_and_city_lines_use_server_clock", function()
    local c = newClient("Vigil")
    local ns, G, pe, env = c.ns, c.ns.panel, c.ns.panelEnv, c.env
    local db = pe.db
    local skew = 650
    local origTime, origSrv, origDead = env.time, env.GetServerTime, env.UnitIsDeadOrGhost
    local base = origTime()
    env.time = function() return base end
    env.GetServerTime = function() return base + skew end
    env.UnitIsDeadOrGhost = function() return true end
    ns.setFeature(db.ui, "wraith", true)

    G.wraithBegin("Skarlok")
    G.wraithSee("target", "Skarlok", "ROGUE", "Ironclad", "target")
    -- Peer kill arrives 10s later stamped with GetServerTime()
    local killJson = ns.buildWarEvent("Morth", "kill", "Skarlok", "ROGUE", "The Barrens", base + skew + 10, "Ironclad")
    ns.receive(db, killJson, "Morth", "Vigil", pe.roster, base + skew + 10)
    local assists = ns.wraith(db).assists
    G.wraithFinish()

    -- City raid kill stamped with server time, read by G.cityLines when local clock is ahead by > CITY_WINDOW
    env.time = function() return base + 3600 end
    env.GetServerTime = function() return base end
    G.cityNow = function() return "Stormwind City" end
    G.cityMates = function() return 10 end
    local origWith = ns.cityWith
    ns.cityWith = function() return true end
    local cityJson = ns.buildWarEvent("Morth", "kill", "Palfoe", "PALADIN", "Stormwind City", base, "Ironclad", nil, {city = 10})
    ns.receive(db, cityJson, "Morth", "Vigil", pe.roster, base)
    local lines = G.cityLines()
    ns.cityWith = origWith
    env.time, env.GetServerTime, env.UnitIsDeadOrGhost = origTime, origSrv, origDead

    check(assists >= 1, "Wraith assist missed under local vs server clock skew (assists=" .. tostring(assists) .. ")")
    check(lines[1] and tostring(lines[1][1]):find("1 of ", 1, true),
        "G.cityLines missed server-stamped city kill under skewed local clock: " .. tostring(lines[1] and lines[1][1]))
end)

-- 8. Guild Bounty card shows total gold including b.adds
run("guild_bounty_card_includes_added_gold", function()
    local c = newClient("Rumor")
    local ns, G, pe, env = c.ns, c.ns.panel, c.ns.panelEnv, c.env
    local db, now = pe.db, env.time()
    ns.setFeature(db.ui, "guildbounty", true)
    local bj = ns.buildGuildBounty({placer = "Rumor", guild = "Silver Oath", gold = 20, shares = 10, at = now})
    assert(ns.receive(db, bj, "Rumor", "Rumor", pe.roster, now))
    local bid = ns.decode(bj).id
    local aj = ns.buildGbAdd(bid, "Morth", 30, now + 5)
    assert(ns.receive(db, aj, "Morth", "Rumor", pe.roster, now + 5))

    if not env.UDLBlackLedgerFrame.shown then env.SlashCmdList.UDLBLACKLEDGER("") end
    G.openView("bounties")
    pe.refresh()
    local found50 = false
    for _, card in ipairs((pe.views.bounties and pe.views.bounties.mCards) or {}) do
        if card:IsShown() and card.gold and card.gold:GetText() == "50 gold" then found50 = true end
    end
    check(found50, "Guild Bounty card did not display combined 50 gold (20 + 30 added)")
end)

-- 9. Gatekeeper hint and empty-submit error say Officer
run("gatekeeper_wording_says_officer", function()
    local c = newClient("Rumor")
    local G = c.ns.panel
    if not c.env.UDLBlackLedgerFrame.shown then c.env.SlashCmdList.UDLBLACKLEDGER("") end
    G.openView("watch")
    G.watchGate()
    check(G.gateBox and G.gateBox.udlHint, "gateBox hint missing")
    local hintTxt = tostring(G.gateBox.udlHint:GetText() or "")
    check(hintTxt:lower():find("officer", 1, true) and not hintTxt:lower():find("member", 1, true),
        "Gatekeeper hint still says member: " .. hintTxt)
    G.gateBox:SetText("")
    local ok, err = pcall(G.gatekeeperPropose)
    check(not ok and tostring(err):lower():find("officer", 1, true) and not tostring(err):lower():find("member", 1, true),
        "Gatekeeper empty error still says member: " .. tostring(err))
end)

-- 10. G.rbDrop preserves previous Raid Buddy refusal history
run("raid_buddy_drop_preserves_refusals", function()
    local c = newClient("Vigil")
    local ns, G, pe, env = c.ns, c.ns.panel, c.ns.panelEnv, c.env
    local db, now = pe.db, env.time()
    ns.setFeature(db.ui, "learnrun", true)
    local day = tostring(G.realmNow()):sub(1, 10)
    local ev = {id = "EV-rb-1", organizer = "Rumor", kind = "Raid", place = "Molten Core", title = "MC", size = 40, startsAt = day .. " 23:55"}
    assert(ns.receive(db, ns.buildEvent(ev), "Rumor", "Vigil", pe.roster, now))
    -- Two helpers offer
    ns.pvePart(db, "helpers")[ev.id] = {
        hollow = {yes = true, by = "Hollow", at = now},
        morth = {yes = true, by = "Morth", at = now},
    }
    local buddy = ns.pvePart(db, "buddy")
    buddy[ev.id] = {who = "Morth", state = "asked", no = {hollow = true}}
    G.rbDrop(ev)
    local nextOne = ns.buddyNext(db, ev.id, "Vigil")
    check(nextOne ~= "Hollow", "G.rbDrop wiped refusal history and re-proposed Hollow")
end)

-- 11. No dead G.featureOn('calendar') check in PanelFloat or PanelModern
run("calendar_no_dead_feature_check", function()
    local floatSrc = readSource("addon/UDLBlackLedger/PanelFloat.lua")
    local modSrc = readSource("addon/UDLBlackLedger/PanelModern.lua")
    check(not floatSrc:find('featureOn("calendar")', 1, true), "PanelFloat.lua still has dead calendar switch check")
    check(not modSrc:find('featureOn("calendar")', 1, true), "PanelModern.lua still has dead calendar switch check")
    local c = newClient("Vigil")
    local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
    local db = pe.db
    local day = tostring(G.realmNow()):sub(1, 10)
    local ev = {id = "EV-cal-hid", organizer = "Vigil", kind = "Raid", place = "Molten Core", title = "Night Raid", size = 40, startsAt = day .. " 23:55"}
    assert(ns.receive(db, ns.buildEvent(ev), "Vigil", "Vigil", pe.roster, c.env.time()))
    db.ui.hidden = db.ui.hidden or {}
    db.ui.hidden.calendar = true
    check(G.pillTonight() == nil, "pillTonight ignored hidden calendar")
end)

-- 12. Heartbeat audio silenced by DND, Quiet Hours, and Sounds off
run("heartbeat_respects_dnd_quiet_and_sounds_off", function()
    local c = newClient("Vigil")
    local G, pe, env = c.ns.panel, c.ns.panelEnv, c.env
    local db = pe.db
    c.ns.setFeature(db.ui, "souls", true)
    db.ui.heartbeat = "soft"
    G.nearby = {Foegrim = {name = "Foegrim", class = "ROGUE", level = 60, lastSeen = env.time()}}
    local played = 0
    env.PlaySoundFile = function() played = played + 1; return true end

    G.dndToggle("on")
    db.ui.dndSounds = false
    G.heartNext = nil
    G.heartTick()
    check(played == 0, "G.heartTick played during DND")

    G.dndToggle("off")
    db.ui.sounds = false
    G.heartNext = nil
    G.heartTick()
    check(played == 0, "G.heartTick played with global sounds off")

    db.ui.sounds = true
    G.heartNext = nil
    G.heartTick()
    check(played == 1, "G.heartTick should play normally when unmuted")
end)

-- 13. G.headFont registers title in G.headFonts for font-switch updates
run("head_font_registers_open_pvebox_title", function()
    local c = newClient("Vigil")
    local G, pe = c.ns.panel, c.ns.panelEnv
    if not c.env.UDLBlackLedgerFrame.shown then c.env.SlashCmdList.UDLBLACKLEDGER("") end
    pe.db.ui.fonts = "Website"
    G.appliedText = nil; G.layout()
    G.pveBox({key = "headreg", title = "Font Check", line = "Line", rows = function() return {{text = "Row"}} end})
    check(G.headFonts and G.headFonts[G.box.title], "G.headFont did not register G.box.title in G.headFonts")
    pe.db.ui.fonts = "Game"
    G.headFont(G.box.title)
    local after = G.box.title:GetFont()
    G.box:Hide()
    check(not tostring(after or ""):find("Cinzel", 1, true), "G.headFont did not revert title under Game font")
end)

-- 14. One-click Proof floater scales height at text 9, 12, 15, 20 and clamps width
run("proof_piece_scales_height_and_caps_width", function()
    local c = newClient("Vigil")
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    local ui = db.ui
    local longId, longName = nil, ""
    for id, q in pairs(ns.catalog) do
        if q.rank == "Squire" and not q.retired and #q.name > #longName then longId, longName = id, q.name end
    end
    db.path = {id = "P-proof", character = "Vigil", rank = "Squire", picks = true, quests = {longId}}
    ui.autoProof = false
    G.pieceSet("proof", "show", true)
    G.pieceSet("proof", "scale", 2.0)
    local heights = {}
    for _, ts in ipairs({9, 12, 15, 20}) do
        G.pieceSet("proof", "text", ts)
        G.lastAutoProof, G.proofAsked = nil, nil
        G.autoProof(longId, "test")
        local pf = G.proofPiece
        heights[ts] = tonumber(pf:GetHeight()) or 0
        check(pf:GetWidth() * 2.0 <= 1920, "Proof floater exceeded screen width at text=" .. ts)
        pf:Hide()
    end
    check(heights[20] > 38 and heights[20] > heights[9], "Proof floater height did not grow at text=20: " .. tostring(heights[20]))
end)

-- 15. Whispers screen says 'Next tomorrow.' on streak day 7
run("whispers_streak_day_7_says_next_tomorrow", function()
    local c = newClient("Vigil")
    local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
    local w = ns.whispers(pe.db)
    w.day, w.streak, w.seventhFor = 100, 7, nil
    w.list = {{slot = "easy", on = "kill", need = 1, have = 1, done = true, text = "Test"}}
    local shown
    local orig = G.whDetails
    G.whDetails = function(text) shown = text end
    G.refreshWhispers()
    G.whDetails = orig
    check(shown and shown:find("Next tomorrow.", 1, true) and not shown:find("Next in 7 days", 1, true),
        "Whispers screen did not say 'Next tomorrow.' on streak day 7")
end)

-- 16. Turning Search off from inside Search closes G.findPanel
run("turning_search_off_closes_find_panel", function()
    local c = newClient("Vigil")
    local ns, G, ui = c.ns, c.ns.panel, c.ns.panelEnv.db.ui
    if not c.env.UDLBlackLedgerFrame.shown then c.env.SlashCmdList.UDLBLACKLEDGER("") end
    ns.setFeature(ui, "find", true)
    G.searchOpen("Search")
    local hit
    for _, it in ipairs(G.findResults or {}) do if it.kind == "Switch" and it.key == "find" then hit = it break end end
    check(hit ~= nil, "Search toggle missing")
    G.searchFlip(hit)
    check(not G.findPanel:IsShown(), "G.findPanel stayed open after disabling Search")
end)

-- 17. Locked floating pieces do not write db.ui.pieces[key].point on OnDragStop
run("locked_floating_piece_drag_does_not_write_point", function()
    local c = newClient("Vigil")
    local G, db = c.ns.panel, c.ns.panelEnv.db
    G.pieceSet("enemy", "locked", true)
    db.ui.pieces.enemy.point = nil
    G.nearby = {Foegrim = {name = "Foegrim", class = "ROGUE", level = 60}}
    G.intelAlert("Kill on Sight: Foegrim near you", "kos", "Foegrim")
    local f = G.enemyPiece
    f:GetScript("OnDragStart")(f)
    f:GetScript("OnDragStop")(f)
    check(db.ui.pieces.enemy.point == nil, "locked floating piece wrote point on drag stop")
end)

-- 18. Waiting for you avoids duplicate Sacrifice line when Merged parts is on
run("waiting_for_you_no_duplicate_sacrifice_when_merged", function()
    local c = newClient("Vigil")
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    ns.setFeature(db.ui, "partmerge", true)
    ns.setFeature(db.ui, "quietacts", true)
    db.ui.trackers = {dungeon = {shown = false}, run = {shown = true}}
    local origCan, origBtn = ns.canSacrifice, G.sacrificeButton
    ns.canSacrifice = function() return true, {final = "Baron Rivendare"} end
    G.sacrificeButton = function() return {hint = "Offer final boss"} end
    local out = {}
    G.waitActs(out)
    ns.canSacrifice, G.sacrificeButton = origCan, origBtn
    for _, row in ipairs(out) do
        check(not tostring(row[1]):find("Sacrifice Baron Rivendare", 1, true), "duplicate Sacrifice line shown when merged run tracker is on")
    end
end)

-- 19. Native minimap button right-click respects guild lock
run("native_minimap_right_click_respects_guild_lock", function()
    local c = newClient("Vigil")
    local G, env = c.ns.panel, c.env
    env.UDLBlackLedgerFrame:Hide()
    G.nav = {tab = "home"}
    G.makeMinimapButton()
    local origGuild, origIn, origMenuRight = env.GetGuildInfo, env.IsInGuild, G.menuRight
    env.GetGuildInfo = function() return "Other Guild", "Member", 3 end
    env.IsInGuild = function() return true end
    G.menuRight = function() return false end
    G.minimapButton:GetScript("OnClick")(G.minimapButton, "RightButton")
    env.GetGuildInfo, env.IsInGuild, G.menuRight = origGuild, origIn, origMenuRight
    check(G.nav.tab ~= "settings", "guild-locked minimap right-click mutated nav to settings")
end)

-- 20. Battlegrounds layout marks New warband with x.udlNoFit = true across text sizes 9, 12, 15, 22
run("battlegrounds_new_warband_marks_udl_no_fit", function()
    local c = newClient("Vigil")
    local G, ui = c.ns.panel, c.ns.panelEnv.db.ui
    c.env.geometry = true
    if not c.env.UDLBlackLedgerFrame.shown then c.env.SlashCmdList.UDLBLACKLEDGER("") end
    for _, ts in ipairs({9, 12, 15, 22}) do
        ui.textSize = ts; G.appliedText = nil
        G.openView("battlegrounds"); G.layout(); c.ns.panelEnv.refresh()
        local btn = G.wbWidgets and G.wbWidgets[4]
        check(btn and btn:IsShown() and btn.udlNoFit == true,
            "New warband button missing udlNoFit=true at textSize=" .. ts)
    end
    -- Old 0.285.0 save compatibility check
    local oldSave = {judgments = {}, ui = {textSize = 15, scale = 1}}
    local mended = c.ns.mendSaved(oldSave)
    check(type(mended) == "table" and mended.ui.textSize == 15, "old save mend failed")
end)

io.write(string.format("\n=== 2 check.lua: %d passed, %d failed (of %d) ===\n", passed, failed, passed + failed))
if failed > 0 then os.exit(1) end
os.exit(0)
end)

_run_section("wording", function()
-- Core logic, wording and handbook sync checks (strictly ASCII, relative paths only)

local h = assert(io.open("tests/addon/panel.lua", "rb"), "cannot open tests/addon/panel.lua from CWD")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "cannot locate newClient cut point")
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local c = newClient("Rumor")
c.event("PLAYER_LOGIN")
local ns = c.ns
local NOW = c.env.GetServerTime and c.env.GetServerTime() or c.env.time()

local passed, failed = 0, {}
local function check(ok, msg)
    if not ok then error(msg or "assertion failed", 2) end
end
local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write("[PASS] " .. name .. "\n")
    else
        failed[#failed + 1] = {name = name, err = tostring(err)}
        io.write("[FAIL] " .. name .. " -> " .. tostring(err) .. "\n")
    end
end

local function makeRoster()
    return {
        Rumor = {rank = "Inner Council", seat = "Officer", level = 60, class = "Priest", classFile = "PRIEST", online = true},
        Vigil = {rank = "Squire", level = 60, class = "Rogue", classFile = "ROGUE", online = true},
        Morth = {rank = "Knight", level = 60, class = "Warrior", classFile = "WARRIOR", online = true},
    }
end

local function roundtripSaved(db)
    local packed = ns.packRecords(db)
    local copy = ns.unpackRecords(packed)
    local mended = ns.mendSaved(copy)
    return mended
end

-- 1. Weekly Rite with Myrkul's Coin keeps week mark on peers, rejects bogus extra cards, supports older 3-card peers & reload
test("weekly_rite_coin_preserved_on_peers", function()
    local ro = makeRoster()
    local coinWeek, wk
    local baseWeek = ns.riteWeek(NOW)
    for w = baseWeek, baseWeek + 40 do
        local cand = ns.weeklyRite(w)
        if cand and ns.riteHas(cand.cards, "coin") then
            coinWeek, wk = w, cand
            break
        end
    end
    check(coinWeek and wk, "found a weekly rite containing coin")

    local id = "Rumor-weekly-coin-1"
    local coinCard = ns.riteCoin(id, wk.cards)
    check(coinCard ~= nil, "deterministic coin card computed")

    local fourCards = {}
    for _, k in ipairs(wk.cards) do fourCards[#fourCards + 1] = k end
    fourCards[#fourCards + 1] = coinCard

    local dbPeer = {}
    local recJson = ns.buildBoneRite("Rumor", "record", {
        id = id, leader = "Rumor", place = wk.place,
        cards = table.concat(fourCards, ","), kept = table.concat(fourCards, ","),
        party = "Rumor,Vigil", minutes = 18, bosses = 3, deaths = 0,
        start = NOW - 1100, week = coinWeek, cleared = 1,
    }, NOW)
    local kind, info = ns.receive(dbPeer, recJson, "Rumor", "Vigil", ro)
    check(kind == "rite-record" and info and info.rec and info.rec.week == coinWeek,
        "peer must preserve rec.week for Weekly Rite with revealed coin card (got week=" .. tostring(info and info.rec and info.rec.week) .. ")")
    local board = ns.riteBoard(dbPeer, coinWeek)
    check(#board == 1, "Weekly Rite leaderboard must include the coin run on peer (got " .. tostring(#board) .. ")")

    -- Reload persistence check
    local reloaded = roundtripSaved(dbPeer)
    check(#ns.riteBoard(reloaded, coinWeek) == 1, "Weekly Rite coin run must survive save/reload")

    -- Older peer compatibility: 3-card weekly list without revealed coin card still keeps rec.week
    local dbOld = {}
    local oldJson = ns.buildBoneRite("Rumor", "record", {
        id = "Rumor-weekly-coin-old", leader = "Rumor", place = wk.place,
        cards = table.concat(wk.cards, ","), kept = table.concat(wk.cards, ","),
        party = "Rumor,Vigil", minutes = 18, bosses = 3, deaths = 0,
        start = NOW - 1100, week = coinWeek, cleared = 1,
    }, NOW)
    local kOld, iOld = ns.receive(dbOld, oldJson, "Rumor", "Vigil", ro)
    check(kOld == "rite-record" and iOld.rec.week == coinWeek, "older 3-card weekly rite record still keeps week")

    -- Negative check: any other extra card (not the deterministic coinCard) must NOT count as Weekly Rite
    local bogusCard
    for _, cand in ipairs(ns.RITE_CARDS) do
        if cand.key ~= coinCard and not ns.riteHas(wk.cards, cand.key) then
            bogusCard = cand.key
            break
        end
    end
    check(bogusCard ~= nil, "found a bogus extra card")
    local badCards = {}
    for _, k in ipairs(wk.cards) do badCards[#badCards + 1] = k end
    badCards[#badCards + 1] = bogusCard
    local dbBad = {}
    local badJson = ns.buildBoneRite("Rumor", "record", {
        id = id, leader = "Rumor", place = wk.place,
        cards = table.concat(badCards, ","), kept = table.concat(badCards, ","),
        party = "Rumor,Vigil", minutes = 18, bosses = 3, deaths = 0,
        start = NOW - 1100, week = coinWeek, cleared = 1,
    }, NOW)
    local kBad, iBad = ns.receive(dbBad, badJson, "Rumor", "Vigil", ro)
    check(kBad == "rite-record" and iBad.rec.week == nil, "wrong extra card must clear rec.week")
end)

-- 2. HEARD_VIEWS.runs includes udl.run, udl.ghost, udl.gather
test("heard_views_runs_includes_run_ghost_gather", function()
    local runs = ns.HEARD_VIEWS and ns.HEARD_VIEWS.runs or {}
    local seen = {}
    for _, s in ipairs(runs) do seen[s] = true end
    check(seen["udl.run"] and seen["udl.ghost"] and seen["udl.gather"],
        "HEARD_VIEWS.runs must include udl.run, udl.ghost and udl.gather")

    for _, schema in ipairs({"udl.run", "udl.ghost", "udl.gather"}) do
        local db = {}
        ns.heardMark(db, schema, NOW - 120)
        local at = ns.heardAt(db, "runs")
        check(at == NOW - 120, "heardAt(runs) must report " .. schema)
    end
end)

-- 3. Multi-zone whisper shows zone progress when incomplete, survives reload, and completes in 2nd zone
test("whisper_line_shows_zone_progress_and_reload", function()
    local db = {}
    local w = ns.whispers(db)
    w.day = 20500
    w.list = {{slot = "strange", on = "kill", need = 2, zones = 2, have = 0, text = "Slay enemies in 2 different zones today."}}

    ns.whisperEvent(db, "kill", {zone = "Hillsbrad Foothills"}, NOW)
    ns.whisperEvent(db, "kill", {zone = "Hillsbrad Foothills"}, NOW + 10)
    local wsp = w.list[1]
    check(not wsp.done, "2 kills in 1 zone must not complete a 2-zone whisper")
    local line = ns.whisperLine(wsp)
    check(line:find("2 of 2", 1, true) and line:find("1 of 2 zones", 1, true),
        "incomplete multi-zone whisper must show zone progress (got: " .. tostring(line) .. ")")

    -- Reload compatibility (and old 0.285.0 save without seenZones still shows 0 of 2 zones cleanly)
    local reloaded = roundtripSaved(db)
    local lineAfter = ns.whisperLine(reloaded.whispers.list[1])
    check(lineAfter:find("1 of 2 zones", 1, true), "zone progress must persist across reload")

    local oldWsp = {slot = "strange", on = "kill", need = 2, zones = 2, have = 1, text = "Slay enemies in 2 different zones today."}
    check(ns.whisperLine(oldWsp):find("0 of 2 zones", 1, true), "old save without seenZones shows 0 of 2 zones")

    -- Second zone completes whisper
    ns.whisperEvent(reloaded, "kill", {zone = "Arathi Highlands"}, NOW + 20)
    check(reloaded.whispers.list[1].done ~= nil, "kill in second zone completes whisper")
    check(ns.whisperLine(reloaded.whispers.list[1]):sub(1, 3) == "[x]", "completed whisper shows [x]")
end)

-- 4. Refusing the hardened Day-4 easy whisper keeps it hardened (draws from hard pool while keeping easy slot)
test("whisper_refuse_keeps_hardened_easy_slot", function()
    local db = {}
    local w = ns.whispers(db)
    w.day = 20500
    w.refuseRun = ns.WHISPER_REFUSE_RUN -- hardened easy whisper threshold reached
    w.refusedOn = 20499
    w.list = {
        {slot = "easy", on = "kill", need = 1, have = 0, text = "Initial hardened whisper"},
        {slot = "hard", on = "kill", need = 5, have = 0, text = "Hard slot"},
        {slot = "strange", on = "call", have = 0, text = "Strange slot"},
    }
    -- Deterministic roll picking last maker in pool: hard pool ends with need=5 ("Five souls before midnight. No fewer.")
    local pickLast = function(n) return n end
    local replacement = ns.whisperRefuse(db, 1, pickLast, NOW)
    check(replacement.slot == "easy", "refused easy slot must keep slot == 'easy'")
    check(replacement.need == 5 and replacement.text:find("Five souls", 1, true),
        "refusing hardened easy whisper must keep hard difficulty (got: " .. tostring(replacement.text) .. ")")

    -- Normal day (refuseRun < WHISPER_REFUSE_RUN) still replaces easy with easy
    local dbNormal = {}
    local wn = ns.whispers(dbNormal)
    wn.day = 20500
    wn.refuseRun = 0
    wn.list = {{slot = "easy", on = "kill", need = 1, have = 0, text = "Initial easy whisper"}}
    local easyRepl = ns.whisperRefuse(dbNormal, 1, pickLast, NOW)
    check(easyRepl.slot == "easy" and not easyRepl.text:find("Five souls", 1, true), "normal day easy refuse draws from easy pool")
end)

-- 5. Words.lua 'Legacy' removes retired Legacy Points and talents
test("words_legacy_no_legacy_points_or_talents", function()
    local w = ns.WORD_BY and ns.WORD_BY["legacy"]
    check(w and type(w[2]) == "string", "Legacy entry exists in WORD_BY")
    local low = w[2]:lower()
    check(not low:find("legacy points", 1, true) and not low:find("talents", 1, true),
        "Legacy glossary entry must not mention Legacy Points or talents (got: " .. w[2] .. ")")
    check(low:find("legacy challenges", 1, true), "Legacy glossary entry must describe Legacy Challenges")
    check(#w[2] <= 110 and w[2]:sub(-1) ~= ".", "Legacy entry must fit 110-char limit without trailing period")
end)

-- 6. Phylactery wording says 'rounded down' in Features.lua (switch + help) and Words.lua
test("phylactery_wording_says_rounded_down", function()
    local feat = ns.FEATURE_BY and ns.FEATURE_BY["phylactery"]
    local help = ns.HELP and ns.HELP["phylactery"]
    local word = ns.WORD_BY and ns.WORD_BY["phylactery"]
    check(feat and feat.line:lower():find("rounded down", 1, true),
        "FEATURE_BY.phylactery.line must say rounded down (got: " .. tostring(feat and feat.line) .. ")")
    check(help and help[2] and help[2]:lower():find("rounded down", 1, true),
        "HELP.phylactery[2] must say rounded down (got: " .. tostring(help and help[2]) .. ")")
    check(word and word[2] and word[2]:lower():find("rounded down", 1, true),
        "WORD_BY.phylactery[2] must say rounded down (got: " .. tostring(word and word[2]) .. ")")
    check(#word[2] <= 110 and word[2]:sub(-1) ~= ".", "Phylactery glossary entry must fit 110-char limit without trailing period")
end)

-- 7. Words.lua Gatekeeper says Officer, not member
test("words_gatekeeper_says_officer", function()
    local word = ns.WORD_BY and ns.WORD_BY["gatekeeper"]
    check(word and type(word[2]) == "string", "Gatekeeper entry exists")
    check(word[2]:find("Officer", 1, true) and not word[2]:lower():find("member", 1, true),
        "Gatekeeper glossary entry must say Officer instead of member (got: " .. word[2] .. ")")
    check(#word[2] <= 110 and word[2]:sub(-1) ~= ".", "Gatekeeper entry must fit 110-char limit without trailing period")
end)

-- 8. Words.lua 'Where to find it' uses exact screen names
test("words_where_to_find_exact_screen_names", function()
    check(ns.WORD_BY["decree"][3] == "Write a Decree",
        "Decree location must be 'Write a Decree' (got: " .. tostring(ns.WORD_BY["decree"][3]) .. ")")
    check(ns.WORD_BY["board of unfinished deaths"][3] == "Write a Decree",
        "Board of Unfinished Deaths location must be 'Write a Decree' (got: " .. tostring(ns.WORD_BY["board of unfinished deaths"][3]) .. ")")
    check(ns.WORD_BY["wraith walk"][3] == "Settings, Alert center",
        "Wraith Walk location must be 'Settings, Alert center' (got: " .. tostring(ns.WORD_BY["wraith walk"][3]) .. ")")
    check(ns.WORD_BY["wraith's debt"][3] == "Settings, Alert center",
        "Wraith's Debt location must be 'Settings, Alert center' (got: " .. tostring(ns.WORD_BY["wraith's debt"][3]) .. ")")
end)

-- 9. Amendments.lua updates UDL-SE-0034 wording and has zero no-op rules
test("amendments_udl_se_0034_and_no_noop_pairs", function()
    local q = ns.catalog and ns.catalog["UDL-SE-0034"]
    check(q ~= nil, "UDL-SE-0034 exists in catalog")
    local blob = tostring(q.description or "") .. " " .. table.concat(q.objectives or {}, " ")
    check(not blob:find("all six Legacy categories.", 1, true),
        "UDL-SE-0034 must not still say 'all six Legacy categories.'")
    check(blob:find("all six Legacy Challenge areas.", 1, true),
        "UDL-SE-0034 must say 'all six Legacy Challenge areas.'")

    for i, pair in ipairs(ns.MILESTONE_WORDING or {}) do
        check(pair[1] ~= pair[2], "MILESTONE_WORDING[" .. i .. "] must not be a no-op identical pair: " .. tostring(pair[1]))
    end
end)

-- 10. PvP Guide Draft and Handbook.lua fix alert grammar and War Oath tier wording and stay in sync
test("pvp_guide_grammar_and_war_oath_tiers", function()
    local f = assert(io.open("handbook/proposals/PvP_Guide_Draft.md", "rb"), "cannot open handbook/proposals/PvP_Guide_Draft.md")
    local md = f:read("*a")
    f:close()

    check(not md:find("Choices on each alert has its", 1, true), "PvP_Guide_Draft.md must fix alert grammar")
    check(md:find("Alert choices set each alert's sound, banner color and voice line.", 1, true),
        "PvP_Guide_Draft.md must contain updated alert choices line")
    check(not md:find("Each comes in tiers.", 1, true), "PvP_Guide_Draft.md must fix 'Each comes in tiers.'")
    check(md:find("Many come in tiers, and each tier opens when the one before it is verified.", 1, true),
        "PvP_Guide_Draft.md must contain updated War Oaths tier line")
    check(md:find("single-tier Oaths list their own Favor.", 1, true),
        "PvP_Guide_Draft.md must note single-tier Oaths")

    local foundAlert, foundTiers, foundSingle = false, false, false
    for _, sec in ipairs(ns.pvpGuide and ns.pvpGuide.sections or {}) do
        for _, line in ipairs(sec.lines or {}) do
            check(not line:find("Choices on each alert has its", 1, true), "Handbook.lua must fix alert grammar")
            check(not line:find("Each comes in tiers.", 1, true), "Handbook.lua must fix 'Each comes in tiers.'")
            if line:find("Alert choices set each alert's sound, banner color and voice line.", 1, true) then foundAlert = true end
            if line:find("Many come in tiers, and each tier opens when the one before it is verified.", 1, true) then foundTiers = true end
            if line:find("single-tier Oaths list their own Favor.", 1, true) then foundSingle = true end
        end
    end
    check(foundAlert and foundTiers and foundSingle, "Handbook.lua must match updated PvP_Guide_Draft.md lines")
end)

io.write(string.format("\n=== wording check: %d passed, %d failed ===\n", passed, #failed))
if #failed > 0 then os.exit(1) end
end)

if _total_failures > 0 then
    error("General features, wording, quiet rules, and layout audit: " .. _total_failures .. " section(s) failed")
end
print("General features, wording, quiet rules, and layout audit: all sections passed.")
