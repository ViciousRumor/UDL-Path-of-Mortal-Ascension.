local addonName, ns = ...

-- The Modern skin (0.232.0): the final look the owner approved on December 25, 2026 (design/final-look).
-- This file holds its sizes, colors and art names. PanelModern.lua draws with them.
-- The game draws no round corners or fades from code, so each is a picture in Media\Modern
-- (tools/build-modern-art.py). Only calls the addon already uses: SetTexture, SetTexCoord and SetVertexColor.
ns.MODERN_ART = "Interface\\AddOns\\UDLBlackLedger\\Media\\Modern\\"
ns.MODERN = {
    width = 736, height = 500,   -- never taller than 500. 0.234.0: all of it, so each screen holds more
    corner = 16,
    strip = 20,                  -- how far the practice and tour strips stand in from the round corners
    glow = .42,                  -- how strong the crimson glow is (0.233.0)
    hero = 66,                   -- Home's next step card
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
-- 0.252.0: the same three as numbers, for the lines of a tooltip and for words that change their color. A tooltip line
-- without a color shows in the game's yellow. Titles are gold, what they say is text, hints are muted.
-- wrap: true for a tooltip line that may take more than one row.
function ns.toneText(name, wrap)
    local c = ns.MODERN_COLORS[name]
    if wrap then return c[1], c[2], c[3], true end
    return c[1], c[2], c[3]
end
function ns.goldText(wrap) return ns.toneText("gold", wrap) end
function ns.bodyText(wrap) return ns.toneText("text", wrap) end
function ns.mutedText(wrap) return ns.toneText("muted", wrap) end
-- The icons of Media\Modern\Icons, four to a row and eight rows.
ns.MODERN_ICONS = {home = 0, mypath = 1, guild = 2, pvp = 3, pve = 4, order = 5, council = 6, settings = 7, search = 8, close = 9, calendar = 10, help = 11,
    check = 12, ring = 13, lock = 14, plus = 15,   -- the three marks, and the ring for not done yet (0.234.0)
    coin = 16, target = 17, bell = 18, doc = 19, people = 20, camera = 21, helm = 22, down = 23}   -- 0.243.0
function ns.modernIcon(name)
    local i = ns.MODERN_ICONS[name]
    if not i then return nil end
    local col, row = i % 4, math.floor(i / 4)
    return col / 4, (col + 1) / 4, row / 8, (row + 1) / 8
end

-- The window's edge runs gold, bronze, dark, bronze, gold from the top left corner to the bottom right.
-- t: how far along that line a point is, from 0 to 1.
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
function ns.modernHomeList(pins, canOpen, last)
    local out, seen = {{key = "home"}}, {}
    for _, key in ipairs(pins or {}) do if canOpen(key) and not seen[key] then seen[key] = true; out[#out+1] = {key = key, view = true} end end
    -- 0.233.0: one screen closes the list where the member did not pin it (the Guild Roster).
    if last and not seen[last] and canOpen(last) then out[#out+1] = {key = last, view = true} end
    return out
end

-- 0.233.0: the cards, rows and fields of every screen in the design's colors.
ns.MODERN_THEME = {card = {.110, .098, .086}, active = {.204, .071, .063}, border = {.255, .200, .149}, activeBorder = {.847, .773, .655},
    background = {.051, .047, .043}, accent = {.847, .773, .655}}
-- A screen's header: the title and its line on one row where they fit, on two where they do not.
ns.MODERN_HEAD = {one = 24, two = 38, tools = 24}
function ns.modernHead(titleWidth, lineWidth, room)
    return (titleWidth + 10 + lineWidth <= room) and "beside" or "below"
end

-- 0.233.0: the one main action of each screen, drawn in crimson. The words a button starts with.
-- A screen not named here has no main action: its buttons are all dark. "@main" is the header's own main button.
ns.MODERN_MAIN = {
    -- 0.235.0: the Guild screens that had none
    daily = "Thank", postevent = "Post event", handbook = {"Propose ruling", "Search rulings", "Find"}, recruitment = "Save what brought them", news = {"Say welcome", "Welcome in guild chat", "Announce in guild chat"},
    -- 0.234.0: the Path screens that had none
    myrecord = {"Send concern", "Save birthday"}, campaign = "Send campaign evidence", myactivities = "Send report", readiness = "Open", epic = "Send",
    plan = "Prepare for Ascension", path = "Start planning", quests = "Prepare evidence", evidence = "Send",
    judgments = {"Update evidence", "Import judgment"}, chronicle = "Publish",
    calendar = "New event", guildnotices = "@main", postnotice = "Post notice", polls = "Post poll", ask = "Ask",
    lfg = {"Ask the guild", "I'm ready"}, guildmap = "Call to Arms", bonegames = "Post question", warchronicle = "Send to guild",
    bonedeck = "Draw 3", runs = "Start a run",
    worldpvp = "Call to Arms", warroom = {"Send answers", "Change answers", "Call to Arms"}, bounties = "@main", placebounty = "Place bounty",
    battlegrounds = {"Send answers", "Change answers", "New warband"}, wars = "Declare war", grounds = "Pick grounds", duels = "Looking for a duel",
    season = "Set season", blooding = "Begin the Blooding",
    activities = {"Check it", "Give an activity", "Give activity"}, decree = "Copy to post", memberrecord = "Save entry", evaluation = "Save entry",
    membernotes = "Add note",
    -- 0.241.0: a list's first line that waits on you, then the page's own button
    ranks = {"Promote", "Admit", "Record promotion"}, trials = {"Judge", "Approve", "Send to"}, operations = {"New campaign", "Prepare campaign", "Assign"},
    seals = {"Seal it", "Seal"}, council = {"Approve", "Seal this Path", "Send decision"}, deeds = {"Verify", "Send judgment"},
    cdeeds = {"Verify", "Send campaign"}, examine = {"Examine", "Send examination"}, orderexams = {"Approve", "Propose exam"},
    ordermentor = {"Approve", "Propose Mentor"}, mentor = {"Read", "Send note"}, chronicles = {"Read", "Add comment"}, witness = {"Testify", "Send testimony"},
}
-- True when a button with these words is the screen's main action.
function ns.modernMain(key, words)
    local want = ns.MODERN_MAIN[key]
    if not want or want == "@main" or type(words) ~= "string" then return false end
    -- 0.234.0: a screen may name two, the first that shows wins ({"Update evidence", "Import judgment"}).
    for _, w in ipairs(type(want) == "table" and want or {want}) do if words:sub(1, #w) == w then return true end end
    return false
end

-- 0.243.0, step 7: Go to anything. What each kind of result is called at its right side, and its icon.
ns.GO_KINDS = {Do = "ACTION", Screen = "SCREEN", Setting = "SETTING", Switch = "SETTING", Tracker = "SETTING", Alert = "SETTING", Word = "HELP", Guide = "HELP",
    Oath = "QUEST", Member = "MEMBER", Dungeon = "DUNGEON", Enemy = "ENEMY"}
ns.GO_ICONS = {Do = "target", Setting = "settings", Switch = "settings", Tracker = "settings", Alert = "bell", Word = "doc", Guide = "help",
    Oath = "mypath", Member = "people", Dungeon = "pve", Enemy = "helm"}
-- Settings: the list at the left, and the pills of its first part. Every section stands on one page.
ns.MODERN_SETTINGS = {
    {name = "Settings", pills = {{"Window", {"Window"}}, {"Look", {"Colors and shape", "Icons", "Login splash", "Behavior"}}, {"Text", {"Text"}},
        {"Sound", {"Notices", "Alert center", "Screen messages", "Myrkul speaks"}},
        {"Features", {"Feature switches", "Raid night", "Bosses", "Dungeons and groups", "Quests and unlocks", "World and leveling", "Events and lore", "Other addons", "Guild switches and amounts"}},
        {"Floating pieces", {"Floating pieces", "Trackers"}}, {"Keys", {"Keys", "Pinned screens"}}}},
    {name = "Path and deeds", sections = {"The Path", "Valor and reviews"}},
    {name = "PvP", sections = {"Nearby enemies card", "Nameplate marks", "Enemy intelligence", "Souls of the Slain", "Past the cap", "War Room", "Wars",
        "Claimed Grounds and seasons", "Fights", "The Hunted", "Crown, Phylactery and Wraith Walk", "Pacts, Wardens and the Lure"}},
    {name = "Dungeons", sections = {"Your dungeon group", "After a run", "Leader calls"}},
    {name = "Guild life", sections = {"Roster", "New members", "Recruiting", "Calendar", "Guild Map", "Maps and war fronts", "Bone Deck", "Myrkul's Omens"}},
    {name = "Your records", sections = {"This character", "Characters", "Records", "Profiles", "Practice", "Game check", "What it reads"}},
}
-- The floating pieces that share one set of options: size, see through, text size, lock in place, and show or hide.
ns.PIECES = {{key = "pill", name = "Status pill"}, {key = "path", name = "My Path tracker"}, {key = "enemy", name = "Enemy alert"},
    {key = "proof", name = "One click proof"}, {key = "menu", name = "Minimap menu"}}
ns.PIECE_FIRST = {scale = 1, alpha = .82, text = 12, locked = false, show = true}
ns.PIECE_LINES = {pill = "Favor, next step and tonight. Even when off, the pill shows when the window closes", path = "Your Path quests and what each still needs",
    enemy = "A card when a wanted enemy is near", proof = "Asks to save the proof when a deed or a run is done", menu = "The button by the minimap. Right-click it for the menu"}
ns.MODERN_ROW = 28   -- one row of Settings
ns.ENEMY_SHOWS, ns.PROOF_ASKS = 10, 60   -- seconds an enemy alert stands, and a proof question waits
ns.MENU_ENTRIES = {{key = "deed", name = "Submit a deed", icon = "doc", view = "evidence"}, {key = "bounty", name = "Place a bounty", icon = "coin", view = "placebounty"},
    {key = "events", name = "Tonight's events", icon = "calendar", view = "calendar"}, {key = "who", name = "Who is online", icon = "people", view = "roster"},
    {key = "hide", name = "Hide all pieces", icon = "close"}, {key = "choose", name = "Choose buttons", icon = "settings"}}
ns.FLOAT_OWN = {intelalert = true, proof = true}   -- these two have a piece of their own
