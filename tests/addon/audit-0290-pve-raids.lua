-- Regression audit for raid loot sample isolation, guest seat caps, dungeon-group raid plans,
-- guest displacement auto-plans, post-plan sit-out credit, raid recap target selection, second-night
-- boss tracking, boss plan 25-boss cap, missing encounter end cleanup, DKP winner reasons, stale
-- death recap filtering, organizer-scoped job reuse, clean disabled quiz error, 80-bench Confirm cap,
-- wipe vote closure on kill, and long boss name deduplication.

local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()

local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local preamble = source:sub(1, cut - 1)
local loader = assert(loadstring(preamble .. [=[
local function deliver()
    for _ = 1, 2000 do
        local moved = false
        for _, c in pairs(clients) do
            c.ns.panel.undoSettle()
            for _, tick in ipairs(c.env.tickers) do tick() end
            local outgoing = c.env.sent
            c.env.sent = {}
            for _, message in ipairs(outgoing) do
                moved = true
                if message[3] == "GUILD" then
                    for _, other in pairs(clients) do other.event("CHAT_MSG_ADDON", message[1], message[2], "GUILD", c.name .. "-Forever") end
                elseif groupChannels[message[3]] then
                    for _, other in pairs(groupClients) do other.event("CHAT_MSG_ADDON", message[1], message[2], message[3], c.name .. "-Forever") end
                else
                    local target = clients[(message[3]:gsub("%-.*$", ""))]
                    if target then target.event("CHAT_MSG_ADDON", message[1], message[2], "WHISPER", c.name .. "-Forever") end
                end
            end
        end
        if not moved then return end
    end
end
return {
    newClient = newClient,
    clients = clients,
    deliver = deliver,
    advance = function(s) clock = clock + s; return clock end,
    now = function() return clock end,
}
]=]))()

local failures = {}
local passed = 0

local function check(ok, msg)
    if not ok then error(msg, 2) end
end

