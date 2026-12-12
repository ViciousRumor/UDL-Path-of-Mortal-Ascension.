-- The Black Ledger, when installed: the Companion adds evidence entries to this character's game log
-- (survey finds in zones the guild has not yet confirmed, crafting an item a guildmate needs, and
-- delivering such an item in a trade) and posts gathering runs to the guild Calendar. Members attach
-- log entries to deed evidence themselves; Inner Council judges every deed. Nothing here awards Favor.
local _, ns = ...
local G = ns.G

local ledger = {}
ns.ledgerUI = ledger

function ledger.api()
    local api = UDLBlackLedgerAPI
    if type(api) == "table" and (api.version or 0) >= 1 and api.ready and api.ready() then return api end
end

function ledger.log(kind, detail, data, witnesses)
    local api = ledger.api()
    if not (api and G.db().settings.ledgerLog and detail) then return nil end
    local ok, id = pcall(api.log, kind, detail, data, witnesses)
    if ok then ledger.lastEntry = detail; return id end
end

local function itemName(id)
    local name = C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(id)
    return name or ("item " .. id)
end

-- Survey: this character's new finds while the zone and kind is not yet confirmed.
G.ownFindHooks[#G.ownFindHooks + 1] = function(kind, mapID, coord, rec, new)
    if not new then return end
    local seen = G.store.counts(kind, mapID)
    local detail = ns.surveyLog(kind, G.mapName(mapID), rec.n, seen)
    if detail then ledger.log("gathering", detail, {map = mapID, kind = kind, node = rec.n}) end
end

-- Crafting: a recipe this character knows made an item a guildmate needs.
G.spellHooks[#G.spellHooks + 1] = function(spellID)
    local profs = G.db().profs and G.db().profs[G.me()]
    if not profs then return end
    for _, snap in pairs(profs) do
        for _, r in ipairs(snap.recipes or {}) do
            if r.id == spellID and r.product then
                local needers = {}
                for _, n in ipairs(G.lib.whoNeeds(r.product)) do if not ns.sameName(n, G.me()) then needers[#needers + 1] = n end end
                if #needers > 0 then ledger.log("crafting", ns.craftLog(itemName(r.product), needers), {item = r.product}) end
                return
            end
        end
    end
end

-- Trades: what each side put up, kept when both accept; logged when the game says the trade completed.
local trade = {}
local function tradeItems(linkOf)
    local out = {}
    for i = 1, 6 do
        local link = linkOf and linkOf(i)
        local id = G.readable(link) and link and tonumber(link:match("item:(%d+)"))
        if id then out[#out + 1] = {id = id, name = link:match("%[(.-)%]") or itemName(id)} end
    end
    return out
end
G.listen("TRADE_SHOW", function()
    local partner = UnitName("NPC")
    trade = {partner = G.readable(partner) and partner or nil}
end)
G.listen("TRADE_ACCEPT_UPDATE", function()
    trade.given = tradeItems(GetTradePlayerItemLink)
    trade.received = tradeItems(GetTradeTargetItemLink)
end)
G.listen("TRADE_PLAYER_ITEM_CHANGED", function() trade.given = tradeItems(GetTradePlayerItemLink) end)
G.listen("TRADE_TARGET_ITEM_CHANGED", function() trade.received = tradeItems(GetTradeTargetItemLink) end)
G.listen("UI_INFO_MESSAGE", function(_, message)
    if not (trade.partner and message and ERR_TRADE_COMPLETE and message == ERR_TRADE_COMPLETE) then return end
    local mine = G.db().needs[G.me()]
    for _, e in ipairs(ns.tradeLogs(trade.given, trade.received, trade.partner, G.me(), G.lib.whoNeeds, mine and mine.items)) do
        ledger.log("crafting", e.detail, nil, {e.witness})
    end
    trade = {}
end)

-- A route posted to the guild Calendar as a gathering run, and shared to the route library.
function G.postGatheringRun(route)
    local api = ledger.api()
    if not api then G.say("the Black Ledger is not loaded (or not ready yet); it carries the guild Calendar."); return end
    if #route.points < 2 then G.say("build the route before posting a run."); return end
    local day = tostring(api.realmNow() or ""):sub(1, 10)
    G.textPopup("When? Realm time as YYYY-MM-DD HH:MM", day .. " 20:00", function(when)
        when = tostring(when or ""):gsub("^%s+", ""):gsub("%s+$", "")
        local ok, result = pcall(api.postEvent, {kind = "Other", place = G.mapName(route.map), size = 5,
            title = ("Gathering run: %s"):format(route.name):sub(1, 100), startsAt = when,
            notes = ("Route \"%s\" is in Gathering, Shared routes, in the UDL Companion."):format(route.name)})
        if not ok then G.say(tostring(result):gsub("^.-:%d+: ", "")); return end
        if G.sync then pcall(G.sync.shareBlob, ns.exportRoute(route)) end
        G.say(("posted %s for %s to the guild Calendar, and shared the route."):format(route.name, when))
    end)
end

G.addSettings("Black Ledger", {{"Log survey finds, crafting and deliveries", "ledgerLog"}})
G.checkHooks = G.checkHooks or {}
table.insert(G.checkHooks, function()
    local api = UDLBlackLedgerAPI
    return "Black Ledger: " .. (ledger.api() and ("ready; evidence logging " .. (G.db().settings.ledgerLog and "on" or "off"))
        or (type(api) == "table" and "loaded, not ready yet" or "not loaded")) .. "."
end)
