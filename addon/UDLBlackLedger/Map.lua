-- The guild map: class-colored dots for guild members on the world map, the zone map (the small battlefield
-- map), the minimap and battleground maps. The game tells an addon where only group members are, so each
-- member's addon shares its own position with the guild, on a prefix of its own, at most every 10 seconds.
-- Inside dungeons and raids the game hides every position, so there the addon only says which instance.
-- Sharing is on unless a member turns it off.
local _, ns = ...

-- The client looks up mixins in its direct caller's environment. Keep the
-- call here, outside panelEnv, and do not tail-call the game function.
local function invoke(fn, ...)
    local a, b = fn(...)
    if issecretvalue and (issecretvalue(a) or issecretvalue(b)) then return nil end
    return a, b, true
end

-- The third result distinguishes a successful empty read (no waypoint)
-- from an unavailable API. Never overwrite a pin we could not read.
function ns.gameObject(fn, ...)
    if not fn then return nil end
    local ok, a, b, read = pcall(invoke, fn, ...)
    if ok then return a, b, read end
    return nil
end

local function xy(pos)
    if pos.GetXY then local x, y = pos:GetXY(); return x, y end
    return pos.x, pos.y
end

function ns.mapXY(pos)
    if (issecretvalue and issecretvalue(pos)) or not pos then return nil end
    local x, y = ns.gameObject(xy, pos)
    if type(x) == "number" and type(y) == "number" then return x, y end
    return nil
end

function ns.mapWorld(get, vector, id, x, y)
    local v
    if vector then v = ns.gameObject(vector, x, y) else v = {x = x, y = y} end
    if v then return ns.gameObject(get, id, v) end
    return nil
end

function ns.setMapPin(pin)
    local point = ns.gameObject(UiMapPoint and UiMapPoint.CreateFromCoordinates, pin.mapID, pin.x, pin.y)
    if not point then return nil end
    local ok, set = pcall(C_Map.SetUserWaypoint, point)
    return ok and set ~= false or nil
end

ns.POS_PREFIX = "UDLBLPOS"
ns.POS_EVERY = 10      -- seconds between position messages while moving
ns.POS_HEARTBEAT = 30  -- seconds between messages while standing still
ns.POS_EXPIRE = 90     -- a member's dot goes after this long without word

