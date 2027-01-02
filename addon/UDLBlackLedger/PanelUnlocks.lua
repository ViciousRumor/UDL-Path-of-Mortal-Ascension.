local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: Quests and unlocks (0.188.0, Unlocks.lua). Function definitions only. See PanelStart.lua.

-- Shared by all of it ---------------------------------------------------------------------------------------------------
function G.ulOn(key) return db and db.ui and me and G.featureOn(key) or false end
function G.ulOff(key) return ns.FEATURE_BY[key].head and G.pveOffLine(key) or ns.FEATURE_BY[key].name .. " is off in Settings, Feature switches" end
function G.ulGold() return {.847, .773, .655} end
function G.ulMuted() return {.66, .61, .54} end
-- "Morth, Bone and 3 more"
function G.ulNames(list, most)
    most = most or 4
    if #list <= most then return safeText(table.concat(list, ", ")) end
    return safeText(table.concat(list, ", ", 1, most)) .. (" and %d more"):format(#list - most)
end
function G.ulLevelOf(name) local m = roster and ns.rosterEntry(roster, name); return m and m.level end
function G.ulClassOf(name)
    local m = roster and ns.rosterEntry(roster, name)
    if m then return tostring(m.classFile or m.class or ""):upper() end
    local raid = IsInRaid and IsInRaid()
    for i = 1, raid and 40 or 4 do
        local u = (raid and "raid" or "party") .. i
        local n = G.readableOr(UnitName(u))
        if type(n) == "string" and ns.sameName(n, name) then return tostring(UnitClass and G.readableOr(select(2, UnitClass(u))) or ""):upper() end
    end
    return ""
end
-- An item by its name in your bags. In practice, what the practice step hands you.
function G.ulHas(name)
    if not name or name == "" then return false end
    if G.practice then return (G.practice.ulItems or {})[ns.unlockKey(name)] == true end
    local count = (C_Item and C_Item.GetItemCount) or _G.GetItemCount
    if not count then return false end
    local ok, n = pcall(count, name)
    return ok and G.readable(n) and (tonumber(n) or 0) > 0
end
function G.ulLog() return G.practice and (G.practice.ulLog or {}) or G.questLog() or {} end
-- The New event form, filled in. Nothing is posted here.
function G.ulPlan(place, title)
    local name, kind = ns.runPlace(place)
    name, kind = name or place, kind or "Other"
    local size = ns.RUN_SIZES[name] or kind == "Dungeon" and 5 or 40
    if kind == "Raid" then for _, p in ipairs(ns.EVENT_PLACES.Raid) do if p.name == name and p.size then size = p.size end end end
    G.boxHide()
    G.openView("calendar")
    G.newEvent(ns.shiftDay(G.realmNow(), 1):sub(1, 10))
    UDLBlackLedgerEventPlace:SetText(name)
    UDLBlackLedgerEventTitle:SetText(title:sub(1, 100))
    for i, k in ipairs(ns.EVENT_KINDS) do if k == kind then G.kind = i end end
    for i, n in ipairs(ns.EVENT_SIZES) do if n == size then G.size = i end end
    refresh()
    return "Pick the day and time, then select Post event"
end
function G.ulHeard() end
-- Someone who left the guild no longer counts. In practice the names are made up, so everyone does.
function G.ulGone(name) return not G.practice and G.kyGone(name) end
-- What only this character knows goes to the guild when it changes, and once a week. Held inside instances.
function G.ulSend(schema, fields)
    local sent = ns.pvePart(db, "ulsent")
    local sigFields = {}
    for k, v in pairs(fields) do
        if k ~= "at" then sigFields[k] = v end
    end
    local sig, now = ns.toJson(sigFields), G.serverNow()
    local old = sent[schema]
    if old and old.sig == sig and now - old.at < 7 * 86400 then return false end
    if not old and fields.quiet then return false end
    fields.quiet = nil
    G.pvePost(schema, fields)
    sent[schema] = {sig = sig, at = now}
    return true
end
function G.ulTell()
    if not (db and me and courier and roster[me]) or G.practice or not G.guildOK() or G.holdGuild() then return end
    if G.ulOn("tiercrew") then
        local s = ns.tierState(db, G.ulLog())
        G.ulSend("udl.tier-step", {quest = s.on and s.step and s.step.name or "", have = s.have, of = s.total, quiet = not s.on or nil})
    end
    if G.ulOn("spelunker") then
        local s = G.ulSpelunk()
        G.ulSend("udl.spelunk", {left = ns.spelunkBits(s.left)})
    end
    if G.ulOn("briefings") then
        local w = ns.doorWays(db, G.ulSkills(), G.ulHas)
        G.ulSend("udl.door-ways", {skills = w.skills, items = w.items, quiet = not next(w.skills) and #w.items == 0 or nil})
    end
    if G.ulOn("repdrive") then G.ulShareSend()
    elseif ns.pvePart(db, "repshare").on or ns.pvePart(db, "ulsent")["udl.rep-share"] then
        local d = ns.repDrive(db)
        ns.pvePart(db, "repshare").on = nil
        ns.pvePart(db, "ulsent")["udl.rep-share"] = nil
        if d and d.name then
            G.pvePost("udl.rep-share", {name = d.name, standing = 0, have = 0, max = 0, at = G.ulLater("reps", ns.lowName(me))})
        end
    end
end
function G.ulTick()
    if not (db and db.ui and me) or G.inCombat or time() - (G.ulAt or 0) < 30 then return end
    G.ulAt = time()
    pcall(G.ulTell)
    pcall(G.ulHeadTick)
    pcall(G.ulDayTick)
end
-- Inner Council adds what the list does not hold: one box for all five kinds.
function G.ulAddBox(kind, place)
    assert(G.pveIC(), "Only Inner Council adds to this list")
    local s = {kind = kind or "quest"}
    return G.pveBox({key = "uladd", title = "Quests, doors, heads and reputations", line = "Add only what you saw in the game. Everyone reads it", rows = function()
        local k, pick, out = ns.UNLOCK_KIND_BY[s.kind], {}, {}
        for i, x in ipairs(ns.UNLOCK_KINDS) do pick[i] = {x.name, function() s.kind = x.key end, nil, x.key == s.kind} end
        out[1] = {stay = true, buttons = {pick[1], pick[2], pick[3]}}
        out[2] = {stay = true, buttons = {pick[4], pick[5]}}
        out[3] = {stay = true, input = "UlName", hint = k.title}
        out[4] = {stay = true, input = "UlPlace", hint = k.place, value = place}
        if k.who then out[#out+1] = {stay = true, input = "UlWho", hint = k.who} end
        if k.num then out[#out+1] = {stay = true, input = "UlNum", hint = k.num} end
        if s.kind == "door" then out[#out+1] = {stay = true, text = "Opened by: a key, a class or a profession. Split several with a comma", color = G.ulMuted()} end
        out[#out+1] = {stay = true, buttons = {{"Add it", function()
            local name, where = G.boxText("UlName"), G.boxText("UlPlace")
            assert(ns.unlockKey(name) ~= "", "Type a name first")
            assert(s.kind == "rep" or ns.unlockKey(where) ~= "", "Type the place too")
            G.pvePost("udl.unlock", {kind = s.kind, name = name:sub(1, 60), place = where:sub(1, 120), who = k.who and G.boxText("UlWho"):sub(1, 60) or "", n = k.num and tonumber(G.boxText("UlNum")) or 0, at = G.ulLater("unlocks", s.kind .. "|" .. ns.unlockKey(name) .. "|" .. ns.unlockKey(where))})
            for _, x in ipairs({"UlName", "UlWho", "UlNum"}) do if G.box.inputs[x] then G.box.inputs[x]:SetText("") end end
            return "Added for the guild: " .. name
        end}}}
        for _, x in ipairs(ns.unlocks(db, s.kind)) do
            out[#out+1] = {text = safeText(x.name .. (x.place and x.place ~= "" and ", " .. x.place or "")), color = not x.added and G.ulMuted() or nil, buttons = x.added and {{"Remove", function()
                G.pvePost("udl.unlock", {kind = s.kind, name = x.name, place = x.place, who = x.who, n = x.n, off = true, at = G.ulLater("unlocks", s.kind .. "|" .. ns.unlockKey(x.name) .. "|" .. ns.unlockKey(x.place))})
                return "Removed: " .. x.name
            end}} or nil}
        end
        return out
    end})
end
-- A second record in the same second still counts as the later one.
function G.ulLater(part, id)
    local old = ns.pvePart(db, part)[id]
    return math.max(G.serverNow(), old and old.at and old.at + 1 or 0)
end

-- Attunement night (Keys and attunements, Calendar) ----------------------------------------------------------------------------
function G.ulNights() return ns.attuneNights(G.kyDb(), me, G.kyStates(), G.ulGone) end
function G.ulNightLines(rows, go)
    if not G.ulOn("attunements") then return end
    local list = G.ulNights()
    if #list == 0 then return end
    rows[#rows+1] = "Attunement night (select a run to see its steps):"
    for i, x in ipairs(list) do
        if i > 4 then break end
        local line = ("%s moves %d: %s"):format(safeText(x.place), x.n, G.ulNames(x.names))
        rows[#rows+1] = "\226\128\162 " .. line
        go[line] = function() G.pveDo(G.ulNightBox, x.place) end
    end
    rows[#rows+1] = ""
end
function G.ulNightBox(place)
    assert(G.ulOn("attunements"), G.ulOff("attunements"))
    return G.pveBox({key = "ulnight", title = "Attunement night: " .. place, line = function()
        local x = ns.attuneNightAt(G.kyDb(), me, G.kyStates(), place, G.ulGone)
        return x and "One run moves " .. ns.plural(x.n, "member") or "Nobody needs this run now"
    end, rows = function()
        local x, out = ns.attuneNightAt(G.kyDb(), me, G.kyStates(), place, G.ulGone), {}
        out[1] = {stay = true, buttons = {{"Plan it", function() return G.ulPlan(place, "Attunement night: " .. place) end, nil, nil, "Fills in a new event. You post it"}, {"Other runs", function() return G.ulNightList() end}}}
        for _, o in ipairs(x and x.on or {}) do
            local what = o.w.kind == "Attunement" and o.w.name or o.w.item or o.w.name
            out[#out+1] = {text = safeText(("%s: %s, step %d of %d%s"):format(o.name, what, o.step, #o.w.steps, o.stop and ". On the way: " .. o.stop or ""))}
        end
        return out
    end})
end
function G.ulNightList()
    assert(G.ulOn("attunements"), G.ulOff("attunements"))
    return G.pveBox({key = "ulnights", title = "Attunement night", line = "The run that moves the most members stands first", rows = function()
        local out = {}
        for _, x in ipairs(G.ulNights()) do out[#out+1] = {text = ("%s: %s"):format(safeText(x.place), G.ulNames(x.names, 6)), buttons = {{"See", function() return G.ulNightBox(x.place) end}}} end
        if #out == 0 then out[1] = {text = "Nobody is on a step that needs a run"} end
        return out
    end})
end
-- An open dungeon or raid on the Calendar says whose step it moves.
function G.ulNightRows(e)
    if e.cancelled or not G.ulOn("attunements") or e.kind ~= "Dungeon" and e.kind ~= "Raid" or G.realmNow() >= e.startsAt then return {} end
    local x = ns.attuneNightAt(G.kyDb(), me, G.kyStates(), e.place, G.ulGone)
    if not x then return {} end
    return {{text = ("This run moves the keys and attunements of %d: %s"):format(x.n, G.ulNames(x.names, 6)), color = G.ulGold(), buttons = {{"See steps", function() G.ulNightBox(x.place) end, "Who is on which step"}}}}
end

-- Who can open it (Boss briefings) -----------------------------------------------------------------------------------------------
-- Your professions and Lockpicking with their skill, as the game's own Skills window reads them.
function G.ulSkills()
    if G.practice then return G.practice.ulSkills or {} end
    local out = {}
    pcall(function()
        local api = C_SkillInfo
        if api and api.GetNumSkillLines and api.GetSkillLineInfo then
            for i = 1, tonumber(G.readableOr(api.GetNumSkillLines())) or 0 do
                local info = api.GetSkillLineInfo(i)
                if type(info) == "table" and G.readable(info.name) and G.readable(info.rank) and not info.isHeader and ns.DOOR_SKILLS[info.name] then out[info.name] = tonumber(info.rank) end
            end
        elseif _G.GetNumSkillLines and _G.GetSkillLineInfo then
            for i = 1, tonumber(G.readableOr(_G.GetNumSkillLines())) or 0 do
                local name, isHeader, _, rank = _G.GetSkillLineInfo(i)
                if G.readable(name) and G.readable(rank) and not G.readableOr(isHeader) and ns.DOOR_SKILLS[name] then out[name] = tonumber(rank) end
            end
        end
    end)
    G.can.ulSkills = next(out) ~= nil or G.can.ulSkills
    return out
end
-- The group as the doors see it: class, professions and keys. A key is known from your bags, or from what a member's addon told.
function G.ulPeople()
    local out, book, told = {}, ns.keyBook(db).members, ns.pvePart(db, "doorways")
    for _, name in ipairs(G.rlThere()) do
        local p = {name = name, class = G.ulClassOf(name), skills = {}, items = {}}
        if ns.sameName(name, me) then
            p.name, p.skills = ns.shortName(me), G.ulSkills()
            for _, x in ipairs(ns.unlocks(db, "door")) do for _, way in ipairs(ns.openWays(x.who, x.n)) do if way.item and G.ulHas(way.item) then p.items[ns.unlockKey(way.item)] = true end end end
        else
            local d = told[ns.lowName(name)]
            if d then for k, v in pairs(d.skills) do p.skills[k] = v end for k in pairs(d.items) do p.items[k] = true end end
            local m = book[ns.shortName(name)]
            for _, w in ipairs(ns.ATTUNEMENTS or {}) do if m and w.item and m.done[w.key] then p.items[ns.unlockKey(w.item)] = true end end
        end
        out[#out+1] = p
    end
    return out
end
function G.ulDoorRows(rows, go, place)
    if not G.ulOn("briefings") then return end
    local list = ns.doorsOf(db, place)
    if #list == 0 and not G.pveIC() then return end
    if #list > 0 then
        rows[#rows+1] = "Who can open it, in this group:"
        local people = G.ulPeople()
        for _, x in ipairs(list) do
            local line, can = ns.doorLine(x, people)
            rows[#rows+1] = "  " .. (can and ns.hueText("good", "8fe09a") .. safeText(line) .. "|r" or safeText(line))
        end
    end
    if G.pveIC() then
        rows[#rows+1] = "\226\128\162 Add a door or shortcut (Inner Council)"
        go["Add a door or shortcut (Inner Council)"] = function() G.pveDo(G.ulAddBox, "door", place) end
    end
end

-- Class quest help and the Tier 0.5 crew (Group quests) ------------------------------------------------------------------------------
function G.ulOnline(name) local m = roster and ns.rosterEntry(roster, name); return m ~= nil and m.online == true end
function G.ulQuests() return ns.classQuestsOf(db, me, G.ulLog(), G.serverNow(), G.ulOnline) end
function G.ulQuestRows(rows, go)
    if not G.ulOn("tiercrew") then return end
    local list = G.ulQuests()
    if #list > 0 then
        rows[#rows+1] = "Class quests that need a group (select one for who can help):"
        for i, x in ipairs(list) do
            if i > 5 then rows[#rows+1] = ("  and %d more"):format(#list - 5) break end
            local n = #ns.questHelpers(db, roster, x.mine and me or x.name, x.quest, G.serverNow())
            local line = safeText(("%s: %s, %s"):format(x.mine and "You" or x.name, x.quest.name, x.quest.place)) .. (x.mine and ". Can help: " .. n .. " online" or "")
            rows[#rows+1] = "\226\128\162 " .. line
            go[line] = function() G.pveDo(G.ulQuestBox, x) end
        end
        rows[#rows+1] = ""
    end
    local s = ns.tierState(db, G.ulLog())
    local _, groups = ns.tierCrew(db, me, s, G.ulGone, G.ulClassOf)
    rows[#rows+1] = "Tier 0.5 crew:"
    local line = s.done and "You: every step is done" or s.on and safeText(("You: step %d of %d, %s"):format(s.have + 1, s.total, s.step.name)) or "You have not begun. Select to set your step"
    rows[#rows+1] = "\226\128\162 " .. line
    go[line] = function() G.pveDo(G.ulTierBox) end
    for i, g in ipairs(groups) do
        if i > 4 then break end
        local l = ("%s: %s"):format(safeText((g.boss and g.boss .. ", " or "") .. g.place), G.ulNames(g.names))
        rows[#rows+1] = "\226\128\162 " .. l
        go[l] = function() G.pveDo(G.ulTierGroup, g) end
    end
    rows[#rows+1] = ""
end
function G.ulQuestBox(x)
    assert(G.ulOn("tiercrew"), G.ulOff("tiercrew"))
    local q = x.quest
    local line = ("%s%s. %s"):format(q.who ~= "" and q.who .. ", " or "", (q.n or 0) > 0 and "level " .. q.n or "any level", q.place)
    if not x.mine then
        return G.pveBox({key = "ulquest", title = x.name .. ": " .. q.name, line = line, rows = function()
            return {{text = "They need a group for it"}, {buttons = {{"Invite", function() return G.questInvite(x.name) end, true, nil, "Into your group"}, {"Plan it", function() return G.ulPlan(q.place, q.name .. ", with " .. x.name) end, nil, nil, "Fills in a new event. You post it"}}}}
        end})
    end
    return G.pveBox({key = "ulquest", title = q.name, line = line, rows = function()
        local out = {{stay = true, buttons = {{"Plan it", function() return G.ulPlan(q.place, q.name) end, nil, nil, "Fills in a new event. You post it"}}}}
        local who = ns.questHelpers(db, roster, me, q, G.serverNow())
        for _, h in ipairs(who) do
            local state = ns.helpState(db, h.name, q.name, G.serverNow())
            out[#out+1] = {text = safeText(("%s, level %d%s"):format(h.name, h.level, h.same and ", has it too" or h.class and h.class ~= "" and ", " .. h.class or "")), color = state == "yes" and {.56, .88, .60} or nil,
                buttons = {state == "yes" and {"Invite", function() return G.questInvite(h.name) end} or state and {state == "no" and "Said no" or "Asked", function() return "They were asked already" end}
                    or {"Ask", function() return G.ulAsk(h.name, q) end, nil, nil, "Only they read it"}}}
        end
        if #who == 0 then out[#out+1] = {text = "Nobody online has the level. Plan it for another time"} end
        return out
    end})
end
function G.ulAsk(name, q)
    assert(G.ulOn("tiercrew"), G.ulOff("tiercrew"))
    assert(ns.helpAsk(db, name, q.name, G.serverNow()), "You asked them already")
    if not G.practice then G.pvePost("udl.quest-help", {title = q.name:sub(1, 60), place = (q.place or ""):sub(1, 60)}, {[name] = true}) end
    return "You asked " .. safeText(name)
end
function G.ulAskHeard(info)
    local x = ns.pvePart(db, "helpasks")[info.key]
    if not (x and G.ulOn("tiercrew")) then return end
    G.alert("questhelp", ("%s asks for help with %s"):format(safeText(x.who), safeText(x.title)), {subject = info.key .. x.at})
    if not ns.alertConf(db.ui, "questhelp").on then return end
    local function show() return G.pveBox({key = "ulhelp", title = x.who .. " asks for help", line = x.title .. (x.place ~= "" and ", " .. x.place or ""), rows = function()
        return {{text = "A class quest that needs a group"}, {buttons = {{"I can help", function() return G.ulAnswer(x, true) end, true}, {"Not now", function() return G.ulAnswer(x, false) end, true}}}}
    end}) or true end
    if G.inCombat or (InCombatLockdown and InCombatLockdown()) or G.handsOn() then return G.handsAdd("ulhelp", safeText(x.who) .. " asks for help", show) end
    show()
end
function G.ulAnswer(x, yes)
    ns.pvePart(db, "helpasks")[ns.lowName(x.who) .. "|" .. ns.unlockKey(x.title)] = nil
    if not G.practice then G.pvePost("udl.quest-help-answer", {title = x.title, place = x.place, yes = yes}, {[x.who] = true}) end
    return yes and safeText(x.who) .. " can invite you now" or "They are told"
end
function G.ulAnswerHeard(info)
    local x = ns.pvePart(db, "helpasked")[info.key]
    if not (x and G.ulOn("tiercrew")) then return end
    G.alert("questhelp", x.answer == "yes" and ("%s helps with %s"):format(safeText(x.who), safeText(x.title)) or safeText(x.who) .. " cannot help now", {subject = info.key .. x.answer})
    if x.answer == "yes" and ns.alertConf(db.ui, "questhelp").on then
        local function show() return G.pveBox({key = "ulhelped", title = x.who .. " can help", line = x.title, rows = function()
            return {{buttons = {{"Invite", function() return G.questInvite(x.who) end, true}, {"Later", function() end, true}}}}
        end}) or true end
        if G.inCombat or (InCombatLockdown and InCombatLockdown()) or G.handsOn() then return G.handsAdd("ulhelped", safeText(x.who) .. " can help", show) end
        show()
    end
end
-- Your own step: read from your quest log, or set by hand. The game's own fees are shown as they are.
function G.ulTierBox()
    assert(G.ulOn("tiercrew"), G.ulOff("tiercrew"))
    local fees = 0
    for _, x in ipairs(ns.unlocks(db, "step")) do fees = fees + (x.gold or 0) end
    local f = G.pveBox({key = "ultier", title = "Tier 0.5: your step", line = ("Your quest log sets it. The game itself asks %d gold over the whole chain"):format(fees), rows = function()
        local s, steps = ns.tierState(db, G.ulLog())
        local out = {{stay = true, buttons = {{"The crew", function() return G.ulCrewBox() end}, {"Use my log", function()
            ns.pvePart(db, "tierown").at = nil
            G.ulAt = nil
            return "Your step follows your quest log again"
        end, nil, nil, "Takes back the step you set by hand"}}}}
        for i, x in ipairs(steps) do
            local now = s.on and i == s.have + 1
            out[#out+1] = {text = safeText(("%d. %s"):format(i, x.name)), color = i <= s.have and G.ulMuted() or now and G.ulGold() or nil,
                buttons = {{now and "Now" or i <= s.have and "Done" or "Set", function()
                    ns.pvePart(db, "tierown").at = i
                    G.ulAt = nil
                    local after = ns.tierState(db, G.ulLog())
                    if after.have > i - 1 then return "Your quest log is already ahead of " .. x.name end
                    return "Your step: " .. x.name
                end}}}
            if now then
                for _, r in ipairs(ns.stepRuns(x, G.ulClassOf(me))) do out[#out+1] = {more = true, text = "      " .. safeText((r.boss and r.boss .. ", " or "") .. r.place)} end
                if x.note then out[#out+1] = {more = true, text = "      " .. safeText(x.note)} end
                if x.gold then out[#out+1] = {more = true, text = ("      The game asks %d gold for it"):format(x.gold)} end
            end
        end
        if #steps > 0 then
            out[#out+1] = {text = "All steps finished", color = s.done and G.ulGold() or G.ulMuted(),
                buttons = {{s.done and "Done" or "Finish", function() ns.pvePart(db, "tierown").at = #steps + 1; G.ulAt = nil; return "Tier 0.5 chain marked finished" end}}}
        end
        return out
    end})
    f.page = math.floor(ns.tierState(db, G.ulLog()).have / 11) + 1
    G.boxFill()
    return ""
end
function G.ulCrewBox()
    assert(G.ulOn("tiercrew"), G.ulOff("tiercrew"))
    return G.pveBox({key = "ulcrew", title = "Tier 0.5 crew", line = "Who is on which step", rows = function()
        local out = {{stay = true, buttons = {{"My step", function() return G.ulTierBox() end}}}}
        local crew = ns.tierCrew(db, me, ns.tierState(db, G.ulLog()), G.ulGone, G.ulClassOf)
        for _, x in ipairs(crew) do out[#out+1] = {text = safeText(("%s: step %d of %d, %s"):format(x.name, x.have + 1, x.of, x.quest))} end
        if #crew == 0 then out[#out+1] = {text = "Nobody is on the chain yet"} end
        return out
    end})
end
function G.ulTierGroup(g)
    return G.pveBox({key = "ulgroup", title = (g.boss and g.boss .. ", " or "") .. g.place, line = #g.names == 1 and "1 member needs it for Tier 0.5" or #g.names .. " members need it for Tier 0.5", rows = function()
        local out = {{stay = true, buttons = {{"Plan it", function() return G.ulPlan(g.place, "Tier 0.5: " .. (g.boss or g.place)) end, nil, nil, "Fills in a new event. You post it"}, {"The crew", function() return G.ulCrewBox() end}}}}
        for _, n in ipairs(g.names) do
            local on = G.ulOnline(n) and not ns.sameName(n, me)
            out[#out+1] = {text = safeText(n) .. (ns.sameName(n, me) and ", you" or on and ", online" or ", offline"), buttons = on and {{"Invite", function() return G.questInvite(n) end}} or nil}
        end
        return out
    end})
end

-- Spelunker run (Dungeons and raids) ----------------------------------------------------------------------------------------------------
function G.ulSpelunk() return ns.spelunkMine(db) end
function G.ulSpelunkRows(rows, go)
    if not G.ulOn("spelunker") then return end
    local mine = G.ulSpelunk()
    local per, runs = {}, ns.spelunkRuns(db, me, mine, G.ulGone, G.ulLevelOf)
    for i, p in ipairs(mine.per) do per[i] = ("%s %d of %d"):format(p.name:match("^%S+"), p.done, p.total) end
    rows[#rows+1] = "Spelunker run for the Legacy Challenges, apart from the Path:"
    local line = "You: " .. table.concat(per, ", ") .. ". Select to see or mark them"
    rows[#rows+1] = "\226\128\162 " .. line
    go[line] = function() G.pveDo(G.ulSpelunkBox) end
    local shown = 0
    for _, r in ipairs(runs) do
        if shown < 3 and (#r.names > 1 or not r.mine) then
            shown = shown + 1
            local l = ("%s helps %d: %s"):format(safeText(r.label), #r.names, G.ulNames(r.names))
            rows[#rows+1] = "\226\128\162 " .. l
            go[l] = function() G.pveDo(G.ulRunBox, r) end
        end
    end
    rows[#rows+1] = ""
end
function G.ulRunBox(r)
    assert(G.ulOn("spelunker"), G.ulOff("spelunker"))
    return G.pveBox({key = "ulrun", title = "Spelunker run: " .. r.label, line = #r.names == 1 and "1 member still needs it" or #r.names .. " members still need it", rows = function()
        local out = {{stay = true, buttons = {{"Plan it", function() return G.ulPlan(r.place, "Spelunker run: " .. r.place) end, nil, nil, "Fills in a new event. You post it"}, {"My dungeons", function() return G.ulSpelunkBox() end}}}}
        for _, n in ipairs(r.names) do
            local on = G.ulOnline(n) and not ns.sameName(n, me)
            out[#out+1] = {text = safeText(n) .. (ns.sameName(n, me) and ", you" or on and ", online" or ", offline"), buttons = on and {{"Invite", function() return G.questInvite(n) end}} or nil}
        end
        return out
    end})
end
function G.ulSpelunkBox()
    assert(G.ulOn("spelunker"), G.ulOff("spelunker"))
    local s = {at = 1}
    return G.pveBox({key = "ulspelunk", title = "Dungeons for the Legacy Challenges", line = "Your own runs count. Mark the ones you did before", rows = function()
        local pick, out, mine = {}, {}, G.ulSpelunk()
        for i, p in ipairs(mine.per) do pick[i] = {("%s %d/%d"):format(p.name:match("^%S+"), p.done, p.total), function() s.at = i; G.box.page = 1 end, nil, i == s.at} end
        out[1] = {stay = true, buttons = pick}
        for _, p in ipairs(ns.LEGACY_DUNGEONS[s.at].places) do
            local k = ns.unlockKey(p.place)
            local done = mine.done[k] == true
            out[#out+1] = {text = safeText(ns.spelunkName(p) .. ": " .. p.boss), color = done and G.ulMuted() or nil, buttons = {{done and "Done" or "Not yet", function()
                ns.pvePart(db, "spelunkticks")[k] = not done
                G.ulAt = nil
            end}}}
        end
        return out
    end})
end

-- Head turn-in (Calendar) ------------------------------------------------------------------------------------------------------------------
function G.ulHeads()
    local out = {}
    for _, x in ipairs(ns.unlocks(db, "head")) do if G.ulHas(x.name) then out[#out+1] = x end end
    return out
end
-- The turn-in you set for this head, still to come.
function G.ulHeadSet(x)
    local now = G.realmNow()
    for _, e in pairs(db.events or {}) do
        if not e.cancelled and e.startsAt >= now and ns.sameName(e.organizer, me) and ns.unlockKey(e.title) == ns.unlockKey(ns.HEAD_TITLE .. x.name) then return e end
    end
end
function G.ulHeadBox(x)
    assert(G.ulOn("headturn"), G.ulOff("headturn"))
    return G.pveBox({key = "ulhead", title = "Turn in: " .. x.name, line = ns.headLine(x), rows = function()
        local soon = {}
        for i, m in ipairs({{15, "15 min"}, {30, "30 min"}, {60, "1 hour"}, {120, "2 hours"}}) do soon[i] = {m[2], function() return G.ulHeadPost(x, ns.shiftWhen(G.realmNow(), m[1])) end, true} end
        return {{text = "In " .. (x.place or "the city") .. (x.note and x.note ~= "" and ". " .. x.note or "")}, {text = "Members read the time on the Calendar and gather for the buff. How soon?"}, {buttons = soon},
            {input = "UlWhen", hint = "Day and time", value = G.realmNow():sub(1, 11) .. "20:00", ok = "Set it", closes = true, fn = function() return G.ulHeadPost(x, (G.boxText("UlWhen"):gsub("^%s+", ""):gsub("%s+$", ""))) end}}
    end})
end
function G.ulHeadPost(x, when)
    assert(G.ulOn("headturn"), G.ulOff("headturn"))
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(not G.ulHeadSet(x), "You set a time for this head already. Cancel that event first")
    local json = ns.buildEvent({organizer = me, kind = "Other", place = x.place ~= "" and x.place or "Orgrimmar", title = ns.HEAD_TITLE .. x.name, startsAt = when, size = 40, notes = ns.headLine(x), now = G.realmNow()})
    local e = ns.decode(json)
    ns.receiveCalendar(db, json, e, me, me, roster)
    G.announced[e.id] = true
    courier.broadcast(json)
    G.practiceShow(e.id)
    return G.heldAfter(("%s: %s. The guild reads it on the Calendar"):format(x.name, when))   -- 0.263.0
end
function G.ulHeadRows(e)
    local x = not e.cancelled and G.evStays("headturn", e) and ns.headOf(db, e)
    if not x then return {} end
    local out = {}
    if not tostring(e.notes or ""):find(ns.HEAD_NOTE, 1, true) then out[1] = {text = ns.headLine(x), color = G.ulGold()} end
    if x.note and x.note ~= "" and ns.sameName(e.organizer, me) then out[#out+1] = {text = "You hand it in. " .. x.note, color = G.ulGold()} end
    return out
end
function G.ulHeadTick()
    if not G.evAny("headturn") then return end
    local on, said, held = G.ulOn("headturn"), ns.pvePart(db, "headsaid"), {}
    for _, x in ipairs(on and G.ulHeads() or {}) do
        local k = ns.unlockKey(x.name)
        held[k] = true
        if not said[k] and not G.instanceKind() then
            said[k] = true
            if not G.ulHeadSet(x) then
                G.alert("headturn", ("You hold the %s. Set a time to turn it in"):format(safeText(x.name)), {subject = "held" .. k})
                if ns.alertConf(db.ui, "headturn").on then
                    local function show() G.ulHeadBox(x); return true end
                    if G.inCombat or (InCombatLockdown and InCombatLockdown()) or G.handsOn() then G.handsAdd("ulhead", "Turn in: " .. safeText(x.name), show) else show() end
                end
            end
        end
    end
    for k in pairs(on and said or {}) do if not held[k] and not (db.events and db.events[k]) then said[k] = nil end end
    local now = G.realmNow()
    for id, e in pairs(db.events or {}) do
        local x = not e.cancelled and not said[id] and e.startsAt > now and G.evStays("headturn", e) and ns.headOf(db, e)
        local left = x and (ns.whenToMinutes(e.startsAt) - ns.whenToMinutes(now)) * 60
        if left and left <= ns.HEAD_SOON then
            said[id] = true
            G.alert("headturn", ("%s is turned in at %s, %s. %s"):format(safeText(x.name), safeText(e.place), e.startsAt:sub(12, 16), ns.HEAD_NOTE), {subject = id, stays = true})
        end
    end
end
function G.ulHeadCmd(rest)
    assert(G.ulOn("headturn"), G.ulOff("headturn"))
    rest = tostring(rest or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local held = G.ulHeads()
    if rest == "" then G.ulHeadBox(assert(held[1], "You hold no boss head. Name one: /bl head and its name")) return "" end
    for _, x in ipairs(ns.unlocks(db, "head")) do if ns.unlockKey(x.name):find(ns.unlockKey(rest), 1, true) then G.ulHeadBox(x) return "" end end
    error("That head is not on the list. Inner Council can add it")
end

-- One line of /blackledger check: what the game lets this version read.
function G.ulCheckLine()
    pcall(G.ulSkills)
    local d = ns.repDrive(db)
    local rep = d and pcall(G.ulStanding, d.name) and G.can.ulRep
    return ("  Quests and unlocks: professions %s, reputation %s."):format(G.can.ulSkills and "read" or "not read", rep and "read" or d and "not read" or "not needed yet")
end

-- The reputation drive (Leaderboard) ------------------------------------------------------------------------------------------------------------
-- Your own standing: {standing 1 to 8, have, max}. nil when the Reputation window does not list it.
function G.ulStanding(name)
    if G.practice then return (G.practice.ulRep or {})[ns.unlockKey(name)] end
    local api, out = C_Reputation, nil
    pcall(function()
        if api and api.GetNumFactions and api.GetFactionDataByIndex then
            for i = 1, tonumber(G.readableOr(api.GetNumFactions())) or 0 do
                local f = api.GetFactionDataByIndex(i)
                if type(f) == "table" and G.readable(f.name) and ns.unlockKey(f.name) == ns.unlockKey(name) and (not f.isHeader or f.isHeaderWithRep) and G.readable(f.reaction) and G.readable(f.currentStanding) then
                    local from, to = tonumber(f.currentReactionThreshold) or 0, tonumber(f.nextReactionThreshold) or 0
                    out = {standing = f.reaction, have = f.currentStanding - from, max = f.reaction < 8 and to - from or 0}
                end
            end
        elseif _G.GetNumFactions and _G.GetFactionInfo then
            for i = 1, tonumber(G.readableOr(_G.GetNumFactions())) or 0 do
                local fname, _, standing, barMin, barMax, barVal, _, _, isHeader, _, hasRep = _G.GetFactionInfo(i)
                if G.readable(fname) and ns.unlockKey(fname) == ns.unlockKey(name) and (not G.readableOr(isHeader) or G.readableOr(hasRep)) and G.readable(standing) and G.readable(barVal) then
                    local from, to = tonumber(G.readableOr(barMin)) or 0, tonumber(G.readableOr(barMax)) or 0
                    out = {standing = standing, have = barVal - from, max = standing < 8 and to - from or 0}
                end
            end
        end
    end)
    G.can.ulRep = out ~= nil or G.can.ulRep
    return out
end
function G.ulSharing(d) return d ~= nil and ns.pvePart(db, "repshare").on == ns.unlockKey(d.name) end
function G.ulShareSend(now)
    local d = ns.repDrive(db)
    local s = G.ulSharing(d) and G.ulStanding(d.name)
    if not s then return false end
    local fields = {name = d.name, standing = s.standing, have = math.max(0, math.floor(s.have)), max = math.max(0, math.floor(s.max)), at = G.ulLater("reps", ns.lowName(me))}
    if now then ns.pvePart(db, "ulsent")["udl.rep-share"] = nil end
    return G.ulSend("udl.rep-share", fields)
end
function G.ulShare(on)
    assert(G.ulOn("repdrive"), G.ulOff("repdrive"))
    local d = assert(ns.repDrive(db), "No reputation is picked")
    if on then
        assert(G.ulStanding(d.name), "Your Reputation window does not show " .. d.name .. ". Open its heading there, or meet them first")
        ns.pvePart(db, "repshare").on = ns.unlockKey(d.name)
        G.ulShareSend(true)
        return "The guild reads your standing with " .. safeText(d.name)
    end
    ns.pvePart(db, "repshare").on = nil
    ns.pvePart(db, "ulsent")["udl.rep-share"] = nil
    G.pvePost("udl.rep-share", {name = d.name, standing = 0, have = 0, max = 0, at = G.ulLater("reps", ns.lowName(me))})
    return "Your standing is no longer shared"
end
function G.ulDriveLines()
    local d = G.ulOn("repdrive") and ns.repDrive(db)
    if not d then return {} end
    local out, need, done = {}, ns.repNeeds(db, G.ulGone)
    out[1] = ("Reputation drive, %s to %s:"):format(safeText(d.name), ns.STANDINGS[d.goal])
    if d.places ~= "" then out[#out+1] = "  Runs that raise it: " .. safeText(d.places) end
    local names = {}
    for i, x in ipairs(need) do if i <= 5 then names[i] = ns.repText(x) end end
    out[#out+1] = #need > 0 and ("  Still need it: %s%s"):format(safeText(table.concat(names, ", ")), #need > 5 and (" and %d more"):format(#need - 5) or "") or "  Nobody has shared that they need it"
    if #done > 0 then
        names = {}
        for i, x in ipairs(done) do names[i] = x.name end
        out[#out+1] = "  There already: " .. G.ulNames(names, 6)
    end
    local s = G.ulStanding(d.name)
    out[#out+1] = "  You: " .. (s and ns.repText({name = "", standing = s.standing, have = s.have, max = s.max}):sub(2) or "not in your Reputation window yet") .. (G.ulSharing(d) and ". You share it" or ". Not shared. Select Reputation below")
    return out
end
function G.ulDriveBox()
    assert(G.ulOn("repdrive"), G.ulOff("repdrive"))
    local s = {goal = (ns.repDrive(db) or {}).goal or 8}
    return G.pveBox({key = "uldrive", title = "Reputation drive", line = function()
        local d = ns.repDrive(db)
        return d and ("%s to %s, picked by %s"):format(d.name, ns.STANDINGS[d.goal], d.by) or "No reputation is picked. Inner Council picks one"
    end, rows = function()
        local d, out = ns.repDrive(db), {}
        if d then
            local mine = G.ulStanding(d.name)
            out[#out+1] = {stay = true, text = "You: " .. (mine and ns.repText({name = "", standing = mine.standing, have = mine.have, max = mine.max}):sub(2) or "not in your Reputation window yet"),
                buttons = {G.ulSharing(d) and {"Stop", function() return G.ulShare(false) end, nil, nil, "The guild no longer reads your standing"} or {"Share", function() return G.ulShare(true) end, nil, nil, "Your own choice. The guild reads your standing"}}}
            for place in d.places:gmatch("[^,]+") do
                place = place:gsub("^%s+", ""):gsub("%s+$", "")
                out[#out+1] = {text = safeText(place), buttons = {{"Plan it", function() return G.ulPlan(place, d.name .. ": " .. place) end, nil, nil, "Fills in a new event. You post it"}}}
            end
        end
        if G.pveIC() then
            local function pick(name, places)
                G.pvePost("udl.rep-drive", {name = name, places = places or "", goal = s.goal, at = math.max(G.serverNow(), (ns.pvePart(db, "drive").at or 0) + 1)})
                return name == "" and "The drive is over" or "The guild works on " .. name .. " now"
            end
            out[#out+1] = {text = "Inner Council: the goal, then the reputation", color = G.ulGold()}
            local goals = {}
            for i = 5, 8 do goals[#goals+1] = {ns.STANDINGS[i], function() s.goal = i end, nil, s.goal == i} end
            out[#out+1] = {buttons = goals}
            for _, x in ipairs(ns.unlocks(db, "rep")) do
                out[#out+1] = {text = safeText(x.name .. (x.place ~= "" and ": " .. x.place or "")), buttons = {{"Pick", function() return pick(x.name, x.place) end, nil, d ~= nil and ns.unlockKey(d.name) == ns.unlockKey(x.name)}}}
            end
            out[#out+1] = {input = "UlRep", hint = "Another", ok = "Pick", fn = function()
                local n = G.boxText("UlRep"):gsub("^%s+", ""):gsub("%s+$", "")
                assert(n ~= "", "Type its name as your Reputation window shows it")
                return pick(n:sub(1, 60), G.boxText("UlRepAt"):sub(1, 160))
            end}
            out[#out+1] = {input = "UlRepAt", hint = "Raised in"}
            if d then out[#out+1] = {buttons = {{"End the drive", function() return pick("") end}}} end
        end
        return out
    end})
end
function G.ulDriveHeard(info)
    local d = ns.repDrive(db)
    if info.what ~= "new" or info.own or not d or not G.ulOn("repdrive") then return end
    G.alert("repdrive", ("%s picked %s for the guild. Leaderboard, Reputation: share yours if you need it"):format(safeText(info.who), safeText(d.name)), {subject = d.name .. d.at})
end

-- Day one (Calendar) ----------------------------------------------------------------------------------------------------------------------------------
function G.ulDayMine(d)
    local x = (ns.pvePart(db, "dayready")[d.key] or {})[ns.lowName(me)]
    return x and x.yes and x or nil
end
function G.ulDayRows(out)
    if not G.ulOn("raidplan") then return end
    local now = G.realmNow()
    local list = ns.dayOnes(db, now)
    for i, d in ipairs(list) do
        if i > 3 then break end
        local ready, mine = ns.dayReady(db, d.key, G.ulGone), G.ulDayMine(d)
        local b = {}
        out[#out+1] = {text = ("Day one: %s %s. %d ready"):format(safeText(d.name), ns.dayCount(d.when, now), #ready), color = G.ulGold(), buttons = b}
        if G.pveIC() then b[1] = {"Change", function() G.ulDaySet(d) end, "Its date and size, or take it off"} end
        b[#b+1] = {"Groups", function() G.ulDayBox(d.key) end, "The first groups, from who is ready"}
        b[#b+1] = {mine and "Ready" or "Be ready", function() G.ulReadyBox(d) end, mine and "You go as " .. mine.role or "Say that you come, and as what"}
    end
    if #list == 0 and G.pveIC() then out[#out+1] = {text = "Day one plan: no new content has a date", color = G.ulMuted(), buttons = {{"Set a date", function() G.ulDaySet() end, "A name and a day. The guild reads the countdown"}}} end
end
function G.ulDaySet(d)
    assert(G.ulOn("raidplan"), G.ulOff("raidplan"))
    assert(G.pveIC(), "Only Inner Council sets a day one")
    local s = {size = d and d.size or 40}
    return G.pveBox({key = "ulday", title = d and "Day one: " .. d.name or "Day one plan", line = "New content, its day and time in realm time, and the size of a group", rows = function()
        local sizes = {}
        for i, n in ipairs(ns.DAY_SIZES) do sizes[i] = {tostring(n), function() s.size = n end, nil, s.size == n} end
        local function send(off)
            local name, when = d and d.name or G.boxText("UlDay"):gsub("^%s+", ""):gsub("%s+$", ""), G.boxText("UlDayWhen"):gsub("^%s+", ""):gsub("%s+$", "")
            assert(ns.unlockKey(name) ~= "", "Type a name first")
            if #when == 10 then when = when .. " 00:00" end
            if off then
                if not ns.validWhen(when) then when = d and d.when or "2027-01-01 00:00" end
            else
                assert(ns.validWhen(when), "Type the day and time as 2027-01-31 18:00")
            end
            G.pvePost("udl.day-one", {name = name:sub(1, 60), when = when, size = s.size, off = off or nil, at = G.ulLater("dayone", ns.unlockKey(name))})
            G.boxHide()
            return off and "Taken off the Calendar" or name .. ": " .. ns.displayDate(when, true)
        end
        local out = {}
        if not d then out[1] = {input = "UlDay", hint = "Name"} end
        out[#out+1] = {input = "UlDayWhen", hint = "Day and time", value = d and d.when or ns.shiftDay(G.realmNow(), 14):sub(1, 11) .. "18:00"}
        out[#out+1] = {text = "Players in a group"}
        out[#out+1] = {buttons = sizes}
        out[#out+1] = {buttons = {{d and "Save" or "Set it", function() return send() end}, d and {"Remove", function() return send(true) end} or nil}}
        return out
    end})
end
function G.ulDayLive(key)
    local d = key and ns.pvePart(db, "dayone")[key]
    if type(d) ~= "table" or d.off or not d.name or not d.when then return nil end
    return d
end
function G.ulReadyBox(d)
    assert(G.ulOn("raidplan"), G.ulOff("raidplan"))
    local live = assert(G.ulDayLive(d and d.key), "This date was removed")
    local key = live.key
    return G.pveBox({key = "ulready", title = "Day one: " .. live.name, line = ns.displayDate(live.when, true) .. G.ownText(live.when) .. ". What do you come as?", rows = function()
        local cur = G.ulDayLive(key)
        if not cur then return nil end
        local mine, b = G.ulDayMine(cur), {}
        for i, role in ipairs(ns.GROUP_ROLES) do
            b[i] = {role, function(btn)
                return G.runListAction(btn, function() return G.ulDayLive(key) end, function(row) return G.ulReady(row, role) end, G.boxFill)
            end, true, mine ~= nil and mine.role == role, nil, listKey = "ulready", itemKey = key .. "|" .. role .. "|" .. tostring(mine and mine.role or "")}
        end
        return {{buttons = b}, mine and {buttons = {{"I cannot come", function(btn)
            return G.runListAction(btn, function() return G.ulDayLive(key) end, function(row) return G.ulReady(row) end, G.boxFill)
        end, true, nil, nil, listKey = "ulready", itemKey = key .. "|off"}}} or nil}
    end})
end
function G.ulReady(d, role)
    assert(G.ulOn("raidplan"), G.ulOff("raidplan"))
    local live = assert(G.ulDayLive(d and d.key), "This date was removed")
    d = live
    local old = (ns.pvePart(db, "dayready")[d.key] or {})[ns.lowName(me)]
    G.pvePost("udl.day-ready", {day = d.key, yes = role ~= nil, role = role, at = math.max(G.serverNow(), old and old.at + 1 or 0)})
    return role and ("You are ready for %s as %s"):format(safeText(d.name), role) or "You are off the list"
end
function G.ulDayBox(id)
    assert(G.ulOn("raidplan"), G.ulOff("raidplan"))
    return G.pveBox({key = "ulgroups", title = "Day one: the first groups", line = function()
        local d = ns.pvePart(db, "dayone")[id]
        if type(d) ~= "table" or d.off or not d.name or not d.when then return "This date was removed" end
        return ("%s, %s%s. Groups of %d, %d ready"):format(d.name, ns.displayDate(d.when, true), G.ownText(d.when), tonumber(d.size) or 40, #ns.dayReady(db, id, G.ulGone))
    end, rows = function()
        local d = ns.pvePart(db, "dayone")[id]
        if type(d) ~= "table" or d.off or not d.name or not d.when then return nil end
        local ready = ns.dayReady(db, id, G.ulGone)
        local groups, bench = ns.dayGroups(ready, tonumber(d.size) or 40)
        local out, role = {{stay = true, buttons = {{"Be ready", function() return G.ulReadyBox(d) end}, G.pveIC() and {"Plan it", function() return G.ulPlan(d.name, "Day one: " .. d.name) end, nil, nil, "Fills in a new event. You post it"} or nil}}}, {}
        for _, m in ipairs(ready) do role[m.name] = m.role end
        for _, g in ipairs(groups) do
            local by, parts = {Tank = {}, Healer = {}, Damage = {}}, {}
            for _, n in ipairs(g.names) do table.insert(by[role[n]] or by.Damage, n) end
            for _, r in ipairs(ns.GROUP_ROLES) do if #by[r] > 0 then parts[#parts+1] = r .. ": " .. table.concat(by[r], ", ") end end
            out[#out+1] = {text = g.name, color = G.ulGold()}
            for _, p in ipairs(parts) do out[#out+1] = {text = "  " .. safeText(p)} end
        end
        if #bench > 0 then out[#out+1] = {text = "Without a group yet: " .. G.ulNames(bench, 12)} end
        if #ready == 0 then out[#out+1] = {text = "Nobody is ready yet"} end
        return out
    end})
end
function G.ulDayHeard(info)
    local d = ns.pvePart(db, "dayone")[info.key]
    if info.what ~= "new" or info.own or not d or d.off or not G.ulOn("raidplan") or d.when < G.realmNow() then return end
    G.alert("dayone", ("%s %s, %s. The Calendar has Be ready"):format(safeText(d.name), ns.dayCount(d.when, G.realmNow()), ns.displayDate(d.when, true)), {subject = info.key .. d.when})
end
function G.ulDayTick()
    if not G.ulOn("raidplan") then return end
    local now = G.realmNow()
    for _, d in ipairs(ns.dayOnes(db, now)) do
        if d.when <= now and not d.told then
            d.told = true
            G.alert("dayone", ("%s is open. Its first groups are on the Calendar"):format(safeText(d.name)), {subject = d.key .. "open"})
        end
    end
end

-- The lines at the top of the Calendar's day list: a day one, and a head you hold.
function G.ulCalRows()
    local out = {}
    if G.ulOn("headturn") then
        for _, x in ipairs(G.ulHeads()) do
            if not G.ulHeadSet(x) then out[#out+1] = {text = ("You hold the %s. %s"):format(safeText(x.name), ns.HEAD_NOTE), color = G.ulGold(), buttons = {{"Set a time", function() G.ulHeadBox(x) end, "When you turn it in"}}} end
        end
    end
    G.ulDayRows(out)
    local wide = 72
    for _, r in ipairs(out) do for _, b in ipairs(r.buttons or {}) do wide = math.max(wide, 14 + 6 * #b[1]) end end
    for _, r in ipairs(out) do if r.buttons then r.buttons.wide = wide end end
    return out
end

-- Practice ------------------------------------------------------------------------------------------------------------------------------------------------
function G.ulKeys(name, near, done)
    ns.keyBook(db).members[name] = {at = G.serverNow(), done = done or {}, near = near or {}, locks = {}}
end
function G.ulOther(n)
    local out = {}
    for _, c in ipairs(ns.PRACTICE_CAST) do if not ns.sameName(c.name, me) then out[#out+1] = c.name end end
    return out[n]
end
function G.practiceAttuneNight()
    local P, step, n = G.practiceStep("attunenight", ns.PRACTICE_ATTUNENIGHT, G.ulOn("attunements"), "Attunement walkthroughs")
    if not P then return false, step end
    local line
    if step == "near" then
        G.ulKeys(G.ulOther(1), {ony = {4, 16}})
        G.ulKeys(G.ulOther(2), {ony = {8, 16}, bwl = {1, 3}})
        G.ulKeys(G.ulOther(3), {mc = {1, 3}})
        G.openView("runs")
        G.ulNightList()
        line = "three guildmates are on steps that need a run. Upper Blackrock Spire moves two of them. Select See"
    else
        local e = G.practiceRaid("EV-practice-night", 1440, 10, G.ulOther(4))
        e.kind, e.place, e.title = "Dungeon", "Upper Blackrock Spire", "Attunement night"
        G.boxHide()
        G.practiceShow(e.id)
        line = "the run is on the Calendar. The open event names who it moves"
    end
    if frame and frame:IsShown() then refresh() end
    return G.practiceTold("attunenight", n, #ns.PRACTICE_ATTUNENIGHT, line)
end
function G.practiceDoors()
    local P, step, n = G.practiceStep("doors", ns.PRACTICE_DOORS, G.ulOn("briefings"), "Boss briefings")
    if not P then return false, step end
    local mate = G.ulOther(1)
    P.party = {mate}
    G.kyPlace = "Scarlet Monastery"
    local line
    if step == "key" then
        G.ulKeys(mate, nil, {sm = true})
        line = mate .. " is in your group and holds The Scarlet Key. Look under Boss briefings"
    else
        G.ulKeys(mate)
        line = "now nobody holds it. The line says what it takes and where it comes from"
    end
    G.openView("runs")
    refresh()
    return G.practiceTold("doors", n, #ns.PRACTICE_DOORS, line)
end
function G.practiceTierCrew()
    local P, step, n = G.practiceStep("tiercrew", ns.PRACTICE_TIERCREW, G.ulOn("tiercrew"), "Tier 0.5 crew")
    if not P then return false, step end
    local line, one, two = nil, G.ulOther(1), G.ulOther(2)
    if step == "crew" then
        G.boxHide()
        P.ulLog = {{title = "The Challenge"}}
        G.practiceHear(one, "udl.tier-step", {quest = "The Challenge", have = 15, of = 29})
        G.practiceHear(two, "udl.tier-step", {quest = "The Three Kings of Flame", have = 18, of = 29})
        line = "you and two guildmates are on the chain. Theldren is what two of you need. Select a line for its group"
    elseif step == "quest" then
        P.ulLog = {{title = "Imp Delivery"}}
        ns.pvePart(db, "helpasked")[ns.lowName(one) .. "|" .. ns.unlockKey("Imp Delivery")] = nil
        G.ulQuestBox({mine = true, name = me, quest = ns.classQuestsIn(db, P.ulLog)[1]})
        line = "a class quest is in your log. The box lists who is online and has the level. Select Ask beside " .. one
    elseif step == "yes" then
        ns.pvePart(db, "helpasked")[ns.lowName(one) .. "|" .. ns.unlockKey("Imp Delivery")] = {who = one, title = "Imp Delivery", at = G.serverNow()}
        G.practiceHear(one, "udl.quest-help-answer", {title = "Imp Delivery", place = "Scholomance", yes = true})
        line = one .. " can help. The box has Invite"
    else
        G.practiceHear(two, "udl.quest-help", {title = "Dreadsteed of Xoroth", place = "Dire Maul: West"})
        line = "now " .. two .. " asks you. I can help or Not now"
    end
    if step == "crew" then G.openView("runs") end
    if frame and frame:IsShown() then refresh() end
    return G.practiceTold("tiercrew", n, #ns.PRACTICE_TIERCREW, line)
end
function G.practiceSpelunker()
    local P, step, n = G.practiceStep("spelunker", ns.PRACTICE_SPELUNKER, G.ulOn("spelunker"), "Spelunker run")
    if not P then return false, step end
    local line
    if step == "list" then
        local ticks = ns.pvePart(db, "spelunkticks")
        ticks.ragefirechasm, ticks.wailingcaverns, ticks.thedeadmines = true, true, true
        G.practiceHear(G.ulOther(1), "udl.spelunk", {left = ns.spelunkBits({"Uldaman", "Maraudon", "Shadowfang Keep"})})
        G.practiceHear(G.ulOther(2), "udl.spelunk", {left = ns.spelunkBits({"Uldaman", "Shadowfang Keep"})})
        G.practiceHear(G.ulOther(3), "udl.spelunk", {left = ns.spelunkBits({"Uldaman"})})
        G.boxHide()
        line = "three guildmates still need dungeons. Uldaman helps the most of you"
    else
        G.ulSpelunkBox()
        line = "your own dungeons. Three are done. Mark another one yourself"
    end
    G.openView("runs")
    refresh()
    return G.practiceTold("spelunker", n, #ns.PRACTICE_SPELUNKER, line)
end
function G.practiceHead()
    local P, step, n = G.practiceStep("headturnin", ns.PRACTICE_HEAD, G.ulOn("headturn"), "Head turn-in")
    if not P then return false, step end
    local x, line = ns.unlocks(db, "head")[2], nil
    if step == "hold" then
        for id, e in pairs(db.events or {}) do if ns.headOf(db, e) then db.events[id] = nil end end
        ns.pvePart(db, "headsaid")[ns.unlockKey(x.name)] = nil
        P.ulItems = {[ns.unlockKey(x.name)] = true}
        G.openView("calendar")
        G.ulHeadTick()
        line = "you hold a boss head. Pick a time in the box, or close it and use the line on the Calendar"
    elseif step == "set" then
        G.boxHide()
        if not G.ulHeadSet(x) then G.ulHeadPost(x, ns.shiftWhen(G.realmNow(), 60)) end
        G.practiceShow(G.ulHeadSet(x).id)
        line = "the turn-in is an event. It says what the buff is, and that it does not work in raids"
    else
        local e = G.ulHeadSet(x)
        if e then e.startsAt = ns.shiftWhen(G.realmNow(), 14); ns.pvePart(db, "headsaid")[e.id] = nil end
        G.ulHeadTick()
        line = "it is 14 minutes away, so everyone is told once"
    end
    if frame and frame:IsShown() then refresh() end
    return G.practiceTold("headturnin", n, #ns.PRACTICE_HEAD, line)
end
function G.practiceRepDrive()
    local P, step, n = G.practiceStep("repdrive", ns.PRACTICE_REPDRIVE, G.ulOn("repdrive"), "Reputation drive")
    if not P then return false, step end
    local line
    if step == "pick" then
        P.ulRep = {cenarioncircle = {standing = 5, have = 1200, max = 6000}}
        ns.pvePart(db, "repshare").on = nil
        local later = math.max(G.serverNow(), (ns.pvePart(db, "drive").at or 0) + 1)
        G.practiceHear(ns.sameName(me, "Graveth") and "Sorrowin" or "Graveth", "udl.rep-drive", {name = "Cenarion Circle", places = "Maraudon", goal = 7, at = later})
        G.practiceHear(G.ulOther(1), "udl.rep-share", {name = "Cenarion Circle", standing = 6, have = 4500, max = 12000})
        G.practiceHear(G.ulOther(2), "udl.rep-share", {name = "Cenarion Circle", standing = 7, have = 100, max = 21000})
        G.boxHide()
        line = "an Officer picked Cenarion Circle. One guildmate needs it and one is there. Nothing of yours is shared"
    else
        G.ulShare(true)
        line = "you share your standing. Select Reputation, then Stop, to take it back"
    end
    G.openView("standings")
    refresh()
    return G.practiceTold("repdrive", n, #ns.PRACTICE_REPDRIVE, line)
end
function G.practiceDayOne()
    local P, step, n = G.practiceStep("dayone", ns.PRACTICE_DAYONE, G.ulOn("raidplan"), "Raid planner")
    if not P then return false, step end
    local days, line = ns.pvePart(db, "dayone"), nil
    local id = "practiceopening"
    local officer = ns.sameName(me, "Graveth") and "Sorrowin" or "Graveth"
    if step ~= "set" and not days[id] then P.steps.dayone.n = 0; return false, "The practice day is gone. Type /bl practice dayone to start again." end
    if step == "set" then
        days[id], ns.pvePart(db, "dayready")[id] = nil, nil
        G.practiceHear(officer, "udl.day-one", {name = "Practice opening", when = ns.shiftDay(G.realmNow(), 12), size = 10})
        G.boxHide()
        line = "an Officer set a date for new content. The Calendar counts down to it. Select Be ready"
    elseif step == "ready" then
        local ready = ns.pvePart(db, "dayready")
        ready[id] = ready[id] or {}
        for i, name in ipairs(ns.PRACTICE_CITY_NAMES) do
            if i <= 14 then ready[id][name:lower()] = {name = name, yes = true, at = G.serverNow() + i, role = (i == 3 or i == 9 or i == 11) and "Tank" or (i == 2 or i == 6 or i == 12) and "Healer" or "Damage"} end
        end
        G.ulDayBox(id)
        line = "14 are ready. The box shows the first raid and a dungeon group"
    else
        G.boxHide()
        days[id].when, days[id].told = ns.shiftWhen(G.realmNow(), -1), nil
        G.ulDayTick()
        line = "it is open, and everyone is told once"
    end
    G.openView("calendar")
    refresh()
    return G.practiceTold("dayone", n, #ns.PRACTICE_DAYONE, line)
end
