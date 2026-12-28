-- Writes down everything one member sees on a screen, in the order the game paints it, for tools/draw-addon.py to draw.
-- Run it through that script: python3 tools/draw-addon.py Officer warroom out.png. It checks nothing itself.
local who, rank, screen, widths, extra = ...
PAGESWAIT = true
local file = assert(io.open("tests/addon/panel.lua")):read("*a")
file = file:sub(1, assert(file:find('local vigil, morth, rumor = newClient', 1, true)) - 1)
local function swap(a, b)
    local i, j = file:find(a, 1, true)
    assert(i, "the panel test still has: " .. a)
    file = file:sub(1, i - 1) .. b .. file:sub(j + 1)
end
WIDE = dofile(widths)
swap(file:match('ui = {startSet = "old", features = {[^}]*}}'), "ui = nil")
-- The guild of the panel test has no Initiate. Ash is one, for every script that starts here.
if who == "Ash" then swap("local guild = {\n", "local guild = {\n    {name = \"Ash-Forever\", rank = \"Initiate\", index = 4, online = true},\n"); swap("local classes = {", "local classes = {Ash = \"MAGE\", ") end
-- Setters the stand-in game ignores are kept, and each widget learns its place in the paint order.
swap("            if small then return nil end\n            return noop", [[
            if small then return nil end
            if key == "SetScrollChild" then return function(self, child)
                rawset(child, "scrollIn", self)
                if #(rawget(child, "points") or {}) == 0 then rawset(child, "points", {{"TOPLEFT", self, "TOPLEFT", 0, 0}}) end
            end end
            if key == "SetVerticalScroll" then return function(self, v) for _, k in ipairs(rawget(self, "kids") or {}) do if rawget(k, "scrollIn") == self then rawset(k, "points", {{"TOPLEFT", self, "TOPLEFT", 0, v}}) end end end end
            if KEEP[key] then return function(self, ...) rawset(self, "k" .. key, {...}) end end
            if key == "GetVertexColor" then return function(self) return unpack(rawget(self, "color") or {1, 1, 1, 1}) end end
            if key == "GetStringWidth" or key == "GetUnboundedStringWidth" then return function(self) return TEXTWIDTH(self, self.text) end end
            return noop]])
swap("function methods:SetVertexColor(r, g, b) rawset(self, \"color\", {r, g, b}) end", "function methods:SetVertexColor(r, g, b, a) rawset(self, \"color\", {r, g, b, a}) end")
swap("function methods:CreateTexture() local t = widget(\"Texture\");", "function methods:CreateTexture(_, layer, _, sub) local t = widget(\"Texture\"); rawset(t, \"layer\", layer); rawset(t, \"sub\", sub); local tx = rawget(self, \"texs\") or {}; rawset(self, \"texs\", tx); tx[#tx+1] = t;")
swap("function methods:CreateFontString()\n            local f = widget(\"FontString\");", "function methods:CreateFontString(_, layer, font)\n            local f = widget(\"FontString\"); rawset(f, \"layer\", layer); rawset(f, \"fontObject\", font);")
-- fit.lua measures thousands of places at once, so it may keep each answer while nothing moves.
swap("    rectOf = function(w)\n", "    local rect0\n    rectOf = function(w) if not RCACHE then return rect0(w) end local m = RCACHE[w]; if not m then m = {rect0(w)}; RCACHE[w] = m end return m[1], m[2], m[3], m[4] end\n    rect0 = function(w)\n")
swap("local w = widget(kind, name); rawset(w, \"parentFrame\", parent)", "local w = widget(kind, name); rawset(w, \"parentFrame\", parent); rawset(w, \"template\", TEMPLATE)")
swap("env.CreateFrame = function(kind, name, parent)", "env.CreateFrame = function(kind, name, parent, TEMPLATE)")
-- The game's red button comes with three pieces, which the addon hides and redraws.
swap("type(parent) == \"table\" then local kids", "TEMPLATE == \"UIPanelButtonTemplate\" or TEMPLATE == \"InputBoxTemplate\" then for _, k in ipairs({\"Left\", \"Middle\", \"Right\"}) do rawset(w, k, widget(\"Texture\")) end end\n        if type(parent) == \"table\" then local kids")
swap("width = math.min(#tostring(w.text or \"\") * 6, 2000)", "width = TEXTWIDTH(w, w.text)")
swap("        local n = 0\n        for line in (text .. \"\\n\"):gmatch", "        if rawget(w, \"kSetWordWrap\") and rawget(w, \"kSetWordWrap\")[1] == false then width = nil end\n        local n = 0\n        for line in (text .. \"\\n\"):gmatch")
swap("local chars = #line:gsub(\"|c%x%x%x%x%x%x%x%x\", \"\"):gsub(\"|r\", \"\")", "local chars = (TEXTWIDTH(w, line) - 1) / 6")
swap("height = textLines(w, rawget(w, \"sizedW\") and w.width or nil) * 14", "height = textLines(w, width) * (FONTOF(w)[2] * 1.2)")
swap("function methods:GetObjectType()", "function methods:GetParent() local p = rawget(self, \"parentFrame\"); if type(p) == \"table\" then return p end return self.parent end\n        function methods:GetObjectType()")
swap("function methods:SetPoint(...)", "function methods:GetFontString() if self.kind ~= \"Button\" then return nil end local f = rawget(self, \"udlWords\") or widget(\"FontString\"); rawset(self, \"udlWords\", f); f.text = self.text; return f end\n        function methods:SetPoint(...)")
swap("function methods:GetStringHeight() return 14 end", "function methods:GetStringHeight() local l, r = nil, nil; if rectOf then l, r = rectOf(self) end; return LINES(self, self.text, l and (r - l) or self.width) * FONTOF(self)[2] * 1.2 end")
function LINES(w, text, width)
    local n = 0
    local ww = rawget(w, "kSetWordWrap")
    if ww and ww[1] == false then return select(2, tostring(text or ""):gsub("\n", "")) + 1 end
    for line in (tostring(text or "") .. "\n"):gmatch("(.-)\n") do n = n + math.max(1, math.ceil((TEXTWIDTH(w, line) - 1) / math.max(1, width or 1))) end
    local most = rawget(w, "kSetMaxLines")
    return most and tonumber(most[1]) and tonumber(most[1]) > 0 and math.min(n, most[1]) or n
