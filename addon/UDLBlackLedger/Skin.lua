local addonName, ns = ...

-- The skin: how the window, its buttons and the trackers are drawn. There is one, Modern (owner decision of December 26, 2026).
-- Each panel is drawn from one small picture cut into nine pieces (Media\Skin), so a panel of any size keeps round corners.
ns.SKIN_ART = "Interface\\AddOns\\UDLBlackLedger\\Media\\Skin\\"
-- The window shell is drawn by PanelModern.lua.
ns.SKINS = {Modern = {line = "Gold edge, crimson wash, round corners", window = 16, card = 9, button = 7, shadow = true, fill = 1, edge = .6}}
-- One accent color marks the chosen tab, the main button and live values. Theme: the skin's own gold.
-- The UDL colours (the overhaul plan, from editions/unified.css). Screens use these and no others.
ns.UDL = {
    ground = {.051, .047, .043},    -- 0D0C0B: the window and the side menu
    panel = {.110, .098, .086},     -- 1C1916: cards and panels
    control = {.145, .129, .110},   -- 25211C: buttons, fields, open tiles
    border = {.510, .376, .235},    -- 82603C: borders
    divider = {.255, .200, .149},   -- 413326: faint dividers and locked edges
    text = {.910, .851, .757},      -- E8D9C1: text
    muted = {.769, .702, .596},     -- C4B398: muted text
    gold = {.847, .773, .655},      -- D8C5A7: headings and gold accents
    crimson = {.420, .012, .004},   -- 6B0301: default main button face
    soft = {.204, .071, .063},      -- 341210: the soft crimson highlight
}
-- Color blind palettes (0.137.0, overhaul stage 7). Three roles carry a meaning: good, warn (careful) and bad (danger).
-- Standard keeps every color as it was. The others were picked with each kind of color blindness simulated, and
-- tests/addon/panel.lua holds them to it. A new color with a meaning goes through ns.hue, ns.hueRgb or ns.hueText,
-- and a word, number or shape beside it says the same thing.
ns.PALETTES = {
    {key = "standard", name = "Standard", line = "Green, amber and red"},
    {key = "redgreen", name = "Red and green", line = "Blue, yellow and orange", good = {.40, .72, 1}, warn = {1, .86, .35}, bad = {.93, .42, .12}},
    {key = "blueyellow", name = "Blue and yellow", line = "Teal, pink and red", good = {.25, .85, .80}, warn = {1, .75, .82}, bad = {1, .32, .30}},
    {key = "mono", name = "Light and dark", line = "Gray, light gray and white", good = {.62, .62, .62}, warn = {.80, .80, .80}, bad = {1, 1, 1}},
}
ns.PALETTE_BY = {}
for _, p in ipairs(ns.PALETTES) do ns.PALETTE_BY[p.key] = p end
-- Sets the palette in use. Returns true when it changed.
function ns.paletteSet(key)
    local p = ns.PALETTE_BY[key or "standard"]
    p = p and p.good and p or nil
    if ns.paletteNow == p then return false end
    ns.paletteNow = p
    return true
end
-- The color for a role: the palette's, or the one given.
function ns.hue(role, r, g, b)
    local c = ns.paletteNow and ns.paletteNow[role]
    if c then return c[1], c[2], c[3] end
    return r, g, b
end
function ns.hueRgb(role, rgb) return ns.paletteNow and ns.paletteNow[role] or rgb end
function ns.hueText(role, hex)
    local c = ns.paletteNow and ns.paletteNow[role]
    if not c then return "|cff" .. hex end
    return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255 + .5), math.floor(c[2] * 255 + .5), math.floor(c[3] * 255 + .5))
end
-- The three roles as words in their colors, for Settings and /bl test palette.
function ns.paletteSample()
    return ns.hueText("good", "7fd17f") .. "good|r, " .. ns.hueText("warn", "ffb840") .. "careful|r, " .. ns.hueText("bad", "ff7366") .. "danger|r"
end
ns.ACCENT_ORDER = {"Theme", "Gold", "Bone", "Crimson"}
-- UDL colours only (the overhaul plan, December 20): heading gold D8C5A7, text bone E8D9C1, banner crimson 5A0301.
ns.ACCENTS = {Gold = {.847, .773, .655}, Bone = {.910, .851, .757}, Crimson = {.353, .012, .004}}
ns.ACCENTS_TEXT = {Gold = ns.ACCENTS.Gold, Bone = ns.ACCENTS.Bone, Crimson = {.910, .420, .380}}

