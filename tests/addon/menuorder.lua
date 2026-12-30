-- Run from the repository root with Lua 5.1. Read positions and words
-- from the drawn controls, independently of the menus' ordering functions.
local tabs = "home mypath guild pvp pve order council settings"
local ranks = {"recruit", "initiate", "squire", "knight", "officer", "arch lich"}
local menus, pages, links, moves = 0, 0, 0, 0
local function add(list, button, key, text)
    if not button:IsVisible() or button.offMenu then return end
    local _, _, _, x, y = button:GetPoint(1)
    assert(x and y, "missing position for " .. tostring(key))
    list[#list+1] = {x=x, y=y, key=key, name=text or button.label:GetText(), button=button}
end
local function placed(list)
    table.sort(list, function(a,b)
        if a.y ~= b.y then return a.y > b.y end
        return a.x < b.x
    end)
    return list
end
local function alphabetical(list, where)
    for i = 2, #list do
        local a, b = list[i-1].name, list[i].name
        assert(a:lower() <= b:lower(), where .. ": " .. a .. " before " .. b)
    end
    menus = menus + 1
end
local function click(b) b.scripts.OnClick(b, "LeftButton") end
local function checkSettings(G, ns, pe, rank)
    G.openTab("settings")
    assert(G.nav.view == "settings")
    local function side()
        local groups, parts = {}, {}
        for _, b in ipairs(G.settingLinks) do
            if b:IsVisible() then
                if b.item.group then add(groups, b, b.item.group)
                else add(parts, b, b.item.section) end
            end
        end
        assert(#groups == #ns.MODERN_SETTINGS)
        alphabetical(placed(groups), rank .. " Settings")
        alphabetical(placed(parts), rank .. " section links")
        return groups, parts
    end
    local function page()
        local _, parts = side()
        local sections = {}
        for _, s in ipairs(G.settingSections) do
            add(sections, s.host, s, G.SECTION_SHORT[s.text] or s.text)
        end
        assert(#sections > 0)
        alphabetical(placed(sections), rank .. " section positions")
        assert(#parts == (#sections > 2 and #sections or 0))
        for i, item in ipairs(parts) do
            local s = sections[i]
            assert(item.key == s.key and item.name == s.name, "wrong section for " .. item.name)
            click(item.button)
            assert(math.abs(G.settingsAt + s.y) < .05, "wrong scroll for " .. item.name)
            links = links + 1
        end
        pages = pages + 1
    end
    for _, group in ipairs(ns.MODERN_SETTINGS) do
        local active
        for _, item in ipairs(side()) do if item.key == group then active = item end end
        assert(active and active.name == group.name)
        click(active.button)
        assert(G.stPage() == group, group.name)
        if group.pills then
            local pills = {}
            for _, b in ipairs(pe.views.settings.stBar.pills) do add(pills, b, b:GetText(), b:GetText()) end
            assert(#pills == #group.pills)
            alphabetical(placed(pills), rank .. " Settings pills")
            for _, item in ipairs(pills) do
                click(item.button)
                local at, pill = G.stPage()
                assert(at == group and pill[1] == item.name, item.name)
                page()
            end
        else page() end
    end
end
local function checkTabs(G, ns, pe, rank)
    local ui, tabNames = pe.db.ui, {}
    for _, tab in ipairs(G.TABS) do tabNames[#tabNames+1] = tab.key end
    assert(table.concat(tabNames, " ") == tabs, "top tabs moved")
    local function read(tab)
        local side, cards = {}, {}
        for _, key in ipairs(tab.cards) do
            add(side, pe.cards[key], key)
            add(cards, G.rows[key], key)
        end
        return placed(side), placed(cards)
    end
    local custom
    for _, joined in ipairs({true, false}) do
        ns.setFeature(ui, "merges", joined)
        pe.refresh()
        for _, tab in ipairs(G.TABS) do
            if tab.cards and G.tabButtons[tab.key]:IsShown() then
                G.openTab(tab.key)
                if tab.key == "pvp" then
                    assert(G.nav.view == "warroom", "PvP must open War Room")
                    -- Also inspect the overview reached with Back.
                    G.history = {}
                    G.goBack()
                end
                assert(G.nav.tab == tab.key and not G.nav.view, "wrong default on " .. tab.key)
                local side, cards = read(tab)
                local where = rank .. " " .. tab.key
                assert(#side > 0 and #cards >= #side, "empty menu on " .. where)
                alphabetical(side, where .. " sidebar")
                alphabetical(cards, where .. " cards")
                if not joined then
                    assert(#side == #cards, where)
                    for i, item in ipairs(side) do assert(item.key == cards[i].key, where) end
                    if #side >= 2 then custom = {tab, side[1].key, side[2].key} end
                end
            end
        end
    end
    local tab, first, second = unpack(assert(custom))
    ui.pins = {second, first}
    G.openTab("home")
    assert(G.homeSide[2].viewKey == second and G.homeSide[3].viewKey == first, "pin order")
    G.openView(second)
    G.moveOpenCard(-1)
    local function checkOrder(one, two)
        G.openTab("home")
        G.openTab(tab.key)
        local side, cards = read(tab)
        for _, menu in ipairs({side, cards}) do
            assert(menu[1].key == one and menu[2].key == two, "custom order lost on " .. tab.key)
        end
    end
    checkOrder(second, first)
    G.openView(second)
    G.moveOpenCard(1)
    checkOrder(first, second)
    moves = moves + 2
end
function AFTER(c, G, ns, pe, env)
    env.GetGuildInfo = function(unit) if unit == "player" then return "Undead Lords" end end
    env.IsInGuild = function() return true end
    env.game.inInstance, env.game.kind = false, nil
    if not G.practiceShown() then G.practiceSwitch() end
    local bl = env.SlashCmdList.UDLBLACKLEDGER
    for _, rank in ipairs(ranks) do
        bl("practice reset")
        bl("practice " .. rank)
        assert(G.practice.as.rankName:lower() == rank)
        local ui = pe.db.ui
        for _, f in ipairs(ns.FEATURES) do
            if f.key ~= "stream" and f.key ~= "streamer" then ns.setFeature(ui, f.key, true) end
        end
        ns.setFeature(ui, "starter", false)
        ui.tourOffered, ui.tourDone, G.tour = true, true, nil
        G.tourDraw()
        G.trackerUi().trackersOff = true
        ui.order = {}
        G.layout()
        pe.refresh()
        checkTabs(G, ns, pe, rank)
        checkSettings(G, ns, pe, rank)
        assert(not G.lookFailed and not next(G.netBad or {}))
    end
    print(("Menu order passed: %d ranks, %d lists, %d Settings pages, %d links, %d custom moves"):format(#ranks, menus, pages, links, moves))
    os.exit(0)
end
assert(loadfile("tests/addon/draw.lua"))("Rumor", nil, "", "tests/addon/widths.lua", "")
