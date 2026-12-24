local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: Hands-free (0.196.0, HandsFree.lua). Function definitions only. See PanelStart.lua.
function G.handsOn() return db ~= nil and db.ui ~= nil and me ~= nil and G.featureOn("handsfree") or false end

-- The list on the Waiting for you tracker. {key, title, open, till}, oldest first. It lasts until you log out.
function G.handsDraw() if G.drawTracker then pcall(G.drawTracker, "waiting") end end
function G.handsNow()
    local now, out = time(), {}
    for _, x in ipairs(G.hands or {}) do if x.till > now then out[#out+1] = x end end
    G.hands = out
    return out
end
-- title: only the question with that title, as two strangers may each have one.
function G.handsDrop(key, title)
    local list = G.handsNow()
    for i = #list, 1, -1 do if list[i].key == key and (not title or list[i].title == title) then table.remove(list, i); G.handsDraw() end end
end
-- open: a function that shows the box, and gives back nothing when it could not.
function G.handsAdd(key, title, open, keep)
    if key == "wipe" or key == "pace" then G.handsDrop(key) else G.handsDrop(key, title) end
    local list = G.handsNow()
    if #list == 0 and (G.handsTold or 0) < time() - 600 then G.handsTold = nil end
    G.handsCount = (G.handsCount or 0) + 1
    if #list >= ns.HANDS_MOST then table.remove(list, 1) end
    list[#list+1] = {key = key, id = key .. "#" .. G.handsCount, title = title, open = open, till = time() + (keep or ns.HANDS_KEEP)}
    local t = db.ui.trackers and db.ui.trackers.waiting
    if not (t and t.shown) and not G.handsTold then
        G.handsTold = time()
        print("|cffbb9a6eBlack Ledger:|r a question waits for you, no hurry. /bl waiting opens it.")
    end
    G.handsDraw()
    return list[#list]
end
function G.handsOpen(key)
    local list, x = G.handsNow(), nil
    for _, y in ipairs(list) do if not x and (not key or y.key == key or y.id == key) then x = y end end
    assert(x, "Nothing waits for you")
    assert(not G.inCombat, "Wait until the fight is over")
    local ok, box = pcall(x.open)
    assert(not ok or box, "Another box is open. Answer or close it first")
    for i = #G.handsNow(), 1, -1 do if G.hands[i] == x then table.remove(G.hands, i) end end
    G.handsDraw()
    if not ok then error(box, 0) end
    return ""
end
function G.handsRows(out)
    for _, x in ipairs(G.handsNow()) do out[#out+1] = {safeText(x.title), "gold", x.id, "Open"} end
    return out
end

-- The Reaping starts with the first quest or kill of the day.
function G.handsReap(kind)
    local now = G.serverNow()
    if not G.handsOn() or not G.reapOn() or (kind ~= "quest" and kind ~= "kill") or ns.pveNum(db, "reap-" .. kind) <= 0 then return end
    G.reapCheck()
    local b = ns.reaping(db)
    if b.now or b.day == ns.dayKey(now) then return end
    ns.reapStart(db, now).auto = true
    G.reapDraw()
end
-- First time here? Asked when your records hold no run and the dungeon suits your level. Records can be missing, so only you
-- say yes (0.197.0). Your no is kept for that dungeon.
function G.handsFirst()
    if not (G.handsOn() and G.featureOn("firstrun")) then return end
    local a, b = ns.runs(db).active, G.groupBook()
    if not a or b.done or b.myFirst or b.handsFirst == a.start or #(a.bosses or {}) > 0 or not ns.DUNGEON_BOSSES[ns.placeKey(a.place)] then return end
    if not ns.medalWorth(a.place, G.mdLevel()) or #G.groupGuildmates() == 0 and not (G.practice and G.practice.party) then return end
    local place, no = ns.placeKey(a.place), ns.pvePart(db, "firstno")
    if no[place] or not ns.firstOK(db, me, {kind = "here", place = place}, a.start - 60, true) then return end
    b.handsFirst = a.start
    G.askOne({key = "firsttime", title = "First time in " .. place .. "?", line = "Yes earns your group Souls at the last boss", buttons = {
        {"Yes", function() local said = b.myFirst and "Ticked already" or G.firstTick("here"); G.askDone("firsttime"); return said end},
        {"No", function() no[place] = true; G.askDone("firsttime"); return "Not asked here again" end}}})
end

function G.practiceHands()
    local P, step, n = G.practiceStep("handsfree", ns.PRACTICE_HANDS, G.handsOn(), "Hands-free")
    if not P then return false, step end
    local now, before, line = G.serverNow(), ns.souls(db).held, nil
    local function got() return ns.plural(ns.souls(db).held - before, "Soul") end
    if step == "mission" then
        P.miZone = G.zoneName() ~= "" and G.zoneName() or "Arathi Highlands"
        ns.pvePart(db, "paid").mission = nil
        ns.missionClear(db)
        G.miAdd("hold", P.miZone)
        for i = 1, ns.missionNeed(db, "strike") do G.miAdd("strike", P.miZone, "Practice" .. ("abcdefgh"):sub(i, i)) end
        line = "you picked no mission. A minute of Hold and every kill of Strike counted, and Strike paid " .. got()
        G.openView("warroom")
    elseif step == "goal" then
        ns.pvePart(db, "paid").matchgoal = nil
        local g = ns.matchGoal(db)
        g.pick, g.run = nil, nil
        ns.matchSecond(db, "Warsong Gulch", now).fight = 300
        G.mgTell(ns.matchOver(db, {kb = 0, hk = 30, deaths = 9}, now, true))
        g.run = nil
        line = "you picked no goal, and the match met one: " .. ns.matchText(db, "honor") .. ". It paid " .. got()
    elseif step == "reaping" then
        local b = ns.reaping(db)
        b.now, b.day = nil, nil
        G.handsReap("quest")
        ns.reapDeed(db, "quest", "practicehands" .. now, now)
        G.reapDraw()
        line = "your first quest of the day started The Reaping. The score is on its tracker"
    elseif step == "list" then
        G.askOne({key = "handsample", title = "Word of thanks", line = "Practice: thank one person", buttons = {
            {"Thank them", function() G.askDone("handsample"); return "Nobody hears it, this is practice" end}, {"Not now", function() G.askDone("handsample"); return "Nothing was sent" end}}})
        line = "a question waits on Waiting for you. No box opened"
    else
        G.handsOpen(G.hands and G.hands[1] and G.hands[1].key == "handsample" and "handsample" or nil)
        line = "you opened it when it suited you"
    end
    if frame and frame:IsShown() then refresh() end
    return G.practiceTold("handsfree", n, #ns.PRACTICE_HANDS, line)
end
