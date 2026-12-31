local _, ns = ...

-- 0.101.0: the login splash, the full enemy card and the nameplate icon picker.
-- Owner's standing rule (December 19, 2026): a member chooses the icon, sound, color, size and place of every
-- feature that has one, and can turn each piece off. The defaults work untouched.

local function short(name) return ns.shortName and ns.shortName(name) or tostring(name or "") end
local function cycle(list, value, key)
    for i, v in ipairs(list) do
        if (key and v[key] or v) == value then local n = list[i % #list + 1]; return key and n[key] or n end
    end
    return key and list[1][key] or list[1]
end
ns.cycleNext = cycle

-- Nameplate icon picker ----------------------------------------------------------------------------------------
-- Eight kinds of marked enemy. When an enemy is more than one, the first kind in this order wins. 0.142.0: the enemy's
-- own Kill on Sight mark leads, and their guild's strikes come last.
ns.MARK_KINDS = {
    {key = "kos", name = "Kill on Sight", icon = "raid8"},
    {key = "spared", name = "Spared", icon = "raid5"},   -- 0.153.0: the Moon. Never green by itself: green is guild strike 1
    {key = "crownthief", name = "Crown-thief", icon = "icon:INV_Crown_01"},
    {key = "bounty", name = "Bounty", icon = "icon:INV_Misc_Coin_01"},
    {key = "blacklist", name = "Black List", icon = "raid7"},
    {key = "wanted", name = "Most Wanted", icon = "raid8"},
    {key = "hunted", name = "The Hunted", icon = "icon:Ability_Hunter_SniperShot"},
    {key = "strikes", name = "Guild strikes", icon = "dot"},
}
ns.MARK_KIND = {}
for _, k in ipairs(ns.MARK_KINDS) do ns.MARK_KIND[k.key] = k end
ns.RAID_MARKS = {"Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull"}
ns.MARK_CLASSES = {"WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"}
ns.MARK_SIZES = {16, 22, 28, 36}
ns.MARK_PLACES = {{key = "above", name = "Above"}, {key = "left", name = "Left"}, {key = "right", name = "Right"}}
ns.MARK_TINTS = {{key = "none", name = "No tint"}, {key = "red", name = "Red", rgb = {1, .25, .2}}, {key = "gold", name = "Gold", rgb = {1, .82, .2}},
    {key = "green", name = "Green", rgb = {.35, .9, .35}}, {key = "blue", name = "Blue", rgb = {.4, .65, 1}},
    {key = "purple", name = "Purple", rgb = {.75, .45, 1}}, {key = "bone", name = "Bone", rgb = {.86, .79, .69}}}
-- Every icon the Icon button steps through: the 8 raid marks, the class icons, Their own class, then the
-- skull-and-coin defaults that are not raid marks.
function ns.markIconList()
    local out = {}
    for i = 1, 8 do out[#out+1] = "raid" .. i end
    for _, c in ipairs(ns.MARK_CLASSES) do out[#out+1] = "class:" .. c end
    out[#out+1] = "own"
    out[#out+1] = "dot"
    out[#out+1] = "icon:INV_Misc_Coin_01"
    out[#out+1] = "icon:INV_Crown_01"
    out[#out+1] = "icon:Ability_Hunter_SniperShot"
    return out
end
local function proper(word) word = tostring(word); return word:sub(1, 1):upper() .. word:sub(2):lower() end
-- A kind's settings, filled from its defaults. c.tex and c.label are set when the member typed a name.
function ns.markConf(ui, kind)
    local def = ns.MARK_KIND[kind]
    if not def then return nil end
    ui.plateMarks = type(ui.plateMarks) == "table" and ui.plateMarks or {}
    local c = type(ui.plateMarks[kind]) == "table" and ui.plateMarks[kind] or {}
    ui.plateMarks[kind] = c
    if c.on == nil then c.on = true end
    if type(c.icon) ~= "string" then c.icon = def.icon end
    if not tonumber(c.size) then c.size = 22 end
    if c.place ~= "left" and c.place ~= "right" then c.place = "above" end
    if type(c.tint) ~= "string" then c.tint = "none" end
    if c.glow == nil then c.glow = false end
    return c
end
function ns.markReset(ui, kind)
    ui.plateMarks = type(ui.plateMarks) == "table" and ui.plateMarks or {}
    if kind then ui.plateMarks[kind] = nil else ui.plateMarks = {} end
end
-- What an icon choice is called on its button.
function ns.markIconName(c)
    local icon = c.icon
    local n = tonumber(icon:match("^raid(%d)$"))
    if n then return ns.RAID_MARKS[n] end
    if icon == "own" then return "Their own class" end
    if icon == "dot" then return "Dot" end
    if icon:find("^class:") then return proper(icon:sub(7)) end
    if icon == "typed" then return tostring(c.label or "By name") end
    if icon == "icon:INV_Misc_Coin_01" then return "Coin" end
    if icon == "icon:INV_Crown_01" then return "Crown" end
    if icon == "icon:Ability_Hunter_SniperShot" then return "Crosshair" end
    return (icon:gsub("^icon:", ""))
end
-- The texture for a choice: a path or file id, and texture coordinates when it is one cell of a sheet.
-- class: the marked enemy's class, for Their own class. coords: the game's CLASS_ICON_TCOORDS.
function ns.markTexture(c, class, coords)
    local icon = c.icon
    local n = tonumber(icon:match("^raid(%d)$"))
    if n then return "Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. n end
    local cls = icon == "own" and class or icon:match("^class:(.+)$")
    if icon == "own" or icon:find("^class:") then
        cls = cls and tostring(cls):upper():gsub("%s", "") or nil
        if not cls or cls == "" then return "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8" end
        if type(coords) == "table" and coords[cls] then return "Interface\\WorldStateFrame\\Icons-Classes", coords[cls] end
        return "Interface\\Icons\\ClassIcon_" .. proper(cls)
    end
    if icon == "typed" and c.tex then return c.tex end
    if icon == "dot" then return "Interface\\AddOns\\UDLBlackLedger\\Media\\Skin\\Dot.tga" end
    if icon:find("^icon:") then return "Interface\\Icons\\" .. icon:sub(6) end
    return "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
end
function ns.markTint(c)
    for _, t in ipairs(ns.MARK_TINTS) do if t.key == c.tint then return t.rgb end end
    return nil
end
-- Icon choices (0.134.0, overhaul stage 6): the same picker for the menu's tabs, each screen and each tracker.
-- Saved as ui.icons["screen:souls"] = {icon, tex, label}. Nothing saved means the first icon, or none on a tracker.
ns.ICON_GROUPS = {{key = "screen", name = "Screen", many = "Screens"},
    {key = "tracker", name = "Tracker", many = "Trackers"}}
ns.ICON_SHEET = {"INV_Crown_01", "INV_Misc_Bone_HumanSkull_01", "INV_Misc_Bone_Skull_01", "INV_Misc_Bone_01", "INV_Misc_Bone_02",
    "INV_Misc_Head_Dragon_01", "INV_BannerPVP_01", "INV_BannerPVP_02", "INV_Banner_02", "INV_Banner_03", "INV_Sword_04", "INV_Sword_27",
    "INV_Sword_39", "INV_Sword_48", "INV_Shield_05", "INV_Shield_06", "Ability_DualWield", "Ability_Rogue_Eviscerate",
    "Ability_Hunter_SniperShot", "Ability_Warrior_BattleShout", "Spell_Shadow_RaiseDead", "Spell_Shadow_Possession",
    "Spell_Shadow_DeathScream", "Spell_Shadow_AuraOfDarkness", "Spell_Holy_SealOfWisdom", "Spell_Holy_SealOfSacrifice",
    "Spell_Holy_Righteousness", "Spell_Holy_PrayerOfHealing", "Spell_Nature_TimeStop", "INV_Misc_Book_06", "INV_Misc_Book_09",
    "INV_Misc_Book_11", "INV_Scroll_03", "INV_Letter_15", "INV_Misc_Note_01", "INV_Misc_Map_01", "INV_Misc_Spyglass_02",
    "INV_Misc_PocketWatch_01", "INV_Misc_Key_10", "INV_Misc_Coin_02", "INV_Misc_Gem_Pearl_04", "INV_Misc_Gift_02", "INV_Misc_Ribbon_01"}
function ns.iconSheet()
    local out = {}
    for i = 1, 8 do out[#out+1] = "raid" .. i end
    for _, c in ipairs(ns.MARK_CLASSES) do out[#out+1] = "class:" .. c end
    for _, n in ipairs(ns.ICON_SHEET) do out[#out+1] = "icon:" .. n end
    return out
end
-- An icon's name in plain words: INV_Misc_Bone_HumanSkull_01 reads Bone human skull.
function ns.iconPlain(c)
    if not c.icon:find("^icon:") then return ns.markIconName(c) end
    local n = c.icon:sub(6):gsub("^INV_", ""):gsub("^Misc_", ""):gsub("^Ability_%a-_", ""):gsub("^Ability_", ""):gsub("^Spell_%a-_", "")
    n = n:gsub("_?%d+$", ""):gsub("PVP", " PvP"):gsub("(%l)(%u)", "%1 %2"):gsub("_", " "):gsub("%s+", " ")
    return n:sub(1, 1):upper() .. n:sub(2):lower():gsub("pvp", "PvP")
end
function ns.iconChoice(ui, group, key)
    if not (ui and type(ui.icons) == "table" and ns.featureOn(ui, "iconlook")) then return nil end
    local c = ui.icons[group .. ":" .. tostring(key)]
    return type(c) == "table" and type(c.icon) == "string" and c or nil
end
-- Choose an icon, or nil for the first one again.
function ns.setIconChoice(ui, group, key, c)
    ui.icons = type(ui.icons) == "table" and ui.icons or {}
    ui.icons[group .. ":" .. tostring(key)] = c and {icon = c.icon, tex = c.tex, label = c.label} or nil
    if next(ui.icons) == nil then ui.icons = nil end
end
function ns.iconsChanged(ui)
    local n = 0
    for _ in pairs(type(ui.icons) == "table" and ui.icons or {}) do n = n + 1 end
    return n
end
-- Which kinds an enemy is, best first. on: a table of feature switches by kind (false leaves the kind out).
function ns.plateKinds(db, name, now, today, on, guild)
    on = on or {}
    local out, n = {}, short(name)
    local listed = ns.kosFind(db, name)
    if listed then out[#out+1] = "kos" end
    if on.spared ~= false and ns.mercyOn and ns.mercyOn(db, name, now, today) then out[#out+1] = "spared" end
    local crown = ns.crown and ns.crown(db)
    if on.crownthief ~= false and crown and crown.thief and ns.sameName(crown.thief, n) then out[#out+1] = "crownthief" end
    if on.bounty ~= false and ns.openBountiesOn and #ns.openBountiesOn(db, name, today) > 0 then out[#out+1] = "bounty" end
    if on.blacklist ~= false and ns.onBlacklist and ns.onBlacklist(db, n, now) then out[#out+1] = "blacklist" end
    if not listed and ns.wantedReason(db, name, now) then out[#out+1] = "wanted" end
    if on.hunted ~= false and ns.huntedTier and (ns.huntedTier(db, n)) > 0 then out[#out+1] = "hunted" end
    if on.strikes ~= false and ns.strikeTip and ns.strikeTip(db, name, guild) then out[#out+1] = "strikes" end
    return out
end
-- The one mark a nameplate carries: the best kind the member has not turned off.
function ns.plateKind(db, ui, name, now, today, on, guild)
    for _, kind in ipairs(ns.plateKinds(db, name, now, today, on, guild)) do
        if ns.markConf(ui, kind).on then return kind end
    end
    return nil
end
-- /bl mark: one word sets one thing. Returns the line to print, or nil and why.
function ns.markSet(ui, kind, word, rest)
    local c = ns.markConf(ui, kind)
    if not c then return nil, "No such mark. Try kos, spared, wanted, bounty, blacklist, hunted, crownthief or strikes" end
    local name = ns.MARK_KIND[kind].name
    word = tostring(word or ""):lower()
    if word == "on" or word == "off" then c.on = word == "on"; return name .. " mark: " .. word end
    if word == "reset" then ns.markReset(ui, kind); return name .. " mark: back to its first look" end
    if word == "glow" then c.glow = not c.glow; return name .. " mark glow: " .. (c.glow and "on" or "off") end
    if word == "size" then
        local n = tonumber(rest)
        if n then c.size = math.max(10, math.min(48, math.floor(n))) else c.size = cycle(ns.MARK_SIZES, c.size) end
        return name .. " mark size: " .. c.size
    end
    if word == "place" then
        local want = tostring(rest or ""):lower()
        if want == "above" or want == "left" or want == "right" then c.place = want else c.place = cycle(ns.MARK_PLACES, c.place, "key") end
        return name .. " mark place: " .. c.place
    end
    if word == "tint" then
        local want, found = tostring(rest or ""):lower(), false
        for _, t in ipairs(ns.MARK_TINTS) do if t.key == want then c.tint, found = want, true end end
        if not found then c.tint = cycle(ns.MARK_TINTS, c.tint, "key") end
        return name .. " mark tint: " .. c.tint
    end
    if word == "icon" then
        local want = tostring(rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        if want == "" then c.icon = cycle(ns.markIconList(), c.icon); return name .. " mark icon: " .. ns.markIconName(c) end
        if want == "own" or want == "their own class" then c.icon = "own"; return name .. " mark icon: Their own class" end
        if want == "dot" then c.icon = "dot"; return name .. " mark icon: Dot" end
        if want == "coin" then c.icon = "icon:INV_Misc_Coin_01"; return name .. " mark icon: Coin" end
        if want == "crown" then c.icon = "icon:INV_Crown_01"; return name .. " mark icon: Crown" end
        if want == "crosshair" then c.icon = "icon:Ability_Hunter_SniperShot"; return name .. " mark icon: Crosshair" end
        for i, r in ipairs(ns.RAID_MARKS) do if r:lower() == want then c.icon = "raid" .. i; return name .. " mark icon: " .. r end end
        for _, cl in ipairs(ns.MARK_CLASSES) do if cl:lower() == want then c.icon = "class:" .. cl; return name .. " mark icon: " .. proper(cl) end end
        return nil, "typed"
    end
    return nil, "Try /bl mark kos icon skull, size, place, tint, glow, off or reset"
end

-- The full enemy card --------------------------------------------------------------------------------------------
ns.CARD_PIECES = {{key = "race", name = "Race"}, {key = "guild", name = "Guild"}, {key = "history", name = "History"},
    {key = "stealth", name = "Stealth"}, {key = "target", name = "On you"}, {key = "range", name = "Range"}, {key = "spec", name = "Spec"}, {key = "company", name = "Runs with"}}
ns.STEALTH_CLASSES = {ROGUE = true, DRUID = true}
function ns.cardPieceOn(ui, key)
    return not (ui and type(ui.cardPieces) == "table" and ui.cardPieces[key] == false)
end
function ns.cardPieceFlip(ui, key)
    ui.cardPieces = type(ui.cardPieces) == "table" and ui.cardPieces or {}
    ui.cardPieces[key] = not ns.cardPieceOn(ui, key)
    return ui.cardPieces[key]
end
-- A spell or buff that gives a spec away. The names are English, as the game shows them on an English client.
ns.SPEC_SIGNS = {
    ["Mortal Strike"] = "Arms", ["Bloodthirst"] = "Fury", ["Shield Slam"] = "Protection",
    ["Holy Shock"] = "Holy", ["Holy Shield"] = "Protection", ["Repentance"] = "Retribution", ["Seal of Command"] = "Retribution",
    ["Bestial Wrath"] = "Beast Mastery", ["Intimidation"] = "Beast Mastery", ["Trueshot Aura"] = "Marksmanship", ["Scatter Shot"] = "Marksmanship",
    ["Wyvern Sting"] = "Survival", ["Counterattack"] = "Survival",
    ["Cold Blood"] = "Assassination", ["Adrenaline Rush"] = "Combat", ["Blade Flurry"] = "Combat", ["Hemorrhage"] = "Subtlety",
    ["Preparation"] = "Subtlety", ["Ghostly Strike"] = "Subtlety",
    ["Power Infusion"] = "Discipline", ["Lightwell"] = "Holy", ["Shadowform"] = "Shadow", ["Mind Flay"] = "Shadow", ["Silence"] = "Shadow",
    ["Elemental Mastery"] = "Elemental", ["Stormstrike"] = "Enhancement", ["Mana Tide Totem"] = "Restoration",
    ["Arcane Power"] = "Arcane", ["Presence of Mind"] = "Arcane", ["Combustion"] = "Fire", ["Pyroblast"] = "Fire", ["Blast Wave"] = "Fire",
    ["Ice Barrier"] = "Frost", ["Ice Block"] = "Frost",
    ["Siphon Life"] = "Affliction", ["Dark Pact"] = "Affliction", ["Soul Link"] = "Demonology", ["Conflagrate"] = "Destruction", ["Shadowburn"] = "Destruction",
    ["Moonkin Form"] = "Balance", ["Hurricane"] = "Balance", ["Feral Charge"] = "Feral", ["Swiftmend"] = "Restoration", ["Nature's Swiftness"] = "Restoration",
}
function ns.specSign(spellName)
    return type(spellName) == "string" and ns.SPEC_SIGNS[spellName] or nil
end
-- Rough range from what the game answers out of combat: within 10 yards, within 28 yards, or farther.
function ns.rangeWord(near, mid)
    if near == true then return "under 10 yd" end
    if mid == true then return "under 30 yd" end
    if near == false and mid == false then return "over 30 yd" end
    return nil
end
-- The card for one enemy: its first line, and a second line of the pieces that are known and wanted.
-- e: the nearby entry. hist: {killedUs, weKilled}. ui: for the piece switches. now: for "on you".
function ns.enemyCard(e, hist, ui, now)
    local cls = e.class and proper(e.class) or "?"
    local lvl = tonumber(e.level) and (tonumber(e.level) < 0 and "??" or tostring(e.level)) or "?"
    local race = ns.cardPieceOn(ui, "race") and e.race and (e.race .. " ") or ""
    local first = ("%s  %s%s %s  %s%s"):format(e.name, race, cls, lvl, e.band or "Low", e.kos and "  KOS" or "")
    local parts = {}
    if ns.cardPieceOn(ui, "guild") and e.guild and e.guild ~= "" then parts[#parts+1] = "<" .. e.guild .. ">" end
    if ns.cardPieceOn(ui, "spec") and e.spec then parts[#parts+1] = "likely " .. e.spec end
    if ns.cardPieceOn(ui, "company") and e.company then parts[#parts+1] = "runs with " .. e.company end
    if ns.cardPieceOn(ui, "stealth") and ns.STEALTH_CLASSES[tostring(e.class or ""):upper()] then parts[#parts+1] = "can stealth" end
    if ns.cardPieceOn(ui, "range") and e.range and now - (e.rangeAt or 0) <= 10 then parts[#parts+1] = e.range end
    if ns.cardPieceOn(ui, "target") and e.targetingMe and now - e.targetingMe <= 5 then parts[#parts+1] = "targeting you" end
    if ns.cardPieceOn(ui, "history") and hist then
        local us, them = tonumber(hist.killedUs) or 0, tonumber(hist.weKilled) or 0
        if us > 0 or them > 0 then parts[#parts+1] = ("killed %d of us, we killed them %d"):format(us, them) end
    end
    return first, #parts > 0 and ("  " .. table.concat(parts, ", ")) or nil
end

-- The login splash -------------------------------------------------------------------------------------------------
ns.SPLASH_WHEN = {{key = "day", name = "Once a day"}, {key = "login", name = "Every login"}, {key = "off", name = "Off"}}
ns.SPLASH_SECONDS = {5, 8, 12, 20}
ns.SPLASH_SIZES = {{key = "small", name = "Small", scale = .85}, {key = "normal", name = "Normal", scale = 1}, {key = "large", name = "Large", scale = 1.25}}
ns.SPLASH_PLACES = {{key = "top", name = "Top", point = "TOP", y = -120}, {key = "center", name = "Center", point = "CENTER", y = 60},
    {key = "bottom", name = "Bottom", point = "BOTTOM", y = 220}}
ns.SPLASH_SOUNDS = {{key = "none", name = "No sound"}, {key = "horn", name = "Horn"}, {key = "rush", name = "Rush"}, {key = "legendary", name = "Legendary"}}
ns.SPLASH_COLORS = {{key = "bone", name = "Bone", rgb = {.92, .88, .82}}, {key = "gold", name = "Gold", rgb = {1, .84, .45}},
    {key = "crimson", name = "Crimson", rgb = {.95, .40, .35}}, {key = "white", name = "White", rgb = {1, 1, 1}}}
-- The lines in the order they show. full: the name in chat and in the guide.
ns.SPLASH_PIECES = {{key = "emblem", name = "Emblem"}, {key = "you", name = "You"}, {key = "rested", name = "Rested", full = "Rested Souls"},
    {key = "haul", name = "Haul", full = "Last haul"},
    {key = "away", name = "Away", full = "Since you were away"}, {key = "waiting", name = "Waiting"},
    {key = "council", name = "Council", full = "Inner Council work"}, {key = "next", name = "Next step"},
    {key = "event", name = "Event", full = "Today's event"}, {key = "oath", name = "Oath", full = "Oath closest to done"},
    {key = "whispers", name = "Whispers", full = "Today's Whispers"}, {key = "omens", name = "Omens", full = "Tonight's Omens"},
    {key = "rite", name = "Rite", full = "Weekly Rite"}, {key = "locks", name = "Lockouts", full = "Lockouts and keys"},
    {key = "online", name = "Online", full = "Guildmates on now"}, {key = "games", name = "Games", full = "Open games"},
    {key = "repair", name = "Repair", full = "Repair and bags"}, {key = "tip", name = "Tip", full = "Tip of the day"},
    {key = "zoneweek", name = "Zone", full = "Zone of the week"}, {key = "quiet", name = "Quiet", full = "Quiet night"},
    {key = "news", name = "News"}}
ns.SPLASH_AWAY = 3600           -- seconds offline before Since you were away has anything to say
ns.SPLASH_REPAIR = 30           -- percent: a lower piece is worth a line
ns.SPLASH_BAGS = 4              -- free slots: fewer is worth a line
-- Tip of the day: one a day, in turn. Each opens the screen it is about.
ns.SPLASH_TIPS = {
    {"Home shows your next step in one line", nil},
    {"A Call to Arms from World PvP tells the whole guild where you fight", "worldpvp"},
    {"Kill on Sight warns every member when someone who killed one of us is near", "intel"},
    {"Kills within 15 minutes of each other build a combo, up to five times the Souls", "souls"},
    {"Lock a Bone Deck hand at the dungeon door for more Souls from the run", "bonedeck"},
    {"Keep a Whisper each day to grow your streak", "whispers"},
    {"The Guild Map shows guildmates in your zone and where enemies were seen", "guildmap"},
    {"Killed a bounty target? Press Sacrifice to Myrkul within two minutes to claim it", "bounties"},
    {"Looking for group lists guildmates who need the same dungeon", "lfg"},
    {"Every alert has its own sound, banner and voice in Settings, Alert center", "settings"},
    {"Streamer mode hides member names. /bl streamer turns it on or off", "settings"},
    {"Each mark has its own icon, size and place in Settings, Nameplate marks", "settings"},
    {"The Calendar lists guild events. Sign up so the leader can plan", "calendar"},
    {"The War Room shows who holds the Crown of Bones and whether a Blood Moon is up", "warroom"},
}
function ns.splashTip(day)
    local t = ns.SPLASH_TIPS[(math.floor(tonumber(day) or 0) % #ns.SPLASH_TIPS) + 1]
    return {text = t[1], view = t[2]}
end
local function plural(n, word) return ("%d %s%s"):format(n, word, n == 1 and "" or "s") end
-- The Oath closest to done. items: {{name, st (open, sent, fix), have, need}}. Counted progress first, then one
-- that only waits on its judges. An Oath with nothing to report says nothing.
function ns.splashOath(items)
    local best, bestScore
    for _, it in ipairs(items or {}) do
        local score
        if tonumber(it.have) and tonumber(it.need) and it.need > 0 and it.have > 0 then score = math.min(1, it.have / it.need)
        elseif it.st == "sent" then score = 1.5 end
        if score and (not bestScore or score > bestScore) then best, bestScore = it, score end
    end
    if not best then return nil end
    if best.st == "sent" then return ("Oath closest to done: %s. Proof sent, Inner Council judges it"):format(best.name) end
    return ("Oath closest to done: %s, %d of %d"):format(best.name, best.have, best.need)
end
-- The text of each added line, or nil when it has nothing to say.
ns.SPLASH_TEXT = {
    away = function(d)
        local parts = {}
        if (d.kos or 0) > 0 then parts[#parts+1] = plural(d.kos, "Kill on Sight name") end
        if (d.bounties or 0) > 0 then parts[#parts+1] = d.bounties == 1 and "1 bounty" or (d.bounties .. " bounties") end
        if (d.marks or 0) > 0 then parts[#parts+1] = plural(d.marks, "gank mark") end
        if (d.events or 0) > 0 then parts[#parts+1] = plural(d.events, "event") end
        return #parts > 0 and ("Since you were away: " .. table.concat(parts, ", ")) or nil
    end,
    council = function(d) return (d.n or 0) > 0 and ("Inner Council work: " .. table.concat(d.parts, ", ")) or nil end,
    event = function(d)
        if not d.title then return nil end
        return ("Today's event: %s at %s%s"):format(d.title, d.time, (d.more or 0) > 0 and (", and %d more"):format(d.more) or "")
    end,
    oath = function(d) return d.text end,
    whispers = function(d) return (d.all or 0) > 0 and d.kept < d.all and ("Today's Whispers: %d of %d kept"):format(d.kept, d.all) or nil end,
    omens = function(d) return d.text and ("Tonight's Omens: " .. d.text) or nil end,
    rite = function(d)
        if not d.place or d.done then return nil end
        return ("Weekly Rite: %s with %s"):format(d.place, table.concat(d.cards or {}, ", "))
    end,
    locks = function(d)
        local parts = {}
        if (d.saved or 0) > 0 then parts[#parts+1] = ("%d saved, %s resets first"):format(d.saved, d.first or "one") end
        if d.key then parts[#parts+1] = d.key end
        return #parts > 0 and ("Lockouts and keys: " .. table.concat(parts, ". ")) or nil
    end,
    online = function(d) return (d.n or 0) > 0 and ("Guildmates on now: %d"):format(d.n) or nil end,
    games = function(d) return d.text and ("Open games: " .. d.text) or nil end,
    repair = function(d)
        local parts = {}
        if tonumber(d.durability) and d.durability < ns.SPLASH_REPAIR then parts[#parts+1] = ("lowest piece %d%%"):format(d.durability) end
        if tonumber(d.free) and d.free < ns.SPLASH_BAGS then parts[#parts+1] = d.free == 1 and "1 bag slot free" or (d.free .. " bag slots free") end
        return #parts > 0 and ("Repair and bags: " .. table.concat(parts, ", ")) or nil
    end,
    tip = function(d) return d.text and ("Tip of the day: " .. d.text) or nil end,
}
function ns.splashPieceFlip(ui, key)
    local c = ns.splashConf(ui)
    c.pieces[key] = not (c.pieces[key] ~= false)
    return c.pieces[key]
end
function ns.splashPieceFind(word)
    word = tostring(word or ""):lower()
    if word == "" then return nil end
    for _, p in ipairs(ns.SPLASH_PIECES) do
        if p.key == word or p.name:lower() == word or (p.full and p.full:lower() == word) then return p end
    end
    return nil
end
local function one(c, field, list, first)
    for _, v in ipairs(list) do if (type(v) == "table" and v.key or v) == c[field] then return end end
    c[field] = first
end
function ns.splashConf(ui)
    ui.splash = type(ui.splash) == "table" and ui.splash or {}
    local c = ui.splash
    one(c, "when", ns.SPLASH_WHEN, "day")
    one(c, "seconds", ns.SPLASH_SECONDS, 8)
    one(c, "size", ns.SPLASH_SIZES, "normal")
    one(c, "place", ns.SPLASH_PLACES, "top")
    one(c, "sound", ns.SPLASH_SOUNDS, "none")
    one(c, "color", ns.SPLASH_COLORS, "bone")
    c.pieces = type(c.pieces) == "table" and c.pieces or {}
    return c
end
function ns.splashPick(list, key) for _, v in ipairs(list) do if v.key == key then return v end end return list[1] end
function ns.splashPieceOn(ui, key) return ns.splashConf(ui).pieces[key] ~= false end
-- Should the splash show at this login? day: today's date as text. Marks the day when it says yes.
function ns.splashDue(ui, day, on)
    local c = ns.splashConf(ui)
    if on == false or c.when == "off" then return false end
    if c.when == "day" and c.lastDay == day then return false end
    c.lastDay = day
    return true
end
-- The lines. info: {guild, name, rank, favor, target, waiting = {{title, n, view}}, step = {text, view},
-- news = {text, view}, and one table for each added line: its facts, view and open}. Each line: {text, view, kind}.
-- Every line can be turned off, and an added line shows only when it has something to say.
function ns.splashLines(ui, info)
    local out = {}
    local made = {}
    made.emblem = function() return {text = info.guild or "Undead Lords", kind = "title"} end
    made.you = function()
        if not info.name then return nil end
        local you = info.name .. (info.rank and (", " .. info.rank) or "")
        if tonumber(info.favor) and tonumber(info.target) and info.target > 0 then
            local left = math.max(0, info.target - info.favor)
            you = you .. (left > 0 and (". %d Favor to your next rank"):format(left) or ". Your Favor is complete")
        end
        return {text = you, view = info.youView}
    end
    made.waiting = function()
        local parts, first = {}, nil
        for i, w in ipairs(info.waiting or {}) do
            if i <= 3 then parts[#parts+1] = ("%d %s"):format(w[2], w[1]) end
            first = first or w[3]
        end
        return {text = #parts > 0 and ("Waiting for you: " .. table.concat(parts, ", ")) or "Nothing is waiting for you", view = first}
    end
    made.next = function() return info.step and {text = "Next: " .. info.step.text, view = info.step.view} or nil end
    made.news = function() return info.news and {text = info.news.text, view = info.news.view} or nil end
    for _, p in ipairs(ns.SPLASH_PIECES) do
        if ns.splashPieceOn(ui, p.key) then
            local line
            if made[p.key] then line = made[p.key]()
            elseif type(info[p.key]) == "table" then
                local text = ns.SPLASH_TEXT[p.key](info[p.key])
                if text then line = {text = text, view = info[p.key].view, open = info[p.key].open} end
            end
            if line then line.kind = line.kind or p.key; out[#out+1] = line end
        end
    end
    return out
end

-- 0.161.0: a splash line as the mockup's card: its heading, and the fact beside it.
ns.SPLASH_HEADS = {you = "You", waiting = "Waiting for you", next = "Next step", news = "News"}
function ns.splashSplit(line)
    local head = ns.SPLASH_HEADS[line.kind]
    if not head then
        for _, p in ipairs(ns.SPLASH_PIECES) do if p.key == line.kind then head = p.full or p.name end end
    end
    local text = tostring(line.text or "")
    if line.kind == "you" or line.kind == "news" then return head, text end
    if line.kind == "missed" then return text:match("^(.-): (.+)$") end
    -- 0.253.0: a page of its own, as Back from a break, names each line itself. The name was left out before.
    if not line.kind then
        local name, rest = text:match("^([^:]-): (.+)$")
        return name or "", ((rest or text):gsub("^%l", string.upper))
    end
    if text == "Nothing is waiting for you" then return head, "Nothing right now" end
    -- The line's own opening words say what the heading already says.
    local fact = text:match("^[^:]-: (.+)$") or text
    return head, (fact:gsub("^%l", string.upper))
end