end
-- A width of 0 means as wide as its words.
swap("function methods:SetWidth(v) self.width = v; rawset(self, \"sizedW\", true) end", "function methods:SetWidth(v) self.width = v; rawset(self, \"sizedW\", (v or 0) > 0 or nil) end")
KEEP = {}
for _, k in ipairs({"EnableMouse", "SetAlpha", "SetTexCoord", "SetJustifyH", "SetJustifyV", "SetDrawLayer", "SetFrameLevel", "SetFrameStrata", "SetTextColor", "SetColorTexture", "SetScale", "SetSpacing", "SetWordWrap", "SetMaxLines", "SetTextInsets", "Disable", "Enable", "SetEnabled", "SetGradient", "SetBlendMode", "SetNormalFontObject"}) do KEEP[k] = true end
OBJ = {GameFontHighlight = 12, GameFontNormal = 12, GameFontHighlightSmall = 10, GameFontNormalSmall = 10, GameFontNormalLarge = 16, GameFontNormalHuge = 20, GameFontDisable = 12, GameFontDisableSmall = 10, GameFontHighlightLarge = 16}
for k, v in pairs({Normal = 12, NormalSmall = 10, NormalLarge = 16, Highlight = 12, HighlightSmall = 10, Disable = 12, DisableSmall = 10, Chat = 14, Number = 16}) do OBJ["UDLFont" .. k] = v end
function FONTOF(w)
    local p, s = rawget(w, "fontPath"), rawget(w, "fontSize")
    if p then return {p, s} end
    local o = rawget(w, "fontObject")
    if type(o) == "table" then o = o.name end
    if tostring(o):find("^UDLFont") or w.kind == "Button" then
        -- FONTSET (fitsweep.lua, FONTS=): the text styles follow the member's font choice. Website is Crimson Pro. The game's own
        -- fonts and the three sets made of them have no width table, so the stand-in for the game's font measures them.
        local set = FONTSET
        if set == "Website" then return {"Crimson", (OBJ[o] or 12) + 1 + (LOOKSTEP and LOOKSTEP() or 0), o} end
        if set == "Game" then return {"game", (OBJ[o] or 12) + (LOOKSTEP and LOOKSTEP() or 0), o} end
        if set == "Clean" or set == "Classic" or set == "Gothic" then return {"game", (OBJ[o] or 12) + 1 + (LOOKSTEP and LOOKSTEP() or 0), o} end
        return {"Alegreya", (OBJ[o] or 12) + 1 + (LOOKSTEP and LOOKSTEP() or 0), o}
    end
    return {"game", OBJ[o] or 12, o}
