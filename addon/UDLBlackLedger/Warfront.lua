local _, ns = ...

-- War fronts, from Overlord (December 18, 2026). Written for the Black Ledger from scratch.
-- Overlord Forever (by Troma, all rights reserved) runs world PvP war fronts, guild keeps and outposts. When it is
-- installed, the Black Ledger reads what Overlord already knows, while both run: the current front and its points,
-- and who holds each keep and outpost. It never changes Overlord, never sends on Overlord's channels and copies
-- none of its code. Overlord offers no official interface to other addons, so every read is guarded: a new
-- Overlord version that moves things leaves these screens empty, never broken.

ns.WARFRONT_REALERT = 600        -- seconds between alerts for the same site under attack
ns.WARFRONT_ALERT_FRESH = 900    -- seconds an attack alert stays on the Defend window

local function str(v) return type(v) == "string" and v or "" end
local function trim(v) return (str(v):gsub("^%s+", ""):gsub("%s+$", "")) end
local function sameGuild(a, b) a, b = trim(a):lower(), trim(b):lower(); return a ~= "" and a == b end
ns.sameGuild = sameGuild

-- Is Overlord loaded and ready? O: the Overlord table, if any.
function ns.warfrontReady(O)
    return type(O) == "table" and O.IsInitialized == true
end
function ns.warfrontVersion(O) return type(O) == "table" and str(O.Version) or "" end

-- Every keep and outpost Overlord knows, with who holds it. O: the Overlord table. DB: OverlordDB.
-- Reads the saved state directly and never asks Overlord to create one.
function ns.warfrontSites(O, DB)
    local out = {}
    if type(O) ~= "table" then return out end
    local L = type(O.L) == "table" and O.L or {}
    local states = type(DB) == "table" and type(DB.outposts) == "table" and DB.outposts or {}
    local function add(kind, list)
        if type(list) ~= "table" then return end
        for key, site in pairs(list) do
            local center = type(site) == "table" and site.center
            if type(center) == "table" and tonumber(site.mapID) and tonumber(center[1]) and tonumber(center[2]) then
                local siteKey = str(site.siteKey) ~= "" and site.siteKey or tostring(key)
                local st = type(states[siteKey]) == "table" and states[siteKey] or {}
                local name = str(L[site.displayNameKey])
                if name == "" then name = siteKey:gsub("_", " "):gsub("(%a)([%w]*)", function(a, b) return a:upper() .. b end) end
                local status = str(st.status) ~= "" and st.status or "neutral"
                local holder, faction = "", nil
                if status == "held" then holder, faction = st.ownerGuild, st.ownerFaction
                elseif status == "in_progress" then holder, faction = st.previousOwnerGuild, st.previousOwnerFaction end
                out[#out+1] = {kind = kind, key = siteKey, name = name, mapID = tonumber(site.mapID),
                    x = tonumber(center[1]) / 100, y = tonumber(center[2]) / 100, status = status,
                    holder = trim(holder), faction = str(faction) ~= "" and faction or nil,
                    attacker = status == "in_progress" and trim(st.ownerGuild) or "",
                    capturer = trim(str(st.opOfficialCapturerName) ~= "" and st.opOfficialCapturerName or st.heldCapturerName),
                    contested = st.isContested == true}
            end
        end
    end
    add("keep", O.GuildKeepSites)
    add("outpost", O.OutpostSites)
    table.sort(out, function(a, b) if a.kind ~= b.kind then return a.kind == "keep" end return a.name < b.name end)
    return out
end

-- A changed or temporarily unreadable Overlord is not a list of sites.
-- Keep the last good sample for the next comparison when a poll fails.
function ns.readWarfrontSites(O, DB)
    local ok, sites = pcall(ns.warfrontSites, O, DB)
    if ok and type(sites) == "table" then return sites end
end

