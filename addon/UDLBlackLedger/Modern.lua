local addonName, ns = ...

-- The Modern skin (0.232.0): the final look the owner approved on December 25, 2026 (design/final-look).
-- This file holds its sizes, colors and art names. PanelModern.lua draws with them.
-- The game draws no round corners or fades from code, so each is a picture in Media\Modern
-- (tools/build-modern-art.py). Only calls the addon already uses: SetTexture, SetTexCoord and SetVertexColor.
ns.MODERN_ART = "Interface\\AddOns\\UDLBlackLedger\\Media\\Modern\\"
ns.MODERN = {
    width = 736, height = 484,   -- never taller than 500
    corner = 16,
    bar = 62,                    -- the title bar
    tabsTop = 69, tabHeight = 24, tabGap = 4, tabPad = 12,
    top = 101,                   -- where the list of screens and the open screen begin
    foot = 26,                   -- the room under them, for the one message line
    listX = 10, listWidth = 150, rowHeight = 21, rowGap = 2,
    gap = 12,                    -- between the list and the screen
    ring = 48, emblem = 37, round = 28,
}
-- The UDL palette of the design. Crimson is 6B0301 here, as the design gives it.
ns.MODERN_COLORS = {
    ground = {.051, .047, .043}, panel = {.110, .098, .086}, control = {.145, .129, .110},
    divider = {.255, .200, .149}, border = {.510, .376, .235}, text = {.910, .851, .757},
    muted = {.769, .702, .596}, gold = {.847, .773, .655}, crimson = {.420, .012, .004}, soft = {.204, .071, .063},
}
-- The icons of Media\Modern\Icons, four to a row.
ns.MODERN_ICONS = {home = 0, mypath = 1, guild = 2, pvp = 3, pve = 4, order = 5, council = 6, settings = 7, search = 8, close = 9, calendar = 10, help = 11}
function ns.modernIcon(name)
    local i = ns.MODERN_ICONS[name]
    if not i then return nil end
    local col, row = i % 4, math.floor(i / 4)
    return col / 4, (col + 1) / 4, row / 4, (row + 1) / 4
end

-- The window's edge runs gold, bronze, dark, bronze, gold from the top left corner to the bottom right.
-- t: how far along that line a point is, from 0 to 1.
function ns.modernEdgeAt(x, y, width, height) return (x + y) / (width + height) end
ns.MODERN_RAMP = {{0, "gold"}, {.16, "border"}, {.5, "divider"}, {.84, "border"}, {1, "gold"}}
function ns.modernRamp(t)
    t = math.max(0, math.min(1, t))
    local C, R = ns.MODERN_COLORS, ns.MODERN_RAMP
    for i = 2, #R do
        if t <= R[i][1] then
            local a, b = C[R[i - 1][2]], C[R[i][2]]
            local k = (t - R[i - 1][1]) / (R[i][1] - R[i - 1][1])
            return a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k
        end
    end
    local g = C.gold
    return g[1], g[2], g[3]
end

-- The four corners of the edge: which quarter of Media\\Modern\\EdgeRing each one is.
ns.MODERN_CORNERS = {tl = {point = "TOPLEFT", col = 0, row = 0}, tr = {point = "TOPRIGHT", col = 1, row = 0},
    bl = {point = "BOTTOMLEFT", col = 0, row = 1}, br = {point = "BOTTOMRIGHT", col = 1, row = 1}}

-- The tabs share the row evenly. Returns each tab's width.
function ns.modernTabWidth(count, width)
    local M = ns.MODERN
    if count < 1 then return 0 end
    return math.floor((width - M.tabPad * 2 - M.tabGap * (count - 1)) / count)
end

-- Home's list on the left: Home, then the member's pinned screens that they can open.
function ns.modernHomeList(pins, canOpen)
    local out = {{key = "home"}}
    for _, key in ipairs(pins or {}) do if canOpen(key) then out[#out+1] = {key = key, view = true} end end
    return out
end