end
-- The color a text shows in: its own, or that of its style. The addon's styles have theirs in Fonts.xml.
FONTCOLOR = {}
for name, r, g, b in assert(io.open("addon/UDLBlackLedger/Fonts.xml")):read("*a"):gmatch('<Font name="(%w+)"[^>]*>%s*<Color r="([%d.]+)" g="([%d.]+)" b="([%d.]+)"') do FONTCOLOR[name] = {tonumber(r), tonumber(g), tonumber(b), 1} end
function TEXTCOLOR(w, object)
    local own = rawget(w, "kSetTextColor")
    if own and not object then return own end
    local o = object or rawget(w, "fontObject") or (w.kind == "Button" and "GameFontNormal")
    if type(o) == "table" then o = o.name end
    o = tostring(o or "")
    return FONTCOLOR[o] or o:find("Disable") and {.5, .5, .5, 1} or o:find("Normal") and not o:find("Number") and {1, .82, 0, 1} or {1, 1, 1, 1}
end
function TEXTWIDTH(w, text)
    local f = FONTOF(w)
    local t = WIDE[f[1]:match("Cinzel") or f[1]:match("Crimson") or f[1]:match("Metamorphous") or f[1]:match("Alegreya") or "game"]
    text = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cnIQ%d+:", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", "[]"):gsub("||", "|")
    local most = 0
    for line in (text .. "\n"):gmatch("(.-)\n") do
        local n = 0
        for i = 1, #line do n = n + (t[line:byte(i)] or .5) end
        most = math.max(most, n * f[2] * (FITWIDE or 1))
    end
    return most + 1
end
local newClient = assert(loadstring(file .. "\nreturn newClient", "=draw"))()
local c = newClient(who)
local G, ns, pe, env = c.ns.panel, c.ns, c.ns.panelEnv, c.env
LOOKSTEP = G.textStep   -- the text styles follow Text size, which the stand-in fonts do not
env.SlashCmdList.UDLBLACKLEDGER()
if rank then pcall(env.SlashCmdList.UDLBLACKLEDGER, "practice " .. rank) end
env.geometry = true
G.lookCached = nil   -- the look was worked out before the harness chose its skin
if extra and extra ~= "" then assert(loadstring("local c, G, ns, pe, env = ...\n" .. extra))(c, G, ns, pe, env) end
if screen ~= "" then G.openView(screen) end
for _ = 1, 3 do for _, t in ipairs(env.tickers) do pcall(t) end end
if screen ~= "" then G.openView(screen) end
pcall(G.layout); pcall(pe.refresh)
if AFTER then AFTER(c, G, ns, pe, env) end