-- The current war front and the state of its points: {name, zones = {{name, status, owner}}, held = {Alliance = n, Horde = n}}.
function ns.warfrontFront(O)
    if type(O) ~= "table" or type(O.Fronts) ~= "table" then return nil end
    local F = O.Fronts
    local front = type(F.Registry) == "table" and F.Registry[F.activeFrontId]
    if type(front) ~= "table" then return nil end
    local live = {}
    for _, z in ipairs(type(O.ZoneDatabase) == "table" and O.ZoneDatabase or {}) do
        if type(z) == "table" and z.id then live[z.id] = z end
    end
    local out = {name = str(front.mapName) ~= "" and front.mapName or str(front.id), zones = {}, held = {Alliance = 0, Horde = 0}}
    for _, z in ipairs(type(front.zones) == "table" and front.zones or {}) do
        if type(z) == "table" then
            local l = live[z.id] or z
            local owner = str(l.owner) ~= "" and l.owner or nil
            local status = str(l.status) ~= "" and l.status or "locked"
            out.zones[#out.zones+1] = {name = str(z.name) ~= "" and z.name or str(z.id), status = status, owner = owner, capital = z.isCapital == true}
            if owner and (status == "captured" or status == "held") and out.held[owner] then out.held[owner] = out.held[owner] + 1 end
        end
    end
    return out
end

-- What changed for our guild between two reads of the sites: captured, attacked, lost. prev: the last read,
-- keyed by site key. Returns the events, and the new read keyed by site key.
function ns.warfrontChanges(prev, sites, guild)
    local events, now = {}, {}
    for _, s in ipairs(sites) do
        now[s.key] = s
        local p = prev and prev[s.key]
        local ours = sameGuild(s.holder, guild)
        if prev then
            local wasHeld = p and p.status == "held" and sameGuild(p.holder, guild)
            local wasDefending = p and p.status == "in_progress" and sameGuild(p.holder, guild)
                and (str(s.capturer) == "" or str(s.capturer) == str(p.capturer))
            if s.status == "held" and ours and not wasHeld and not wasDefending then
                events[#events+1] = {kind = "captured", site = s}
            elseif s.status == "in_progress" and ours and not (p and p.status == "in_progress") then
                events[#events+1] = {kind = "attacked", site = s}
            elseif p and sameGuild(p.holder, guild) and not ours then
                events[#events+1] = {kind = "lost", site = s}
            end
        end
    end
    return events, now
end

function ns.warfrontKindName(kind) return kind == "keep" and "guild keep" or "outpost" end
function ns.warfrontLine(s, guild)
    local what = s.name .. " (" .. ns.warfrontKindName(s.kind) .. ")"
    if s.status == "held" then
        return ("%s: held by %s%s"):format(what, s.holder ~= "" and s.holder or "?", s.faction and (", " .. s.faction) or "")
            .. (sameGuild(s.holder, guild) and ". Ours." or "")
    end
    if s.status == "in_progress" then
        if s.holder ~= "" then
            return ("%s: %s's, under attack%s"):format(what, s.holder, s.attacker ~= "" and (" by " .. s.attacker) or "")
        end
        return what .. ": being captured" .. (s.attacker ~= "" and (" by " .. s.attacker) or "")
    end
    return what .. ": nobody holds it"
end

-- Attack alerts travel to the guild, so members without Overlord can answer too.
function ns.buildWarfront(me, s, now)
    return '{"schema":"udl.warfront","version":1,"by":' .. ns.quote(me) .. ',"kind":"attack","key":' .. ns.quote(s.key)
        .. ',"name":' .. ns.quote(s.name) .. ',"site":' .. ns.quote(s.kind) .. ',"mapID":' .. math.floor(tonumber(s.mapID) or 0)
        .. ',"x":' .. string.format("%.4f", tonumber(s.x) or 0) .. ',"y":' .. string.format("%.4f", tonumber(s.y) or 0)
        .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
ns.WARFRONT_ALERTS_MAX = 40
ns.warfrontAlerts = ns.warfrontAlerts or {}
function ns.noteWarfront(alerts, record, now)
    local key, name, mapID, x, y = str(record.key), str(record.name), tonumber(record.mapID), tonumber(record.x), tonumber(record.y)
    if key == "" or name == "" or #key > 60 or #name > 80 or not (mapID and x and y) or x < 0 or x > 1 or y < 0 or y > 1 then return nil, "invalid war front alert" end
    local old = alerts[key]
    if old and now - old.at < ns.WARFRONT_REALERT then return "warfront", nil end
    alerts[key] = {key = key, name = name, kind = record.site == "keep" and "keep" or "outpost", mapID = mapID, x = x, y = y, at = now,
        by = ns.shortName(record.by or "?")}
    local n = 0
    for k, a in pairs(alerts) do
        if type(a) ~= "table" or now - (tonumber(a.at) or 0) > ns.WARFRONT_ALERT_FRESH then
            alerts[k] = nil
        else
            n = n + 1
        end
    end
    if n > ns.WARFRONT_ALERTS_MAX then
        local rows = {}
        for k, a in pairs(alerts) do rows[#rows + 1] = {k = k, at = tonumber(a.at) or 0} end
        table.sort(rows, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.k < b.k end)
        for i = ns.WARFRONT_ALERTS_MAX + 1, #rows do alerts[rows[i].k] = nil end
    end
    return "warfront", alerts[key]
end
function ns.receiveWarfront(record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by or "", sender) then return nil, "a member reports only what they saw" end
    return ns.noteWarfront(ns.warfrontAlerts, record, now)
end
function ns.warfrontActive(alerts, now)
    local out = {}
    for key, a in pairs(alerts) do
        if now - a.at <= ns.WARFRONT_ALERT_FRESH then out[#out+1] = a else alerts[key] = nil end
    end
    table.sort(out, function(a, b) return a.at > b.at end)
    return out
end

-- Sites as map marks, for the Guild Map painter: ours gold, Alliance blue, Horde red, nobody grey.
function ns.warfrontMarks(sites, guild)
    local out = {}
    for _, s in ipairs(sites) do
        local color, tag = {0.6, 0.6, 0.6}, nil
        if sameGuild(s.holder, guild) then color, tag = {1, 0.82, 0.2}, "Ours"
        elseif s.faction == "Alliance" then color, tag = {0.25, 0.5, 1}, "Alliance"
        elseif s.faction == "Horde" then color, tag = {0.9, 0.2, 0.15}, "Horde" end
        out[#out+1] = {mapID = s.mapID, x = s.x, y = s.y, color = color, tag = tag, label = ns.warfrontLine(s, guild)}
    end
    return out
end
