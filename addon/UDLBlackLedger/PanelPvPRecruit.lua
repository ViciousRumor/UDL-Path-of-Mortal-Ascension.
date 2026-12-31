local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- These choices belong beside the existing recruiting controls, outside the Officer amount list.
function G.pvpRecruitSettings()
    for _, s in ipairs(ns.PVP_RECRUIT) do
        G.settingChoice(s.name, ns.pveSay(s.key, s.default), function()
            assert(ns.archLich(roster, me), "Only the Arch Lich sets PvP recruiting")
            local value = ns.pvpRecruitValue(db, roster, s)
            return G.pveSet(s.key, value == nil and s.default or ns.cycleNext(s.choices, value))
        end, function()
            local value = ns.pvpRecruitValue(db, roster, s)
            return G.settingTwo(s.name, s.line), value and ns.pveSay(s.key, value) or "Reset"
        end)
        G.settingGone(function() return not ns.archLich(roster, me) end)
    end
end

function G.pvpRecruitAccess()
    if not (db and me and G.featureOn("pvpreview") and G.talkOn()) or G.streaming() then return end
    return ns.pvpRecruitPolicy(db, roster, me)
end

function G.pvpClear()
    G.pvpMatch = nil
    local p = G.pvpPane
    if p then
        p:Hide()
        p.line:SetText("")
        p.pick, p.confirm = nil, nil
    end
end

function G.pvpEligible(name, now)
    return not (ns.sameName(name, me) or G.inGuild(name) or G.talkGet(name) or ns.avoidLine(db, name, now))
end

-- A visible guild rules a player out. No visible guild still needs the recruiter's confirmation.
function G.pvpGuildKnown(name)
    local unit = G.frameUnit(name)
    return unit and (G.plateGuild(unit) or "") ~= ""
end

function G.pvpCollect(rows, policy)
    local now, world = G.serverNow(), G.whereAmI()
    local realm = (type(rows) == "table" and rows.localRealm) or world.normalized or world.realm
    local list = ns.pvpShortlist(rows, me, realm and realm:gsub("[%s'%-]", ""):lower(), policy, function(name)
        return G.pvpEligible(name, now) and not G.pvpGuildKnown(name)
    end)
    G.pvpMatch = {owner = me, book = db, at = now, list = list, policy = policy}
end

-- Recheck every time, including after Undo, a roster change or another recruiter adding a name.
function G.pvpChoices(now)
    local policy, match = G.pvpRecruitAccess(), G.pvpMatch
    if not policy then G.pvpClear(); return end
    local list = {}
    if match then
        if match.owner ~= me or match.book ~= db or now < match.at or now - match.at >= 1800
            or match.policy.pvpkb ~= policy.pvpkb or match.policy.pvphk ~= policy.pvphk then
            G.pvpClear()
        else
            for _, r in ipairs(match.list) do
                if not r.guild and G.pvpEligible(r.name, now) then list[#list+1] = r end
            end
        end
    end
    return list, policy.canAdd
end

function G.pvpChoose(p, action)
    local pick = p.pick
    local list, add = G.pvpChoices(G.serverNow())
    local index
    for i, r in ipairs(list or {}) do if r == pick then index = i end end
    assert(index, "This player is no longer available")
    if action == "next" then
        p.pick, p.confirm = list[index % #list + 1], nil
        return
    end
    assert(add, "You may only review these players")
    if G.pvpGuildKnown(pick.name) then
        p.confirm, pick.guild = nil, true
        return "This player has a guild"
    end
    if action == "review" then p.confirm = pick; return end
    assert(action == "add" and p.confirm == pick, "Check this player first")
    p.confirm = nil
    local entry = G.talkAdd(pick.name, "Battleground", "")
    return entry.name .. " is on Interested"
end

function G.pvpBuild(parent)
    local p = CreateFrame("Frame", nil, parent)
    G.pvpPane = p
    p.line = p:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    p.next = G.recruitButton(p, "Next player", 108, function() return G.pvpChoose(p, "next") end)
    p.review = G.recruitButton(p, "Review player", 126, function() return G.pvpChoose(p, "review") end)
    p.add = G.recruitButton(p, "Add to Interested", 150, function() return G.pvpChoose(p, "add") end)
    p.cancel = G.recruitButton(p, "Cancel", 84, function() p.confirm = nil end)
    G.skinAll(p, views.recruitment)
    return p
end

function G.pvpReview(parent, width, y, now)
    local list, add = G.pvpChoices(now)
    if not list then return y end
    local p = G.pvpPane or G.pvpBuild(parent)
    local index = 1
    for i, r in ipairs(list) do if r == p.pick then index = i end end
    local pick = list[index]
    p.pick = pick
    if pick ~= p.confirm or not add then p.confirm = nil end
    p:ClearAllPoints()
    p:SetPoint("TOPLEFT", 0, -y)
    p:SetWidth(width)
    local text = "PvP: no matches to review"
    if pick then
        text = ("PvP %d of %d: %s, %d killing blows, %d honorable kills"):format(index, #list, pick.name, pick.kb, pick.hk)
        if p.confirm then text = "Confirm " .. pick.name .. " has no guild and is on your realm before adding" end
    end
    p.line:SetText(safeText(text))
    p.line:ClearAllPoints()
    G.formLabelAt(p.line, p, 8, 0, width - 16)
    local high = G.formRowTall(p.line, 26)
    local buttons = {}
    local function show(b, on)
        b:SetShown(on and true or false)
        if on then buttons[#buttons+1] = b end
    end
    show(p.next, #list > 1 and not p.confirm)
    show(p.review, pick and add and not p.confirm)
    show(p.add, p.confirm)
    show(p.cancel, p.confirm)
    if #buttons > 0 then high = high + G.cardLine(p, buttons, 8, -high, width - 16) end
    p:SetHeight(high)
    p:Show()
    return y + high + 4
end
