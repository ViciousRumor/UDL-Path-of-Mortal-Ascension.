-- The Macro Creator: templates to start from, a check against the game's limits, an icon search
-- by name (the character's spells and items) beside every icon the game has, and the guild's macro
-- library (any member publishes; the author or Inner Council removes).
-- WoW: Forever runs the modern client, so macro conditions such as [@mouseover] and [mod:shift] work.
local _, ns = ...

ns.MACRO_BODY_MAX = 255
ns.MACRO_NAME_MAX = 16

-- Templates. {spell} is filled with the spell (or item) chosen; {name} with a character's name.
ns.MACRO_TEMPLATES = {
    {class = "", title = "Mouseover help", body = "#showtooltip {spell}\n/cast [@mouseover,help,nodead][] {spell}"},
    {class = "", title = "Mouseover harm", body = "#showtooltip {spell}\n/cast [@mouseover,harm,nodead][] {spell}"},
    {class = "", title = "Focus cast", body = "#showtooltip {spell}\n/cast [@focus,exists,nodead][] {spell}"},
    {class = "", title = "Self-cast with Alt", body = "#showtooltip {spell}\n/cast [mod:alt,@player][] {spell}"},
    {class = "", title = "Stop casting, then cast", body = "#showtooltip {spell}\n/stopcasting\n/cast {spell}"},
    {class = "", title = "Trinket with a cast", body = "#showtooltip {spell}\n/use 13\n/cast {spell}"},
    {class = "", title = "Set focus", body = "/focus [@mouseover,exists][]"},
    {class = "", title = "Assist a leader", body = "/assist {name}"},
    {class = "", title = "Mark target with a skull", body = "/tm [@target] 8"},
    {class = "", title = "Hail the guild", body = "/g Hail, Undead Lords. Myrkul keeps the count."},
    {class = "Warrior", title = "Charge or Intercept", body = "#showtooltip\n/cast [stance:1] Charge; [stance:3] Intercept"},
    {class = "Rogue", title = "Opener from stealth", body = "#showtooltip\n/cast [stealth] Ambush; Sinister Strike"},
    {class = "Mage", title = "Mouseover Polymorph", body = "#showtooltip Polymorph\n/cast [@mouseover,harm,nodead][] Polymorph"},
    {class = "Priest", title = "Mouseover shield", body = "#showtooltip Power Word: Shield\n/cast [@mouseover,help,nodead][] Power Word: Shield"},
    {class = "Warlock", title = "Focus Fear", body = "#showtooltip Fear\n/cast [@focus,harm,nodead][] Fear"},
    {class = "Hunter", title = "Pet attack with a shot", body = "#showtooltip Arcane Shot\n/petattack\n/cast Arcane Shot"},
    {class = "Druid", title = "Mouseover Healing Touch", body = "#showtooltip Healing Touch\n/cast [@mouseover,help,nodead][] Healing Touch"},
    {class = "Paladin", title = "Mouseover Holy Light", body = "#showtooltip Holy Light\n/cast [@mouseover,help,nodead][] Holy Light"},
    {class = "Shaman", title = "Interrupt with Earth Shock", body = "#showtooltip Earth Shock\n/stopcasting\n/cast Earth Shock"},
}

function ns.fillTemplate(body, values)
    return (tostring(body or ""):gsub("{(%a+)}", function(key)
        local v = values and values[key]
        if v and v ~= "" then return v end
        return "{" .. key .. "}"
    end))
end

-- Check a macro against the game's limits. Returns ok, list of problems (blocking), list of notes.
function ns.checkMacro(name, body)
    local problems, notes = {}, {}
    name, body = tostring(name or ""), tostring(body or "")
    if name:gsub("%s", "") == "" then problems[#problems + 1] = "Give the macro a name." end
    if #name > ns.MACRO_NAME_MAX then problems[#problems + 1] = ("The name is %d characters; the game allows %d."):format(#name, ns.MACRO_NAME_MAX) end
    if body:gsub("%s", "") == "" then problems[#problems + 1] = "The macro is empty." end
    if #body > ns.MACRO_BODY_MAX then problems[#problems + 1] = ("The macro is %d characters; the game allows %d."):format(#body, ns.MACRO_BODY_MAX) end
    if body:find("{%a+}") then problems[#problems + 1] = "Fill in the {placeholders}." end
    local n = 0
    for line in (body .. "\n"):gmatch("(.-)\n") do
        n = n + 1
        if line ~= "" and not line:match("^%s*[/#]") then
            notes[#notes + 1] = ("Line %d does not start with / or #; the game will say it as chat."):format(n)
        end
    end
    return #problems == 0, problems, notes
end

-- Free macro slots: general (account-wide) and character-specific.
function ns.macroSlots(numGeneral, numCharacter, maxGeneral, maxCharacter)
    return math.max(0, (maxGeneral or 120) - (numGeneral or 0)), math.max(0, (maxCharacter or 18) - (numCharacter or 0))
end

-- Library format: id, title, class, icon, body, time.
function ns.encodeMacro(m)
    return ns.pack(ns.LIB_TAG.macro, {m.id, m.title, m.class or "", tostring(m.icon or ""), m.body, m.at or 0})
end

function ns.decodeMacro(f)
    if #f ~= 6 or f[1] == "" then return nil end
    local title = tostring(f[2]):sub(1, ns.MACRO_NAME_MAX)
    local body = tostring(f[5])
    if title == "" or body == "" or #body > ns.MACRO_BODY_MAX then return nil end
    local icon = tonumber(f[4]) or (f[4] ~= "" and f[4]) or nil
    return {id = f[1], title = title, class = f[3] or "", icon = icon, body = body, at = tonumber(f[6]) or 0}
end

-- Icons by name: named = list of {name, icon, kind}. Returns matches for the query, spells first.
function ns.searchIcons(named, query)
    query = tostring(query or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local out, seen = {}, {}
    for _, e in ipairs(named) do
        if e.icon and (query == "" or tostring(e.name):lower():find(query, 1, true)) then
            local key = tostring(e.icon) .. ":" .. tostring(e.name)
            if not seen[key] then seen[key] = true; out[#out + 1] = e end
        end
    end
    table.sort(out, function(a, b)
        if a.kind ~= b.kind then return a.kind == "spell" end
        return a.name < b.name
    end)
    return out
end
