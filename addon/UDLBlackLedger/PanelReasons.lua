local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: reasons to go back (0.186.0, Reasons.lua). Function definitions only. See PanelStart.lua.

function G.rsOn(key) return db and db.ui and me and G.featureOn(key) or false end
function G.rsNow() return G.serverNow() end
function G.rsRow() return roster and roster[me] or nil end
-- The roster by short name, read once a second at most: the lists below ask for many names.
function G.rsMembers()
    local c = G.rsRosterNow
    if c and c.at == time() and c.of == roster then return c.map end
    c = {at = time(), of = roster, map = {}}
    for n, m in pairs(roster or {}) do c.map[ns.lowName(n)] = m end
    G.rsRosterNow = c
    return c.map
end
function G.rsLevel()
    if G.practice then return tonumber((G.rsRow() or {}).level) or 60 end
    return G.unLevel()
end
function G.rsOnline(name) local m = G.rsMembers()[ns.lowName(name)]; return m ~= nil and m.online == true end
function G.rsLevelOf(name)
    if ns.sameName(name, me) then return G.rsLevel() end
    return tonumber((G.rsMembers()[ns.lowName(name)] or {}).level)
end
function G.rsMyClass()
    if G.practice then return (G.rsRow() or {}).classFile end
    local ok, _, class = pcall(UnitClass or error, "player")
    return ok and G.readable(class) and class or nil