local STRATA = {BACKGROUND = 0, LOW = 1, MEDIUM = 2, HIGH = 3, DIALOG = 4, FULLSCREEN = 5, FULLSCREEN_DIALOG = 6, TOOLTIP = 7}
local LAYER = {BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3, HIGHLIGHT = 4}
local out, seq = {}, 0
local function rect(w) local l, r = w:GetLeft(), w:GetRight(); if not l then return nil end return l, w:GetTop(), r, w:GetBottom() end
local function esc(s) return (s:gsub("[%c\"\\]", function(ch) return ("\\u%04x"):format(ch:byte()) end)) end
local function num(v) return type(v) == "number" and ("%.3f"):format(v) or "null" end
local function add(o)
    local p = {}
    for k, v in pairs(o) do
        local s
        if type(v) == "table" then local a = {}; for i = 1, #v do a[i] = num(v[i]) end; s = "[" .. table.concat(a, ",") .. "]"
        elseif type(v) == "number" then s = num(v) elseif type(v) == "boolean" then s = tostring(v) else s = '"' .. esc(tostring(v)) .. '"' end
        p[#p+1] = '"' .. k .. '":' .. s
    end
    out[#out+1] = "{" .. table.concat(p, ",") .. "}"
end
local function visit(f, strata, level, alpha, clip)
    if not f.shown then return end
    local s = rawget(f, "kSetFrameStrata"); strata = s and STRATA[s[1]] or strata
    local lv = rawget(f, "kSetFrameLevel"); level = lv and tonumber(lv[1]) or level
    local a = rawget(f, "kSetAlpha"); alpha = alpha * (a and tonumber(a[1]) or 1)
    seq = seq + 1
    local function key(layer, sub) return {strata, level, seq, LAYER[layer or "ARTWORK"] or 2, tonumber(sub) or 0} end
    local l, t, r, b = rect(f)
    if l and (f.kind == "EditBox" or f.kind == "CheckButton" or f.kind == "Button" or f.kind == "Slider") then
        add({what = f.kind, order = key("BACKGROUND", -9), box = {l, t, r, b}, text = f.text or "", template = tostring(rawget(f, "template") or ""), alpha = alpha, clip = clip, checked = f.checked and true or false, skinned = rawget(f, "udlFill") ~= nil or rawget(f, "udlSkinned") == true, light = rawget(f, "kSetNormalFontObject") ~= nil, switch = type(rawget(f, "udlSwitch")) == "table" and f.udlSwitch.on or false})
    end
    for _, x in ipairs(rawget(f, "texs") or {}) do
        local d = rawget(x, "kSetDrawLayer")
        local layer, sub = d and d[1] or rawget(x, "layer"), d and d[2] or rawget(x, "sub")
        if x.shown and layer ~= "HIGHLIGHT" then
            local xl, xt, xr, xb = rect(x)
            local xa = rawget(x, "kSetAlpha")
            local ct = rawget(x, "kSetColorTexture")
            local tc = rawget(x, "kSetTexCoord")
            if xl then add({what = "tex", order = key(layer, sub), box = {xl, xt, xr, xb}, path = tostring(rawget(x, "texturePath") or (ct and "solid" or "")), color = ct or rawget(x, "color") or {1, 1, 1, 1}, coord = tc or {0, 1, 0, 1}, alpha = alpha * (xa and tonumber(xa[1]) or 1), clip = clip}) end
        end
    end
    if l and f.kind == "Button" and type(f.text) == "string" and f.text ~= "" then
        local face = rawget(f, "kSetNormalFontObject")
        add({what = "words", order = key("OVERLAY", 0), box = {l, t, r, b}, text = f.text, size = FONTOF(f)[2], color = TEXTCOLOR(f, face and face[1] or "GameFontNormal"), alpha = alpha, clip = clip, light = rawget(f, "kSetNormalFontObject") ~= nil, switch = type(rawget(f, "udlSwitch")) == "table" and f.udlSwitch.on or false})
    end
    for _, x in ipairs(rawget(f, "regs") or {}) do
        local xa = rawget(x, "kSetAlpha")
        if x.shown and x.text ~= "" then
            local xl, xt, xr, xb = rect(x)
            local font = FONTOF(x)
            local jh, jv = rawget(x, "kSetJustifyH"), rawget(x, "kSetJustifyV")
            local ww = rawget(x, "kSetWordWrap")
            if xl then add({what = "text", order = key(rawget(x, "layer") or "OVERLAY", 0), box = {xl, xt, xr, xb}, text = x.text, font = font[1], size = font[2], obj = tostring(font[3] or ""), color = TEXTCOLOR(x), h = jh and jh[1] or "CENTER", v = jv and jv[1] or "MIDDLE", wrap = not (ww and ww[1] == false), alpha = alpha * (xa and tonumber(xa[1]) or 1), clip = clip}) end
        end
    end
    for _, k in ipairs(rawget(f, "kids") or {}) do
        local inside = clip
        if rawget(k, "scrollIn") and l then inside = {l, t, r, b} end
        visit(k, strata, level + 1, alpha, inside)
    end
end
do local l, t, r, b = rect(env.UDLBlackLedgerFrame); add({what = "window", order = {0}, box = {l, t, r, b}, alpha = 0}) end
for _, f in ipairs(env.frames) do
    if f.kind ~= "Texture" and f.kind ~= "FontString" then
        local p = rawget(f, "parentFrame")
        if (p == nil or p == env.UIParent) and f ~= env.UIParent and f ~= env.WorldMapFrame and f ~= env.Minimap then visit(f, 2, 1, 1, nil) end
    end
end
io.write("[" .. table.concat(out, ",\n") .. "]")
