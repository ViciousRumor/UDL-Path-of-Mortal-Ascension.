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
-- Six kinds of marked enemy. When an enemy is more than one, the first kind in this order wins.
ns.MARK_KINDS = {
    {key = "crownthief", name = "Crown-thief", icon = "icon:INV_Crown_01"},
    {key = "bounty", name = "Bounty", icon = "icon:INV_Misc_Coin_01"},
    {key = "kos", name = "Kill on Sight", icon = "raid8"},
    {key = "blacklist", name = "Black List", icon = "raid7"},
    {key = "wanted", name = "Most Wanted", icon = "raid8"},
    {key = "hunted", name = "The Hunted", icon = "icon:Ability_Hunter_SniperShot"},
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
    if icon:find("^icon:") then return "Interface\\Icons\\" .. icon:sub(6) end
    return "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
end
function ns.markTint(c)
    for _, t in ipairs(ns.MARK_TINTS) do if t.key == c.tint then return t.rgb end end
    return nil
end
-- Which kinds an enemy is, best first. on: a table of feature switches by kind (false leaves the kind out).
function ns.plateKinds(db, name, now, today, on)
    on = on or {}
    local out, n = {}, short(name)
    local crown = ns.crown and ns.crown(db)
    if on.crownthief ~= false and crown and crown.thief and ns.sameName(crown.thief, n) then out[#out+1] = "crownthief" end
    if on.bounty ~= false and ns.openBountiesOn and #ns.openBountiesOn(db, name, today) > 0 then out[#out+1] = "bounty" end
    local g = ns.guildWar(db)
    if g.kos[n] then out[#out+1] = "kos" end
    if on.blacklist ~= false and ns.onBlacklist and ns.onBlacklist(db, n, now) then out[#out+1] = "blacklist" end
    if not g.kos[n] and ns.wantedReason(db, name, now) then out[#out+1] = "wanted" end
    if on.hunted ~= false and ns.huntedTier and (ns.huntedTier(db, n)) > 0 then out[#out+1] = "hunted" end
    return out
end
-- The one mark a nameplate carries: the best kind the member has not turned off.
function ns.plateKind(db, ui, name, now, today, on)
    for _, kind in ipairs(ns.plateKinds(db, name, now, today, on)) do
        if ns.markConf(ui, kind).on then return kind end
    end
    return nil
end
-- /bl mark: one word sets one thing. Returns the line to print, or nil and why.
function ns.markSet(ui, kind, word, rest)
    local c = ns.markConf(ui, kind)
    if not c then return nil, "No such mark. Try kos, wanted, bounty, blacklist, hunted or crownthief" end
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
        if want == "coin" then c.icon = "icon:INV_Misc_Coin_01"; return name .. " mark icon: Coin" end
        if want == "crown" then c.icon = "icon:INV_Crown_01"; return name .. " mark icon: Crown" end
        for i, r in ipairs(ns.RAID_MARKS) do if r:lower() == want then c.icon = "raid" .. i; return name .. " mark icon: " .. r end end
        for _, cl in ipairs(ns.MARK_CLASSES) do if cl:lower() == want then c.icon = "class:" .. cl; return name .. " mark icon: " .. proper(cl) end end
        return nil, "typed"
    end
    return nil, "Try /bl mark kos icon skull, size, place, tint, glow, off or reset"
end

-- The full enemy card --------------------------------------------------------------------------------------------
ns.CARD_PIECES = {{key = "race", name = "Race"}, {key = "guild", name = "Guild"}, {key = "history", name = "History"},
    {key = "stealth", name = "Stealth"}, {key = "target", name = "On you"}, {key = "range", name = "Range"}, {key = "spec", name = "Spec"}}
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
ns.SPLASH_PIECES = {{key = "emblem", name = "Emblem"}, {key = "you", name = "You"}, {key = "waiting", name = "Waiting"},
    {key = "next", name = "Next step"}, {key = "news", name = "News"}}
function ns.splashConf(ui)
    ui.splash = type(ui.splash) == "table" and ui.splash or {}
    local c = ui.splash
    local function one(field, list, first)
        local ok = false
        for _, v in ipairs(list) do if (type(v) == "table" and v.key or v) == c[field] then ok = true end end
        if not ok then c[field] = first end
    end
    one("when", ns.SPLASH_WHEN, "day")
    one("seconds", ns.SPLASH_SECONDS, 8)
    one("size", ns.SPLASH_SIZES, "normal")
    one("place", ns.SPLASH_PLACES, "top")
    one("sound", ns.SPLASH_SOUNDS, "none")
    one("color", ns.SPLASH_COLORS, "bone")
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
-- The lines, five at most. info: {guild, name, rank, favor, target, waiting = {{title, n, view}}, step = {text, view},
-- news = {text, view}}. Each line: {text, view, kind}.
function ns.splashLines(ui, info)
    local out = {}
    if ns.splashPieceOn(ui, "emblem") then out[#out+1] = {text = info.guild or "Undead Lords", kind = "title"} end
    if ns.splashPieceOn(ui, "you") and info.name then
        local you = info.name .. (info.rank and (", " .. info.rank) or "")
        if tonumber(info.favor) and tonumber(info.target) and info.target > 0 then
            local left = math.max(0, info.target - info.favor)
            you = you .. (left > 0 and (". %d Favor to your next rank"):format(left) or ". Your Favor is complete")
        end
        out[#out+1] = {text = you, view = info.youView, kind = "you"}
    end
    if ns.splashPieceOn(ui, "waiting") then
        local parts, first = {}, nil
        for i, w in ipairs(info.waiting or {}) do
            if i <= 3 then parts[#parts+1] = ("%d %s"):format(w[2], w[1]) end
            first = first or w[3]
        end
        out[#out+1] = {text = #parts > 0 and ("Waiting for you: " .. table.concat(parts, ", ")) or "Nothing is waiting for you", view = first, kind = "waiting"}
    end
    if ns.splashPieceOn(ui, "next") and info.step then out[#out+1] = {text = "Next: " .. info.step.text, view = info.step.view, kind = "next"} end
    if ns.splashPieceOn(ui, "news") and info.news then out[#out+1] = {text = info.news.text, view = info.news.view, kind = "news"} end
    return out
end