local function runCheck(name, fn)
    local ok, err = xpcall(fn, debug.traceback)
    if ok then
        passed = passed + 1
        io.write(string.format("%-60s PASS\n", name))
    else
        failures[#failures + 1] = name .. ": " .. tostring(err)
        io.write(string.format("%-60s FAIL: %s\n", name, tostring(err)))
    end
end

local function boot(name)
    local c = loader.newClient(name)
    local db = c.env.UDLBlackLedgerCharDB
    for _, k in ipairs({"raidplan", "raidloot", "learnrun", "missed", "bossjobs", "resist", "flaskcalls", "lastpull", "readycheck", "whatkills", "bossnotes", "bossquiz", "souls", "breather", "holdpull", "recruitplay"}) do
        c.ns.setFeature(db.ui, k, true)
    end
    c.G = c.ns.panelEnv.G
    c.db = db
    c.roster = c.ns.panelEnv.roster
    return c
end

local function clone(v, seen)
    if type(v) ~= "table" then return v end
    seen = seen or {}
    if seen[v] then return seen[v] end
    local out = {}
    seen[v] = out
    for k, x in pairs(v) do out[k] = clone(x, seen) end
    return out
end

local function reloadClient(c)
    c.event("PLAYER_LOGOUT")
    local saved = clone(c.db)
    local nc = boot(c.name)
    for k in pairs(nc.db) do nc.db[k] = nil end
    for k, v in pairs(saved) do nc.db[k] = v end
    nc.ns.panelEnv.db = nc.db
    nc.ns.panel.db = nc.db
    return nc
end

local function postEvent(c, id, offsetMin, size, place, title)
    local s = c.ns.buildEvent({
        id = id,
        kind = "Raid",
        organizer = c.name,
        startsAt = c.ns.shiftWhen(c.G.realmNow(), offsetMin),
        size = size or 20,
        place = place or "Molten Core",
        title = title or ("Test " .. id),
    })
    assert(c.ns.receiveCalendar(c.db, s, c.ns.decode(s), c.name, c.name, c.roster))
    loader.clients[c.name] = c
    c.ns.panelEnv.courier.broadcast(s)
    loader.deliver()
    return c.db.events[id]
end

local function signUp(c, eventId, role, status)
    local e = assert(c.db.events[eventId], "event missing on " .. c.name)
    local s = c.ns.buildSignup(e, c.name, role or "Damage", status or "Coming", "")
    assert(c.ns.receiveCalendar(c.db, s, c.ns.decode(s), c.name, c.name, c.roster))
    c.ns.panelEnv.courier.broadcast(s)
    loader.deliver()
end

local function clickBoxBtn(c, label, matchText)
    if c.G.box and c.G.box:IsShown() and c.G.box.rows then
        for _, r in ipairs(c.G.box.rows) do
            if r.fs and r.fs:IsShown() and (not matchText or tostring(r.fs:GetText() or ""):find(matchText, 1, true)) then
                for _, b in ipairs(r.btn or {}) do
                    if b:IsShown() and b:GetText() == label then
                        local res = b.act(b)
                        if c.G.box:IsShown() then c.G.boxFill() end
                        return res
                    end
                end
            end
        end
    end
    local rows = assert(c.G.box and c.G.box.spec and c.G.box.spec.rows(), "no open pveBox rows")
    for _, row in ipairs(rows) do
        if not matchText or (row.text or ""):find(matchText, 1, true) then
            for _, b in ipairs(row.buttons or {}) do
                if b[1] == label then
                    local res = b[2]({udlListKey = b.listKey, udlItemKey = b.itemKey})
                    if c.G.box:IsShown() then c.G.boxFill() end
                    return res
                end
            end
        end
    end
    error("box button not found: " .. label)
end

local function submitBoxInput(c, key, text)
    local rows = assert(c.G.box and c.G.box.spec and c.G.box.spec.rows(), "no open pveBox rows")
    for _, row in ipairs(rows) do
        if row.input == key then
            c.G.box.inputs[key]:SetText(text)
            return row.fn()
        end
    end
    error("box input not found: " .. key)
end

local rum = boot("Rumor")
local vig = boot("Vigil")
local mor = boot("Morth")
local hol = boot("Hollow")
local gra = boot("Grave")
local bon = boot("Bone")
local gho = boot("Ghoul")

-- 1. Sample raid loot items are completely isolated from live rolls, RandomRoll, and group chat
runCheck("raid_loot_sample_isolation", function()
    local c = boot("Rumor")
    local G, ns, db = c.G, c.ns, c.db
    local keepSend, keepSay, keepRoll = G.groupSend, G.groupSay, c.env.RandomRoll
    local keepIsInRaid, keepNum, keepExists, keepName = c.env.IsInRaid, c.env.GetNumGroupMembers, c.env.UnitExists, c.env.UnitName
    local sent, said, rolls = 0, 0, 0
    G.groupSend = function() sent = sent + 1; return true end
    G.groupSay = function() said = said + 1; return true end
    c.env.RandomRoll = function() rolls = rolls + 1 end
    c.env.IsInRaid = function() return true end
    c.env.GetNumGroupMembers = function() return 2 end
    c.env.UnitExists = function(u) return u == "raid1" end
    c.env.UnitName = function() return "Vigil" end

    local live = G.rlNew(99, "srb", "Moon Cloak", nil, "EV-live", "Morth")
    check(G.rl == live and live.item == "Moon Cloak", "live item should be set")

    -- Creating a sample item via rlNew(..., true) must not replace live G.rl
    local s1 = G.rlNew(1, "srb", "Sample Blade", nil, "EV-sample", "Morth", true)
    check(G.rl == live and G.rl.item == "Moon Cloak", "sample rlNew must never overwrite live G.rl")
    check(s1 and s1.sample == true, "sample item should carry sample = true")

    -- Direct sample operations with sample item passed in must never touch live G.rl or send/roll
    G.rlRoll(s1)
    G.rlNeed(true, s1)
    G.rlGive("Vigil", "test", s1)
    G.rlOver(nil, s1)
    local sSouls = {token = 2, rule = "souls", item = "Sample Helm", event = "EV-sample", lead = "Morth", sample = true, need = {}, rolls = {}, more = {}, votes = {}, paid = {}, at = 1, price = 10, why = ""}
    local heldBefore = ns.souls(db).held
    G.rlPayRoll(sSouls)
    check(ns.souls(db).held == heldBefore and db.raidHold == nil, "sample PayRoll must not spend Souls or set raidHold")
    check(G.rl == live, "sample operations must keep live G.rl intact")
    check(sent == 0 and said == 0 and rolls == 0, "sample operations must never send or call RandomRoll")

    -- Even if G.rl itself holds a sample item, UI boxes and direct calls stay read-only/local
    G.rl = s1
    G.rlRoll()
    G.rlNeed(false)
    G.rlItemBox()
    check(G.boxIs("raiditem"), "sample item box should open")
    clickBoxBtn(c, "Roll")
    G.boxHide("raiditem")
    s1.lead = "Rumor"
    G.rlLeadBox("EV-sample")
    check(G.boxIs("raidlead"), "sample lead box should open")
    G.rlOver()
    G.rl = nil
    check(sent == 0 and said == 0 and rolls == 0, "sample G.rl calls and boxes must never send or call RandomRoll")

    G.groupSend, G.groupSay, c.env.RandomRoll = keepSend, keepSay, keepRoll
    c.env.IsInRaid, c.env.GetNumGroupMembers, c.env.UnitExists, c.env.UnitName = keepIsInRaid, keepNum, keepExists, keepName
end)

-- 2. Total confirmed seats including guests are capped at event.size
runCheck("guest_seats_capped_at_event_size", function()
    local c = boot("Rumor")
    local e = postEvent(c, "EV-GUESTCAP", 120, 5, "Stratholme", "Five Seat")
    local guestNames = {"GuestOne", "GuestTwo", "GuestThree", "GuestFour", "GuestFive", "GuestSix"}
    for i, gn in ipairs(guestNames) do
        local gj = c.ns.buildGuest("Rumor", e.id, gn, "Damage", c.G.serverNow() + i)
        assert(c.ns.receiveGuest(c.db, gj, c.ns.decode(gj), "Rumor", c.roster, c.G.serverNow() + i))
    end
    local r = c.ns.eventRoster(c.db, e)
    check(r.confirmed == 5, "expected confirmed capped at 5, got " .. tostring(r.confirmed))
    check(r.waiting == 1, "expected 1 waiting guest, got " .. tostring(r.waiting))
    check(r.guests[6].waiting == true and not r.guests[5].waiting, "only 6th guest should be waiting")

    -- Also verify with a confirmed raid plan on the same 5-seat event
    local pj = c.ns.toJson({schema = "udl.raid-plan", version = 1, by = "Rumor", at = c.G.serverNow(), event = e.id, title = e.title, place = e.place, starts = e.startsAt, size = 5, org = "Rumor", raid = {"Rumor"}, bench = {}, will = {}})
    c.ns.receivePve(c.db, pj, c.ns.decode(pj), "Rumor", "Rumor", c.roster, c.G.serverNow())
    local rp = c.ns.eventRoster(c.db, e)
    check(rp.confirmed <= 5 and rp.waiting >= 1, "planned roster must also cap confirmed seats at event.size")
end)

-- 3. Dungeon-only confirmed raid plan (0 raid, >0 groups) grants places to group members and benches bench members
runCheck("dungeon_group_only_plan_honored_by_roster_and_invite", function()
    local e = postEvent(rum, "EV-DGONLY", 180, 20, "Molten Core", "MC DG")
    signUp(mor, e.id, "Tank", "Coming")
    signUp(hol, e.id, "Healer", "Coming")
    signUp(rum, e.id, "Damage", "Coming")
    signUp(vig, e.id, "Damage", "Coming")
    signUp(gra, e.id, "Damage", "Coming")
    signUp(bon, e.id, "Damage", "Coming")
    loader.advance(1)
    signUp(gho, e.id, "Damage", "Coming")

    rum.G.rpSizeBox(e)
    clickBoxBtn(rum, "Confirm")
    rum.G.boxHide()
    loader.deliver()

    local p = rum.ns.raidPlan(rum.db, e.id)
    check(#p.raid == 0 and #p.groups == 1 and #p.bench == 2, "expected 0 raid, 1 group, 2 bench")
    local rRum = rum.ns.eventRoster(rum.db, e)
    local rVig = vig.ns.eventRoster(vig.db, vig.db.events[e.id])
    check(rRum.confirmed == 5 and rRum.waiting == 2, "expected 5 confirmed and 2 waiting on organizer, got " .. rRum.confirmed .. "/" .. rRum.waiting)
    check(rVig.confirmed == 5 and rVig.waiting == 2, "expected 5 confirmed and 2 waiting on member")

    local invited = {}
    local keepInvite, keepRaid = rum.env.InviteUnit, rum.env.IsInRaid
    rum.env.InviteUnit = function(who) invited[#invited + 1] = who end
    rum.env.IsInRaid = function() return true end
    rum.G.inviteComing(e)
    rum.env.InviteUnit, rum.env.IsInRaid = keepInvite, keepRaid
    check(#invited == 4, "expected only the 4 other group members invited, got " .. #invited)
    for _, who in ipairs(invited) do
        for _, b in ipairs(p.bench) do check(who ~= b, "benched member must not be invited: " .. b) end
    end

    local cj = rum.ns.cancelEvent(e.json, rum.name)
    rum.ns.receiveCalendar(rum.db, cj, rum.ns.decode(cj), rum.name, rum.name, rum.roster)
    vig.ns.receiveCalendar(vig.db, cj, vig.ns.decode(cj), rum.name, vig.name, vig.roster)
end)

-- 4. rpAuto accounts for guests so a guild member displaced by a guest receives bench credit
runCheck("rpAuto_accounts_for_guests", function()
    local e = postEvent(rum, "EV-AUTOGUEST", -40, 5, "Zul'Gurub", "ZG Guest")
    signUp(mor, e.id, "Tank", "Coming")
    signUp(hol, e.id, "Healer", "Coming")
    signUp(vig, e.id, "Damage", "Coming")
    signUp(bon, e.id, "Damage", "Coming")
    loader.advance(1)
    signUp(gho, e.id, "Damage", "Coming")
    local gj = rum.ns.buildGuest("Rumor", e.id, "Outsider", "Damage", rum.G.serverNow())
    assert(rum.ns.receiveGuest(rum.db, gj, rum.ns.decode(gj), "Rumor", rum.roster, rum.G.serverNow()))
    rum.ns.panelEnv.courier.broadcast(gj)
    loader.deliver()

    local future = postEvent(rum, "EV-AUTOGUEST-F", 120, 5, "Zul'Gurub", "ZG Future")
    rum.G.rpAutoAt = nil
    rum.G.rpAuto()
    loader.deliver()

    local plan = rum.ns.raidPlan(rum.db, e.id)
    check(plan ~= nil and #plan.bench == 1, "expected rpAuto to create a plan with 1 benched member")
    check(rum.ns.benchOwed(rum.db, plan.bench[1], future.startsAt) == 2, "expected displaced member to receive 2 bench credit")
    rum.db.events[e.id].cancelled = true
    rum.db.events[future.id].cancelled = true
end)

-- 5. benchOwed and rpPlaceLine respect a post-plan sit-out offer
runCheck("bench_owed_respects_post_plan_sit_out", function()
    local e = postEvent(rum, "EV-SITOUT", 135, 5, "Blackwing Lair", "BWL Sitout")
    signUp(mor, e.id, "Tank", "Coming")
    signUp(hol, e.id, "Healer", "Coming")
    signUp(gra, e.id, "Damage", "Coming")
    signUp(bon, e.id, "Damage", "Coming")
    signUp(gho, e.id, "Damage", "Coming")
    signUp(vig, e.id, "Damage", "Coming")

    local before = rum.ns.benchOwed(rum.db, "Vigil", e.startsAt)
    rum.G.rpSizeBox(e)
    clickBoxBtn(rum, "-", "Vigil,")
    clickBoxBtn(rum, "Confirm")
    rum.G.boxHide()
    loader.deliver()

    local ve = vig.db.events[e.id]
    for _, row in ipairs(vig.G.rpEventRows(ve)) do
        for _, b in ipairs(row.buttons or {}) do
            if b[1] == "I can sit out" then b[2]() end
        end
    end
    loader.deliver()

    local futureWhen = rum.ns.shiftWhen(e.startsAt, 300)
    check(rum.ns.benchOwed(rum.db, "Vigil", futureWhen) == before, "post-plan sit-out must not add bench credit on leader")
    check(vig.ns.benchOwed(vig.db, "Vigil", futureWhen) == vig.ns.benchOwed(vig.db, "Vigil", e.startsAt), "post-plan sit-out must not add bench credit on member")
    local placeText = vig.G.rpPlaceLine(vig.ns.raidPlan(vig.db, e.id), "Vigil")
    check(placeText == "sitting out, as you offered", "expected offered wording, got " .. tostring(placeText))
    rum.db.events[e.id].cancelled = true
end)

-- 6. rpRunOver records kills against the current/matching raid event, not an earlier one at the same place
runCheck("rpRunOver_matches_current_raid_event", function()
    local e1 = postEvent(rum, "EV-RECAP-OLD", -230, 10, "Onyxia's Lair", "Ony Earlier")
    local e2 = postEvent(rum, "EV-RECAP-NEW", -20, 10, "Onyxia's Lair", "Ony Newer")

    rum.G.rpRunOver({kind = "raid", place = "Onyxia's Lair", bosses = {{name = "Onyxia"}}, with = {"Morth", "Vigil"}})
    loader.deliver()

    local n1 = rum.ns.raidNight(rum.db, e1.id)
    local n2 = rum.ns.raidNight(rum.db, e2.id)
    check(n1 == nil, "earlier raid must not receive the kill")
    check(n2 and #n2.down == 1 and n2.down[1] == "Onyxia", "newer raid must receive the kill")
    rum.db.events[e1.id].cancelled = true
    rum.db.events[e2.id].cancelled = true
end)

-- 7. Second night skips already-killed bosses and retires Night 1 when finished
runCheck("second_night_skips_killed_bosses_and_retires_night_one", function()
    local e1 = postEvent(rum, "EV-N1", -1200, 10, "Twin Spires", "Night 1")
    rum.G.rpNightPost(e1, {"Oak"}, {"Elm"}, {"Vigil", "Morth"})
    loader.deliver()

    local e2 = postEvent(rum, "EV-N2", -20, 10, "Twin Spires", "Night 2")
    rum.G.rpAgainOf = rum.ns.raidNight(rum.db, e1.id)
    rum.G.rpPosted(e2.json)
    rum.G.pvePost("udl.boss-flask", {event = e2.id, starts = e2.startsAt, org = e2.organizer, bosses = {"Oak", "Elm"}, yes = {"Oak"}, at = rum.G.serverNow()})
    loader.deliver()

    rum.ns.runStart(rum.db, rum.G.serverNow(), e2.place, "raid", {"Vigil"})
    local nextBoss = rum.G.rrNext()
    check(nextBoss == "Elm", "expected rrNext on night 2 to skip Oak and pick Elm, got " .. tostring(nextBoss))
    local stepped = rum.G.rrStep()
    check(tostring(stepped):find("Elm", 1, true) ~= nil, "expected rrStep to skip Oak, got " .. tostring(stepped))

    rum.ns.runEnd(rum.db, rum.G.serverNow() + 2)
    rum.G.rpRunOver({kind = "raid", place = e2.place, bosses = {{name = "Elm"}}, with = {"Morth", "Vigil"}})
    loader.deliver()

    local n2 = rum.ns.raidNight(rum.db, e2.id)
    check(n2 and #n2.left == 0, "expected night 2 to have 0 bosses left")
    local leftRows = {}
    rum.G.rpLeftRows(leftRows, {})
    check(#leftRows == 0, "expected Raids to finish to retire night 1 once night 2 finishes, got " .. #leftRows)
    rum.db.events[e2.id].cancelled = true
end)

-- 8. Boss plan enforces 25-boss cap cleanly on Add and discards unsent bosses on Start over / reload
runCheck("boss_plan_25_boss_cap_and_discard_on_reset", function()
    local e1 = postEvent(rum, "EV-BOSSCAP-1", 365, 10, "Frost Citadel", "FC 1")
    rum.G.rrPlanBox(e1)
    submitBoxInput(rum, "Boss", "Frosty")
    clickBoxBtn(rum, "Start over")
    local rowsAfterReset = {}
    for _, r in ipairs(rum.G.box.spec.rows()) do if r.text then rowsAfterReset[#rowsAfterReset + 1] = r.text end end
    rum.G.boxHide()
    check(table.concat(rowsAfterReset, ","):find("Frosty", 1, true) == nil, "unsent boss must be discarded on Start over")

    local e2 = postEvent(rum, "EV-BOSSCAP-2", 500, 10, "Frost Citadel", "FC 2")
    rum.G.rrPlanBox(e2)
    for i = 1, 25 do submitBoxInput(rum, "Boss", "Boss " .. i) end
    local ok26 = pcall(submitBoxInput, rum, "Boss", "Boss 26")
    check(not ok26, "adding a 26th boss must be rejected on Add")
    local ok25, msg25 = pcall(rum.G.rrPlanSend, e2)
    check(ok25, "25 bosses should send cleanly: " .. tostring(msg25))
    rum.G.boxHide()

    local reloaded = reloadClient(rum)
    loader.clients["Rumor"] = reloaded
    local e3 = postEvent(reloaded, "EV-BOSSCAP-3", 600, 10, "Frost Citadel", "FC 3")
    reloaded.G.rrPlanBox(e3)
    check(#reloaded.G.rrPlan.bosses == 25, "reloaded event should have 25 bosses, got " .. #reloaded.G.rrPlan.bosses)
    local okReload = pcall(reloaded.G.rrPlanSend, e3)
    check(okReload, "reloaded boss plan should still send cleanly")
    reloaded.G.boxHide()
    reloaded.db.events[e3.id].cancelled = true
    rum = reloaded
end)

-- 9. Missing ENCOUNTER_END clears G.rrPulling after combat idle so Last pull is not stuck blocked
runCheck("missing_encounter_end_clears_pull_flag", function()
    local e = postEvent(rum, "EV-LP", -100, 10, "Molten Core", "MC LP")
    local endWhen = rum.ns.shiftWhen(rum.G.realmNow(), 8)
    rum.G.pvePost("udl.raid-end", {event = e.id, starts = e.startsAt, org = e.organizer, ends = endWhen, at = rum.G.serverNow()})
    loader.deliver()

    rum.ns.runStart(rum.db, rum.G.serverNow(), e.place, "raid", {"Vigil"})
    rum.G.inCombat = true
    rum.G.rrPullStart("Lucifron")
    loader.advance(40)
    rum.G.inCombat = false
    rum.G.bpWatch(rum.G.serverNow())
    loader.advance(20)
    rum.G.bpWatch(rum.G.serverNow())

    check(rum.G.rrPulling == nil, "G.rrPulling should clear when bpWatch closes missed encounter")
    local lp = rum.G.lpTick(nil, e, true)
    check(lp == "last", "expected Last pull to fire after pull clears, got " .. tostring(lp))

    -- Also verify clearing when breather is off (no bpPull)
    rum.ns.setFeature(rum.db.ui, "breather", false)
    rum.ns.pvePart(rum.db, "lastsaid")[e.id] = nil
    rum.G.inCombat = true
    rum.G.rrPullStart("Magmadar")
    loader.advance(25)
    rum.G.inCombat = false
    rum.G.lpTick(nil, e, true)
    loader.advance(20)
    local lpNoBreather = rum.G.lpTick(nil, e, true)
    check(rum.G.rrPulling == nil and lpNoBreather == "last", "expected Last pull to clear stale rrPulling even without breather")
    rum.ns.setFeature(rum.db.ui, "breather", true)
    rum.ns.runEnd(rum.db, rum.G.serverNow() + 1)
    rum.db.events[e.id].cancelled = true
end)

-- 10. DKP loot reason only says "The most points" when recipient actually has the top score
runCheck("dkp_reason_only_credits_most_points_to_top_score", function()
    local e = postEvent(rum, "EV-DKPREASON", -10, 10, "Molten Core", "MC DKP")
    local ruleJson = rum.ns.toJson({schema = "udl.raid-rule", version = 1, by = "Rumor", at = rum.G.serverNow(), event = e.id, rule = "dkp", n = 1, bonus = 0, when = rum.G.realmNow(), starts = e.startsAt, title = e.title, place = e.place, org = e.organizer})
    rum.G.pvePost("udl.raid-rule", rum.ns.decode(ruleJson))
    loader.deliver()

    rum.G.rlLine(e.id, {k = "give", who = {"Vigil"}, pts = 30, why = "Bonus"})
    rum.G.rlLine(e.id, {k = "give", who = {"Morth"}, pts = 10, why = "Bonus"})
    loader.deliver()

    local keepRaid, keepNum, keepEx, keepNm = rum.env.IsInRaid, rum.env.GetNumGroupMembers, rum.env.UnitExists, rum.env.UnitName
    rum.env.IsInRaid = function() return true end
    rum.env.GetNumGroupMembers = function() return 3 end
    rum.env.UnitExists = function(u) return u == "raid1" or u == "raid2" end
    rum.env.UnitName = function(u) return u == "raid1" and "Vigil" or u == "raid2" and "Morth" or rum.name end
    rum.G.rlLeadBox(e.id)
    submitBoxInput(rum, "Item", "Obsidian Edge")
    rum.G.rl.need = {vigil = true, morth = true}
    rum.G.boxFill()
    clickBoxBtn(rum, "Give", "Morth: 10")
    rum.G.boxHide()
    loader.deliver()
    rum.env.IsInRaid, rum.env.GetNumGroupMembers, rum.env.UnitExists, rum.env.UnitName = keepRaid, keepNum, keepEx, keepNm

    local itemLine
    for _, x in ipairs(rum.ns.raidLines(rum.db)) do
        if x.l and x.l.k == "item" and x.l.item == "Obsidian Edge" then itemLine = x.l end
    end
    check(itemLine and itemLine.to == "Morth", "expected item awarded to Morth")
    check(not tostring(itemLine.why):find("The most points", 1, true), "lower DKP choice must not say The most points, got " .. tostring(itemLine.why))
    rum.db.events[e.id].cancelled = true
end)

-- 11. Stale death recap from an earlier death is ignored in bbReadDeath
runCheck("stale_death_recap_ignored", function()
    rum.ns.runStart(rum.db, rum.G.serverNow(), "The Deadmines", "party", {"Vigil"})
    local tDeath = rum.G.serverNow()
    rum.G.rrPulling = {boss = "Mr. Smite", at = tDeath - 10}
    rum.G.bbDied()
    rum.G.rrPulling = nil

    local callCount = 0
    local keepRecap = rum.env.C_DeathRecap
    rum.env.C_DeathRecap = {
        GetRecapEvents = function()
            callCount = callCount + 1
            if callCount == 1 then
                return {{timestamp = tDeath - 3600, event = "SPELL_DAMAGE", spellName = "Old Fireball", overkill = 100}}
            end
            return {{timestamp = tDeath, event = "SPELL_DAMAGE", spellName = "Smite Stomp", overkill = 200}}
        end
    }
    loader.advance(5)
    rum.G.bbReadDeath()
    loader.advance(2)
    rum.G.bbReadDeath()
    rum.env.C_DeathRecap = keepRecap

    local rec = rum.ns.pvePart(rum.db, "mydeaths")[rum.ns.bossKey("The Deadmines", "Mr. Smite")]
    check(rec and rec.causes["Old Fireball"] == nil, "stale death recap must be ignored")
    check(rec and rec.causes["Smite Stomp"] == 1, "current death recap must be recorded")
    rum.ns.runEnd(rum.db, rum.G.serverNow() + 1)
end)

-- 12. Same as before only copies the current organizer's own prior boss jobs
runCheck("same_as_before_only_copies_own_jobs", function()
    local eOther = postEvent(mor, "EV-JOBS-OTHER", 200, 10, "Naxxramas", "Morth Naxx")
    signUp(vig, eOther.id, "Damage", "Coming")
    mor.G.pvePost("udl.boss-jobs", {event = eOther.id, starts = eOther.startsAt, org = eOther.organizer, boss = "Bridge", jobs = "Vigil~Interrupt", n = 1, at = mor.G.serverNow() + 10})
    loader.deliver()

    local eMine = postEvent(rum, "EV-JOBS-MINE", 300, 10, "Ahn'Qiraj", "Rumor AQ")
    signUp(vig, eMine.id, "Damage", "Coming")
    rum.G.rrPlanBox(eMine)
    rum.G.rrJobsBox(eMine, "Bank")
    local ok, err = pcall(clickBoxBtn, rum, "Same as before")
    rum.G.boxHide()
    check(not ok and tostring(err):find("No jobs were sent before", 1, true) ~= nil, "must not copy another leader's jobs, got ok=" .. tostring(ok) .. " err=" .. tostring(err))
end)

-- 13. Boss quiz sample with feature off prints a clean plain message without internal Lua file/line
runCheck("boss_quiz_sample_off_clean_message", function()
    local c = boot("Rumor")
    local printed = {}
    local keepPrint = c.env.print
    c.env.print = function(...)
        local t = {}
        for i = 1, select("#", ...) do t[i] = tostring(select(i, ...)) end
        printed[#printed + 1] = table.concat(t, " ")
    end
    c.ns.setFeature(c.db.ui, "bossquiz", false)
    local ok = c.G.runTest("bossquiz")
    c.env.print = keepPrint
    local out = printed[#printed] or ""
    check(not ok, "disabled bossquiz sample should fail")
    check(out:find("PanelBoss.lua", 1, true) == nil and out:find(":%d+:") == nil, "must not leak internal Lua file:line, got " .. out)
end)

-- 14. Confirm caps/trims bench above 80 cleanly so it never fails with "invalid raid plan"
runCheck("confirm_trims_bench_above_80", function()
    local c = boot("Rumor")
    local now = c.G.serverNow()
    local ev = postEvent(c, "EV-BENCH81", 120, 5, "Molten Core", "Bench 81")
    c.db.signups[ev.id] = {}
    for i = 1, 86 do
        local name = string.format("Raider%02d", i)
        c.db.signups[ev.id][name:lower()] = {character = name, status = "Coming", role = "Damage", signedAt = c.ns.timestamp(now - 100)}
        c.roster[name] = {rank = "Initiate", full = name}
    end
    c.G.rpSizeBox(ev)
    local ok, msg = pcall(c.G.rpConfirm, ev)
    c.G.boxHide()
    check(ok, "Confirm with >80 bench must succeed cleanly, got " .. tostring(msg))
    local p = c.ns.raidPlan(c.db, ev.id)
    check(p and #p.bench == 80, "expected bench capped at 80")
end)

-- 15. Open wipe vote closes when the encounter is won
runCheck("wipe_vote_closes_on_win", function()
    local c = boot("Rumor")
    local now = c.G.serverNow()
    c.ns.runs(c.db).active = {place = "Deadmines", kind = "party", start = now - 600, clock = "server", bosses = {}, deaths = 0, loot = {}, with = {"Rumor", "Vigil"}}
    local keepMates = c.G.groupMates
    c.G.groupMates = function() return {"Rumor", "Vigil"} end
    c.G.bpRound("Boulder", 5)
    check(c.G.bpRoundNow() ~= nil, "wipe vote should be open before kill")
    c.G.bpPullStart("Boulder")
    loader.advance(35)
    c.ns.runBoss(c.db, "Boulder", c.G.serverNow())
    c.G.bpPullEnd(true, c.G.serverNow())
    c.G.groupMates = keepMates
    check(c.G.bpRoundNow() == nil, "wipe vote must close when encounter is won")
    check(not pcall(c.G.bpVote, 4), "voting after win must be rejected")
end)

-- 16. Long boss name (>120 chars) cannot receive duplicate points award confirmation
runCheck("long_boss_name_no_duplicate_award", function()
    local c = boot("Rumor")
    local ev = postEvent(c, "EV-LONGBOSS", -10, 40, "Molten Core", "Long Boss")
    local keepThere = c.G.rlThere
    c.G.rlThere = function() return {"Vigil"} end
    local longBoss = string.rep("Longname ", 14) .. "Dragon"
    assert(#longBoss == 132)
    local before = c.ns.dkp(c.db, "Vigil")
    local ok1 = pcall(c.G.rlBoss, ev.id, longBoss)
    local after1 = c.ns.dkp(c.db, "Vigil")
    local ok2 = pcall(c.G.rlBoss, ev.id, longBoss)
    local after2 = c.ns.dkp(c.db, "Vigil")
    c.G.rlThere = keepThere
    check(ok1 and not ok2, "second award for same long boss must be rejected")
    check(after1 > before and after2 == after1, "points must be awarded exactly once")
end)

if #failures > 0 then
    io.stderr:write("\nFailures (" .. #failures .. "):\n")
    for _, f in ipairs(failures) do io.stderr:write("  - " .. f .. "\n") end
    os.exit(1)
end
io.write(string.format("\nAll %d checks passed.\n", passed))
