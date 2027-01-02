local _, ns = ...

-- Leader calls (0.151.0, owner request of December 21, 2026). The group's leader gives one short order and every member with
-- the Black Ledger sees it large, with an icon, words and a sound. Open world only: group messages wait inside instances.
ns.CALLS = {
    {key = "attack", name = "Attack", icon = "Interface\\Icons\\Ability_DualWield", color = "crimson"},
    {key = "fallback", name = "Fall back", icon = "Interface\\Icons\\Ability_Rogue_Sprint", color = "gold"},
    {key = "regroup", name = "Regroup", icon = "Interface\\Icons\\INV_BannerPVP_01", color = "blue"},
    {key = "hide", name = "Hide", icon = "Interface\\Icons\\Ability_Stealth", color = "purple"},
}
ns.CALL_BY = {}
for _, c in ipairs(ns.CALLS) do ns.CALL_BY[c.key] = c end
ns.CALL_OWN = 4          -- calls of the leader's own
ns.CALL_LETTERS = 20
ns.CALL_BYTES = 80
ns.CALL_GAP = 2          -- seconds between two calls in one group
ns.CALL_LATE = 10        -- a call older than this was held somewhere and is no longer true
ns.CALL_POST = 15        -- seconds the last call may still be posted in chat
ns.CALL_SECS = {3, 4, 6, 8}
ns.CALL_SIZES = {{key = "medium", name = "Medium", px = 28}, {key = "large", name = "Large", px = 40}, {key = "huge", name = "Huge", px = 56}}
ns.CALL_PLACES = {{key = "top", name = "Top", point = "TOP", y = -150}, {key = "upper", name = "Upper middle", point = "CENTER", y = 220},
    {key = "middle", name = "Middle", point = "CENTER", y = 60}, {key = "low", name = "Lower middle", point = "CENTER", y = -180}}

local function clean(text) return (tostring(text or ""):gsub("[|:%c]", ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function utf8Len(s) return (select(2, s:gsub("[^\128-\191]", ""))) end
local function utf8Sub(s, maxChars, maxBytes)
    local count, cut = 0, #s
    for i = 1, #s do
        local b = s:byte(i)
        if b < 128 or b >= 192 then
            count = count + 1
            if count > maxChars or (maxBytes and i - 1 > maxBytes) then cut = i - 1; break end
        elseif maxBytes and i > maxBytes then
            break
        end
    end
    if maxBytes and cut > maxBytes then
        while cut > 0 and s:byte(cut) >= 128 and s:byte(cut) < 192 do cut = cut - 1 end
        if cut > 0 and cut > maxBytes then cut = cut - 1 end
    end
    return s:sub(1, cut)
end
-- Your choices, filled from the defaults. Nothing needs setting.
function ns.callConf(ui)
    ui.leadCalls = type(ui.leadCalls) == "table" and ui.leadCalls or {}
    local c = ui.leadCalls
    c.size, c.place, c.secs, c.color = c.size or "large", c.place or "upper", tonumber(c.secs) or 4, c.color or "call"
    c.own = type(c.own) == "table" and c.own or {}
    return c                   -- c.allow: assistants may call. c.post: offer the chat line. c.own[1 to 4] = {text, icon}
end
-- Keep, change or empty one of your own calls. icon is a raid mark, 1 to 8.
function ns.callSetOwn(ui, i, text, icon)
    i = tonumber(i)
    assert(i and i >= 1 and i <= ns.CALL_OWN and i % 1 == 0, "Your own calls are 1 to " .. ns.CALL_OWN)
    text = clean(text)
    assert(utf8Len(text) <= ns.CALL_LETTERS and #text <= ns.CALL_BYTES, "A call is " .. ns.CALL_LETTERS .. " letters at most")
    local own = ns.callConf(ui).own
    icon = math.max(1, math.min(8, math.floor(tonumber(icon) or own[tostring(i)] and own[tostring(i)].icon or i)))
    own[tostring(i)] = text ~= "" and {text = text, icon = icon} or nil
    return own[tostring(i)]
end
function ns.callIcon(kind)
    if ns.CALL_BY[kind] then return ns.CALL_BY[kind].icon end
    return "Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. (tonumber(kind) or 8)
end
-- What the leader can call: the four, then their own. n is the key binding's number.
function ns.callList(ui)
    local out = {}
    for i, c in ipairs(ns.CALLS) do out[#out+1] = {n = i, kind = c.key, text = c.name} end
    local own = ns.callConf(ui).own
    for i = 1, ns.CALL_OWN do
        local o = own[tostring(i)]
        if o then out[#out+1] = {n = #ns.CALLS + i, kind = tostring(o.icon), text = o.text} end
    end
    return out
end
-- Only the leader, and an assistant while the leader allows it.
function ns.callMay(role, allowed) return role == "leader" or (role == "assistant" and allowed == true) end
-- On the group prefix: "C:when:kind:words" is a call, "A:1" or "A:0" says if assistants may call.
function ns.callText(kind, text, at) return ("C:%d:%s:%s"):format(at, kind, utf8Sub(clean(text), ns.CALL_LETTERS, ns.CALL_BYTES)) end
function ns.callAllowText(on) return "A:" .. (on and 1 or 0) end
function ns.callRead(msg)
    msg = tostring(msg)
    local allow = msg:match("^A:([01])$")
    if allow then return {allow = allow == "1"} end
    local at, kind, text = msg:match("^C:(%d+):(%w+):([^:|%c]*)$")
    if not at then return nil end
    if ns.CALL_BY[kind] then text = ns.CALL_BY[kind].name
    elseif not kind:match("^[1-8]$") or text == "" or utf8Len(text) > ns.CALL_LETTERS or #text > ns.CALL_BYTES then return nil end
    return {at = tonumber(at), kind = kind, text = text}
end
-- Take a call that was heard? last: when the last one shown was given.
function ns.callTake(rec, last, now)
    if now - rec.at > ns.CALL_LATE or rec.at - now > ns.CALL_LATE then return false, "too old" end
    if last and rec.at - last < ns.CALL_GAP then return false, "too soon" end
    return true
end
ns.PRACTICE_CALLS = {"lead", "replace", "assistant", "member", "inside"}

-- Rank points (0.151.0): the game's own currency list is asked for one named Rank Points. Its cap may be a week's own, or a
-- season total that rises each week. Returns have, cap, or nil when this is not a capped currency.
function ns.rankFrom(info)
    if type(info) ~= "table" or type(info.name) ~= "string" then return nil end
    local week, max = tonumber(info.maxWeeklyQuantity) or 0, tonumber(info.maxQuantity) or 0
    if week > 0 then return tonumber(info.quantityEarnedThisWeek) or 0, week, "week" end
    if max > 0 then return tonumber(info.useTotalEarnedForMaxQty and info.totalEarned or info.quantity) or 0, max, "season" end
    return tonumber(info.quantity) or 0, nil
end
function ns.rankNamed(name) name = tostring(name or ""):lower(); return name:find("rank point", 1, true) ~= nil or name:find("ranking point", 1, true) ~= nil end
ns.RANK_IDS = 6000          -- how many currency numbers are looked at, once
