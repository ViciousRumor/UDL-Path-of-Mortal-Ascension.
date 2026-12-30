-- Synthetic settings changes and fresh login with the saved font choice.
local f = assert(io.open("tests/addon/panel.lua"))
local src = f:read("*a")
f:close()
src = src:sub(1, assert(src:find("local vigil, morth, rumor", 1, true))-1)
src = src:gsub('startSet = "old"', 'fonts = choice, startSet = "old"', 1)
-- A style change can leave a FontString's explicit face in control. Do not
-- depend on the simulator clearing that override for the Game choice.
local clear = 'rawset(self, "fontPath", nil)'
local pos = assert(src:find(clear, 1, true))
src = src:sub(1, pos-1) .. src:sub(pos + #clear)
local function login(choice)
    local c = assert(loadstring("local choice, PAGESWAIT = ..., true\n" .. src .. "return newClient('Rumor')"))(choice)
    c.env.SlashCmdList.UDLBLACKLEDGER()
    local G = c.ns.panel
    G.openView("settings")
    return G, c.ns.panelEnv.db.ui, c.env
end

local function check(G, ui, env, choice, poster)
    assert(ui.fonts == choice)
    local expected = G.FONT_SETS[choice].head or (choice == "Game" and env.GameFontNormal:GetFont() or G.FONT_HEAD)
    local function heading(fs, name)
        local obj = rawget(fs, "fontObject")
        local file = fs:GetFont() or (obj and obj:GetFont())
        assert(file == expected, choice .. " " .. name .. " got " .. tostring(file))
    end
    local count = 0
    for key, b in pairs(G.tabButtons) do
        if b:IsShown() then
            heading(b.title, key)
            if choice ~= "Game" then assert(select(2, b.title:GetFont()) == 11, key .. " size") end
            count = count + 1
        end
    end
    assert(count >= 3)
    heading(G.bannerTitle, "title")
    heading(G.modern.sub, "guild")
    heading(poster.title, "poster")
end
local G, ui, env = login("Guild")
local poster = G.makePoster()
for _, choice in ipairs(G.FONT_ORDER) do
    G.stPicks().Fonts.set(choice)
    G.saveShared()
    G.layout()
    G.refreshSettings()
    check(G, ui, env, choice, poster)
    local reload, saved, fresh = login(choice)
    check(reload, saved, fresh, choice, reload.makePoster())
end
print("Heading fonts passed, live and after reload.")
