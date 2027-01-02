local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: what the guild knows about a boss (0.184.0, BossBook.lua). Function definitions only. See PanelStart.lua.
-- It stands on the boss cards of Dungeons and raids, on the Current run tracker and in one small box.

function G.bbOn(key) return db ~= nil and me ~= nil and G.featureOn(key) end
function G.bbHeard() G.kyDraw() end

-- The upper half of Blackrock Spire may come under the name of the lower one: its bosses are looked up there too.
function G.bbWhere(place, name)
    place = ns.briefingDungeon(place) or place
    local boss = ns.briefingMatch(db, place, name)
    if not boss and place == "Lower Blackrock Spire" then
        boss = ns.briefingMatch(db, "Upper Blackrock Spire", name)
        if boss then place = "Upper Blackrock Spire" end
    end
    return place, boss
end

-- Which boss ----------------------------------------------------------------------------------------------------------------
-- A boss by a few letters of its name, else the open card, else the one in front of you.
function G.bbFind(text)
    local want = G.placeKey(text or "")
    if want == "" then
        local place = G.kyPlaceNow()
        local boss = place and (G.kyCard or G.kyBoss)
        assert(boss, "Open a boss card first, or name a boss")
        return place, boss
    end
    local places = {}
    for place in pairs(ns.BRIEFINGS) do places[#places+1] = place end
    table.sort(places)
    for _, place in ipairs(places) do
        for _, b in ipairs(ns.briefingBosses(db, place)) do if G.placeKey(b):find(want, 1, true) then return place, b end end
    end
    error("No boss card by that name", 0)
end
-- The boss being fought now, for a death or a wipe: from the game's own start and end, else the one seen last.
function G.bbFighting()
    if G.bbPretend then return G.bbPretend[1], G.bbPretend[2] end
    local a = db and ns.runs(db).active
    if not a then return nil end
    local name = G.rrPulling and G.rrPulling.boss ~= "Boss" and G.rrPulling.boss or nil
    -- On a wipe the game ends the fight first, and the last death and the wipe are noticed after it.
    if not name and not G.rrPulling and G.bbLost and time() - G.bbLost.at <= 60 then name = G.bbLost.boss end
    if not name and not G.can.bossEvents and G.bbNear and time() - G.bbNear.at <= 180 then name = G.bbNear.boss end
    if not name then return nil end
    local place, boss = G.bbWhere(a.place, name)
    return place, boss or name
end
function G.bbPullEnd(boss, won)
    local p = G.rrPulling
    local okWon = G.readable(won) and (won == 1 or won == true) or false
    G.bbLost = p and p.boss ~= "Boss" and not okWon and {boss = p.boss, at = time()} or nil
end
function G.bbReach(name)
    local a = db and G.readable(name) and ns.runs(db).active
    if not a then return end
    local place, boss = G.bbWhere(a.place, name)
    if not boss then return end
    local before = G.bbNear and G.bbNear.boss
    G.bbNear = {boss = boss, at = time()}
    -- A card kept under another name than the run's: told here, as Boss briefings cannot find it.
    if place ~= ns.briefingDungeon(a.place) and before ~= boss and G.featureOn("briefings") then
        for _, b in ipairs(a.bosses) do if b.name == boss then return end end
        local lines = ns.briefing(db, place, boss)
        if lines[1] then G.alert("briefing", boss .. ": " .. lines[1], {subject = place .. boss}) end
    end
end

-- A row of a box holds one line: a longer text goes on in rows of its own under it, and the buttons stay on the first.
function G.bbLong(out, row, most)
    local parts = {""}
    for word in row.text:gmatch("%S+") do
        local now = parts[#parts]
        if now ~= "" and #now + 1 + #word > most then parts[#parts+1] = word else parts[#parts] = now == "" and word or now .. " " .. word end
    end
    row.text = parts[1]
    out[#out+1] = row
    for i = 2, #parts do out[#out+1] = {text = parts[i], color = row.color, more = true} end
end

-- After a kill ----------------------------------------------------------------------------------------------------------------
function G.bbKill(name)
    local a = db and ns.runs(db).active
    if not a or G.practice then return end
    local place, boss = G.bbWhere(a.place, name)
    boss = boss or name
    G.bbNear = nil
    local first = ns.bossKills(db, place, boss) == 0
    ns.bossKillAdd(db, place, boss, time())
    if first and G.bbOn("bossnotes") then G.bbAsk = {place = place, boss = boss, at = time()} end
end
-- The first kill of a boss asks for one line, once the fight is over and no other box is open.
function G.bbAskNow()
    local x = G.bbAsk
    if not x or not G.bbOn("bossnotes") then G.bbAsk = nil return end
    if time() - x.at > 600 then G.bbAsk = nil return end
    if G.inCombat or time() - x.at < 5 or G.box and G.box:IsShown() then return end
    G.bbAsk = nil
    if G.handsOn() and ns.alertConf(db.ui, "bossnote").on then return G.handsAdd("bossnote", "A line about " .. safeText(x.boss), function() G.bbNotesBox(x.place, x.boss, true); return true end) end
    G.alert("bossnote", ("%s is down. Add one line to the notebook"):format(safeText(x.boss)), {subject = x.place .. x.boss})
    if ns.alertConf(db.ui, "bossnote").on then G.bbNotesBox(x.place, x.boss, true) end
end

-- The notebook ----------------------------------------------------------------------------------------------------------------
function G.bbSave(place, boss, text)
    assert(G.bbOn("bossnotes"), G.pveOffLine("bossnotes"))
    assert(ns.bossKills(db, place, boss) > 0, "Kill " .. boss .. " first, then add your line")
    text = tostring(text or ""):gsub("[%c|]", " "):gsub("^%s+", ""):gsub("%s+$", "")
    assert(#text <= ns.NOTE_CHARS, ("Keep it to %d letters"):format(ns.NOTE_CHARS))
    G.pvePost("udl.boss-note", {dungeon = place, boss = boss, text = text})
    return text == "" and "Your line is taken out" or "Your line stands in the notebook of " .. boss
end
function G.bbAgree(place, boss, note)
    assert(G.bbOn("bossnotes"), G.pveOffLine("bossnotes"))
    G.pvePost("udl.boss-agree", {dungeon = place, boss = boss, who = note.by, of = note.at, on = not note.agreed})
    return (note.agreed and "No longer agreed with " or "Agreed with ") .. note.by
end
function G.bbRemove(place, boss, note)
    assert(G.pveIC(), "Only Inner Council removes a line")
    G.pvePost("udl.boss-noteoff", {dungeon = place, boss = boss, who = note.by, of = note.at})
    return "The line of " .. note.by .. " is removed"
end
function G.bbNotesBox(place, boss, fresh)
    assert(G.bbOn("bossnotes"), G.pveOffLine("bossnotes"))
    return G.pveBox({key = "bossnotes", title = "Notebook: " .. safeText(boss),
        line = fresh and "Your first kill. What should the next group know?" or "The three most agreed lines stand on the card",
        rows = function()
            local out, list, mine = {}, ns.bossNotes(db, place, boss, me), nil
            for _, x in ipairs(list) do if x.mine then mine = x end end
            if ns.bossKills(db, place, boss) > 0 then
                out[1] = {input = "BossNote", hint = "Your line", value = mine and mine.text or "", ok = "Save", closes = fresh, stay = true,
                    tip = "One line. The guild sees it on the boss card.", fn = function() return G.bbSave(place, boss, G.boxText("BossNote")) end}
            else out[1] = {text = "Kill this boss once to add a line of your own", stay = true} end
            local council = G.pveIC()
            for _, x in ipairs(list) do
                local btns = {}
                if x.mine then btns[1] = {"Clear", function() return G.bbSave(place, boss, "") end, nil, nil, "Takes your own line out."}
                else btns[1] = {"Agree", function() return G.bbAgree(place, boss, x) end, nil, x.agreed, "You found the same. The most agreed lines stand on the card."} end
                if council and not x.mine then btns[2] = {"Remove", function() return G.bbRemove(place, boss, x) end, nil, nil, "Takes this line out for the whole guild."} end
                G.bbLong(out, {text = safeText(x.text) .. (x.n > 0 and (", %d agree"):format(x.n) or "") .. (x.mine and ", yours" or ", " .. safeText(x.by)), color = x.mine and {1, .84, .45} or nil, buttons = btns}, council and not x.mine and 56 or 66)
            end
            if #list == 0 then out[#out+1] = {text = "No lines yet", color = {.77, .70, .60}} end
            return out
        end})
end

-- What kills us -----------------------------------------------------------------------------------------------------------------
-- A death at a boss is read from the game's own recap once the fight is over. It is tried for two minutes from then.
function G.bbDied()
    if G.practice or not G.bbOn("whatkills") then return end
    local place, boss = G.bbFighting()
    if place then G.bbDeath = {place = place, boss = boss, at = time(), serverAt = G.serverNow()} end
end
function G.bbReadDeath()
    local d = G.bbDeath
    if not d then return end
    if not G.bbOn("whatkills") then G.bbDeath = nil return end
    if G.rrPulling or G.inCombat then d.over = time() return end
    if time() - (d.over or d.at) > 120 then G.bbDeath = nil return end
    if time() - d.at < 3 or time() == d.tried then return end
    d.tried = time()
    if not (C_DeathRecap and C_DeathRecap.GetRecapEvents) then G.bbDeath = nil return end
    local ok, list = pcall(C_DeathRecap.GetRecapEvents)
    local fine, cause, stamp = pcall(ns.recapCause, ok and list, G.readable, d.serverAt)
    if not (fine and cause) or stamp ~= 0 and (stamp == G.bbStamp or d.serverAt and stamp > 1e9 and stamp < d.serverAt - (ns.RECAP_FRESH or 30)) then return end
    G.bbDeath, G.bbStamp, G.can.recapCause = nil, stamp, cause
    ns.deathAdd(db, d.place, d.boss, cause)
end
-- Told to the guild once outside, one record for each boss, with the counts alone.
function G.bbTellDeaths(now)
    if not G.bbOn("whatkills") or not now and (G.inCombat or G.instanceKind()) then return end
    for _, x in pairs(ns.pvePart(db, "mydeaths")) do
        if x.dirty and pcall(G.pvePost, "udl.boss-deaths", {dungeon = x.dungeon, boss = x.boss, causes = x.causes}) then x.dirty = nil end
    end
end
function G.bbWipe()
    local b = G.gp
    local w = b and b.wipes[#b.wipes]
    if w then local place, boss = G.bbFighting(); w.boss = place and {place, boss} or nil end
end
-- The answers of a run, counted for their boss once.
function G.bbWrong(b)
    for _, w in ipairs(b and b.wipes or {}) do
        local top = w.boss and not w.counted and ns.wipeTop(w.votes)
        if top then w.counted = true; ns.wrongAdd(db, w.boss[1], w.boss[2], top) end
    end
end

-- The quiz -------------------------------------------------------------------------------------------------------------------------
function G.bbQuizBox(place, boss)
    if not G.bbOn("bossquiz") then error(G.pveOffLine("bossquiz"), 0) end
    local list = ns.bossQuiz(db, place, boss)
    if not list then error("No quiz for " .. boss .. ". Its card is empty or not confirmed yet", 0) end
    local q = {list = list, at = 1, right = 0}
    G.bbQuiz = q
    return G.pveBox({key = "bossquiz", title = "Boss quiz: " .. safeText(boss),
        line = function()
            local x = q.list[q.at]
            return x and ("%d of %d. %s"):format(q.at, #q.list, safeText(x.text)) or ("%d of %d right"):format(q.right, #q.list)
        end,
        rows = function()
            local out, x = {}, q.list[q.at]
            if not x then
                out[1] = {text = q.said}
                out[2] = {buttons = {{"Again", function() G.bbQuizBox(place, boss) end}, {"Close", function() end, true}}}
                return out
            end
            for i, o in ipairs(x.options) do
                local color
                if q.picked and i == x.right then color = {ns.hue("good", .45, .85, .45)} elseif q.picked == i then color = {ns.hue("bad", .95, .45, .40)} end
                local said = q.picked and (i == x.right and "Right: " or q.picked == i and "Yours: ") or ""
                G.bbLong(out, {text = said .. safeText(o), color = color, buttons = {{"Pick", function() return G.bbPick(q, i) end}}}, 56)
            end
            if q.picked then
                out[#out+1] = {text = q.picked == x.right and "That is right" or "Not this one", buttons = {{"Next", function() G.bbNext(q, place, boss) end}}}
            end
            return out
        end})
end
function G.bbPick(q, i)
    if q.picked or not q.list[q.at] then return end
    q.picked = i
    if i == q.list[q.at].right then q.right = q.right + 1 end
end
function G.bbNext(q, place, boss)
    if not q.picked then return end
    q.picked, q.at = nil, q.at + 1
    if q.at > #q.list then q.said = G.bbQuizPay(place, boss, q.right, #q.list) end
end
function G.bbQuizPay(place, boss, right, of)
    if right < of then return (G.soulsOn() and "All three right pays Souls. " or "") .. "Try again any time" end
    if ns.quizDone(db, place, boss) then return "You were already paid for this boss" end
    if not G.soulsOn() then return "All three right" end
    if ns.pvePaid(db, ns.QUIZ_PAY, G.serverNow()) >= ns.pveNum(db, "quizday") then return "Today's quizzes are paid. " .. ns.backAt(G.serverNow()) end   -- 0.268.0 (Decide 275)
    local want = ns.pvePay(db, ns.QUIZ_PAY, G.serverNow(), ns.bossKey(place, boss))
    if want <= 0 then return "All three right" end
    ns.pvePart(db, "quiz")[ns.bossKey(place, boss)] = G.serverNow()
    local souls = G.addRunSouls(want)
    local waits = G.soulsWait("quiz|" .. ns.bossKey(place, boss), want, souls, "Boss quiz: " .. tostring(boss), "runs")
    return "All three right" .. (souls > 0 and ": " .. ns.plural(souls, "Soul") or "") .. waits .. ". Once for each boss"
end

-- On the boss card ---------------------------------------------------------------------------------------------------------------
function G.bbMark(rows, place)
    local d = ns.BRIEFINGS[place]
    if d and d.mark then rows[#rows+1] = "  " .. d.mark end
end
function G.bbCardRows(place, boss, go)
    local out, d = {}, ns.BRIEFINGS[place]
    local function click(text, fn) out[#out+1] = "      \226\128\162 " .. text; go[text] = function() G.pveDo(fn) end end
    if d and (d.mark or (d.unsure or {})[boss]) then out[1] = "      Not confirmed in the game yet." end
    if G.kySample then return out end
    if G.bbOn("whatkills") then
        local line = ns.deathLine(db, place, boss)
        if line then out[#out+1] = "      What kills us: " .. safeText(line) .. "." end
        local wrong, n = ns.wrongTop(db, place, boss)
        if wrong and G.featureOn("whatwrong") then out[#out+1] = ("      What went wrong: %s, %s."):format(wrong, ns.plural(n, "wipe")) end
    end
    if G.bbOn("bossnotes") then
        local list = ns.bossNotes(db, place, boss, me)
        for i, x in ipairs(list) do if i <= ns.NOTES_SHOWN then out[#out+1] = "      " .. safeText(x.text) .. (x.n > 0 and (" (%d agree)"):format(x.n) or "") end end
        click(#list == 0 and "Notebook: no lines yet" or "Notebook: " .. ns.plural(#list, "line"), function() G.bbNotesBox(place, boss) end)
    end
    if G.bbOn("bossquiz") and ns.quizReady(db, place, boss) then
        local souls = G.soulsOn() and ns.pveNum(db, "quizsouls") or 0
        click(ns.quizDone(db, place, boss) and "Quiz: paid" or souls > 0 and "Quiz: three questions, " .. ns.plural(souls, "Soul") or "Quiz: three questions", function() G.bbQuizBox(place, boss) end)
    end
    return out
end
-- Any dungeon or raid with cards, picked from one list.
function G.bbPlacesBox()
    assert(G.featureOn("briefings"), "Boss briefings are off in Settings, Feature switches")
    return G.pveBox({key = "bossplaces", title = "Boss cards", line = "Pick a raid or a dungeon", rows = function()
        local raids, dungeons, out = {}, {}, {}
        for place, d in pairs(ns.BRIEFINGS) do
            local target = d.raid and raids or dungeons
            target[#target + 1] = place
        end
        local function byName(a, b) return ns.plainName(a) < ns.plainName(b) end
        table.sort(raids, byName)
        table.sort(dungeons, byName)
        local function addSection(heading, items, closeLast)
            if #items == 0 then return end
            out[#out + 1] = {text = heading, color = ns.MODERN_COLORS and ns.MODERN_COLORS.gold}
            for i = 1, #items, 2 do
                local btns = {}
                for j = i, i + 1 do
                    local x = items[j]
                    if x then
                        btns[#btns + 1] = {x, function() G.bbShow(x) end, true, G.kyPlaceNow() == x}
                    elseif closeLast then
                        btns[#btns + 1] = {"Close", function() end, true}
                    end
                end
                out[#out + 1] = {buttons = btns, more = i == 1}
            end
        end
        addSection("Raids", raids, false)
        addSection("Dungeons", dungeons, true)
        return out
    end})
end
function G.bbShow(place, boss)
    G.kyPlace, G.kyCard, G.kyCardSet = place, boss, nil
    G.openView("runs")
    refresh()
end
function G.bbRunRows(rows, go)
    if not G.featureOn("briefings") or G.kySample then return end
    local text = G.kyPlaceNow() and "Boss cards of another place" or "Boss cards: pick a raid or a dungeon"
    rows[#rows+1] = "\226\128\162 " .. text
    go[text] = function() G.pveDo(G.bbPlacesBox) end
end
-- The Current run tracker: the most agreed lines right under the card in front of you, before who needs a summon.
function G.bbExtra(out, max)
    local a, from = db and ns.runs(db).active, #out
    G.bbOldExtra(out, max)
    local place = a and ns.briefingDungeon(a.place)
    if not (place and G.kyBoss and G.featureOn("briefings") and G.bbOn("bossnotes")) or G.kySample then return end
    local at = math.min(from + 1 + #ns.briefing(db, place, G.kyBoss), #out)
    for i, x in ipairs(ns.bossNotes(db, place, G.kyBoss, me)) do
        if i <= ns.NOTES_SHOWN and #out < max then at = at + 1; table.insert(out, math.min(at, #out + 1), {x.text, "gold"}) end
    end
end

function G.bbTick()
    if not (db and db.ui and me) then return end
    if G.bbAsk then pcall(G.bbAskNow) end
    if G.bbDeath then pcall(G.bbReadDeath) end
    if time() - (G.bbTold or 0) >= 60 then G.bbTold = time(); if not G.practice then pcall(G.bbTellDeaths) end end
end
function G.bbCheckLine()
    if not (C_DeathRecap and C_DeathRecap.GetRecapEvents) then return "  Death recap: not here. What kills us stays empty." end
    return G.can.recapCause and "  Death recap: read, last " .. G.can.recapCause .. ". What kills us works." or "  Death recap: not read at a boss yet. Die to one and check again."
end
function G.bbCmd(what, rest)
    if what == "cards" and G.placeKey(rest or "") == "" then G.bbPlacesBox() return end
    local place, boss = G.bbFind(rest)
    if what == "quiz" then G.bbQuizBox(place, boss) elseif what == "notebook" then G.bbNotesBox(place, boss) else G.bbShow(place, boss) end
end

-- Practice -----------------------------------------------------------------------------------------------------------------------
function G.practiceBossBook()
    local on = G.bbOn("bossnotes") or G.bbOn("whatkills") or G.bbOn("bossquiz")
    local P, step, n = G.practiceStep("bossbook", ns.PRACTICE_BOSSBOOK, on, "Boss notebook")
    if not P then return false, step end
    local place, boss, line = "Deadmines", "Mr. Smite", nil
    local now, a, b = G.serverNow(), ns.sameName(me, "Bonewick") and "Mournel" or "Bonewick", ns.sameName(me, "Duskhelm") and "Ashgrave" or "Duskhelm"
    local function hear(who, schema, f) f.dungeon, f.boss = place, boss; return G.practiceHear(who, schema, f) end
    if step == "kill" then
        ns.bossKillAdd(db, place, boss, now)
        if G.bbOn("bossnotes") then
            G.bbAsk = {place = place, boss = boss, at = time() - 10}
            G.boxHide()
            G.bbAskNow()
        end
        line = "you killed Mr. Smite for the first time. Write one line and Save"
    elseif step == "agree" then
        G.boxHide()
        hear(a, "udl.boss-note", {text = "A practice line: his two adds first", at = now - 60})
        hear(b, "udl.boss-note", {text = "A practice line: big heals for the hammer", at = now - 50})
        hear(b, "udl.boss-agree", {who = a, of = now - 60, on = true})
        for _, x in ipairs(ns.bossNotes(db, place, boss, me)) do if x.mine then hear(a, "udl.boss-agree", {who = me, of = x.at, on = true}); hear(b, "udl.boss-agree", {who = me, of = x.at, on = true}) end end
        G.bbShow(place, boss)
        line = "two members wrote a line too. Select Notebook on the card to agree"
    elseif step == "deaths" then
        G.boxHide()
        hear(a, "udl.boss-deaths", {causes = {["Melee hits"] = 3, Falling = 1}})
        hear(b, "udl.boss-deaths", {causes = {["Melee hits"] = 2, Fire = 2}})
        ns.wrongAdd(db, place, boss, ns.WIPE_CAUSES[1])
        G.bbShow(place, boss)
        line = "the card says what killed members here. No names stand anywhere"
    else
        G.bbShow(place, boss)
        if G.bbOn("bossquiz") then G.bbQuizBox(place, boss) end
        line = "three questions from the boss cards. All three right pays Souls, once for each boss"
    end
    if frame and frame:IsShown() then refresh() end
    return G.practiceTold("bossbook", n, #ns.PRACTICE_BOSSBOOK, line)
end