-- One icon set, drawn at one weight: the cells of Media\Skin\Icons, four to a row.
ns.SKIN_ICONS = {close = 0, minimize = 1, gear = 2, help = 3, sliders = 4, list = 5, left = 6, right = 7, search = 8, lock = 9}
function ns.skinIconCoords(name)
    local i = ns.SKIN_ICONS[name]
    if not i then return nil end
    local col, row = i % 4, math.floor(i / 4)
    return col / 4, (col + 1) / 4, row / 4, (row + 1) / 4
end

function ns.skinAccent(ui) return ui and ns.ACCENTS[ui.accent or "Theme"] or nil end
function ns.skinAccentText(ui) return ui and ns.ACCENTS_TEXT[ui.accent or "Theme"] or nil end

-- The skin with the member's own choices worked in. on: the Look choices feature switch. Off: the skin as it comes.
-- What an older version saved for another skin (skin, skinRed) is not read.
function ns.skinChoice(ui, field)
    return type(ui) ~= "table" or ui[field] ~= false
end
function ns.skinOf(ui, on)
    ui = on ~= false and type(ui) == "table" and ui or {}
    local base = ns.SKINS.Modern
    local scale = (tonumber(ui.skinCorner) or 100) / 100
    local function size(v) v = math.floor(v * scale + .5); return v >= 2 and v or 0 end
    ns.skinPlain = ui.skinCards == false
    return {name = "Modern", line = base.line, fill = base.fill, edge = base.edge, art = true, red = true,
        scale = scale, window = base.window, card = size(base.card), button = size(base.button),
        shadow = ui.skinShadow ~= false, motion = ui.skinMotion ~= false,
        cards = ui.skinCards ~= false,   -- 0.141.0: each section of a screen on its own card
        icons = ui.skinIcons ~= false}   -- the small buttons from the icon set, or letters
end

function ns.skinLine(ui, on)
    local active = on ~= false and ui or nil
    local s = ns.skinOf(ui, on)
    return ("Look: corners %d%%, shadow %s, motion %s, accent %s"):format(tonumber(active and active.skinCorner) or 100,
        s.shadow and "on" or "off", s.motion and "on" or "off", active and active.accent or "as designed")
end

-- A box of nine pieces. region: what it covers (a frame or one of its textures).
ns.skinBoxMethods = {}
-- dir: the folder of the picture, Media\\Skin unless given.
function ns.skinBox(owner, region, layer, sub, art, cut, dir)
    local box = {parts = {}, region = region or owner, cut = cut or .25, alpha = 1, shown = false, dir = dir or ns.SKIN_ART, art = art}
    for i = 1, 9 do
        local t = owner:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
        t:SetTexture(box.dir .. art)
        t:Hide()
        box.parts[i] = t
    end
    return setmetatable(box, {__index = ns.skinBoxMethods})
end

-- size: the corner on screen. out: how far past the region it reaches. drop: moved down by this much.
-- square: corners left square, as a string of tl, tr, bl and br.
function ns.skinBoxMethods:Lay(size, out, drop, square)
    local p, r, c = self.parts, self.region, self.cut
    out, drop, square = out or 0, drop or 0, square or ""
    local w, h = r.GetWidth and r:GetWidth() or 0, r.GetHeight and r:GetHeight() or 0
    if type(w) == "number" and w > 0 then size = math.min(size, math.floor((w + out * 2 - 1) / 2)) end
    if type(h) == "number" and h > 0 then size = math.min(size, math.floor((h + out * 2 - 1) / 2)) end
    if size < 1 then size = 1 end
    -- Fresh slices have no anchors to clear on their first layout.
    if self.size then for i = 1, 9 do p[i]:ClearAllPoints() end end
    p[1]:SetPoint("TOPLEFT", r, "TOPLEFT", -out, out - drop)
    p[3]:SetPoint("TOPRIGHT", r, "TOPRIGHT", out, out - drop)
    p[7]:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", -out, -out - drop)
    p[9]:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", out, -out - drop)
    for _, i in ipairs({1, 3, 7, 9}) do p[i]:SetSize(size, size) end
    p[2]:SetPoint("TOPLEFT", p[1], "TOPRIGHT"); p[2]:SetPoint("BOTTOMRIGHT", p[3], "BOTTOMLEFT")
    p[8]:SetPoint("TOPLEFT", p[7], "TOPRIGHT"); p[8]:SetPoint("BOTTOMRIGHT", p[9], "BOTTOMLEFT")
    p[4]:SetPoint("TOPLEFT", p[1], "BOTTOMLEFT"); p[4]:SetPoint("BOTTOMRIGHT", p[7], "TOPRIGHT")
    p[6]:SetPoint("TOPLEFT", p[3], "BOTTOMLEFT"); p[6]:SetPoint("BOTTOMRIGHT", p[9], "TOPRIGHT")
    p[5]:SetPoint("TOPLEFT", p[1], "BOTTOMRIGHT"); p[5]:SetPoint("BOTTOMRIGHT", p[9], "TOPLEFT")
    local cols = {{0, c}, {c, 1 - c}, {1 - c, 1}}
    local names = {[1] = "tl", [3] = "tr", [7] = "bl", [9] = "br"}
    for i = 1, 9 do
        local col, row = (i - 1) % 3 + 1, math.floor((i - 1) / 3) + 1
        -- A square corner is drawn from the middle of the picture, which is solid.
        if names[i] and square:find(names[i], 1, true) then col, row = 2, 2 end
        p[i]:SetTexCoord(cols[col][1], cols[col][2], cols[row][1], cols[row][2])
    end
    self.size = size