-- Minimap view diameter in yards at each zoom level (the game's fixed values).
ns.MINIMAP_YARDS = {
    indoor = {[0] = 300, [1] = 240, [2] = 180, [3] = 120, [4] = 80, [5] = 50},
    outdoor = {[0] = 466 + 2 / 3, [1] = 400, [2] = 333 + 1 / 3, [3] = 266 + 2 / 3, [4] = 200, [5] = 133 + 1 / 3},
}

-- Messages: "P:map:x:y:class:level" (x and y in ten-thousandths), "I:instance:class:level", "O" (stopped sharing).
function ns.encodePosition(p)
    if not p then return "O" end
    local class, level = tostring(p.class or ""):gsub("[^%u]", ""), math.floor(tonumber(p.level) or 0)
    if p.mapID and p.x and p.y then
        return ("P:%d:%d:%d:%s:%d"):format(p.mapID, math.floor(p.x * 10000 + 0.5), math.floor(p.y * 10000 + 0.5), class, level)
    elseif p.instance then
        return ("I:%s:%s:%d"):format(tostring(p.instance):gsub("[:\r\n]", ""):sub(1, 60), class, level)
    end
    return "O"
end

function ns.decodePosition(text)
    if text == "O" then return {off = true} end
    local m, x, y, class, level = tostring(text):match("^P:(%d+):(%d+):(%d+):(%u*):(%d+)$")
    if m then
        x, y = tonumber(x) / 10000, tonumber(y) / 10000
        if x > 1 or y > 1 then return nil end
        return {mapID = tonumber(m), x = x, y = y, class = class, level = tonumber(level)}
    end
    local instance, c2, l2 = tostring(text):match("^I:([^:]+):(%u*):(%d+)$")
    if instance then return {instance = instance, class = c2, level = tonumber(l2)} end
end

-- api: the game functions this needs, so tests can stand in for them.
function ns.newGuildMap(api)
    local gm = {revision = 0, members = {}, last = nil, lastAt = 0}

    -- All writers, including temporary calls and practice, share this path.
    -- A repeated position renews its lifetime without repainting the map.
    function gm.setMember(name, p)
        local old = gm.members[name]
        if not old and not p then return end
        if old and p and old.mapID == p.mapID and old.x == p.x and old.y == p.y
            and old.level == p.level and old.class == p.class and old.instance == p.instance then
            old.at = p.at
            return
        end
        gm.members[name] = p
        gm.revision = gm.revision + 1
    end

    -- Keep a guild member's message. Only guild members; never this character.
    function gm.receive(text, sender, me, roster, now)
        if issecretvalue and (issecretvalue(text) or issecretvalue(sender)) then return false end
        local m, name = ns.rosterEntry(roster, sender)
        if not m or m.self or ns.sameName(name, me) or ns.sameName(ns.shortName(sender), me) then return false end
        local p = ns.decodePosition(text)
        if not p then return false end
        p.at = now
        if p.off then p = nil end
        gm.setMember(name, p)
        return true
    end

    function gm.expire(now)
        for name, p in pairs(gm.members) do
            if now - p.at > ns.POS_EXPIRE then gm.setMember(name, nil) end
        end
    end

    -- Where this character is: a map position, or the instance whose positions the game hides.
    function gm.myPosition()
        local class = select(2, api.UnitClass("player"))
        local level = api.UnitLevel("player")
        local mapID = ns.gameObject(api.GetBestMapForUnit, "player")
        local pos = mapID and ns.gameObject(api.GetPlayerMapPosition, mapID, "player")
        local x, y = ns.mapXY(pos)
        if mapID and x and y and (x > 0 or y > 0) then return {mapID = mapID, x = x, y = y, class = class, level = level} end
        local inInstance = api.IsInInstance()
        if inInstance then return {instance = (api.GetInstanceInfo()), class = class, level = level} end
        return nil
    end

    -- The message to send now, or nil: when the position changed and 10 seconds passed, or every 30 seconds.
    function gm.toSend(sharing, now)
        if not sharing then
            if gm.last and gm.last ~= "O" then gm.last, gm.lastAt = "O", now; return "O" end
            return nil
        end
        local text = ns.encodePosition(gm.myPosition())
        local due = (text ~= gm.last and now - gm.lastAt >= ns.POS_EVERY) or now - gm.lastAt >= ns.POS_HEARTBEAT
        if due then gm.last, gm.lastAt = text, now; return text end
    end

    -- A member's position on another map, through world coordinates; nil if not on that map.
    function gm.onMap(p, mapID)
        if not (p and p.mapID) then return nil end
        if p.mapID == mapID then return p.x, p.y end
        local continent, world = ns.mapWorld(api.GetWorldPosFromMapPos, api.vector, p.mapID, p.x, p.y)
        if not (continent and world) then return nil end
        local _, pos = ns.gameObject(api.GetMapPosFromWorldPos, continent, world, mapID)
        local x, y = ns.mapXY(pos)
        if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then return x, y end
    end

    -- Where a member's dot goes on the minimap, in minimap pixels from its center, or nil if off its edge.
    -- The player's map and position, the map's size in yards, the view diameter in yards, the minimap's
    -- size in pixels and, when the minimap rotates, the player's facing.
    function gm.minimapOffset(p, mapID, px, py, mapWidth, mapHeight, diameter, pixels, facing)
        local x, y = gm.onMap(p, mapID)
        if not x then return nil end
        -- Map x grows east and y grows south. Facing is measured counterclockwise from north; a rotating
        -- minimap turns the world by minus that, so what the player faces points up.
        local east, north = (x - px) * mapWidth, -(y - py) * mapHeight
        if facing then
            local c, s = math.cos(facing), math.sin(facing)
            east, north = east * c + north * s, -east * s + north * c
        end
        local scale = pixels / diameter
        local dx, dy = east * scale, north * scale
        if math.sqrt(dx * dx + dy * dy) > pixels / 2 then return nil end
        return dx, dy
    end

    -- Who is inside which dungeon or raid.
    function gm.instances()
        local by = {}
        for name, p in pairs(gm.members) do
            if p.instance then
                by[p.instance] = by[p.instance] or {}
                table.insert(by[p.instance], name)
            end
        end
        for _, list in pairs(by) do table.sort(list) end
        return by
    end

    return gm
end

ns.MARK_WORDS = {killed = "Killed", attacked = "Attacked", wraith = "Wraith"}
-- Drawing. Each map gets an overlay of small class-colored dots with the member's name on mouseover.
-- Every call is guarded: a map this client lacks is simply skipped.
function ns.newMapPainter(gm, api)
    local painter = {sets = {}}
    local function color(class)
        if class == "UDL_CALL" then if ns.hue then return ns.hue("bad", 1, 0.12, 0.08) end return 1, 0.12, 0.08 end
        local c = api.classColors and api.classColors[class]
        if c then return c.r, c.g, c.b end
        return 0.8, 0.8, 0.8
    end
    local function dotSet(key, parent, size)
        local set = painter.sets[key]
        if not set then
            set = {parent = parent, dots = {}, size = size}
            painter.sets[key] = set
        end
        return set
    end
    local function dot(set, i)
        local d = set.dots[i]
        if not d then
            d = api.CreateFrame("Frame", nil, set.parent)
            d:SetSize(set.size, set.size)
            d:SetFrameLevel((set.parent.GetFrameLevel and set.parent:GetFrameLevel() or 1) + 20)
            d.texture = d:CreateTexture(nil, "OVERLAY")
            d.texture:SetAllPoints(d)
            d.texture:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
            d:EnableMouse(true)
            d:SetScript("OnEnter", function(self)
                if api.GameTooltip then
                    api.GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    api.GameTooltip:SetText(ns.streamText and ns.streamText(self.label or "") or self.label or "", ns.goldText())
                    api.GameTooltip:Show()
                end
            end)
            d:SetScript("OnLeave", function() if api.GameTooltip then api.GameTooltip:Hide() end end)
            -- A click on a member's pin sets a waypoint to them (TomTom when installed).
            d:SetScript("OnMouseUp", function(self) if self.pin and api.onPinClick then api.onPinClick(self.pin) end end)
            d.nameText = d:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            d.nameText:SetPoint("LEFT", d, "RIGHT", 2, 0)
            set.dots[i] = d
        end
        return d
    end
    -- A pin's look: the class icon when chosen and known, else a class-colored dot.
    local ICONS, MASK = "Interface\\WorldStateFrame\\Icons-Classes", "Interface\\CharacterFrame\\TempPortraitAlphaMask"
    local function paint(d, class)
        local all = type(api.classCoords) == "function" and api.classCoords() or api.classCoords
        local coords = api.classIcons and api.classIcons() and type(all) == "table" and class and all[class]
        if coords then
            d.texture:SetTexture(ICONS)
            d.texture:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
            d.texture:SetVertexColor(1, 1, 1)
        else
            d.texture:SetTexture(MASK)
            d.texture:SetTexCoord(0, 1, 0, 1)
            d.texture:SetVertexColor(color(class))
        end
    end
    painter.paint = paint
    -- Only a completed pass is reusable. Include the viewport and display
    -- options as well as the guild positions. A failed library call retries.
    local function unchanged(set, ...)
        local icons = api.classIcons and api.classIcons()
        local stream = ns.stream and ns.stream.on
        local same = set.valid and set.revision == gm.revision and set.members == gm.members
            and set.icons == icons and set.stream == stream
        set.revision, set.members, set.icons, set.stream = gm.revision, gm.members, icons, stream
        for i = 1, select("#", ...) do
            local value = select(i, ...)
            if set[i] ~= value then same = false; set[i] = value end
        end
        set.valid = same
        return same
    end
    local function pin(d, name, p)
        local t = d.pin or {}
        t.name, t.mapID, t.x, t.y = name, p.mapID, p.x, p.y
        d.pin = t
    end
    local function finish(set, used)
        set.valid = nil
        for i = used + 1, #set.dots do set.dots[i]:Hide() end
    end

    -- A map canvas: the world map, or the small zone map.
    function painter.canvas(key, mapFrame, size)
        if not (mapFrame and mapFrame.IsShown and mapFrame:IsShown() and mapFrame.GetCanvas and mapFrame.GetMapID) then
            local set = painter.sets[key]
            if set then finish(set, 0) end
            return 0
        end
        local canvas = mapFrame:GetCanvas()
        local mapID = mapFrame:GetMapID()
        local set = dotSet(key, canvas, size)
        set.size = size
        local names = api.showNames and api.showNames()
        local width, height = canvas:GetWidth(), canvas:GetHeight()
        if unchanged(set, canvas, size, names, width, height, mapID) then return set.used end
        local used = 0
        for name, p in pairs(gm.members) do
            local x, y = gm.onMap(p, mapID)
            if x then
                used = used + 1
                local d = dot(set, used)
                d:ClearAllPoints()
                d:SetPoint("CENTER", canvas, "TOPLEFT", x * width, -y * height)
                paint(d, p.class)
                pin(d, name, p)
                d.label = name .. (p.level and p.level > 0 and (" (" .. p.level .. ")") or "")
                d:SetSize(size, size)
                d.nameText:SetText(names and (ns.streamText and ns.streamText(name) or name) or "")
                d:Show()
            end
        end
        finish(set, used)
        set.valid, set.used = true, used
        return used
    end

    -- Marks that are not members (the gank map): red for a death, orange for an attack, a tooltip each.
    function painter.marks(key, mapFrame, marks, size)
        if not (mapFrame and mapFrame.IsShown and mapFrame:IsShown() and mapFrame.GetCanvas and mapFrame.GetMapID) then
            local set = painter.sets[key]
            if set then finish(set, 0) end
            return 0
        end
        local canvas = mapFrame:GetCanvas()
        local mapID = mapFrame:GetMapID()
        local set = dotSet(key, canvas, size)
        local width, height = canvas:GetWidth(), canvas:GetHeight()
        local list = marks or {}
        local listLen = #list
        local pal = ns.paletteNow or false
        local stream = (ns.stream and ns.stream.on) or false
        local snap = set.mSnap
        if not snap then snap = {}; set.mSnap = snap end
        local same = set.valid and snap[1] == canvas and snap[2] == mapID and snap[3] == size
            and snap[4] == width and snap[5] == height and snap[6] == pal
            and snap[7] == stream and snap[8] == listLen
        snap[1], snap[2], snap[3], snap[4], snap[5], snap[6], snap[7], snap[8] =
            canvas, mapID, size, width, height, pal, stream, listLen
        local idx = 8
        for i = 1, listLen do
            local m = list[i]
            local c = m.color
            local c1, c2, c3 = c and c[1] or false, c and c[2] or false, c and c[3] or false
            local v1, v2, v3, v4 = m.mapID or false, m.x or false, m.y or false, m.kind or false
            local v5, v6, v7 = m.label or false, m.tag or false, m.tagAlways or false
            local v8, v9 = m.enemy or false, m.at or false
            if same then
                if snap[idx + 1] ~= v1 or snap[idx + 2] ~= v2 or snap[idx + 3] ~= v3 or snap[idx + 4] ~= v4
                    or snap[idx + 5] ~= v5 or snap[idx + 6] ~= v6 or snap[idx + 7] ~= v7
                    or snap[idx + 8] ~= c1 or snap[idx + 9] ~= c2 or snap[idx + 10] ~= c3
                    or snap[idx + 11] ~= v8 or snap[idx + 12] ~= v9 then
                    same = false
                end
            end
            snap[idx + 1], snap[idx + 2], snap[idx + 3], snap[idx + 4] = v1, v2, v3, v4
            snap[idx + 5], snap[idx + 6], snap[idx + 7] = v5, v6, v7
            snap[idx + 8], snap[idx + 9], snap[idx + 10] = c1, c2, c3
            snap[idx + 11], snap[idx + 12] = v8, v9
            idx = idx + 12
        end
        if same then return set.used end
        local used = 0
        for _, m in ipairs(list) do
            if used >= 200 then break end
            local x, y = gm.onMap(m, mapID)
            if x then
                used = used + 1
                local d = dot(set, used)
                d:ClearAllPoints()
                d:SetPoint("CENTER", canvas, "TOPLEFT", x * width, -y * height)
                d:SetSize(size, size)
                paint(d, nil)
                if m.color then d.texture:SetVertexColor(m.color[1], m.color[2], m.color[3])
                elseif m.kind == "killed" then d.texture:SetVertexColor(ns.hue("bad", 0.85, 0.08, 0.06))
                elseif m.kind == "wraith" then d.texture:SetVertexColor(0.72, 0.84, 1) else d.texture:SetVertexColor(ns.hue("warn", 1, 0.55, 0.1)) end
                if m.color then
                    local t = d.pinBuf or {}
                    t.name, t.mapID, t.x, t.y = m.label, m.mapID, m.x, m.y
                    d.pinBuf, d.pin = t, t
                else
                    d.pin = nil
                end
                d.label = m.label or (ns.gankLabel and ns.gankLabel(m)) or ""
                -- A short word beside the mark: always where a color was the only sign, else with a color blind palette.
                local tag = m.tag or m.kind and ns.MARK_WORDS[m.kind]
                d.nameText:SetText(tag and (m.tagAlways or ns.paletteNow) and tag or "")
                d:Show()
            end
        end
        finish(set, used)
        set.valid, set.used = true, used
        return used
    end

    function painter.minimap(minimap, show, size)
        local set = dotSet("minimap", minimap, size or 8)
        set.size = size or 8
        if not (show and minimap) then finish(set, 0); return 0 end
        local mapID = ns.gameObject(api.GetBestMapForUnit, "player")
        local pos = mapID and ns.gameObject(api.GetPlayerMapPosition, mapID, "player")
        local px, py = ns.mapXY(pos)
        if not px then finish(set, 0); return 0 end
        local w, h = ns.gameObject(api.GetMapWorldSize, mapID)
        if not (w and h and w > 0) then finish(set, 0); return 0 end
        local indoors = api.IsIndoors and api.IsIndoors()
        local diameter = ns.MINIMAP_YARDS[indoors and "indoor" or "outdoor"][minimap:GetZoom()] or 400
        local facing = api.rotating and api.rotating() and api.GetPlayerFacing and api.GetPlayerFacing() or nil
        if unchanged(set, minimap, size, mapID, px, py, w, h, diameter, facing, minimap:GetWidth()) then return set.used end
        local used = 0
        for name, p in pairs(gm.members) do
            local dx, dy = gm.minimapOffset(p, mapID, px, py, w, h, diameter, minimap:GetWidth(), facing)
            if dx then
                used = used + 1
                local d = dot(set, used)
                d:ClearAllPoints()
                d:SetPoint("CENTER", minimap, "CENTER", dx, dy)
                d:SetSize(set.size, set.size)
                paint(d, p.class)
                pin(d, name, p)
                d.label = name
                d.nameText:SetText("")
                d:Show()
            end
        end
        finish(set, used)
        set.valid, set.used = true, used
        return used
    end
    -- When another map addon has loaded HereBeDragons, hand it the dots: it places them on the world map
    -- and the minimap (rotation, zoom and edges included), and every addon using it shares those maps.
    -- A library can fail after registering some dots. Remove only this
    -- painter's entries and hide its frames even when removal itself fails.
    function painter.clearHbd(pins)
        painter.valid = nil
        pcall(function() pins:RemoveAllWorldMapIcons(painter) end)
        pcall(function() pins:RemoveAllMinimapIcons(painter) end)
        if painter.sets["hbd-world"] then finish(painter.sets["hbd-world"], 0) end
        if painter.sets["hbd-minimap"] then finish(painter.sets["hbd-minimap"], 0) end
    end
    function painter.hbd(pins, show, size, skipMinimap)
        if not pins.AddWorldMapIconMap or not (skipMinimap or pins.AddMinimapIconMap) then return false end
        local showFlag = show and true or false
        if not showFlag and painter.valid and painter[1] == pins and painter[2] == false then return 0 end
        local labels = api.showNames and api.showNames()
        if unchanged(painter, pins, showFlag, size, skipMinimap, labels,
            pins.AddWorldMapIconMap, pins.AddMinimapIconMap,
            pins.RemoveAllWorldMapIcons, pins.RemoveAllMinimapIcons) then return painter.used end
        if pins:RemoveAllWorldMapIcons(painter) == false then return false end
        if pins:RemoveAllMinimapIcons(painter) == false then return false end
        local world = dotSet("hbd-world", api.UIParent, size)
        local mini = dotSet("hbd-minimap", api.UIParent, math.max(6, size - 2))
        world.size, mini.size = size, math.max(6, size - 2)
        if not showFlag then finish(world, 0); finish(mini, 0); painter.valid, painter.used = true, 0; return 0 end
        local names = api.showNames and api.showNames()
        local used, attempted = 0, 0
        for name, p in pairs(gm.members) do
            if p.mapID and p.x and p.y then
                attempted = attempted + 1
                local slot = used + 1
                local d, m = dot(world, slot), dot(mini, slot)
                for j = 1, 2 do
                    local f = j == 1 and d or m
                    f:SetSize(f == d and world.size or mini.size, f == d and world.size or mini.size)
                    paint(f, p.class)
                    pin(f, name, p)
                    f.label = name .. (p.level and p.level > 0 and (" (" .. p.level .. ")") or "")
                end
                d.nameText:SetText(names and (ns.streamText and ns.streamText(name) or name) or "")
                m.nameText:SetText("")
                local wok = pins:AddWorldMapIconMap(painter, d, p.mapID, p.x, p.y, api.HBD_SHOW_WORLD or 3)
                local mok = (wok ~= false) and (skipMinimap or pins:AddMinimapIconMap(painter, m, p.mapID, p.x, p.y, false, false) ~= false)
                if wok ~= false and mok then
                    used = slot
                else
                    d:Hide(); m:Hide()
                end
            end
        end
        if attempted > 0 and used == 0 then
            finish(world, 0)
            finish(mini, 0)
            painter.valid = nil
            return false
        end
        finish(world, used)
        finish(mini, skipMinimap and 0 or used)
        painter.valid, painter.used = true, used
        return used
    end
    return painter
end
