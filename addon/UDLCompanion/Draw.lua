-- Draws routes as lines: on the world map's canvas, and on the minimap clipped to its edge
-- (round or square), turning with it when the minimap rotates.
local _, ns = ...

-- Minimap view diameter in yards at each zoom level (the game's fixed values).
ns.MINIMAP_YARDS = {
    indoor = {[0] = 300, [1] = 240, [2] = 180, [3] = 120, [4] = 80, [5] = 50},
    outdoor = {[0] = 466 + 2 / 3, [1] = 400, [2] = 333 + 1 / 3, [3] = 266 + 2 / 3, [4] = 200, [5] = 133 + 1 / 3},
}

-- A route's legs as segments in map fractions: {x1, y1, x2, y2}.
function ns.routeSegments(route)
    local pts, segs = route.points, {}
    local n = #pts
    if n < 2 then return segs end
    for i = 1, n - 1 do segs[#segs + 1] = {pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y} end
    if route.loop ~= false and n > 2 then segs[#segs + 1] = {pts[n].x, pts[n].y, pts[1].x, pts[1].y} end
    return segs
end

-- A map point to minimap pixels from the center. Map x grows east and y south; facing is
-- counterclockwise from north, and a rotating minimap turns the world so the facing points up.
function ns.toMinimap(x, y, px, py, mapW, mapH, scale, facing)
    local east, north = (x - px) * mapW, -(y - py) * mapH
    if facing then
        local c, s = math.cos(facing), math.sin(facing)
        east, north = east * c + north * s, -east * s + north * c
    end
    return east * scale, north * scale
end

-- Clip a segment to a circle of radius r around the origin. Returns the clipped ends or nil.
function ns.clipCircle(x1, y1, x2, y2, r)
    local dx, dy = x2 - x1, y2 - y1
    local a = dx * dx + dy * dy
    local in1, in2 = x1 * x1 + y1 * y1 <= r * r, x2 * x2 + y2 * y2 <= r * r
    if in1 and in2 then return x1, y1, x2, y2 end
    if a == 0 then return nil end
    local b = 2 * (x1 * dx + y1 * dy)
    local c = x1 * x1 + y1 * y1 - r * r
    local disc = b * b - 4 * a * c
    if disc <= 0 then return nil end
    local sq = math.sqrt(disc)
    local t1, t2 = (-b - sq) / (2 * a), (-b + sq) / (2 * a)
    t1, t2 = math.max(0, t1), math.min(1, t2)
    if t1 >= t2 then return nil end
    return x1 + t1 * dx, y1 + t1 * dy, x1 + t2 * dx, y1 + t2 * dy
end

-- Clip a segment to a square of half-size r around the origin (Liang-Barsky).
function ns.clipSquare(x1, y1, x2, y2, r)
    local dx, dy = x2 - x1, y2 - y1
    local t0, t1 = 0, 1
    local p = {-dx, dx, -dy, dy}
    local q = {x1 + r, r - x1, y1 + r, r - y1}
    for i = 1, 4 do
        if p[i] == 0 then
            if q[i] < 0 then return nil end
        else
            local t = q[i] / p[i]
            if p[i] < 0 then if t > t1 then return nil elseif t > t0 then t0 = t end
            else if t < t0 then return nil elseif t < t1 then t1 = t end end
        end
    end
    return x1 + t0 * dx, y1 + t0 * dy, x1 + t1 * dx, y1 + t1 * dy
end

-- A route's legs on the minimap, in pixels from its center, clipped to its edge.
-- view: {px, py, mapW, mapH, diameter, pixels, facing, square}
function ns.minimapSegments(route, view)
    local out = {}
    local scale = view.pixels / view.diameter
    local r = view.pixels / 2
    for _, s in ipairs(ns.routeSegments(route)) do
        local ax, ay = ns.toMinimap(s[1], s[2], view.px, view.py, view.mapW, view.mapH, scale, view.facing)
        local bx, by = ns.toMinimap(s[3], s[4], view.px, view.py, view.mapW, view.mapH, scale, view.facing)
        local cx1, cy1, cx2, cy2
        if view.square then cx1, cy1, cx2, cy2 = ns.clipSquare(ax, ay, bx, by, r)
        else cx1, cy1, cx2, cy2 = ns.clipCircle(ax, ay, bx, by, r) end
        if cx1 then out[#out + 1] = {cx1, cy1, cx2, cy2} end
    end
    return out
end

-- Painter: keeps a pool of line textures on a frame and draws segments with them.
-- api: newLine(parent) -> line object with SetStartPoint, SetEndPoint, SetThickness, SetColorTexture, Show, Hide
function ns.newLinePool(api, parent)
    local pool = {lines = {}, used = 0}
    function pool.begin() pool.used = 0 end
    -- (x1, y1) and (x2, y2) are offsets from the anchor point of the relative frame.
    function pool.line(relative, anchor, x1, y1, x2, y2, thickness, c)
        pool.used = pool.used + 1
        local line = pool.lines[pool.used]
        if not line then line = api.newLine(parent); pool.lines[pool.used] = line end
        line:SetStartPoint(anchor, relative, x1, y1)
        line:SetEndPoint(anchor, relative, x2, y2)
        line:SetThickness(thickness)
        line:SetColorTexture(c.r, c.g, c.b, c.a)
        line:Show()
    end
    function pool.finish()
        for i = pool.used + 1, #pool.lines do pool.lines[i]:Hide() end
    end
    return pool
end