end

-- Lays the box out only when something about it changed.
function ns.skinBoxMethods:Fit(size, out, drop, square)
    local key = size .. ":" .. (out or 0) .. ":" .. (drop or 0) .. ":" .. (square or "")
    local r = self.region
    local w, h = r.GetWidth and r:GetWidth() or 0, r.GetHeight and r:GetHeight() or 0
    if self.fit == key and self.width == w and self.height == h then return end
    self.fit, self.width, self.height = key, w, h
    self:Lay(size, out, drop, square)
end

function ns.skinBoxMethods:SetColor(r, g, b, a)
    r, g, b, a = r or 1, g or 1, b or 1, a == nil and 1 or a
    local c = self.color
    -- The same color again is nothing to paint (0.135.0): a redraw sets every row's color, changed or not.
    if c and c[1] == r and c[2] == g and c[3] == b and c[4] == a and self.painted == self:Alpha() then return end
    if not c then c = {}; self.color = c end
    c[1], c[2], c[3], c[4] = r, g, b, a
    self:Paint()
end

-- 0.247.0: a box that is the card behind a section is see-through while Section cards is off.
function ns.skinBoxMethods:Section() self.section = true return self end
function ns.skinBoxMethods:Alpha() return self.section and ns.skinPlain and 0 or self.alpha end

function ns.skinBoxMethods:Paint()
    local c = self.color
    if not c then return end
    self.painted = self:Alpha()
    for i = 1, 9 do self.parts[i]:SetVertexColor(c[1], c[2], c[3], c[4] * self.painted) end
end

function ns.skinBoxMethods:SetShown(shown)
    self.shown = shown and true or false
    local show = self.shown and not self.flatHidden
    if self.drawn == show then return end
    self.drawn = show
    for i = 1, 9 do self.parts[i]:SetShown(show) end
end

-- Another picture in the same nine pieces.
function ns.skinBoxMethods:Art(name)
    if self.art == name then return end
    self.art = name
    for i = 1, 9 do self.parts[i]:SetTexture(self.dir .. name) end
end

-- The box follows a flat texture: its color, and whether it is shown. The flat one is left in place,
-- so every screen keeps painting it as before, and it is what stands where the corner size is none.
function ns.skinMirror(tex, box)
    local color, show, hide, set = tex.SetVertexColor, tex.Show, tex.Hide, tex.SetShown
    -- Hide the flat layer without also hiding its mirror.
    box.flat, box.flatHide, box.flatShow = tex, hide, show
    tex.SetVertexColor = function(self, r, g, b, a) color(self, r, g, b, a); box:SetColor(r, g, b, a) end
    tex.Show = function(self)
        if box.usingArt then hide(self) else show(self) end
        box.flatHidden = nil
        box:SetShown(box.shown)
    end
    tex.Hide = function(self) hide(self); box.flatHidden = true; box:SetShown(box.shown) end
    tex.SetShown = function(self, v) set(self, v and not box.usingArt); box.flatHidden = not v or nil; box:SetShown(box.shown) end
    if tex.GetVertexColor then
        local r, g, b, a = tex:GetVertexColor()
        if type(r) == "number" then box:SetColor(r, g, b, a) end
    end
    if tex.IsShown and tex:IsShown() == false then box.flatHidden = true end
    return box
end

-- Switch the flat texture with its original methods. A fade can restore
-- alpha, but cannot reveal a hidden texture. Respect explicit caller hides.
function ns.skinSwap(box, art)
    box:SetShown(art)
    if not box.flat then return end
    box.usingArt = art
    if art then box.flatHide(box.flat) elseif not box.flatHidden then box.flatShow(box.flat) end
end