end
-- Everyone of the guild in your group, you first.
function G.rsParty()
    local out = {me}
    for _, n in ipairs(G.practice and (G.practice.party or {}) or G.groupGuildmates()) do out[#out+1] = n end
    return out
end
function G.rsDraw()
    if G.drawTracker then pcall(G.drawTracker, "run") end
    if G.boxIs and G.boxIs("wantedgear") then G.boxFill() end
    if frame and frame:IsShown() then pcall(refresh) end
end

-- Your own reasons to go: quests, keys and the Weekly Rite. ------------------------------------------------------------
-- Dungeon quests stand under the dungeon's name in the quest log.
function G.rsQuestPlaces()
    local out, q = {}, C_QuestLog
    if not (q and q.GetNumQuestLogEntries and q.GetInfo) then return out end
    local ok, n = pcall(q.GetNumQuestLogEntries)
    local place
    for i = 1, ok and tonumber(n) or 0 do
        local okInfo, info = pcall(q.GetInfo, i)
        if okInfo and type(info) == "table" then
            if info.isHeader then place = G.readable(info.title) and ns.dungeonName(tostring(info.title)) or nil
            elseif place and not info.isHidden and G.readable(info.title) then
                out[place] = out[place] or {}
                table.insert(out[place], tostring(info.title))
            end
        end
    end
    return out
end
function G.rsFacts()
    local c, now = G.rsCache, time()
    if c and now - c.at < 30 and c.who == me then return c end
    c = {at = now, who = me, quests = G.rsQuestPlaces(), lack = c and c.who == me and now - c.lackAt < 300 and c.lack or {}, lackAt = c and c.who == me and now - c.lackAt < 300 and c.lackAt or now, keys = {}}
    if G.featureOn("attunements") then
        local states = G.kyStates()
        for _, w in ipairs(ns.ATTUNEMENTS) do
            local s = states[w.key]
            local step = s and not s.done and s.nextStep and w.steps[s.nextStep]
            if step and step.where and G.rsLevel() >= (w.level or 0) then
                for _, place in ipairs(ns.wantPlaces(1)) do
                    if step.where:find(place, 1, true) then c.keys[place] = ("step %d of %d for %s"):format(s.nextStep, s.total, w.item or w.name) end
                end
            end
        end
    end
    if G.featureOn("weeklyrite") and G.featureOn("bonedeck") then
        local week = ns.riteWeek(G.rsNow())
        local rite, done = ns.weeklyRite(week), false
        for _, rec in ipairs((ns.riteBoard(db, week))) do
            for _, n in ipairs(rec.with or {}) do if ns.sameName(n, me) then done = true end end
            if ns.sameName(rec.leader or "", me) then done = true end
        end
        c.rite = rite and not done and rite.place or nil
    end
    G.rsCache = c
    return c
end
function ns.ownReasons(place)
    if not (db and me) then return {} end
    if G.practice then return (G.practice.reasons or {})[place] or {} end
    local out, c = {}, G.rsFacts()
    local range = ns.DUNGEON_LEVELS[place]
    local quests = c.quests[place]
    if quests then out[#out+1] = {key = "quests", text = ns.plural(#quests, "quest") .. " in your log", n = #quests} end
    if G.featureOn("beforeyougo") and range and G.rsLevel() >= range[1] and G.rsLevel() <= range[2] then
        if c.lack[place] == nil then local list = G.questsLacking(place); c.lack[place] = list and #list or false end
        if c.lack[place] and c.lack[place] > 0 then out[#out+1] = {key = "pickup", text = ns.plural(c.lack[place], "quest") .. " to pick up", n = c.lack[place]} end
    end
    if c.keys[place] then out[#out+1] = {key = "keys", text = c.keys[place], n = 1} end
    if c.rite == place and not (range and G.rsLevel() < range[1]) then out[#out+1] = {key = "rite", text = "Weekly Rite not run yet", n = 1} end
    return out
end
-- Each dungeon with a reason of yours, or a guildmate online who needs it. Bosses left alone are Unfinished business.
function G.rsBack()
    local level, seen, out = G.rsLevel(), {}, {}
    local places = ns.dungeonsFor(level)
    for _, w in ipairs(ns.wants(db)) do places[#places+1] = w.place end
    if not G.practice then
        local c = G.rsFacts()
        for p in pairs(c.keys) do places[#places+1] = p end
        for p in pairs(c.quests) do places[#places+1] = p end
        places[#places+1] = c.rite
    end
    for _, place in ipairs(places) do
        if not seen[place] then
            seen[place] = true
            local list, score = ns.dungeonReasons(db, me, place), 0
            local mates = ns.reasonMates(db, me, place, G.rsOnline)
            for _, r in ipairs(list) do if r.key ~= "bosses" then score = score + 1 end end
            if #mates > 0 then score = score + 1 end
            if score > 0 then out[#out+1] = {place = place, list = list, mates = mates, score = score} end
        end
    end
    table.sort(out, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        if #a.mates ~= #b.mates then return #a.mates > #b.mates end
        return a.place < b.place
    end)
    return out
end
function G.rsNames(list, max)
    if #list == 1 then return list[1] end
    if #list <= max then return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list] end
    return table.concat(list, ", ", 1, max) .. " and " .. (#list - max) .. " more"
end
function G.rsBackLine(b)
    local parts = {}
    for _, r in ipairs(b.list) do parts[#parts+1] = r.text end
    if #b.mates > 0 then parts[#parts+1] = G.rsNames(b.mates, 2) .. (#b.mates == 1 and " needs it" or " need it") end
    return b.place .. ": " .. table.concat(parts, ", ")
end

-- Dungeons and raids: Worth going back, Time to play and Dungeon mastery. ----------------------------------------------
function G.rsRunRows(rows, go)
    local function put(text, open, fn)
        text = safeText(text)
        rows[#rows+1] = (open and "> " or "\226\128\162 ") .. text
        go[text] = function() local msg = fn(); if msg then status:SetText(msg) end refresh() end
    end
    if G.rsOn("wantedgear") then
        rows[#rows+1] = "Worth going back (select one):"
        local list = G.rsBack()
        for i, b in ipairs(list) do
            if i <= 6 or G.rsAll then
                local open = G.rsOpen == b.place
                put(G.rsBackLine(b), open, function() G.rsOpen = not open and b.place or nil end)
                if open then
                    local quests = not G.practice and G.rsFacts().quests[b.place]
                    if quests then rows[#rows+1] = "      Quests: " .. safeText(G.rsNames(quests, 4)) end
                    for _, w in ipairs(ns.wantedBy(db, b.place)) do
                        if not w.own and G.rsOnline(w.name) then rows[#rows+1] = "      " .. safeText(w.name .. " wants " .. w.item) end
                    end
                    if b.mates[3] then rows[#rows+1] = "      Online: " .. safeText(G.rsNames(b.mates, 8)) end
                    put("Mark gear from " .. b.place, false, function() G.rsWantBox(AtlasLoot and {pick = true, place = b.place} or nil, b.place) end)
                    if G.unOn() then
                        for _, s in ipairs(G.unList()) do
                            local mates = s.place == b.place and ns.unfinMates(db, s, me, G.unOnline) or {}
                            if #mates > 0 then put(("Ask %s to go to %s"):format(ns.plural(#mates, "online member"), b.place), false, function() return safeText(G.unClick("ask:" .. b.place)) end) end
                        end
                    end
                end
            end
        end
        if #list > 6 then put(G.rsAll and "Show the first 6" or ("Show all %d dungeons"):format(#list), false, function() G.rsAll = not G.rsAll or nil end) end
        local best, names = ns.wantedBest(db, G.rsOnline, G.rsLevelOf, G.rsNow())
        put(("Wanted gear: %d of %d marked"):format(#ns.wants(db), ns.WANTS_MAX) .. (best and (". %s helps the most online members, %d"):format(best, #names) or ""), false, function() G.rsWantBox() end)
        local found = #G.rsFound()
        if found > 0 then put("In your bags for guildmates: " .. ns.plural(found, "item"), false, function() G.rsWhoBox() end) end
        rows[#rows+1] = ""
    end
    if G.rsOn(ns.TONIGHT) then
        rows[#rows+1] = "Time to play (select one):"
        for _, m in ipairs(ns.TIME_PICKS) do
            local open = db.ui.rsTime == m
            put(m .. " minutes", open, function() db.ui.rsTime = not open and m or nil end)
            if open then for _, l in ipairs(G.rsTimeLines(m)) do rows[#rows+1] = "      " .. safeText(l) end end
        end
        rows[#rows+1] = ""
    end
end
function G.rsTimeLines(minutes)
    local fits, few = ns.timeFits(db, ns.dungeonsFor(G.rsLevel()), minutes)
    local out = {}
    for i, f in ipairs(fits) do if i <= 6 then out[#out+1] = ("%s: usually %s, from %s"):format(f.place, ns.plural(math.floor(f.minutes), "minute"), ns.plural(f.runs, "run")) end end
    if #fits == 0 then out[1] = "No dungeon for your level is known to fit" end
    if #few > 0 then out[#out+1] = "Too few runs to know: " .. G.rsNames(few, 3) end
    return out
end
function G.rsMasteryRows(rows, go)
    if not G.rsOn("mastery") then return end
    local list = ns.masteryList(db)
    if #list == 0 then return end
    rows[#rows+1] = "Dungeon mastery (the guild's clears, no Favor):"
    for i, m in ipairs(list) do
        if i <= 5 or G.rsAllMastery then
            rows[#rows+1] = ("  %s: %s, %s%s"):format(safeText(m.place), m.rank and m.rank.name or "no rank", ns.plural(m.n, "clear"), m.next and (". %s at %d"):format(m.next.name, m.next.at) or "")
        end
    end
    if #list > 5 then
        local text = G.rsAllMastery and "Show the first 5 ranks" or ("Show all %d ranks"):format(#list)
        rows[#rows+1] = "\226\128\162 " .. text
        go[text] = function() G.rsAllMastery = not G.rsAllMastery or nil; refresh() end
    end
    rows[#rows+1] = ""
end

-- Wanted gear: the box. ------------------------------------------------------------------------------------------------
-- G.rsNew: what is being marked. {name, id}: where does it drop. {pick, place, boss}: chosen from a dungeon, by AtlasLoot.
function G.rsWantBox(new, place)
    assert(G.rsOn("wantedgear"), G.pveOffLine("wantedgear"))
    G.rsNew, G.rsFrom = new, place
    G.pveBox({key = "wantedgear", title = "Wanted gear", line = G.rsWantLine, rows = G.rsWantRows})
end
function G.rsWantStep(new)
    G.rsNew = new
    if G.boxIs("wantedgear") then G.box.page = 1 end
end
function G.rsWantLine()
    local n = G.rsNew
    if not n and G.rsFrom then return "Shift-click or type what you want from " .. G.rsFrom end
    if not n then return db.ui.rsPrivate and "Only you see your list" or "Guildmates see your list, and how many runs you went without" end
    if not n.place then return n.name and ("Where does %s drop?"):format(n.name) or "Pick a dungeon or raid" end
    if not n.boss then return n.name and ("Which boss drops %s?"):format(n.name) or "Pick a boss of " .. n.place end
    return n.boss .. ", from AtlasLoot"
end
function G.rsWantRows()
    assert(G.rsOn("wantedgear"), "off")
    local n, out = G.rsNew, {}
    if not n then
        out[1] = {input = "WantItem", hint = "Item, by link", ok = "Add", fn = function() return G.rsWantType(G.boxText("WantItem")) end, tip = "Shift-click an item or type its name"}
        if AtlasLoot then out[2] = {text = "Or pick it from AtlasLoot", buttons = {{"Browse", function() G.rsWantStep({pick = true}) end}}} end
        for _, w in ipairs(ns.wants(db)) do
            local key = tostring(w.id or "") .. "|" .. tostring(w.name or "")
            out[#out+1] = {item = {item = w.name, id = w.id}, text = w.name .. ", " .. w.place .. (w.runs > 0 and ", " .. ns.plural(w.runs, "run") or ""), buttons = {{"Remove", function(btn)
                return G.runListAction(btn, function() return ns.wantFind(db, w.name, w.id) end, function(live) return G.rsWantDrop(live) end, G.boxFill)
            end, nil, nil, nil, listKey = "wantedgear", itemKey = key}}}
        end
        out[#out+1] = {text = db.ui.rsPrivate and "Your list is private" or "Your list is shared", stay = true, buttons = {{db.ui.rsPrivate and "Share" or "Hide", G.rsPrivacy, false, nil, "Guildmates see what you want, or only you do"}}}
        return out
    end
    if not n.place then
        for _, place in ipairs(ns.wantPlaces(G.rsLevel())) do out[#out+1] = {text = place, buttons = {{"Pick", function() return G.rsWantPlace(place) end}}} end
    elseif not n.boss then
        for _, b in ipairs((ns.DUNGEON_BOSSES[n.place] or {bosses = {}}).bosses) do out[#out+1] = {text = b, buttons = {{"Pick", function() return G.rsWantBoss(b) end}}} end
        if n.name then out[#out+1] = {text = "Not sure which boss", buttons = {{"Pick", function() return G.rsWantSave(n) end}}} end
    else
        local list = G.rsAtlas(n.boss)
        for _, x in ipairs(list or {}) do
            local has = ns.wantFind(db, x.name or "", x.id)
            local key = tostring(x.id or x.name or "") .. "|" .. (has and "rem" or "mark")
            out[#out+1] = {item = {item = x.name, id = x.id}, text = x.name or "Reading the name", buttons = {{has and "Remove" or "Mark", function(btn)
                return G.runListAction(btn, function()
                    local cur = ns.wantFind(db, x.name or "", x.id)
                    if has then return cur end
                    return not cur and x or nil
                end, function(live)
                    if has then return G.rsWantDrop(live) end
                    assert(live.name, "The game is still reading this item. Try again in a moment")
                    return G.rsWantSave({name = live.name, id = live.id, place = n.place, boss = n.boss}, true)
                end, G.boxFill)
            end, nil, nil, nil, listKey = "wantedgear", itemKey = key}}}
        end
        if #out == 0 then out[1] = {text = list and "AtlasLoot lists nothing for this boss" or "Open AtlasLoot once, then try again"} end
    end
    out[#out+1] = {stay = true, buttons = {{"Step back", function() return G.rsWantStep(G.rsWantBack(n)) end}, {"My list", function() G.rsWantStep(nil) end}}}
    return out
end
function G.rsWantBack(n)
    if n.boss then return {pick = n.pick, name = n.name, id = n.id, place = n.place} end
    if n.place then return {pick = n.pick, name = n.name, id = n.id} end
end
-- A boss's items as AtlasLoot has them: {{id, name}}. A name the game has not read yet comes a moment later.
function G.rsAtlas(boss)
    local ok, ids = pcall(ns.atlasLoot, AtlasLoot, boss, 24)
    if not ok or not ids then return nil end
    local out, info = {}, C_Item and C_Item.GetItemInfo or GetItemInfo
    for _, id in ipairs(ids) do
        local got, name = pcall(info or error, id)
        name = got and G.readable(name) and type(name) == "string" and name or nil
        if not name then G.rsFillAt = time() + 1 end
        out[#out+1] = {id = id, name = name}
    end
    return out
end
function G.rsHave(id)
    local count = C_Item and C_Item.GetItemCount or GetItemCount
    local ok, n = pcall(count or error, id, true)
    return ok and G.readable(n) and tonumber(n) or nil
end
function G.rsWantType(text)
    assert(G.rsOn("wantedgear"), G.pveOffLine("wantedgear"))
    local name, id = ns.itemFrom(text)
    assert(name, "Shift-click an item or type its name first")
    assert(not ns.wantFind(db, name, id), name .. " is on your list")
    local ok, boss = pcall(ns.atlasFind, AtlasLoot, id)
    local place, known = ns.placeOfBoss(ok and boss or nil)
    if place then return G.rsWantSave({name = name, id = id, place = place, boss = known}) end
    local new = {name = name, id = id, place = G.boxIs("wantedgear") and G.rsFrom or nil}
    if new.place and not ns.DUNGEON_BOSSES[new.place] then return G.rsWantSave(new) end
    if not G.boxIs("wantedgear") then G.rsWantBox(new) else G.rsWantStep(new) end
    return "Now pick " .. (new.place and "which boss drops " .. name or "where " .. name .. " drops")
end
function G.rsWantPlace(place)
    local n = G.rsNew
    if n.name and not ns.DUNGEON_BOSSES[place] then return G.rsWantSave({name = n.name, id = n.id, place = place}) end
    assert(ns.DUNGEON_BOSSES[place], "Its bosses are not listed yet. Type the item's name instead")
    G.rsWantStep({pick = n.pick, name = n.name, id = n.id, place = place})
end
function G.rsWantBoss(boss)
    local n = G.rsNew
    if n.name then return G.rsWantSave({name = n.name, id = n.id, place = n.place, boss = boss}) end
    -- With no AtlasLoot the item is typed, and it already knows its boss.
    assert(AtlasLoot, "AtlasLoot is not installed. Type the item's name on your list instead")
    G.rsWantStep({pick = true, place = n.place, boss = boss})
end
function G.rsWantSave(n, stay)
    n.have = n.id and G.rsHave(n.id) or nil
    local w = ns.wantAdd(db, n, G.rsNow())
    G.rsDirty = time()
    if not stay then G.rsWantStep(nil) end
    if G.box and G.box.inputs.WantItem then G.box.inputs.WantItem:SetText("") end
    return "Marked: " .. w.name .. ", " .. w.place
end
function G.rsWantDrop(w)
    ns.wantRemove(db, w.name, w.id)
    G.rsDirty = time()
    return w.name .. " is off your list"
end
function G.rsPrivacy()
    db.ui.rsPrivate = not db.ui.rsPrivate or nil
    G.rsDirty = time()
    return db.ui.rsPrivate and "Only you see your list now" or "Guildmates see your list now"
end
-- Your list goes out three seconds after the last change, and never from inside an instance.
function G.rsShare()
    G.rsDirty = nil
    local old = ns.pvePart(db, "wanted")[ns.shortName(me)]
    local items = (db.ui.rsPrivate or not G.rsOn("wantedgear")) and {} or ns.wantsText(ns.wants(db))
    if #items == 0 and not (old and #old.list > 0) then return end
    G.pvePost("udl.wanted", {items = items, at = math.max(G.rsNow(), old and old.at + 1 or 0)})
end
function G.rsWantHeard(info) if info.what == "new" then G.rsDraw() end end
function G.rsGot(name, id)
    if not (G.rsOn("wantedgear") and name) then return end
    local w = ns.wantRemove(db, name, id)
    if not w then return end
    G.rsDirty = time()
    G.alert("wantgot", ("You have %s%s. It is off your Wanted gear"):format(w.name, w.runs > 0 and " after " .. ns.plural(w.runs, "run") or ""), {subject = w.name})
    if G.playFacts and not G.practice then
        pcall(function()
            G.playFacts.wantDone=(G.playFacts.wantDone or 0)+1
            G.playFacts.wantGone=ns.sameItem(w.name,w.id,name,id) and not ns.wantFind(db,w.name,w.id) and 1 or 2
        end)
    end
    G.rsDraw()
    return w
end
-- Gear that came another way: a trade, a quest or the mail.
function G.rsBagLook()
    for _, w in ipairs(ns.wants(db)) do
        local n = w.id and G.rsHave(w.id)
        if n and n > (w.have or 0) then G.rsGot(w.name, w.id) return true end
        if n and n < (w.have or 0) then w.have = n end
    end
end
function G.rsWantCmd(rest)
    assert(G.rsOn("wantedgear"), G.pveOffLine("wantedgear"))
    rest = tostring(rest or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local gone = rest:match("^[Rr][Ee][Mm][Oo][Vv][Ee]%s+(.+)$")
    if gone then
        local name, id = ns.itemFrom(gone)
        return G.rsWantDrop(assert(ns.wantFind(db, name, id), tostring(name) .. " is not on your list"))
    end
    if rest ~= "" then return G.rsWantType(rest) end
    G.rsWantBox()
    return ("Wanted gear: %d of %d marked"):format(#ns.wants(db), ns.WANTS_MAX)
end

-- Bad luck list: the fifth loot rule, its counts on the tracker and beside the roll. -------------------------------------
function G.rsWaitRule() local b = G.gp; return G.rsOn("wantedgear") and G.ltOn() and not G.rlRaidRule() and b ~= nil and b.loot ~= nil and b.loot.rule == ns.WAIT_RULE end
function G.rsWaits(boss)
    local a = ns.runs(db).active
    return a and ns.waitList(db, a.place, G.rsParty(), boss) or {}
end
function G.rsRuleRow(put, rows)
    if not G.rsOn("wantedgear") then return rows end
    local b = G.gp
    put(rows + 1, 1, 1, ns.LOOT_RULES[ns.WAIT_RULE].name, function() return G.ltRule(ns.WAIT_RULE) end, G.groupAnswered, b and b.loot and b.loot.rule == ns.WAIT_RULE)
    return rows + 1
end
-- Under the rule beside a roll: who waited longest for what this boss drops.
function G.rsRollBar(f, rule)
    local b, lines = G.gp, {}
    rule = rule or b and b.loot and b.loot.rule
    if rule == ns.WAIT_RULE and G.rsWaitRule() then
        local a = ns.runs(db).active
        local last = a and a.bosses[#a.bosses]
        for i, w in ipairs(G.rsWaits(last and last.name)) do if i <= 3 then lines[#lines+1] = ns.waitLine(w) end end
    end
    if #lines > 0 then
        f.text:SetText(tostring(f.text:GetText()) .. "\n" .. table.concat(lines, "\n"))
        f:SetWidth(math.max(180, (tonumber((f.text:GetStringWidth())) or 200) + 24))
    end
    f:SetHeight(26 + 13 * #lines)
    return f
end

-- Helping hand ---------------------------------------------------------------------------------------------------------
-- Looked at from the door on: whether you had a reason yourself, and which guildmates here have one.
function G.rsHelp()
    local a = db and ns.runs(db).active
    if not a or not G.rsOn("helpinghand") or not ns.DUNGEON_BOSSES[ns.placeKey(a.place)] then return nil end
    local place = ns.placeKey(a.place)
    local h = a.rsHelp
    if not h then
        h = {own = #a.bosses > 0 or #ns.dungeonReasons(db, me, place, true) > 0, who = {}}
        a.rsHelp = h
    end
    if not h.own and #a.bosses == 0 and (h.at or 0) < time() - 10 then
        h.at = time()
        for i, n in ipairs(G.rsParty()) do
            if i > 1 and #h.who < 4 then
                local known = false
                for _, k in ipairs(h.who) do if ns.sameName(k, n) then known = true end end
                if not known and #ns.dungeonReasons(db, n, place, true) > 0 then h.who[#h.who+1] = n end
            end
        end
    end
    return not h.own and #h.who > 0 and h or nil
end
function G.rsHelpLeft() return math.max(0, ns.pveNum(db, "helpday") - ns.pvePaid(db, ns.HELP_PAY, G.rsNow())) end
-- The last boss fell.
function G.rsBoss(name)
    local a = db and ns.runs(db).active
    local h = a and ns.isFinalBoss(a.place, name) and G.rsHelp()
    if not h or h.paid then return nil end
    h.paid = true
    local place, now = ns.placeKey(a.place, a.bosses), G.rsNow()
    local want = 0
    if ns.runBest(db, a.start, "help", ns.pveNum(db, "helpsouls"), true) > 0 then
        want = ns.runBest(db, a.start, "help", ns.pvePay(db, ns.HELP_PAY, now, place .. a.start))
    end
    local souls, waits = G.soulsPay("help|" .. tostring(place) .. "|" .. tostring(a.start), want, "Helping hand", "runs")
    G.alert("helping", ("You helped %s finish %s%s%s"):format(table.concat(h.who, " and "), place, souls > 0 and ". " .. ns.plural(souls, "Soul") or "", waits), {subject = place .. a.start})
    local wait = ns.pvePart(db, "helpout")
    wait[#wait+1] = {place = place, who = h.who, start = math.floor(a.start), at = now}
    G.rsDraw()
    return souls
end
-- Told once you are outside: guild messages are held in there.
function G.rsHelpSend()
    local wait = ns.pvePart(db, "helpout")
    if #wait == 0 then return end
    local w = table.remove(wait, 1)
    ns.pvePart(db, "helplast")[ns.resetWeekStart(w.at)] = {place = w.place, who = w.who, start = w.start, at = w.at}
    G.pvePost("udl.helped", {place = w.place, who = w.who, start = w.start, at = w.at, show = db.ui.standings and 1 or 0})
end
function G.rsHelpSync()
    if not (db and db.ui and me and courier) or G.practice then return end
    if G.instanceKind() then ns.pvePart(db, "helpsync").due = true; return end
    ns.pvePart(db, "helpsync").due = nil
    local show = db.ui.standings and true or false
    local curWeek = ns.resetWeekStart(G.rsNow())
    local lastMap = ns.pvePart(db, "helplast")
    for _, wk in ipairs({curWeek, curWeek - ns.WEEK}) do
        local m = ns.helpWeek(db, wk)[ns.lowName(me)]
        local w = lastMap[wk]
        if m and w and m.show ~= show then
            G.pvePost("udl.helped", {place = w.place, who = w.who, start = w.start, at = w.at, show = show and 1 or 0})
        end
    end
end
function G.rsHelpHeard(info)
    if info.what ~= "new" or not G.rsOn("helpinghand") then return end
    for _, n in ipairs(not info.own and info.record.who or {}) do
        if ns.sameName(n, me) then G.alert("helping", ("%s had no reason to run %s and came for you"):format(info.who, info.record.place), {subject = info.who .. tostring(info.record.start)}) end
    end
end
-- Once after the week turns, when the others had time to tell theirs.
function G.rsThanks(force)
    local b, week = ns.pvePart(db, "thanked"), ns.resetWeekStart(G.rsNow())
    if not b.week then b.week = week; if not force then return end end
    if b.week == week and not force then return end
    b.week = week
    local best = ns.bestHelpers(db, week - ns.WEEK, 3)
    if #best > 0 then return G.alert("helpers", "Last week's best helpers: " .. ns.helperWords(best) .. ". The guild thanks them") end
end
function G.rsStandRows(rows)
    if not G.rsOn("helpinghand") then return end
    local week = ns.resetWeekStart(G.rsNow())
    local best, last = ns.bestHelpers(db, week, 3), ns.bestHelpers(db, week - ns.WEEK, 3)
    rows[#rows+1] = "Helping hand this week. " .. ns.weekReset("helpinghand", G.rsNow())
    if #best == 0 then rows[#rows+1] = "  Nobody yet" end
    for i, h in ipairs(best) do rows[#rows+1] = ("  %d. %s - %d"):format(i, safeText(h.name), h.n) end
    if #last > 0 then rows[#rows+1] = "  Thanks for last week: " .. safeText(ns.helperWords(last)) end
    rows[#rows+1] = ""
end

-- Who can use this: gear in your bags that your class has no use for. ----------------------------------------------------
function G.rsBags()
    if G.practice then return G.practice.bags or {} end
    if G.rsBagList and time() - G.rsBagAt < 20 then return G.rsBagList end
    local out = {}
    G.rsBagList, G.rsBagAt = out, time()
    local slots, info = C_Container and C_Container.GetContainerNumSlots, C_Container and C_Container.GetContainerItemInfo
    local instant, full = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant, C_Item and C_Item.GetItemInfo or GetItemInfo
    if not (slots and info and instant and full) then return out end
    for bag = 0, 4 do
        local ok, count = pcall(slots, bag)
        for slot = 1, ok and tonumber(count) or 0 do
            local okItem, x = pcall(info, bag, slot)
            if okItem and type(x) == "table" and x.itemID and x.isBound == false and (tonumber(x.quality) or 0) >= 2 then
                local okI, _, _, _, equip, _, class, sub = pcall(instant, x.itemID)
                if okI and (class == 2 or class == 4) and equip and equip ~= "" then
                    local okF, name, _, _, _, level = pcall(full, x.hyperlink or x.itemID)
                    if okF and type(name) == "string" and G.readable(name) then out[#out+1] = {name = name, id = x.itemID, link = x.hyperlink, class = class, sub = sub, slot = equip, level = tonumber(level) or 0} end
                end
            end
        end
    end
    return out
end
-- {{item, who}}: what you cannot use, with the guildmates online who can.
function G.rsFound()
    local out, class, seen = {}, G.rsMyClass(), {}
    if not (G.rsOn("wantedgear") and class) then return out end
    for _, x in ipairs(G.rsBags()) do
        if not seen[x.name] and ns.classEver(class, x) == false then
            seen[x.name] = true
            local who = ns.whoCanUse(db, roster, me, x)
            if #who > 0 then out[#out+1] = {item = x, who = who} end
        end
    end
    return out
end
function G.rsWhoBox()
    assert(G.rsOn("wantedgear"), G.pveOffLine("wantedgear"))
    G.rsBagAt = 0
    G.pveBox({key = "whouse", title = "Who can use this", line = function() return G.rsHeld() and "Whispers are held in here. Open this again outside" or "Gear in your bags that is not for your class. You choose who hears of it" end, rows = function()
        assert(G.rsOn("wantedgear"), "off")
        local out, held = {}, G.rsHeld()
        for _, f in ipairs(G.rsFound()) do
            out[#out+1] = {text = f.item.name .. (f.item.level > 0 and ", from level " .. f.item.level or ""), color = {.92, .75, .35}}
            for i, p in ipairs(f.who) do
                local told = G.rsTold and G.rsTold[f.item.name .. p.name]
                if i <= 5 then out[#out+1] = {text = ("    %s, %s %d%s"):format(p.name, tostring(p.class or "?"), p.level, p.wants and ", wants it" or ""), buttons = not held and {{told and "Whispered" or "Whisper", function() return G.rsWhisper(f.item, p) end}} or nil} end
            end
        end
        if #out == 0 then out[1] = {text = "Nothing in your bags that a guildmate online can use"} end
        return out
    end})
end
-- Where the game holds chat, there is no button to press.
function G.rsHeld() return not G.practice and G.holdGuild() end
function G.rsWhisper(item, p)
    assert(not G.rsHeld(), "Whispers are held in here. Try again outside")
    G.rsTold = G.rsTold or {}
    assert(not G.rsTold[item.name .. p.name], p.name .. " has been whispered about " .. item.name)
    local text = ("I found %s and cannot use it. Do you want it?"):format(item.link or "[" .. item.name .. "]")
    if G.practice then
        G.rsTold[item.name .. p.name] = true
        return "In the real game this whispers " .. p.name .. ": " .. text
    end
    assert(G.sendChat(text, "WHISPER", nil, G.wowTarget(p.full or p.name) or ns.characterName(p.full or p.name)), "Chat is not available right now")
    G.rsTold[item.name .. p.name] = true
    return "Whispered " .. p.name .. " about " .. item.name
end

-- Dungeon mastery ------------------------------------------------------------------------------------------------------
function ns.masteryRose(d, place, rank)
    if d ~= db or not G.rsOn("mastery") then return end
    G.alert("mastery", ("Dungeon mastery: %s is now %s, %s"):format(place, rank.name, ns.plural(ns.masteryBook(db)[place].n, "clear")), {subject = place .. rank.name})
    G.rsDraw()
end
function G.rsMasteryHeard(info) if info.what == "new" then G.rsDraw() end end
-- The guild's counts are told once a day by whoever knows the most.
function G.rsMasteryShare()
    local list = ns.masteryText(db)
    if #list > 0 then G.pvePost("udl.mastery", {list = list}) end
end

-- The Current run tracker, the end of a run and the clock. ---------------------------------------------------------------
function G.rsTrackRows(add)
    local a = db and ns.runs(db).active
    if not a then return end
    local h = G.rsHelp()
    if h then
        local souls = G.soulsOn() and G.rsHelpLeft() > 0 and ns.pveNum(db, "helpsouls") or 0
        add({"You help " .. G.rsNames(h.who, 2) .. (h.paid and ": done" or souls > 0 and ": " .. ns.plural(souls, "Soul") or ""), "gold"})
    end
    if G.rsOn("wantedgear") then
        if G.rsWaitRule() then
            for i, w in ipairs(G.rsWaits()) do if i <= 3 then add({ns.waitLine(w, true)}) end end
        else
            local n = 0
            for _, w in ipairs(ns.wants(db)) do
                if w.place == ns.placeKey(a.place) and n < 2 then n = n + 1; add({"Wanted: " .. w.name}) end
            end
        end
        local found = #G.rsFound()
        if found > 0 then add({"Others can use " .. ns.plural(found, "item"), nil, "rswho", "See"}) end
    end
end
function G.rsRunOver(a)
    if ns.wantRun(db, a.place, a.bosses) > 0 then G.rsDirty = time() end
end
function G.rsTick()
    if not (db and db.ui and me and roster and G.rsRow()) then return end
    local now = time()
    G.rsBorn = G.rsBorn or now
    if G.rsFillAt and now >= G.rsFillAt then G.rsFillAt = nil; if G.boxIs("wantedgear") then G.boxFill() end end
    if G.practice then return end
    if (G.rsLookAt or 0) < now - 10 then
        G.rsLookAt = now
        G.rsHelp()
        if G.rsOn("wantedgear") then G.rsBagLook() end
    end
    if G.instanceKind() or not courier then return end
    if G.rsDirty and now - G.rsDirty >= 3 then G.rsShare()
    elseif not G.rsOn("wantedgear") then
        local old = ns.pvePart(db, "wanted")[ns.shortName(me)]
        if old and #old.list > 0 then G.rsShare() end
    end
    if ns.pvePart(db, "helpsync").due then pcall(G.rsHelpSync) end
    if G.rsOn("helpinghand") then
        G.rsHelpSend()
        if now - G.rsBorn >= 120 then G.rsThanks() end
    end
end

-- Practice -------------------------------------------------------------------------------------------------------------
function G.practiceWanted()
    local P, step, n = G.practiceStep("wanted", ns.PRACTICE_WANTED, G.rsOn("wantedgear"), "Wanted gear")
    if not P then return false, step end
    local place, line = "Blackrock Depths", nil
    local boss = ns.DUNGEON_BOSSES[place].final
    local mate = ns.practiceMate(P.as.name)
    local other = P.as.name == "Mournel" and "Ashgrave" or "Mournel"
    local blade = {name = "Practice Blade", place = place, boss = boss}
    if step ~= "mark" and not ns.wantFind(db, blade.name) then ns.wantAdd(db, blade, G.rsNow()) end
    local function hear(who, runs) G.practiceHear(who, "udl.wanted", {items = ns.wantsText({{name = "Practice Blade", place = place, boss = boss, runs = runs}, {name = "Practice Ring", place = "Scholomance", runs = 1}}), at = G.rsNow() + n}) end
    if step == "mark" then
        ns.pve(db).wants, ns.pve(db).wanted, P.reasons = {}, {}, nil
        G.rsWantSave(blade)
        G.rsShare()
        G.rsWantBox()
        line = "Practice Blade is marked. Add your own: shift-click an item or type a name, then pick the dungeon and the boss"
    elseif step == "guild" then
        G.boxHide("wantedgear")
        hear(mate, 1); hear(other, 6)
        P.reasons = {[place] = {{key = "quests", text = "2 quests in your log", n = 2}, {key = "keys", text = "step 2 of 5 for a key", n = 1}}}
        G.rsOpen = nil
        G.openView("runs")
        line = "two guildmates marked gear too. Dungeons and raids lists your reasons for each dungeon, and the one that helps the most"
    elseif step == "run" then
        for _ = 1, 3 do ns.wantRun(db, place, {boss}) end
        G.rsShare()
        G.openView("runs")
        line = "three runs in which its boss fell without it. Your count says 3 runs"
    elseif step == "agree" then
        if G.rlRaidRule() then P.steps.wanted.n = n - 1; return false, G.practiceSay("a practice raid with its own loot rule is on. Type /bl practice end, then start again") end
        P.party = {mate, other}
        hear(mate, 1); hear(other, 6)
        G.groupReset()
        ns.runs(db).active = nil
        ns.runStart(db, G.serverNow() - 600, place, "party", P.party)
        G.ltRule(ns.WAIT_RULE)
        G.ltHeard(ns.lootText("agree", 1, ns.WAIT_RULE), mate); G.ltHeard(ns.lootText("agree", 2, ns.WAIT_RULE), other)
        line = "you picked Longest wait goes first and both agree. The Current run tracker shows who waited how long"
    elseif step == "roll" then
        if not ns.runs(db).active then ns.runStart(db, G.serverNow() - 600, place, "party", P.party or {mate, other}) end
        P.party = P.party or {mate, other}
        if not G.rsWaitRule() then G.ltRule(ns.WAIT_RULE) end
        ns.runBoss(db, boss, G.serverNow())
        G.ltShow(20)
        line = "the boss fell. The rule and the counts stand on your screen for 20 seconds. You roll yourself, the addon hands out nothing"
    else
        G.ltHide()
        G.rsGot(blade.name)
        ns.runs(db).active, P.party = nil, nil
        G.groupReset()
        line = "you got the blade. It left your list by itself"
    end
    G.groupDraw()
    if frame and frame:IsShown() then refresh() end
    return G.practiceTold("wanted", n, #ns.PRACTICE_WANTED, line)
end
function G.practiceWhoUse()
    local P, step, n = G.practiceStep("whouse", {"bags"}, G.rsOn("wantedgear"), "Wanted gear")
    if not P then return false, step end
    P.bags = {{name = "Practice Robe", class = 4, sub = 1, slot = "INVTYPE_CHEST", level = 55}, {name = "Practice Boots", class = 4, sub = 2, slot = "INVTYPE_FEET", level = 55},
        {name = "Practice Shield", class = 4, sub = 6, slot = "INVTYPE_SHIELD", level = 55}}
    G.rsTold = nil
    G.practiceHear(ns.practiceMate(P.as.name), "udl.wanted", {items = {"0~Practice Shield~Scholomance~~2"}, at = G.rsNow() + 20})
    G.rsWhoBox()
    return G.practiceTold("whouse", n, 1, "sample gear lies in your bags. The box names who can use what your class cannot. Whisper sends nothing in practice")
end
function G.practiceHelping()
    local P, step, n = G.practiceStep("helping", ns.PRACTICE_HELPING, G.rsOn("helpinghand"), "Helping hand")
    if not P then return false, step end
    local place, line = "Deadmines", nil
    local mate = ns.practiceMate(P.as.name)
    if step == "join" or step == "boss" and not ns.runs(db).active then
        P.party, P.reasons = {mate}, nil
        ns.unfinTick(db, place)
        ns.pve(db).wants, ns.pve(db).wanted = {}, {}
        ns.unfinBook(db).members[mate] = {at = time(), list = {[place] = {total = 7, no = {[7] = true}}}}
        ns.runs(db).active = nil
        ns.runStart(db, G.serverNow() - 900, place, "party", P.party)
        G.rsHelp()
        line = ("you have no reason to run the Deadmines, and %s has a boss left. The Current run tracker says so"):format(mate)
    end
    if step == "boss" then
        local before = ns.souls(db).held
        local final = ns.DUNGEON_BOSSES[place].final
        ns.runBoss(db, final, G.serverNow())
        G.rsBoss(final)
        db.ui.standings = true
        G.rsHelpSend()
        line = ("the last boss is down: %s for helping. %d a day at most"):format(ns.plural(ns.souls(db).held - before, "Soul"), ns.pveNum(db, "helpday"))
    elseif step == "week" then
        ns.runs(db).active, P.party = nil, nil
        local now = G.rsNow()
        for i, who in ipairs({mate, "Bonewick", "Bonewick"}) do
            G.practiceHear(who, "udl.helped", {place = place, who = {"Ashgrave"}, start = now - ns.WEEK - i * 5000, at = now - ns.WEEK, show = 1})
        end
        G.rsThanks(true)
        G.openView("standings")
        line = "the week turned. The best helpers are thanked once, and the Leaderboard names them"
    end
    G.groupDraw()
    if frame and frame:IsShown() then refresh() end
    return G.practiceTold("helping", n, #ns.PRACTICE_HELPING, line)
end
function G.practiceMastery()
    local P, step, n = G.practiceStep("mastery", ns.PRACTICE_MASTERY, G.rsOn("mastery"), "Dungeon mastery")
    if not P then return false, step end
    local place, line = "Deadmines", nil
    local mate, final = ns.practiceMate(P.as.name), ns.DUNGEON_BOSSES.Deadmines.final
    local function run(i)
        local now = G.serverNow()
        local r = {by = mate, place = place, kind = "party", minutes = 45, deaths = 0, bosses = {final}, with = {me}, start = now - i * 7200}
        ns.receiveRun(db, r, mate, roster, now)
        r.by, r.with = me, {mate}
        ns.receiveRun(db, r, me, roster, now)
    end
    if step == "clears" or (ns.masteryBook(db)[place] or {n = 0}).n ~= 4 then
        db.guildRuns, ns.pve(db).mastery = {}, {seeded = true}
        for i = 5, 2, -1 do run(i) end
        line = "the guild cleared the Deadmines four times. Dungeons and raids shows its rank and the next one"
    end
    if step == "rank" then
        run(1)
        line = "the fifth clear makes it Skull. It earns no Favor and is not a guild rank"
    end
    G.openView("runs")
    return G.practiceTold("mastery", n, #ns.PRACTICE_MASTERY, line)
end
function G.practicePlaytime()
    local P, step, n = G.practiceStep("playtime", ns.PRACTICE_PLAYTIME, G.rsOn(ns.TONIGHT), "Tonight's pick")
    if not P then return false, step end
    local mate, line = ns.practiceMate(P.as.name), nil
    db.guildRuns = {}
    if step == "few" then line = "you have 60 minutes. The guild has no runs yet, so Time to play says it does not know"
    else
        for p, minutes in pairs({Scholomance = 55, Stratholme = 75}) do
            for i = 1, ns.USUAL_RUNS do
                db.guildRuns[#db.guildRuns+1] = {place = p, by = mate, minutes = minutes, deaths = 0, bosses = {G.rsLast(p)}, with = {me}, start = time() - i * 86400, seen = time()}
            end
        end
        line = "three runs each of two dungeons. Scholomance fits in 60 minutes and Stratholme does not"
    end
    db.ui.rsTime = 60
    G.openView("runs")
    return G.practiceTold("playtime", n, #ns.PRACTICE_PLAYTIME, line)
end
function G.rsLast(place) local d = ns.DUNGEON_BOSSES[place]; return d.final or d.wings[#d.wings].final end
