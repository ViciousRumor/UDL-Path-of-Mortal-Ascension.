local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: the PvP tab (0.103.0). Function definitions only. See PanelStart.lua.

function G.boardRows() return (ns.bountyBoard(db, G.today(), G.serverNow())) end

function G.bountyId(b) return b and b.id or nil end
function G.bountyPayId(b)
    if not b then return nil end
    if b.guildwide then
        local d = G.gbOwe(b)
        return b.id .. ":" .. tostring(d and d.claim or "")
    end
    return b.id
end
function G.bountyZoneId(b)
    if not b then return nil end
    if b.guildwide then
        local z = b.zones and b.zones[#b.zones]
        return b.id .. ":" .. tostring(z and z.zone or "") .. ":" .. #(b.zones or {})
    end
    return b.id
end
function G.bountySubKeys() return {"bounties_pledge", "bounties_close", "bounties_paid", "bounties_zone"} end

function G.refreshBounties()
    G.pvpEnsureHooks()
    ns.kosSettle(db)
    local today = G.today()
    local rows = ns.bountyBoard(db, today, G.serverNow())
    local prevId = G.picks and G.picks.bounties and G.picks.bounties.id
    local userPick = G.userPicked and G.userPicked.bounties
    G.bounty = G.pvpSyncPick("bounties", {"bounties_pledge", "bounties_close"}, rows, G.bounty, G.bountyId, function() G.pledgeBox:SetText("") end)
    local selected = rows[G.bounty]
    if userPick then G.userPick("bounties_paid"); G.userPick("bounties_zone") end
    G.pickMark("bounties_paid", G.bountyPayId(selected), G.bounty)
    G.pickMark("bounties_zone", G.bountyZoneId(selected), G.bounty)
    local newId = G.bountyId(selected)
    if prevId ~= nil and prevId ~= newId then G.pledgeBox:SetText("") end
    G.bountyHeading:SetText("Bounty board of <Undead Lords>")
    local rule = ns.bountyRule(db)
    local open = selected and selected.status == "Open" and not selected.claim
    local auto = selected and selected.auto or false
    G.pledgeBox:SetShown(open and auto or false); G.pledgeButton:SetShown(open and auto or false)
    if auto and open then G.pledgeButton:SetText(ns.myPledge(selected, me) and "Change pledge" or "Pledge gold") end
    views.bounties.withdraw:SetShown(open and ns.sameName(selected.placer, me) or false)
    views.bounties.remove:SetShown(open and not auto and (roster[me] and roster[me].rank) == "Inner Council" or false)
    local mine = auto and selected.claim and ns.myPledge(selected, me)
    views.bounties.paid:SetShown(selected and selected.claim and not selected.paid and (ns.sameName(selected.placer, me) or (mine and not mine.paid)) or false)
    local council = (roster[me] and roster[me].rank) == "Inner Council"
    if views.bounties.rule then
        views.bounties.rule:SetShown(council)
        views.bounties.rule:SetText(rule.open and "Placing: all members" or "Placing: Knights and up")
    end
    G.bountyRuleLine = (rule.open and "Recruits, Initiates and Squires may place bounties" or "Only Knights and Inner Council may place bounties")
        .. (rule.by and (" (set by " .. safeText(rule.by) .. ")") or " (the default)") .. "."
    G.gbButtons(selected)
    G.gbPlaceDraw()
    -- 0.234.0: the board is a row of wanted cards, the open one's facts stand under them, and Place Bounty is
    -- one form on a panel.
    if (G.bountyCards(rows, today) or 0) > 0 then G.bountyHeading:SetText("") end
    local lines = G.bountyModernLines(selected, today)
    G.placeBountyLay(rule)
    G.bountyDetails(table.concat(lines, "\n"))
    views.placebounty.days:SetText("Lasts " .. ns.BOUNTY_DAYS[G.days] .. (ns.BOUNTY_DAYS[G.days] == 1 and " day" or " days"))
end

-- 0.234.0: what a bounty's card and its facts say of its state. short: for the card.
function G.bountyState(b, today, short)
    local c = b.claim and b.claims and b.claims[b.claim]
    if b.guildwide then
        local now = G.serverNow()
        if b.status ~= "Open" then return b.status == "Withdrawn" and "Withdrawn" or "Removed by " .. safeText(b.closed.by), "Closed" end
        if ns.gbOpen(b, now) then return "Open until " .. ns.displayDate(b.expiresOn), "Guild bounty" end
        return #ns.gbTaken(b) >= b.shares and "Every kill claimed" or "Expired", "Closed"
    end
    if b.status == "Withdrawn" and not ns.bountyOwed(b) then return "Withdrawn", "Closed" end   -- 0.255.0: a kill before it still counts
    if b.status == "Removed" then return "Removed by " .. safeText(b.closedBy or "Inner Council"), "Closed" end
    if c and b.auto then return "Claimed by " .. safeText(c.hunter) .. (short and "" or G.lateText(b)), "Claimed" end
    if c then
        if short then return "Claimed by " .. safeText(c.hunter), b.paid and "Paid" or "Claimed" end
        return "Claimed by " .. safeText(c.hunter) .. (c.source == "honorable kill" and ", honorable kill" or "")
            .. (b.paid and ", paid" or ", not yet paid" .. G.lateText(b)), b.paid and "Paid" or "Claimed"
    end
    if b.auto then return "Open until claimed", "Automatic" end
    if b.expiresOn < today then return "Expired", "Closed" end
    return "Open until " .. ns.displayDate(b.expiresOn), "Wanted"
end

-- The board's cards: three to a row, the page that holds the open bounty. A card opens its bounty, as < Bounty and
-- Bounty > do. Returns how high the row is, 0 where there is none.
function G.bountyCards(rows, today)
    local v = views.bounties
    local on = #rows > 0
    local per = 3
    if v.prev then v.prev:SetShown(#rows > per); v.next:SetShown(#rows > per) end
    if not (on or v.mCards) then return 0 end
    v.mCards = v.mCards or {}
    local C = ns.MODERN_COLORS
    local W = tonumber(v:GetWidth()) or 0
    if W < 300 then W = 549 end
    local gap, pad = 8, 8
    local w = (W - gap * (per - 1)) / per
    -- The cards follow the member's text size a little way, so three still stand side by side.
    local ts = G.clamp(db.ui.textSize or 12, 10, 14)
    local first = math.floor((G.bounty - 1) / per) * per
    local tall, laid = 0, {}
    for i = 1, per do
        local b, c = on and rows[first + i] or nil, v.mCards[i]
        if b and not c then
            c = CreateFrame("Button", nil, v)
            c.fill = ns.skinBox(c, c, "BACKGROUND", 1, "Fill")
            c.edge = ns.skinBox(c, c, "BACKGROUND", 2, "Edge")
            c.cap = c:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
            c.nth = c:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
            c.name = c:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge")
            c.by = c:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            c.state = c:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            c.gold = c:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge")
            c.hl = c:CreateTexture(nil, "HIGHLIGHT")
            c.hl:SetPoint("TOPLEFT", 4, -4); c.hl:SetPoint("BOTTOMRIGHT", -4, 4)
            c.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
            c.hl:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], .06)
            c:SetScript("OnClick", function(self) if self.index then G.pvpUserPick("bounties", G.bountySubKeys()); G.bounty = self.index; refresh() end end)
            v.mCards[i] = c
        end
        if c then
            c:SetShown(b ~= nil)
            c.fill:SetShown(b ~= nil); c.edge:SetShown(b ~= nil)
        end
        if b then
            local picked = first + i == G.bounty
            local state, cap = G.bountyState(b, today, true)
            c.index = first + i
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", v, "TOPLEFT", (i - 1) * (w + gap), 0)
            c:SetWidth(w)
            G.face(c.cap, math.max(8, ts - 2), false); G.face(c.nth, math.max(8, ts - 2), false)
            G.face(c.name, ts + 4, true); G.face(c.by, ts + 1, false); G.face(c.state, ts + 1, false); G.face(c.gold, ts + 5, true)
            c.cap:SetText(cap:upper())
            c.nth:SetText(#rows > per and ("%d of %d"):format(first + i, #rows) or "")
            c.name:SetText(safeText(b.target))
            c.by:SetText("Placed by " .. safeText(b.placer))
            c.state:SetText(state)
            local totalGold = tonumber(b.gold) or 0
            if b.guildwide and type(b.adds) == "table" then
                for _, a in ipairs(b.adds) do totalGold = totalGold + (tonumber(a.gold) or 0) end
            end
            c.gold:SetText(b.auto and G.autoPays(b) or (totalGold .. " gold"))
            local fill, edge = picked and C.soft or C.panel, picked and C.gold or C.divider
            c.fill:Fit(G.lookNow().card); c.edge:Fit(G.lookNow().card)
            c.fill:SetColor(fill[1], fill[2], fill[3], 1); c.edge:SetColor(edge[1], edge[2], edge[3], 1)
            c.cap:SetTextColor(C.muted[1], C.muted[2], C.muted[3]); c.nth:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
            c.name:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
            c.by:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
            c.state:SetTextColor(C.text[1], C.text[2], C.text[3])
            c.gold:SetTextColor(C.text[1], C.text[2], C.text[3])
            c.cap:ClearAllPoints(); c.cap:SetPoint("TOPLEFT", c, "TOPLEFT", pad + 2, -pad)
            c.nth:ClearAllPoints(); c.nth:SetPoint("TOPRIGHT", c, "TOPRIGHT", -pad - 2, -pad)
            local y = pad + math.ceil(tonumber((c.cap:GetStringHeight())) or 10) + 4
            for _, fs in ipairs({c.name, c.by, c.state, c.gold}) do
                fs:ClearAllPoints()
                fs:SetPoint("TOP", c, "TOP", 0, -y)
                fs:SetWidth(w - pad * 2)
                fs:SetJustifyH("CENTER")
                y = y + math.ceil(tonumber((fs:GetStringHeight())) or 12) + (fs == c.state and 4 or 2)
            end
            tall = math.max(tall, y + pad - 2)
            laid[#laid+1] = c
        end
    end
    for _, c in ipairs(laid) do c:SetHeight(tall) end
    -- The facts of the open bounty start under the cards.
    local area = _G.UDLBlackLedgerBountyScroll
    if area then
        area:SetPoint("TOPLEFT", v, "TOPLEFT", 0, on and -(tall + 8) or -26)
        area:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -26, 40)
    end
    return on and tall or 0
end

-- Under the cards: the open bounty, the hunters, who may place, and the outside bounties, each under
-- its own heading.
-- A record's own stamp as a member reads it, in their own time.
function G.stampSaid(at) local t = ns.stampTime(at); return t and ns.displayDate(t, true) or safeText(at) end
function G.bountyModernLines(selected, today)
    -- Only another addon's bounties are open: the page says the guild has none.
    local lines = not selected and #G.outsideOpen() > 0 and {"Guild bounties:", "  No bounty is open.", ""} or {}
    if selected then
        lines[#lines+1] = safeText(selected.target) .. ":"
        if selected.guildwide then
            local more = G.gbMore(selected)
            lines[#lines+1] = "  " .. (selected.reason ~= "" and safeText(selected.reason) or "No reason given")
            lines[#lines+1] = "  " .. ns.gbShort(selected) .. ". " .. (G.bountyState(selected, today))
            for i = 2, #more do lines[#lines+1] = more[i] end
        else
            lines[#lines+1] = "  " .. (selected.reason ~= "" and safeText(selected.reason) or "No reason given")
            if selected.auto then
                lines[#lines+1] = "  " .. G.autoPays(selected) .. ". " .. (G.bountyState(selected, today))
            else
                lines[#lines+1] = ("  %d gold, placed by %s"):format(selected.gold, safeText(selected.placer))
                lines[#lines+1] = "  " .. (G.bountyState(selected, today))
            end
            if selected.revenge then
                local c = selected.claim and selected.claims and selected.claims[selected.claim]
                local took = c and ns.sameName(c.hunter, selected.victim or "")
                lines[#lines+1] = ("  Revenge bonus: %dg more if %s makes the kill%s"):format(selected.revenge, safeText(selected.victim or "?"),
                    took and (selected.paid and ". Paid: the victim took their revenge" or ". Owed: the victim took their revenge") or "")
            end
            local seen = db.sightings and db.sightings[ns.bountyName(selected.target)]
            if seen then lines[#lines+1] = "  Last seen in " .. safeText(seen.zone) .. " by " .. safeText(seen.by) .. " at " .. G.stampSaid(seen.at) end
            for _, c in pairs(selected.claims or {}) do
                local ok, named = ns.claimWitnessed(c)
                lines[#lines+1] = "  " .. (c.source == "honorable kill" and "Honorable kill by " or "Killing blow by ") .. safeText(c.hunter) .. " in " .. safeText(c.zone) .. " at " .. G.stampSaid(c.killedAt)
                lines[#lines+1] = named > 0 and ("  %d of %d named witnesses confirmed for %s"):format(ok, named, safeText(c.hunter))
                    or ("  No witnesses named for " .. safeText(c.hunter))
            end
            if selected.auto then
                for _, l in ipairs(G.autoBountyMore(selected)) do
                    -- Two facts in one long line stand on a row each.
                    local one, two = l:match("^(.-%.) (.+)$")
                    if one and #l > 90 then lines[#lines+1] = "  " .. one; l = two end
                    lines[#lines+1] = "  " .. (l:gsub("^%s+", ""))
                end
            end
        end
        lines[#lines+1] = ""
    end
    local hunters = ns.hunters(db)
    if #hunters > 0 then
        lines[#lines+1] = "Hunters:"
        for _, h in ipairs(hunters) do lines[#lines+1] = ("• %s, %d claimed, %d gold paid"):format(safeText(h.name), h.claims, h.gold) end
        lines[#lines+1] = ""
    end
    lines[#lines+1] = "Who may place:"
    lines[#lines+1] = "  " .. G.bountyRuleLine
    for _, line in ipairs(G.outsideLines(10)) do lines[#lines+1] = line end
    return lines
end

-- Place Bounty: one line of help, then the form on a panel that reaches down to the buttons. Each box
-- starts on the same edge, and the reason has the room that is left.
function G.placeBountyLay(rule)
    local v = views.placebounty
    local target, gold, why = _G.UDLBlackLedgerBountyTarget, _G.UDLBlackLedgerBountyGold, _G.UDLBlackLedgerBountyReasonScroll
    if not (target and gold and why and G.placeGoldLabel and G.placeWhyLabel) then return end
    -- Each piece is placed afresh, so the row fitting (G.fitView) takes this place as its drawn place.
    local function at(x, px, py, w)
        x:ClearAllPoints(); x:SetPoint("TOPLEFT", v, "TOPLEFT", px, py)
        if w then x:SetWidth(w) end
        x.udlFit, x.udlFitSet = nil, nil
    end
    local C = ns.MODERN_COLORS
    if UDLFontHighlightSmall then G.placeWhyLabel:SetFontObject(UDLFontHighlightSmall) end
    if not v.mBox then
        -- Drawn on the screen itself, so the boxes and the labels stand over it.
        local b = v:CreateTexture(nil, "BACKGROUND")
        b.fill = ns.skinBox(v, b, "BACKGROUND", -2, "Fill")
        b.edge = ns.skinBox(v, b, "BACKGROUND", -1, "Edge")
        v.mBox = b
        v.mNote = v:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        v.mNote:SetJustifyH("LEFT")
    end
    local W, H = tonumber(v:GetWidth()) or 0, tonumber(v:GetHeight()) or 0
    if W < 300 then W = 549 end
    if H < 200 then H = 340 end
    local whole = G.gbOnNow() and G.placeGuild or false
    if whole then
        local n = ns.gbShares(db.ui)
        G.placeHelp:SetText(("Gold on a whole enemy guild, split over %d kills. At least %d gold."):format(n, ns.gbLeast(n)))
        v.mNote:SetText("The same enemy counts once an hour. Grey kills never count. You mail each hunter yourself.")
    else
        G.placeHelp:SetText((rule.open and "Any member" or "Knights and Inner Council") .. " may place a bounty. You mail the gold yourself.")
        v.mNote:SetText("The hunter claims it by a sacrifice to Myrkul within two minutes of the kill.")
    end
    G.placeHelp:SetWidth(W)
    local pad, right = 12, W - 26   -- align with the reason field inside its scroll bar
    local function wide(fs) return G.modernWide(fs) end
    local function high(fs) return math.ceil(tonumber((fs:GetStringHeight())) or 12) end
    local top = high(G.placeHelp) + 8
    local col = pad + math.max(wide(G.placeWho), wide(G.placeGoldLabel), wide(G.placeWhyLabel)) + 12
    local wl, wf, wrap = 0, 0, false
    if not whole then
        wl, wf = wide(G.revengeLabel), wide(G.revengeFor)
        wrap = col + 90 + 16 + wl + 12 + 60 + 10 + wf + 12 + 80 > right
        if wrap then col = math.max(col, pad + wl + 12) end
    end
    local step = math.max(28, high(G.placeWho) + 12)
    local y = -(top + 10)
    at(G.placeWho, pad, y - 4); at(target, col, y, right - col)
    y = y - step
    at(G.placeGoldLabel, pad, y - 4); at(gold, col, y, 90)
    if not whole then
        local x = col + 90 + 16
        if wrap then
            -- No room beside the gold: the revenge bonus has a line of its own.
            y = y - step
            at(G.revengeLabel, pad, y - 4); x = col
        else
            at(G.revengeLabel, x, y - 4); x = x + wl + 12
        end
        at(G.revengeGold, x, y, 60); x = x + 60 + 10
        at(G.revengeFor, x, y - 4); x = x + wf + 12
        at(G.revengeVictim, x, y, math.max(60, right - x))
    end
    y = y - step
    at(G.placeWhyLabel, pad, y - 4)
    -- The note stands over the buttons where the reason still keeps three lines.
    local foot = 40
    v.mNote:SetWidth(W - pad * 2)
    local noteH = high(v.mNote)
    local note = H + y - (foot + 10 + noteH + 8) >= 48
    v.mNote:SetShown(note)
    v.mNote:ClearAllPoints()
    v.mNote:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", pad, foot + 9)
    v.mNote:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -pad, foot + 9)
    v.mNote:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    why:ClearAllPoints()
    why:SetPoint("TOPLEFT", v, "TOPLEFT", col - 5, y)
    why:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -26, foot + 10 + (note and noteH + 8 or 0))
    local b = v.mBox
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -top)
    b:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", 0, foot)
    b.fill:Fit(G.lookNow().card); b.edge:Fit(G.lookNow().card)
    b.fill:SetColor(C.panel[1], C.panel[2], C.panel[3], 1); b.edge:SetColor(C.divider[1], C.divider[2], C.divider[3], 1)
    b.fill:SetShown(true); b.edge:SetShown(true)
end

function G.registerBountyEvents(f)
    G.pvpEnsureHooks()
    G.can.combatLog = false
    for bountyEvent in pairs(G.bountyEvents) do
        if bountyEvent == "UNIT_HEALTH" and f.RegisterUnitEvent then pcall(f.RegisterUnitEvent, f, "UNIT_HEALTH", "target")
        else pcall(f.RegisterEvent, f, bountyEvent) end
    end
    for _, e in ipairs(G.GAME_EVENTS) do pcall(G.gameFrame.RegisterEvent, G.gameFrame, e) end
    G.killTestOn = pcall(G.killFrame.RegisterEvent, G.killFrame, "PARTY_KILL")
end

function G.honorKills() local hk = GetPVPLifetimeStats and GetPVPLifetimeStats(); return G.readable(hk) and hk or nil end

-- A bounty target slain: the kill waits for its sacrifice to Myrkul, and the bounty is claimed once it is offered.
function G.bountySlain(b, name, source, now)
    local k = ns.bountyKill(db, b, name, G.groupGuildmates(), source, now, GetRealZoneText and GetRealZoneText() or "")
    if not k then return end
    if b.auto then k.pays = G.autoPays(b) end
    G.notice("bounties", b.auto and ("Black Ledger: %s slain. Sacrifice them to Myrkul within two minutes to claim the bounty: %s. Press Sacrifice to Myrkul on the Bounty kill tracker, or type /bl sacrifice."):format(name, G.autoPays(b))
        or ("Black Ledger: %s slain. Sacrifice them to Myrkul within two minutes to claim %s's bounty of %d gold. Press Sacrifice to Myrkul on the Bounty kill tracker, or type /bl sacrifice."):format(name, tostring(b.placer), b.gold))
    if db.ui.runAlerts ~= false then pcall(G.bigAlert, name .. ": Sacrifice to Myrkul within 2 minutes", ns.lookColor(db.ui, "runs")) end
    if G.drawTracker then pcall(G.drawTracker, "bountykill") end
end

-- The backup when the combat log is hidden: the game credits an honorable kill as a bounty target dies.
function G.honorClaim()
    local now, hk = time(), G.honorKills()
    local gained = hk and G.lastHK and hk > G.lastHK
    G.lastHK = hk or G.lastHK
    if not gained then return end
    db.recentHK = now
    if G.can.combatLog then return end
    local name = G.enemyIn("target")
    if not (type(name) == "string" and name ~= "" and G.safeBool(UnitIsDeadOrGhost, "target")) then return end
    if ns.rosterEntry and ns.rosterEntry(roster, name) then return end
    if G.lastVictim and ns.sameName(G.lastVictim, name) and now - (G.lastVictimAt or 0) < 30 then return end
    if G.lastClaimVictim and ns.sameName(G.lastClaimVictim, name) and now - (G.lastClaimAt or 0) < 30 then return end
    G.lastClaimVictim, G.lastClaimAt = name, now
    G.bountyDead(name, now)
end

-- An enemy with open bounties died to you: each waits for the one sacrifice.
function G.bountyDead(name, now)
    if ns.rosterEntry and ns.rosterEntry(roster, name) then return end
    for _, b in ipairs(ns.openBountiesOn(db, name, G.today())) do
        if not ns.sameName(b.placer, me) then G.bountySlain(b, name, "honorable kill", now) end
    end
    pcall(G.gbDead, name, now)
end

-- Kill event test (0.136.0, New ideas row 32). PARTY_KILL may say who landed a killing blow. This only counts what the
-- game lets the addon read. No kill, Souls, bounty or record comes from it, and it has a frame of its own.
-- It is a unit event, not the combat log.
function G.killTestPlace()
    local kind = G.instanceKind()
    return kind == nil and "world" or (kind == "pvp" or kind == "arena") and "battleground" or "instance"
end

-- What the game gives for one event: attacker and victim are the ids in the event, which can be secret.
function G.killTestRead(attacker, victim)
    local r = {attacker = G.readable(attacker), victim = G.readable(victim)}
    if r.victim and type(victim) == "string" then r.player = victim:find("^Player%-") ~= nil end
    if r.attacker and UnitGUID then
        local ok, mine = pcall(UnitGUID, "player")
        r.mine = ok and G.readable(mine) and mine == attacker or false
    end
    -- A secret id may still be handed to these. The name that comes back is tried the same way.
    local function nameOf(id)
        if GetPlayerInfoByGUID then
            local ok, _, _, _, _, _, name = pcall(GetPlayerInfoByGUID, id)
            if ok and G.readable(name) and type(name) == "string" and name ~= "" then return name end
        end
        if UnitNameFromGUID then
            local ok, name = pcall(UnitNameFromGUID, id)
            if ok and G.readable(name) and type(name) == "string" and name ~= "" then return name end
        end
        return nil
    end
    r.victimName, r.attackerName = nameOf(victim), nameOf(attacker)
    return r
end

function G.killTestNote(t, place, r)
    local p = t[place]
    if type(p) ~= "table" then p = {fired = 0, attacker = 0, victim = 0, name = 0, players = 0, mine = 0}; t[place] = p end
    p.fired = p.fired + 1
    if r.attacker then p.attacker = p.attacker + 1 end
    if r.victim then p.victim = p.victim + 1 end
    if r.victimName then p.name = p.name + 1 end
    if r.player then p.players = p.players + 1 end
    if r.mine then p.mine = p.mine + 1 end
    return p
end

function G.onKillTest(attacker, victim)
    if not db or G.practice or not G.featureOn("killevent") then return end
    local r = G.killTestRead(attacker, victim)
    db.killTest = type(db.killTest) == "table" and db.killTest or {}
    local place = G.killTestPlace()
    G.killTestNote(db.killTest, place, r)
    -- The names of the last one are kept until you log out, and are never saved.
    G.killTestLast[place] = {victim = r.victimName or "no name", attacker = r.attackerName or "no name"}
end

function G.killTestLines(t, last)
    if not G.featureOn("killevent") then return {"  Kill event test: off in Settings, Feature switches."} end
    t, last = t or db.killTest or {}, last or G.killTestLast
    local out = {"  Kill event (PARTY_KILL): " .. (G.killTestOn and "the game accepts it" or "the game refuses it") .. ". A test only: no kill, Souls or bounty comes from it."}
    if not G.killTestOn then return out end
    for _, p in ipairs(G.KILL_PLACES) do
        local s = t[p.key]
        if type(s) == "table" then
            local l = last[p.key]
            local function word(n, none) return n == s.fired and "readable" or n == 0 and none or ("readable %d of %d"):format(n, s.fired) end
            out[#out+1] = ("  Kill event, %s: fired %d. Attacker %s, victim %s, victim's name %s. Known players %d, your blows %d.%s"):format(
                p.name, s.fired, word(s.attacker, "secret"), word(s.victim, "secret"), word(s.name, "not readable"), s.players, s.mine, l and (" Last: " .. ns.streamText(l.victim .. " by " .. l.attacker) .. ".") or "")
        elseif p.key ~= "instance" then
            out[#out+1] = ("  Kill event, %s: not fired yet. Kill an enemy player there and check again."):format(p.name)
        end
    end
    return out
end

-- /bl killtest shows these lines alone. /bl killtest reset counts again.
function G.killTestCmd(rest)
    if tostring(rest or ""):lower():find("reset", 1, true) then
        db.killTest, G.killTestLast = nil, {}
        return "The kill event test counts again from now"
    end
    local lines = G.killTestLines()
    for i, l in ipairs(lines) do lines[i] = l:gsub("^%s+", ""):gsub("%.$", "") end
    return table.concat(lines, ". ")
end

-- Small in-game tests (0.144.0, GameTest.lua). Nothing is counted in practice, or with the switch off.
function G.gameNote(key, yes, n)
    if not db or G.practice or not G.featureOn("gametests") then return end
    ns.gameTestNote(db, key, yes, n)
end

function G.onGameTest(event, a, b)
    if event == "PVP_MATCH_ACTIVE" or event == "PLAYER_ENTERING_WORLD" then G.matchOver = nil end
    if event == "PVP_MATCH_COMPLETE" then
        G.matchOver = true
        pcall(G.phylMatchOver)
        if db and not G.practice and G.instanceKind() == "pvp" then pcall(G.capMatch) end
    end
    if not db or G.practice or not G.featureOn("gametests") then return end
    if event == "CHAT_MSG_WHISPER" then return G.whisperTest(b) end
    if event == "PLAYER_TARGET_CHANGED" then return G.gameTestLevel() end
    if event == "UPDATE_BATTLEFIELD_SCORE" then return G.gameTestScores() end
    if event == "PVP_MATCH_ACTIVE" or event == "PLAYER_ENTERING_WORLD" then return end
    if event == "PVP_MATCH_COMPLETE" then
        if C_Timer and C_Timer.After then C_Timer.After(2, function() pcall(G.gameTestScores) end) end
        return
    end
    -- Three good links are proof enough, and then chat is no longer looked at.
    if event == "CHAT_MSG_CHANNEL" then
        local r = db.gameTest and db.gameTest.links
        if r and (r.yes or 0) >= 3 then
            if G.playFacts and not G.practice then
                if not G.readable(a) then G.can.linksExtraNo = (G.can.linksExtraNo or 0) + 1
                else
                    local id = ns.questLinkIn(a)
                    if id then G.can.linksExtraYes = (G.can.linksExtraYes or 0) + 1; G.can.linksExtraLast = id end
                end
            end
            return
        end
        if not G.readable(a) then return G.gameNote("links", false) end
        local id = ns.questLinkIn(a)
        if id then G.gameNote("links", true, id) end
    end
end

-- a. An enemy far above you: the level is a number, a skull (-1) or hidden. Only 10 or more above you counts.
function G.gameTestLevel()
    if not (G.safeBool(UnitExists, "target") and G.safeBool(UnitIsPlayer, "target") and G.safeBool(UnitIsEnemy, "player", "target")) then return end
    local level, mine = G.intelLevel("target"), G.intelLevel("player") or 0
    if not level or level <= 0 then return G.gameNote("level", false) end
    if level >= mine + 10 then G.gameNote("level", true, level) end
end

function G.scoreName(info) return info.name end

-- The names on the scoreboard the game lets the addon read: how many rows, and a list of {name, faction}.
function G.scoreRows()
    local get = C_PvP and C_PvP.GetScoreInfo
    if not get then return 0, {} end
    local n, out = 0, {}
    for i = 1, 100 do
        local ok, info = pcall(get, i)
        if not ok or type(info) ~= "table" then break end
        n = n + 1
        local okName, name = pcall(G.scoreName, info)
        if okName and G.readable(name) and type(name) == "string" and name ~= "" then
            out[#out+1] = {name = name, faction = G.readableOr(info.faction)}
        end
    end
    return n, out
end

-- b. During the match and after it, at most every 20 seconds.
function G.gameTestScores()
    if G.instanceKind() ~= "pvp" then return end
    local key = G.matchOver and "after" or "names"
    G.gameScoreAt = G.gameScoreAt or {}
    if time() - (G.gameScoreAt[key] or 0) < 20 then return end
    local rows, names = G.scoreRows()
    if rows < 2 then return end
    G.gameScoreAt[key] = time()
    G.gameNote(key, #names > 1, #names)
end

-- c. A message to your own group. The game hands it back to the sender, so one member with the addon is enough.
function G.groupChannel()
    if not (IsInGroup and IsInGroup()) then return nil end
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    return IsInRaid and IsInRaid() and "RAID" or "PARTY"
end

-- Sends to the group. Returns true, or false and why.
function G.groupSend(text)
    local channel = G.groupChannel()
    if not channel then return false, "you are not in a group" end
    if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) or G.practice then return false, "the game cannot send it here" end
    local ok, result = pcall(C_ChatInfo.SendAddonMessage, ns.GROUP_PREFIX, text, channel)
    if not ok then return false, "the game refused it" end
    local codes = Enum and Enum.SendAddonMessageResult
    if codes and G.readable(result) and type(result) == "number" and result ~= codes.Success then return false, "the game refused it" end
    return true
end

function G.groupTest()
    assert(G.featureOn("gametests"), "Game tests are off in Settings, Feature switches")
    assert(not G.practice, "This needs the real game. Type /bl practice end first")
    local kind = G.instanceKind()
    assert(kind == "party" or kind == "raid", "Go inside a dungeon or raid first")
    assert(G.groupChannel(), "Join a group first")
    return G.groupTestSend(UnitAffectingCombat and G.readableOr(UnitAffectingCombat("player")) and "fight" or "group")
end
function G.groupTestSend(key)
    local t = {key = key, token = math.random(1, 999999), at = GetTime and GetTime() or time(), others = 0}
    G.groupTry = t
    local sent, why = G.groupSend(ns.groupTestText("T", t.token))
    if not sent then
        G.gameNote(key, false)
        return ns.GAME_TEST_BY[key].name .. ": blocked, " .. why
    end
    C_Timer.After(5, function() pcall(G.groupTestDone, t) end)
    return "Sent. The answer comes in 5 seconds"
end

function G.groupTestDone(t)
    if t.done then return end
    t.done = true
    G.gameNote(t.key, t.ms ~= nil, t.ms)
    if t.quiet then return G.bpQuiet(t) end
    print("|cffbb9a6eBlack Ledger:|r " .. ns.GAME_TEST_BY[t.key].name .. ": " .. (t.ms and ("works, heard after %d ms. %d guildmate%s answered."):format(t.ms, t.others, t.others == 1 and "" or "s")
        or "blocked, nothing was heard."))
end

function G.onGroupMessage(text, channel, sender)
    if G.practice or not (G.readable(text) and G.readable(sender)) then return end
    local call = ns.callRead(text)
    if call then return G.leadHeard(call, sender) end
    local kind, token = ns.groupTestRead(text)
    if not kind then
        local n = ns.likelyRead(text)
        if n then return G.likelyHeard(n, sender) end
        return G.groupHeard(text, sender)
    end
    local t = G.groupTry
    if kind == "T" then
        if ns.sameName(ns.shortName(sender), ns.shortName(me)) then
            if t and t.token == token and not t.ms then t.ms = math.floor(((GetTime and GetTime() or time()) - t.at) * 1000 + .5) end
        elseif G.featureOn("gametests") then
            -- 0.253.0: one answer to each member every 3 seconds. A flood of asks once made the whole group answer each.
            local who, now = ns.shortName(sender), time()
            G.groupReplied = G.groupReplied or {}
            if math.abs(now - (G.groupReplied[who] or 0)) >= 3 then G.groupReplied[who] = now; G.groupSend(ns.groupTestText("R", token)) end
        end
    elseif t and t.token == token and not t.done and not ns.sameName(ns.shortName(sender), ns.shortName(me)) then
        t.others = t.others + 1
    end
end

-- d. Which of your quests the game calls elite or meant for a group.
function G.questElite(id)
    local q = C_QuestLog
    if not (q and id) then return nil end
    local okTag, tag = pcall(q.GetQuestTagInfo or function() end, id)
    local okSize, size = pcall(q.GetSuggestedGroupSize or function() end, id)
    if not ((okTag and type(tag) == "table") or (okSize and G.readable(size) and tonumber(size))) then return nil end
    size = okSize and tonumber(G.readableOr(size)) or nil
    return ns.questIsElite(okTag and tag or nil, size), size
end

function G.eliteTest()
    assert(G.featureOn("gametests"), "Game tests are off in Settings, Feature switches")
    assert(not G.practice, "This needs the real game. Type /bl practice end first")
    local list = assert(G.questLog(), "The quest log cannot be read here")
    assert(#list > 0, "Your quest log is empty. Take an elite quest first")
    local n, read = 0, 0
    for _, q in ipairs(list) do
        local e = G.questElite(q.id)
        if e ~= nil then read = read + 1 end
        if e then n = n + 1 end
    end
    if n > 0 then G.gameNote("elite", true, n)
    elseif read == 0 then G.gameNote("elite", false) end
    if n == 0 and read > 0 then return ("Read %s, none marked elite or group. Take an elite quest and try again"):format(ns.plural(#list, "quest")) end
    return ("Elite and group quests: %s. %d found in %s"):format(n > 0 and "works" or "blocked", n, ns.plural(#list, "quest"))
end

-- /bl gametest shows every test. group and elite run one now. reset counts again.
function G.gameTestCmd(rest)
    if not G.featureOn("gametests") then return "Game tests are off in Settings, Feature switches" end
    local word = tostring(rest or ""):lower():match("^%s*(%S*)")
    if word == "reset" then
        db.gameTest, G.gameScoreAt = nil, nil
        if G.can then G.can.whisperExtraYes, G.can.whisperExtraNo, G.can.linksExtraYes, G.can.linksExtraNo, G.can.linksExtraLast = nil, nil, nil, nil, nil end
        return "The game tests count again from now"
    end
    if word == "group" then return G.groupTest() end
    if word == "elite" then return G.eliteTest() end
    if word == "raidid" then return G.raidIdTest() end
    if word == "fight" then return G.fightTest() end
    if word == "rank" then return G.rankTest() end
    if word == "guild" then return G.noGuildTest() end
    for _, l in ipairs(ns.gameTestLines(db)) do print("|cffbb9a6eBlack Ledger:|r " .. l .. ".") end
    return ("%d work, %d blocked, %d in all"):format(ns.gameTestCount(db))
end

function G.gameCheckLine()
    if not G.featureOn("gametests") then return "Game tests: off in Settings, Feature switches." end
    local works, blocked, all = ns.gameTestCount(db)
    return ("Game tests: %d work, %d blocked, %d not tried. Type /bl gametest."):format(works, blocked, all - works - blocked)
end

-- An enemy player in a unit slot, if the game shows the name: name, class, guild.
function G.enemyIn(unit)
    if not (G.safeBool(UnitExists, unit) and G.safeBool(UnitIsPlayer, unit) and G.safeBool(UnitIsEnemy, "player", unit)) then return nil end
    if type(UnitName) ~= "function" then return nil end
    local okName, name, realm = pcall(UnitName, unit)
    if not okName or not G.readable(name) or type(name) ~= "string" or name == "" then return nil end
    if G.readable(realm) and type(realm) == "string" and realm ~= "" and not name:find("-", 1, true) then
        name = name .. "-" .. realm
    end
    -- Keep the localized name for existing records and the stable token for guild sightings.
    local ok, class, token = pcall(UnitClass, unit)
    local guild = GetGuildInfo and select(2, pcall(GetGuildInfo, unit))
    return name, ok and G.readable(class) and class or nil, G.readable(guild) and guild or nil,
        ok and G.readable(token) and token or nil
end

function G.shareWar(kind, name, class, zone, guild, tags, extra)
    if not (courier and G.guildOK()) then return end
    -- 0.87.0: battleground events are marked, so the Hierarchy can leave them out.
    local ikind = G.instanceKind()
    if ikind == "pvp" or ikind == "arena" then extra = extra or {}; extra.bg = 1 end
    if not G.practice and ikind and ikind ~= "pvp" and ikind ~= "arena" then extra = extra or {}; extra.inst = 1 end
    -- 0.147.0: a kill or death in an accepted guild battle.
    if not ikind then extra = extra or {}; pcall(G.battleNote, kind, name, guild, extra) end
    -- 0.179.0: a kill that counts for a Guild hunt.
    if not ikind and kind == "kill" then pcall(G.huntNote, zone, extra); pcall(G.cityNote, zone, extra) end
    local now = G.serverNow()
    local json = ns.buildWarEvent(me, kind, name, class, zone, now, guild, tags, extra)
    -- 0.83.0 fallback: no guild name shown on the enemy while UDL is at war. Offer to tag the kill.
    if kind == "kill" and (guild or "") == "" and db.ui.warTagAsk ~= false and #ns.activeWars(db) > 0
        and not ((ikind == "pvp" or ikind == "arena") and ns.pveNum(db, "warbg") ~= 1) then
        G.untagged = G.untagged or {}
        table.insert(G.untagged, 1, {enemy = ns.shortName(name), zone = zone, at = time()})
        while #G.untagged > 5 do table.remove(G.untagged) end
    end
    ns.noteWarEvent(db, ns.decode(json), me, now)
    courier.broadcast(json)
end

-- Record a death once, from the recap when the game gave one, else from the enemy you were fighting.
function G.recordDeath(death, recap)
    if death.done then return end
    death.done = true
    if recap then G.lastRecapStamp = recap.stamp end
    local inBg = false
    if IsInInstance then local _, kind = IsInInstance(); inBg = kind == "pvp" end
    local zone, guess = death.zone, death.guess
    local name, how, guid
    if recap then
        -- The recap is exact: when it names no enemy player, no enemy player killed you.
        if recap.killer then name, guid, how = recap.killer.name, recap.killer.guid, "recap" end
    elseif guess then
        name, how = guess.name, "guess"
    end
    -- Class, guild and level: from what the game showed of them this session, or from their GUID.
    local seen = name and ((guess and guess.name == name and guess) or G.nearby[name]) or nil
    local class, guild, level = seen and seen.class, seen and seen.guild, seen and seen.level
    if name and not level and G.nearby[name] then level = G.nearby[name].level end
    if name and not class and guid and GetPlayerInfoByGUID then
        local ok, cls = pcall(GetPlayerInfoByGUID, guid)
        if ok and G.readable(cls) then class = cls end
    end
    local tags = name and ns.deathTags(ns.warRecord(db).deaths, {killer = name, level = level, myLevel = death.myLevel, at = death.at,
        pressed = recap and recap.pressed}) or {}
    local streak = ns.warDeath(db, death.at, name, class, zone, name ~= nil or inBg, guild, {how = how, level = level, tags = tags})
    -- For Death Review: what you were fighting and who was near, from what the addon already saw.
    local d1 = ns.warRecord(db).deaths[1]
    if d1 then
        d1.serverAt = death.serverAt
        local foes = {}
        for n in pairs(G.fight and G.fight.enemies or {}) do if #foes < 5 then foes[#foes+1] = n end end
        d1.fighting = table.concat(foes, ", ")
        d1.nearby = table.concat(G.groupGuildmates(), ", ")
        d1.odds = G.fight and G.fight.odds or nil
        local bl, role = ns.myBlooding(db, me)
        if bl and role == "recruit" then d1.blooding = true end
    end
    if death.fight then ns.fightKiller(death.fight, name, tags) end
    if name and not inBg then pcall(G.markGank, "killed", name) end
    if name then
        G.shareWar("death", name, class, zone, guild, tags, {pack = G.huntedPack(), level = level, mine = death.myLevel,
            -- 0.142.0: only a killer the recap names, with the killing blow, in the open world and no duel, counts.
            guess = how == "recap" and recap.killer.blow and 0 or 1, stamp = G.serverNow() - (time() - death.at), duel = G.inDuel(name, death.at) and 1 or nil,
            sur = recap and recap.killer and recap.killer.sur or ns.surnameOf(db, name), spot = death.spot, zone = zone})
        -- 0.88.0: a death in the open world starts the Wraith Walk.
        local ikind = G.instanceKind()
        if not inBg and ikind ~= "party" and ikind ~= "raid" and ikind ~= "arena" then pcall(G.wraithBegin, name) end
        pcall(G.campCheck, name, tags)
        local lvl = tonumber(level) and (tonumber(level) < 0 and " ??" or (" " .. level)) or ""
        local tagLine = ns.tagText(tags)
        G.notice("sightings", ("Black Ledger: slain by %s%s in %s.%s%s%s"):format(name, (class or lvl ~= "") and (" (" .. (class or "?") .. lvl .. ")") or "", zone,
            how == "guess" and " Best guess, the game gave no death recap." or "",
            tagLine ~= "" and (" " .. tagLine .. ".") or "",
            streak >= 2 and (" Your streak of " .. streak .. " ends.") or ""))
    end
end

function G.intelUnits()
    local raid = IsInRaid and IsInRaid() and true or false
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    -- 0.252.0: the same list until the group's size or kind changes.
    local kept = G.intelKept
    if kept and kept.raid == raid and kept.n == n then return kept end
    local units = {"target", "mouseover", "focus", raid = raid, n = n}
    G.intelKept = units
    for i = 1, 40 do units[#units+1] = "nameplate" .. i end
    for i = 1, n do units[#units+1] = (raid and "raid" or "party") .. i .. "target" end
    return units
end

function G.intelLevel(unit)
    local ok, lvl = pcall(UnitLevel, unit)
    return ok and G.readable(lvl) and tonumber(lvl) or nil
end

-- Wait for combat to end. A group arriving together gets one popup.
function G.nearNotice(list)
    if db.ui.nearNotice ~= "popup" or db.ui.intelOff or G.inCombat or (InCombatLockdown and InCombatLockdown()) or G.hushed() then return end
    local now = time()
    G.nearTold = G.nearTold or {}
    for key, at in pairs(G.nearTold) do if now - at >= ns.INTEL_REALERT then G.nearTold[key] = nil end end
    local first, count
    for _, e in ipairs(list) do
        local key = e.name:lower()
        if not G.nearTold[key] then
            G.nearTold[key] = now
            -- A Kill on Sight banner already covers this name.
            if not (e.kos and db.ui.bigAlerts and G.intelAlerted[e.name] and now - G.intelAlerted[e.name] < ns.INTEL_REALERT) then
                first, count = first or e.name, (count or 0) + 1
            end
        end
    end
    if first then G.bigAlert("Nearby enemies: " .. safeText(first) .. (count > 1 and (" and " .. (count - 1) .. " more") or "")) end
end

-- Scan what the game shows, score the list and raise the alerts. Runs every second.
function G.intelScan()
    if not (db and db.ui) or db.ui.intelOff then return end
    -- World PvP only: battlegrounds have the hunt, and every nameplate there is an enemy.
    local kind = G.instanceKind()
    if kind == "party" or kind == "raid" or kind == "pvp" or kind == "arena" then
        if G.intelList then G.intelList = nil; if G.drawTracker then pcall(G.drawTracker, "nearby") end end
        G.heartSync()
        return
    end
    for _, unit in ipairs(G.intelUnits()) do
        if UnitExists and UnitExists(unit) then pcall(G.intelSee, unit, unit:find("^nameplate") and "nameplate" or unit) end
    end
    local list = ns.intelNearby(G.nearby, db, time(), G.intelLevel("player"))
    for _, e in ipairs(list) do
        local last = G.intelAlerted[e.name] or 0
        if (e.kos or e.score >= 60) and time() - last >= ns.INTEL_REALERT then
            G.intelAlerted[e.name] = time()
            G.intelAlert(("%s: %s near you"):format(e.kos and "Kill on Sight" or e.band, ns.enemyLine(e)), e.kos and "kos" or "threat", e.name)
        end
    end
    G.intelList = list
    if db.ui.nearNotice == "popup" then pcall(G.nearNotice, list) end
    pcall(G.revenantCheck, list)
    pcall(G.crownPlates)
    G.heartSync()
    if G.drawTracker then
        local prev = G.trackerPass
        G.trackerPass = prev or (G.trackerUi and G.trackerUi())
        pcall(G.drawTracker, "nearby")
        if not ns.trackerHost(db.ui, "intelalert") then pcall(G.drawTracker, "intelalert") end
        G.trackerPass = prev
    end
end

-- Speech, when the member turns it on, through the game's own text to speech.
function G.speak(text)
    if G.practice and G.practice.acting then return false end   -- 0.168.0: a practice guildmate, not you
    if not (C_VoiceChat and C_VoiceChat.SpeakText) then return false end
    local voices = C_VoiceChat.GetTtsVoices and C_VoiceChat.GetTtsVoices() or {}
    local voice = voices[1] and voices[1].voiceID or 0
    -- 0.228.0: this client takes the voice, the text, the rate and the volume. The old order sent volume 0.
    return pcall(C_VoiceChat.SpeakText, voice, text, 0, 100)
end

-- Where you stand, for the gank map: map, x and y from the game, or nil.
function G.myMapSpot()
    local map = ns.gameObject(C_Map and C_Map.GetBestMapForUnit, "player")
    local pos = map and ns.gameObject(C_Map.GetPlayerMapPosition, map, "player")
    local x, y = ns.mapXY(pos)
    if not x then return nil end
    return map, x, y
end

-- True when exact location coordinates must not be shared.
function G.locationPaused()
    return db.shareLocation == false or (db.ui and db.ui.pauseInPvP and G.inPvP()) or false
end

-- A gank mark: kept here, and shared with the guild unless the member turned sharing off.
function G.markGank(kind, enemyName)
    local map, x, y = G.myMapSpot()
    if not map then return end
    local zone, now = G.zoneName(), time()
    local private = G.locationPaused()
    local json = ns.buildGank(me, kind, enemyName, map, x, y, zone, now)
    ns.noteGank(db, ns.decode(json), me, now, private or db.ui.gankShare == false)
    if courier and db.ui.gankShare ~= false and G.guildOK() then
        courier.broadcast(private and ns.buildGank(me, kind, enemyName, nil, nil, nil, zone, now, true) or json)
    end
end

function G.soulsOn() return db ~= nil and db.ui ~= nil and db.ui.soulsOff ~= true end

-- 0.253.0: the next Myrkul's Hunger and its time, the same words on the War Room and on Souls of the Slain.
function G.hungerNext(now)
    local today = now - now % 86400
    for d = 0, 1 do
        for _, n in ipairs(ns.hungerDay(today + d * 86400)) do
            if n.start > now then return ("Next: %s at %s"):format(ns.hungerText(n), date("%H:%M", n.start)) end
        end
    end
    return "No Hunger today."
end
function G.serverNow() return GetServerTime and GetServerTime() or time() end

-- Our own sounds, with the raid warning sound if the game cannot play the file.
function G.soulSound(name)
    if not (db and db.ui) or db.ui.soulSounds == false then return end
    if G.hushedSounds() then return end   -- 0.256.0: silent in Do not disturb and quiet hours, where the member chose so
    -- Myrkul speaks: his line for the kill stands in for the Bloodrush and rare soul sounds.
    if G.vcKill and (name == "rush" or name == "legendary") then G.vcKill.muted = name; return end
    local ok, played = false, false
    if PlaySoundFile then ok, played = pcall(PlaySoundFile, G.SOUND_DIR .. name .. ".ogg", "SFX") end
    if not (ok and played) and PlaySound then pcall(PlaySound, 8959) end
end

-- Enemy players the game showed near you in the last few seconds.
function G.nearCount(window)
    local n, now = 0, time()
    for _, e in pairs(G.nearby) do if not e.sample and now - (e.lastSeen or 0) <= (window or 20) then n = n + 1 end end
    return n
end

-- A deed for the guild feed: kept here, and sent unless guild shouts are off.
function G.shareSoul(kind, fields, at)
    local now = tonumber(at) or G.serverNow()
    local json = ns.buildSoul(me, kind, fields, now)
    ns.noteSoul(db, ns.decode(json), me, G.serverNow())
    if courier and G.guildOK() and (kind == "bank" or kind == "hunger" or db.ui.soulShouts ~= false) then courier.broadcast(json) end
end

-- What the game shows of a dead enemy in your target: race, class, PvP rank and level.
function G.soulVictim(unit)
    local out = {}
    local okR, raceName, raceToken = pcall(UnitRace, unit)
    if okR and G.readable(raceToken) then out.race = ns.raceOf(raceToken, raceName) end
    local okC, className, classToken = pcall(UnitClass, unit)
    if okC and G.readable(classToken) then out.class = ns.classOf(classToken, className) end
    local id = UnitPVPRank and select(2, pcall(UnitPVPRank, unit)) or nil
    local number = GetPVPRankInfo and id and select(3, pcall(GetPVPRankInfo, id, unit)) or nil
    local pvpName = UnitPVPName and select(2, pcall(UnitPVPName, unit)) or nil
    out.rank = ns.pvpRankOf(G.readable(id) and id or nil, G.readable(number) and number or nil, G.readable(pvpName) and pvpName or nil)
    out.level = G.intelLevel(unit)
    return out
end

-- Death ends the kill combo and the Bloodrush. Your Souls stay yours.
function G.soulDeath()
    if not db then return end   -- 0.230.0: the combo ends with Souls off too, so the switch cannot save it
    local s = ns.souls(db)
    s.rush.n, s.rush.last = 0, nil
    s.revStreak, s.run, s.runAt = 0, 0, nil
    if G.drawTracker then pcall(G.drawTracker, "souls") end
end

-- What you earned lately, for the guild's weekly board: at most every five minutes, never from inside.
function G.soulTell(force)
    local s = ns.souls(db)
    local n = tonumber(s.untold) or 0
    if n <= 0 or not (courier and G.guildOK()) or G.holdGuild() or not force and time() - (G.soulToldAt or 0) < 300 then return end
    local buckets, accounted = {}, 0
    if type(s.untoldWeeks) == "table" then
        local keys = {}
        for wk, ub in pairs(s.untoldWeeks) do
            if type(ub) == "table" and (tonumber(ub.n) or 0) > 0 then keys[#keys + 1] = wk end
        end
        table.sort(keys)
        for _, wk in ipairs(keys) do
            local ub = s.untoldWeeks[wk]
            local amt = math.floor(tonumber(ub.n) or 0)
            if amt > 0 then
                buckets[#buckets + 1] = {wk = wk, n = amt, at = tonumber(ub.at) or G.serverNow()}
                accounted = accounted + amt
            end
        end
    end
    if n > accounted then
        buckets[#buckets + 1] = {n = n - accounted, at = G.serverNow()}
    end
    s.untold, s.untoldWeeks, G.soulToldAt = 0, nil, time()
    local cap = ns.SOUL_REPORT or 2000
    for _, b in ipairs(buckets) do
        local left = b.n
        while left > 0 do
            local chunk = math.min(left, cap)
            G.soulChunkSeq = (G.soulChunkSeq or 0) + 1
            G.shareSoul("bank", {amount = chunk, id = "b" .. G.soulChunkSeq}, b.at)
            left = left - chunk
        end
    end
end

-- Revenants: an enemy who has killed a member, seen again.
function G.revenantCheck(list)
    if not G.soulsOn() then return end
    for _, e in ipairs(list or {}) do
        local r = ns.revenantOf(db, e.name)
        if r and time() - (G.revenantAlerted[e.name] or 0) >= ns.REVENANT_REALERT then
            G.revenantAlerted[e.name] = time()
            if not G.hushed() then G.soulSound("revenant") end
            G.intelAlert(("REVENANT: %s returns. Killed %d of us"):format(e.name, r.killedUs), "revenant", e.name)
            G.shareSoul("revenant", {enemy = e.name, zone = G.zoneName()})
        end
    end
end

-- Guild fights: how many enemies are near you, told to guildmates while enemies are about. The game hides
-- layers from addons, so this names members and zones, never layers.
function G.fightScan()
    if not (db and db.ui) or db.ui.fightShare == false or not G.soulsOn() then return end
    local inside = IsInInstance and IsInInstance()
    if inside or not (courier and G.guildOK()) then return end
    local zone, enemies, now = G.zoneName(), G.nearCount(20), time()
    local last = G.fightSent
    local changed = not last or last.zone ~= zone or last.enemies ~= enemies
    local gap = last and now - last.at or math.huge
    if (changed and gap >= ns.FIGHT_SEND_GAP and (enemies > 0 or (last and last.enemies > 0))) or (enemies > 0 and gap >= ns.FIGHT_SEND_EVERY) then
        G.fightSent = {zone = zone, enemies = enemies, at = now}
        courier.broadcast(ns.buildFight(me, zone, enemies, now))
    end
end

-- The War Room sample is over: what was real stays, with what came in since.
function G.wrSampleEnd()
    local s = G.wrSampleKept
    if not s then return end
    G.wrSampleKept, ns.heat["Sample Member"] = nil, nil
    local p, out = ns.pressure(s.db), {}
    local had = {}
    for _, e in ipairs(s.e) do had[e] = true end
    for _, e in ipairs(p.e) do if had[e] or not e.sample then out[#out+1] = e end end
    p.e = out
    if G.nav and G.nav.view == "warroom" and frame:IsShown() then refresh() end
end
function G.fightList() return ns.fightHeat(ns.heat, G.zoneName(), time(), me) end

-- Soul Ferry: ask a guildmate for a group invite. Joining their group can move you to their layer.
function G.ferryJoin(name)
    assert(courier and G.guildOK(), "Not ready yet. Try again in a moment.")
    assert(not (IsInGroup and IsInGroup()), "Leave your group first. Joining " .. name .. "'s group is what can bring you to their layer.")
    courier.post(ns.buildFerry(me, name, G.zoneName(), time()), {[name] = true}, "Join their fight")
    return "Asked " .. name .. " for a group invite. Accept it, then accept the game's layer prompt out of combat."
end

function G.onFerryAsk(name)
    if db.ui.ferryAuto == true and not (InCombatLockdown and InCombatLockdown()) then
        if pcall(G.ferryInvite, name) then return true end
    end
    G.soulSound("rush")
    G.notice("sightings", "Black Ledger: " .. name .. " asks to join your fight. Select Invite on the " .. (ns.trackerHost(db.ui, "ferry") and "Guild fights" or "Asking to join") .. " tracker.")
    if G.drawTracker then pcall(G.drawTracker, "ferry") end
end

function G.ferryInvite(name)
    assert(not (InCombatLockdown and InCombatLockdown()), "Invite out of combat.")
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    assert(invite, "This game client cannot send group invites.")
    assert(not (IsInGroup and IsInGroup()) or not UnitIsGroupLeader or UnitIsGroupLeader("player"),
        "Only your group leader can invite. The game moves new members to the leader's layer.")
    local ok = pcall(invite, name)
    assert(ok, "Could not invite " .. tostring(name) .. ".")
    ns.ferryAsks[name] = nil
    if G.drawTracker then pcall(G.drawTracker, "ferry") end
    return "Invited " .. name .. ". Once in your group, the game can move them to your layer."
end

-- A guildmate's deed: a line in chat, and the Revenant toll when one is seen.
function G.onSoulHeard(record)
    if type(record) ~= "table" or ns.sameName(record.by or "", me) then return end
    if record.kind == "bank" then return end   -- Souls earned lately: only the board shows them
    if record.kind == "revenant" then G.soulSound("revenant") end
    if db.ui.soulShouts ~= false then
        local line = ns.soulLine({by = ns.shortName(record.by), kind = record.kind, enemy = record.enemy, zone = record.zone, tier = record.tier,
            rush = record.rush, amount = tonumber(record.amount), id = record.id})
        G.notice("sightings", "Black Ledger: " .. line .. (record.kind == "revenant" and ". Join them from the Guild fights window." or "."))
    end
end

-- Every second: Myrkul's Hunger, and the trackers that count down.
-- 0.254.0 (owner, Decide 210): Souls that waited for a day with room are paid, under that day's limits.
function G.soulsSettle()
    local s, now = ns.souls(db), G.serverNow()
    if not G.soulsOn() or G.soulsFull() then return 0 end
    if G.mdOn and G.mdOn("chartworld") and G.ztCheck then
        for map in pairs(ns.pvePart(db, "rarelist")) do
            local t = ns.trophyOf(db, map)
            if t and not t.done and t.of > 0 and t.n >= t.of then pcall(G.ztCheck, map) end
        end
    end
    if not (type(s.owed) == "table" and next(s.owed)) or G.soulsFull() then return 0 end
    local day, total = ns.dayKey(now), 0
    local paid = ns.soulsSettle(s, function(n, o)
        if o.kind == "firstrun" then
            -- It takes one of the day's bonus runs, once.
            if G.soulsFull("runs") then return 0 end
            if not o.day then
                local known = o.run and ns.soulTimesUsed(s, "firstrun of " .. tostring(o.run), now) > 0
                if not known and not ns.soulTimes(s, "firstrun", ns.FIRST_RUNS_DAY, now) then return 0 end
                if o.run and not known then ns.soulTimes(s, "firstrun of " .. tostring(o.run), 1, now) end
                o.day = day
                if o.run then
                    for _, other in pairs(s.owed) do
                        if type(other) == "table" and other.kind == "firstrun" and other.run == o.run then other.day = day end
                    end
                end
            end
            return G.addRunSouls(n)
        end
        if o.kind == "runs" then return G.addRunSouls(n) end
        if o.kind == "unrested" then return ns.unrested(G.addSoulsOnce, n) or 0 end
        return G.addSoulsOnce(n) or 0
    end)
    for _, p in ipairs(paid) do
        total = total + p.got
        G.notice("records", ("Black Ledger: %s, %s that waited for a day with room%s."):format(p.label, ns.plural(p.got, "Soul"),
            p.left > 0 and (". " .. p.left .. " more wait") or ""))
    end
    return total
end
-- What a reward that comes once did not pay because the cap was full waits. Returns the words for its line.
function G.soulsWait(key, want, got, label, kind, run)
    local s, now = ns.souls(db), G.serverNow()
    local owed = ns.soulsOwe(s, key, (tonumber(want) or 0) - (tonumber(got) or 0), label, kind, run) or 0
    if not G.soulsOn() or owed <= 0 then return "" end
    local weekCap = ns.soulMost("soulsweek")
    local weekFull = weekCap > 0 and ns.earnedSince(s, ns.mondayStart(ns.mondayWeek(now))) >= weekCap
    local why = weekFull and "for Monday: this week's are earned" or ("until " .. ns.dayTurn(now) .. ": today's are earned")
    return ". " .. ns.plural(owed, "Soul") .. (owed == 1 and " waits " or " wait ") .. why
end
-- Pay a reward that comes once and queue any unpaid part (cap or Souls off). Returns paid now, wait text.
function G.soulsPay(key, want, label, kind, run)
    want = math.floor(tonumber(want) or 0)
    if want <= 0 then return 0, "" end
    local got = 0
    if kind == "runs" then got = G.addRunSouls(want) or 0
    elseif kind == "unrested" then got = ns.unrested(G.addSoulsOnce, want) or 0
    else got = G.addSoulsOnce(want) or 0 end
    local wait = G.soulsWait(key, want, got, label, kind or "all", run)
    return got, wait
end

function G.soulTick()
    if not G.soulsOn() then return end
    pcall(G.soulTell)
    if (G.settleAt or 0) <= time() - 60 then G.settleAt = time(); pcall(G.soulsSettle) end
    if G.featureOn("souls") then
        local h = ns.hungerNow(G.serverNow())
        if h and G.hungerSeen ~= h.id then
            G.hungerSeen = h.id
            if db.ui.hungerAlerts ~= false then
                G.soulSound("hunger")
                local left = math.max(1, math.floor((tonumber(h.ends) or 0) - G.serverNow()))
                local span = left < 60 and ns.plural(left, "second") or ns.plural(math.ceil(left / 60), "minute")
                pcall(G.bigAlert, ("Myrkul hungers: %s. %s."):format(ns.hungerText(h), span), ns.lookColor(db.ui, "hunger"))
            end
        end
    end
    if G.drawTracker then
        for _, k in ipairs({"souls", "fights", "ferry"}) do
            if k ~= "ferry" or not ns.trackerHost(db.ui, "ferry") then
                local tf = G.trackerFrames and G.trackerFrames[k]
                local def = G.TRACKER_BY and G.TRACKER_BY[k]
                local shown = tf and tf.IsShown and tf:IsShown()
                if shown or not def or not def.only or def.only(db) then
                    if G.driver and G.queueTracker then G.queueTracker(k) else pcall(G.drawTracker, k) end
                end
            end
        end
    end
end

function G.heartStop()
    local t = G.heartTicker
    if type(t) == "table" and t.Cancel then pcall(t.Cancel, t) end
    G.heartTicker = nil
end

function G.heartRun() G.timed("heartbeat", G.heartTick) end

function G.heartSync()
    local quiet = (db and db.ui and db.ui.sounds == false) or (G.hushed and G.hushed()) or (G.hushedSounds and G.hushedSounds())
    local need = not quiet and G.soulsOn() and db and db.ui and G.HEART_FILES[db.ui.heartbeat or "soft"] and ns.heartPace(G.nearCount(8))
    if need then
        if not G.heartTicker and C_Timer and C_Timer.NewTicker then
            G.heartTicker = C_Timer.NewTicker(0.1, G.heartRun) or true
        end
    else
        G.heartStop()
    end
end

function G.heartTick()
    if not G.soulsOn() or (db and db.ui and db.ui.sounds == false) or (G.hushed and G.hushed()) or (G.hushedSounds and G.hushedSounds()) then
        G.heartNext = nil; G.heartStop(); return
    end
    local file = G.HEART_FILES[db.ui.heartbeat or "soft"]
    local pace = file and ns.heartPace(G.nearCount(8))
    if not pace then G.heartNext = nil; G.heartStop(); return end
    local now = GetTime and GetTime() or time()
    if not G.heartNext or now >= G.heartNext then
        if PlaySoundFile then pcall(PlaySoundFile, G.SOUND_DIR .. file .. ".ogg", "SFX") end
        G.heartNext = now + pace
    end
end

-- After-action reports: a fight begins when combat starts with enemy players about, outside instances.
function G.intelCombat(starting)
    if not db then return end
    local kind = G.instanceKind()
    if starting then
        if kind == "party" or kind == "raid" or kind == "pvp" or kind == "arena" then return end
        -- A fight with players: an enemy player in your target, or one who had you targeted in the last 10 seconds.
        local recent, onMe = {}, nil
        for name, e in pairs(G.nearby) do
            if time() - (e.lastSeen or 0) <= 20 then recent[#recent+1] = name end
            if e.targetingMe and time() - e.targetingMe <= 10 then onMe = name end
        end
        local mine = G.enemyIn("target")
        if not (mine or onMe) then return end
        G.fight = ns.fightStart(time(), G.zoneName(), recent, G.groupGuildmates())
        -- 0.85.0: the odds, taken when the fight starts, from enemies the addon saw and your group.
        G.fight.odds = {e = math.max(#recent, G.nearCount(ns.ODDS_WINDOW)), a = math.max(1, GetNumGroupMembers and GetNumGroupMembers() or 1)}
        if mine then ns.fightSaw(G.fight, mine) end
        -- Set upon: an enemy had you targeted and you had no enemy player in your target.
        if onMe and not mine then pcall(G.markGank, "attacked", onMe) end
    elseif G.fight then
        local f = G.fight
        C_Timer.After(3, function()
            if G.inCombat or G.fight ~= f then return end
            G.fight = nil
            for _, n in ipairs(G.groupGuildmates()) do ns.fightAlly(f, n) end
            local r = ns.fightEnd(db, f, time())
            if r then G.notice("sightings", "Black Ledger: after action. " .. ns.aarText(r)) end
        end)
    end
end

-- The battleground scoreboard. A later update may complete an early result.
function G.readScoreboard(review)
    -- Only the player's realm is needed outside the optional recruitment review.
    -- Forever can leave the realm API empty, but the guild roster may know it.
    local where = G.whereAmI()
    local realm = where.normalized or where.realm
    local rows = {localRealm = realm and G.realmIn("x-" .. realm) or G.realmIn(roster[me] and roster[me].full)}
    local function playerRealm(name)
        if ns.sameName(ns.shortName(name), me) then return G.realmIn(name) end
    end
    -- A hidden score is not a zero. A missing competitor also makes places uncertain.
    local function num(v) return G.readable(v) and tonumber(v) or nil end
    local get = C_PvP and C_PvP.GetScoreInfo
    if get then
        local failed
        for i = 1, 100 do
            local ok, info = pcall(get, i)
            if not ok then rows.incomplete, failed = true, true; break end
            if type(info) ~= "table" then break end
            if G.readable(info.name) and type(info.name) == "string" and info.name ~= "" then
                rows[#rows+1] = {name = ns.shortName(info.name), full = review and info.name or nil, realm = playerRealm(info.name), kb = num(info.killingBlows), hk = num(info.honorableKills),
                    deaths = num(info.deaths), honor = num(info.honorGained), faction = G.readableOr(info.faction)}
            else rows.incomplete = true end
        end
        -- A hidden competitor is not an API failure. Keep the rank withheld.
        if not failed and (#rows > 0 or rows.incomplete) then return rows end
    end
    -- Each API describes its own snapshot. A failed modern read must not
    -- disqualify a complete legacy board or be mixed into its ranks.
    local modern = #rows > 0 and rows or nil
    if not (GetNumBattlefieldScores and GetBattlefieldScore) then return modern end
    local counted, count = pcall(GetNumBattlefieldScores)
    if not counted or not G.readable(count) or type(count) ~= "number" or count < 1 then return modern end
    rows = {localRealm = rows.localRealm}
    for i = 1, count do
        local ok, name, kb, hk, deaths, honor, faction = pcall(GetBattlefieldScore, i)
        if ok and G.readable(name) and type(name) == "string" and name ~= "" then
            rows[#rows+1] = {name = ns.shortName(name), full = review and name or nil, realm = playerRealm(name), kb = num(kb), hk = num(hk), deaths = num(deaths),
                honor = num(honor), faction = G.readableOr(faction)}
        else rows.incomplete = true end
    end
    if modern and (rows.incomplete or #rows < #modern) then return modern end
    return rows
end

function G.onScore()
    local kind = G.instanceKind()
    local w = ns.warRecord(db)
    if kind == "pvp" or kind == "arena" then
        G.bgZoneWas = kind
    elseif G.bgZoneWas == "pvp" or G.bgZoneWas == "arena" or kind == "party" or kind == "raid" then
        w.scoreLock = nil
        return
    end
    local winner = G.bgWinner()
    if winner == nil then
        w.scoreLock = nil
        return
    end
    local previous
    if G.recapDone then
        previous = w.recaps[1]
        if not previous or previous ~= G.lastScore then return end
        local need = previous.kb == nil or previous.hk == nil or previous.deaths == nil or previous.honor == nil
            or previous.kbPlace == nil or previous.hkPlace == nil or previous.won == nil
        -- Some clients announce a winner with only our own row. Otherwise
        -- do not rescan a settled board unless the client reports more rows or fields are still missing.
        if previous.players > 1 then
            local getN = GetNumBattlefieldScores or (C_PvP and C_PvP.GetNumScores)
            if getN then
                local ok, count = pcall(getN)
                if ok and G.readable(count) and type(count) == "number" then
                    if count < previous.players or (count == previous.players and not need) then return end
                elseif not need then
                    return
                end
            else
                return
            end
        end
    end
    local ok, review
    if not previous then ok, review = pcall(G.pvpRecruitAccess) end
    local rows = G.readScoreboard(ok and review)
    -- 0.228.0: a scoreboard the game has not filled yet is read again at its next update.
    if not rows or #rows == 0 then return end
    local okSide, side = pcall(UnitFactionGroup, "player")
    local faction = okSide and G.readableOr(side)
    local won
    if (winner == 0 or winner == 1) and (faction == "Horde" or faction == "Alliance") then
        won = (winner == 0) == (faction == "Horde")
    end
    local recap = ns.battlegroundRecap(rows, me, G.zoneName(), won, time())
    if not recap then return end
    -- Restore settled match state across reload while still at the final scoreboard.
    if not previous and not G.lastScore then
        local lock = w.scoreLock
        local top = w.recaps[1]
        if type(lock) == "table" and top and math.abs(time() - (lock.at or 0)) < 900
            and lock.place == recap.place and lock.won == recap.won
            and (lock.kb == nil or recap.kb == nil or lock.kb == recap.kb)
            and (lock.hk == nil or recap.hk == nil or lock.hk == recap.hk)
            and (lock.deaths == nil or recap.deaths == nil or lock.deaths == recap.deaths) then
            G.recapDone, G.lastScore, previous = true, top, top
        end
    end
    if previous then
        -- Update the same record, keeping the original time and guildmates.
        -- Announcements, warband credit, proof and recruitment happen once.
        if recap.players > previous.players then
            previous.players = recap.players
            previous.kbPlace, previous.hkPlace = recap.kbPlace, recap.hkPlace
            for _, key in ipairs({"kb", "hk", "deaths", "honor"}) do
                if recap[key] ~= nil then previous[key] = recap[key] end
            end
            if previous.won == nil then previous.won = recap.won end
        elseif recap.players == previous.players then
            for _, key in ipairs({"kb", "hk", "deaths", "honor", "kbPlace", "hkPlace"}) do
                if recap[key] ~= nil then previous[key] = recap[key] end
            end
            if previous.won == nil then previous.won = recap.won end
        end
        if type(w.scoreLock) == "table" then
            w.scoreLock.players = previous.players
            for _, key in ipairs({"kb", "hk", "deaths", "honor", "won"}) do
                if previous[key] ~= nil then w.scoreLock[key] = previous[key] end
            end
        end
        return
    end
    G.recapDone, G.lastScore = true, recap
    w.scoreLock = {at = recap.at, place = recap.place, won = recap.won, kb = recap.kb, hk = recap.hk, deaths = recap.deaths, honor = recap.honor, players = recap.players}
    recap.mates = #G.groupGuildmates()   -- 0.257.0: how many guildmates were in your group as it ended
    ns.addRecap(db, recap)
    if G.pvpMatch or ok and review then
        G.pvpClear()
        if ok and review then pcall(G.pvpCollect, rows, review) end
        G.talkDraw()
    end
    pcall(G.capMatch)
    local band = ns.warbandOf(db, me)
    if band then
        local group = {me}
        for _, m in ipairs(G.groupGuildmates()) do if not ns.sameName(m, me) then group[#group + 1] = m end end
        pcall(ns.warbandRecap, band, recap, group)
        if band.jobs then band.inMatch = true end   -- Battleground jobs (0.150.0): its ticks open once you are outside
    end
    G.notice("records", "Black Ledger: " .. ns.recapText(recap))
    if db.ui.bgAlerts ~= false then pcall(G.bigAlert, ns.matchHeadline(recap), ns.lookColor(db.ui, "matches")) end
    -- Proof Capture: the scoreboard is on screen, for the Path's quest that names this battleground.
    local zone = G.zoneName()
    G.autoProof(G.pathQuest(function(q) return q.activity == "PvP" and zone ~= "" and q.name:find(zone, 1, true) ~= nil end), "battleground")
end

-- The sacrifice to Myrkul (Sacrifice.lua): one approved emote at random, recorded for the member's evidence.
-- The Sacrifice button now: its state, label and hint. The target rule is on unless Settings, The Path turns it off.
function G.sacrificeTargetRule() return G.featureOn("sacbutton") and db.ui.sacrificeTarget ~= false end
function G.sacrificeButton()
    local dead = G.safeBool(UnitExists, "target") and G.safeBool(UnitIsDeadOrGhost, "target") and G.safeVal(UnitName, "target") or nil
    local key = _G.GetBindingKey and _G.GetBindingKey("UDLBLACKLEDGER_SACRIFICE") or nil
    return ns.sacrificeButton(db, dead, G.sacrificeTargetRule(), key)
end
-- The tracker's button: sacrifice, or once offered, capture the proof.
function G.sacrificeAct()
    local b = G.sacrificeButton()
    if b and b.state == "done" then return _G.UDLBlackLedger_CaptureProof() end
    return G.sacrifice()
end

-- 0.116.0: the sound of a sacrifice, the member's choice in Settings, The Path.
function G.sacrificeSound()
    local kit = G.SAC_SOUNDS[db.ui.sacrificeSound or "Quest bell"]
    if kit and PlaySound then pcall(PlaySound, kit) end
    return kit
end

function G.sacrificeKey()
    return _G.GetBindingKey and _G.GetBindingKey("UDLBLACKLEDGER_SACRIFICE") or nil
end

function G.sacrifice()
    if not db then return end
    local pending = ns.huntPending(db, time())
    if pending and (pending.leader or pending.bounty or G.inBattleground()) then return G.huntSacrifice() end
    local ended = ns.hunt(db).expiredAt
    if not pending and ended and time() - ended <= 2 * ns.HUNT_WINDOW and not G.instanceKind() then
        G.notice("records", "Black Ledger: The two minutes to sacrifice the bounty kill ran out.")
        return
    end
    local ok, why = ns.canSacrifice(db)
    if not ok then G.notice("records", "Black Ledger: " .. why); return end
    -- The target rule: the dead final boss is the target. The hotkey and the slash command follow it too.
    local b = G.sacrificeButton()
    if b and not b.enabled then G.notice("records", "Black Ledger: " .. b.hint .. "."); return end
    local line = ns.sacrificeLine(db, why.final, math.random(1, #ns.SACRIFICE_LINES - (db.lastSacrificeLine and 1 or 0)))
    if SendChatMessage and not G.practice then pcall(SendChatMessage, line, "EMOTE") end
    local entry = ns.recordSacrifice(db, time(), line)
    if entry then
        G.sacrificeSound()
        G.notice("records", "Black Ledger: " .. ns.sacrificeText(entry) .. ". Add your screenshot to the evidence.")
        G.autoProof(G.pathQuest(function(q) local d = ns.questDungeon(q); return d and d:gsub("^The ", "") == tostring(entry.place):gsub("^The ", "") end), "sacrifice")
    end
    if G.drawTracker then pcall(G.drawTracker, "dungeon") end
end

-- The battleground hunt (Sacrifice.lua): a kill the game credits, on an Alliance race and class on the list, waits
-- two minutes for its sacrifice to Myrkul. The dead player is read from the target, or the mouseover.
function G.inBattleground()
    return G.instanceKind() == "pvp"
end

function G.huntRank() return db and G.pathRank() or nil end

function G.onHuntKill()
    if not (db and G.inBattleground() and ns.huntLive()) then return end
    for _, unit in ipairs({"target", "mouseover"}) do
        if G.safeBool(UnitExists, unit) and G.safeBool(UnitIsPlayer, unit) and G.safeBool(UnitIsDeadOrGhost, unit)
            and G.safeVal(UnitFactionGroup, unit) == "Alliance" then
            local name = G.safeVal(UnitName, unit)
            local okR, raceName, raceToken = pcall(UnitRace or error, unit)
            local okC, className, classToken = pcall(UnitClass or error, unit)
            if type(name) == "string" and name ~= "" and okR and G.readable(raceName) and G.readable(raceToken)
                and okC and G.readable(className) and G.readable(classToken) then
                local k = ns.huntKill(db, {name = ns.shortName(name), raceToken = raceToken, raceName = raceName, classToken = classToken,
                    className = className, zone = G.zoneName()}, G.groupRanks(), time())
                if k then
                    if db.ui.runAlerts ~= false then pcall(G.bigAlert, ("Sacrifice %s (%s %s) to Myrkul"):format(k.name, k.race, k.class), ns.lookColor(db.ui, "runs")) end
                    if G.drawTracker then pcall(G.drawTracker, "hunt") end
                end
                return k
            end
        end
    end
end

-- A dead Alliance leader in the target waits for its sacrifice (Sacrifice.lua).
function G.leaderCheck()
    if not (db and ns.leaderLive() and G.safeBool(UnitExists, "target")) then return end
    if G.safeBool(UnitIsPlayer, "target") or not G.safeBool(UnitIsDeadOrGhost, "target") then return end
    local name = G.safeVal(UnitName, "target")
    if not (type(name) == "string" and name ~= "" and ns.isLeader(name)) then return end
    local k = ns.leaderKill(db, name, G.groupRanks(), time(), G.zoneName())
    if k then
        if db.ui.runAlerts ~= false then pcall(G.bigAlert, "Sacrifice " .. name .. " to Myrkul", ns.lookColor(db.ui, "runs")) end
        if G.drawTracker then pcall(G.drawTracker, "leaders") end
    end
    return k
end

-- Gear Oaths (Sacrifice.lua): a set piece looted or received, from the game's own loot lines. The game may not
-- know the item yet the moment it arrives, so the item is asked for again a moment later.
function G.onGearLoot(text, tries)
    if not db or not G.readable(text) then return end
    text = tostring(text or "")
    local how = G.selfLoot(text)
    if not how then return end
    -- 0.228.0: this client colours links as |cnIQ4: too, and keeps item facts under C_Item.
    local link = text:match("(|c%x+|Hitem:[^|]+|h%[.-%]|h|r)") or text:match("(|cnIQ%d+:|Hitem:[^|]+|h%[.-%]|h|r)")
    local itemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
    if not (link and itemInfo) then return end
    local info = {pcall(itemInfo, link)}
    local name, setID = info[2], info[17]
    if info[1] and name == nil and (tries or 0) < 3 then
        C_Timer.After(1, function() G.onGearLoot(text, (tries or 0) + 1) end)
        return
    end
    if not (G.readable(name) and G.readable(setID) and tonumber(setID) and tonumber(setID) > 0) then return end
    local setInfo = C_Item and C_Item.GetItemSetInfo or GetItemSetInfo
    local setName = setInfo and select(2, pcall(setInfo, setID)) or nil
    local e = ns.gearAcquire(db, {name = name, setID = setID, setName = type(setName) == "string" and setName or nil,
        how = how, zone = G.zoneName()}, G.groupGuildmates(), time())
    if e then
        local n = select(1, ns.gearMost(db))
        G.notice("records", ("Black Ledger: set piece recorded, %s (%s). %d of one set since your Path was approved."):format(e.name,
            e.setName or "set " .. e.setID, n))
    end
    return e
end

-- When you killed this enemy last, for what one kill may pay.
function G.killAt(enemy)
    return G.lastVictim and ns.sameName(G.lastVictim, enemy) and G.lastVictimAt or time()
end
-- An offered bounty kill claims its bounty. An automatic one pays Souls, once a day for each enemy.
function G.claimBounty(bounty, entry)
    if bounty.guildwide then return G.gbClaim(bounty, entry) end
    local at = G.serverNow() - (time() - entry.at)
    local json = ns.buildBountyClaim(bounty, me, {target = entry.name, zone = entry.zone, at = at, witnesses = entry.with, source = entry.source}, G.serverNow())
    local kind, id = ns.receiveBounty(db, json, ns.decode(json), me, me, roster)
    if not kind then
        -- 0.253.0: withdrawn, run out or refused: nothing was claimed, and it says so.
        G.notice("bounties", ("Black Ledger: %s offered to Myrkul. No bounty claimed: %s."):format(entry.name, tostring(id)))
        return
    end
    courier.broadcast(json)
    if not bounty.auto and bounty.claim == id then
        G.notice("bounties", "Black Ledger: bounty claimed! " .. entry.name .. " offered to Myrkul. " .. tostring(bounty.placer) .. " pledged " .. bounty.gold .. " gold.")
        return
    end
    if kind ~= "bounty-claim" or bounty.claim ~= id then
        G.notice("bounties", "Black Ledger: another hunter claimed " .. entry.name .. " first.")
        return
    end
    local worth = bounty.paysSouls and G.soulsOn() and bounty.souls or 0
    local souls = ns.killBest(db, entry.name, entry.at, worth)
    local paid = G.addBonusSouls(souls)
    local list, gold = ns.bountyPledges(bounty, true)
    G.notice("bounties", ("Black Ledger: bounty claimed! %s offered to Myrkul. %s.%s"):format(entry.name,
        paid > 0 and ns.plural(paid, "Soul") or souls > 0 and "No more bonus Souls today" or worth > 0 and "This kill already paid its largest bonus" or (bounty.paysSouls and "Souls are off in Settings, Souls of the Slain" or "This enemy already paid Souls today"),
        #list > 0 and (" %d gold pledged by %d member%s, mailed by each."):format(gold, #list, #list == 1 and "" or "s") or ""))
end

function G.huntSacrifice()
    local ok, k = ns.canHuntSacrifice(db, time())
    if not ok then G.notice("records", "Black Ledger: " .. k); return end
    local line = ns.sacrificeLine(db, k.name, math.random(1, #ns.SACRIFICE_LINES - (db.lastSacrificeLine and 1 or 0)))
    if SendChatMessage and not G.practice then pcall(SendChatMessage, line, "EMOTE") end
    local entry = ns.recordHuntSacrifice(db, time(), line)
    -- A bounty kill: offered, so now it claims the bounty.
    local bounty = entry and entry.bounty and (db.bounties and db.bounties[entry.bounty] or ns.gbBook(db)[entry.bounty])
    if bounty and courier then
        G.claimBounty(bounty, entry)
        -- 0.142.0: one sacrifice answers every bounty on the same enemy.
        local more = ns.huntPending(db, time())
        while more and more.bounty and ns.sameName(more.name, entry.name) do
            local other = ns.recordHuntSacrifice(db, time(), line)
            local b = other and (db.bounties and db.bounties[other.bounty] or ns.gbBook(db)[other.bounty])
            if b then G.claimBounty(b, other) end
            more = ns.huntPending(db, time())
        end
        if G.drawTracker then pcall(G.drawTracker, "bountykill") end
        return
    end
    if entry then
        G.autoProof(G.pathQuest(function(q)
            if entry.leader then return ns.questLeader(q) == entry.leader end
            return ns.questHuntRace(q) == entry.race
        end), "sacrifice")
        G.notice("records", "Black Ledger: " .. ns.huntText(entry) .. "."
            .. (ns.huntCounts(entry) and "" or " It does not count: the group needs 2 other UDL members, a Knight or Inner Council among them."))
    end
    if G.drawTracker then pcall(G.drawTracker, "hunt"); pcall(G.drawTracker, "leaders") end
end

function G.onBountyEvent(event, unitArg)
    if not (db and courier) then return end
    if not G.readable(unitArg) then unitArg = nil end
    if event == "UNIT_HEALTH" then if unitArg == "target" then pcall(G.leaderCheck) end return end
    if event == "PLAYER_TARGET_CHANGED" then pcall(G.leaderCheck) end
    if event == "PLAYER_DEAD" then G.onDied(); return end
    if event == "UPDATE_BATTLEFIELD_SCORE" then pcall(G.onScore); return end
    if event == "PLAYER_PVP_KILLS_CHANGED" then
        local before = G.lastHK
        G.honorClaim()
        local now = G.honorKills()
        if before and now and now > before then G.onHonorKillGained(now - before); pcall(G.onHuntKill) end
        return
    end
    local unit = event == "PLAYER_TARGET_CHANGED" and "target" or event == "UPDATE_MOUSEOVER_UNIT" and "mouseover" or unitArg
    if not (unit and G.safeBool(UnitIsPlayer, unit) and G.safeBool(UnitIsEnemy, "player", unit)) then return end
    local name = G.safeVal(UnitName, unit)
    G.can.enemyNames = name ~= nil
    if type(name) ~= "string" or name == "" then return end
    -- World PvP: remember the enemy you are fighting, note who is about, and warn of wanted enemies.
    local _, class, guild = G.enemyIn(unit)
    if guild then G.can.enemyGuild = true end
    if unit == "target" or G.safeBool(UnitAffectingCombat, "player") then
        G.lastEnemy = {name = ns.shortName(name), class = class, guild = guild, level = G.intelLevel(unit), at = time()}
    end
    ns.warSeen(db, time(), name, class, G.zoneName(), guild)
    pcall(G.kosSaw, unit, name, class, guild)
    local reason = ns.wantedReason(db, name, time())
    G.warSeen = G.warSeen or {}
    local wkey = ns.shortName(name):lower()
    local note = ns.enemyNote(db, name)
    local noteText = note and (" Your note: " .. note) or ""
    -- Revenge: an enemy who killed you within the hour. For you alone, never sent to the guild.
    local mins, where = ns.revengeFor(db, name, time())
    if db.ui.revengeAlerts == false then mins = nil end
    local revenge = mins and ("REVENGE! %s killed you %s%s."):format(name, mins < 1 and "just now" or (mins .. " minute" .. (mins == 1 and "" or "s") .. " ago"),
        (where and where ~= "") and (" in " .. where) or "")
    if reason and (G.warSeen[wkey] or 0) < time() - 120 then
        G.warSeen[wkey] = time()
        local text = ("Black Ledger: WANTED %s%s is here in %s (%s).%s"):format(name, class and (" (" .. class .. ")") or "", G.zoneName(), reason,
            revenge and (" " .. revenge) or "")
        G.notice("sightings", text .. noteText)
        if db.ui.notices.sightings ~= false and db.ui.wantedAlerts ~= false then pcall(G.bigAlert, text, ns.lookColor(db.ui, "wanted")) end
        G.shareWar("seen", name, class, G.zoneName(), guild)
    end
    if G.featureOn("hunted") then pcall(G.huntedSighted, name, class, guild, reason ~= nil) end
    -- Revenge, and your own note, when the enemy is not wanted by the guild.
    G.mineSeen = G.mineSeen or {}
    if not reason and (G.mineSeen[wkey] or 0) < time() - 120 then
        if revenge then
            G.mineSeen[wkey] = time()
            local text = "Black Ledger: " .. revenge
            G.notice("sightings", text .. noteText)
            if db.ui.notices.sightings ~= false then pcall(G.bigAlert, text, ns.lookColor(db.ui, "revenge")) end
        elseif note then
            G.mineSeen[wkey] = time()
            G.notice("sightings", "Black Ledger: " .. name .. "." .. noteText)
        end
    end
    if #ns.openBountiesOn(db, name, G.today()) == 0 then return end
    G.seenTarget = G.seenTarget or {}
    G.seenTarget[ns.bountyName(name)] = time()
    local key = ns.bountyName(name)
    if G.seen[key] and time() - G.seen[key] < ns.SIGHTING_GAP then return end
    G.seen[key] = time()
    local zone = GetRealZoneText and GetRealZoneText() or ""
    G.notice("sightings", "Black Ledger: bounty target " .. name .. " is here in " .. zone .. "!")
    courier.broadcast(ns.buildSighting(name, me, zone))
end

function G.mapApi()
    return {UnitClass = UnitClass, UnitLevel = UnitLevel, IsInInstance = IsInInstance, GetInstanceInfo = GetInstanceInfo,
        GetBestMapForUnit = C_Map and C_Map.GetBestMapForUnit, GetPlayerMapPosition = C_Map and C_Map.GetPlayerMapPosition,
        GetWorldPosFromMapPos = C_Map and C_Map.GetWorldPosFromMapPos, GetMapPosFromWorldPos = C_Map and C_Map.GetMapPosFromWorldPos,
        GetMapWorldSize = C_Map and C_Map.GetMapWorldSize, vector = CreateVector2D, classColors = RAID_CLASS_COLORS,
        CreateFrame = CreateFrame, GameTooltip = GameTooltip, IsIndoors = IsIndoors, GetPlayerFacing = GetPlayerFacing,
        rotating = function() return GetCVar and GetCVar("rotateMinimap") == "1" end,
        showNames = function() return db and db.ui and db.ui.mapNames end,
        classIcons = function() return db and db.ui and db.ui.mapIcons ~= "dots" end, classCoords = function() return CLASS_ICON_TCOORDS end,
        onPinClick = function(pin) pcall(G.waypointTo, pin) end,
        UIParent = UIParent, HBD_SHOW_WORLD = HBD_PINS_WORLDMAP_SHOW_WORLD}
end

-- A map the marks can be drawn on now, by the same rule as the painter's.
function G.mapSeen(map) return map and map.IsShown and map:IsShown() and map.GetCanvas and map.GetMapID and true or false end

-- Only a live Banner can add a temporary Guild Map dot. Never change the saved choice.
function G.bannerSharing()
    local b = db and me and ns.bannerNow(db, G.serverNow())
    return b and ns.sameName(b.by, me) or false
end
function G.mapSharing()
    return db.shareLocation ~= false or G.bannerSharing()
end

-- A position is replaced by the next one. A withdrawal is normally sent
-- just once, so keep only that signal until accepted or the old dot expires.
function G.sendMapPosition(now)
    local gm = G.gm
    local text = gm.toSend(G.mapSharing() and not G.pvpPaused, now)
    if text then
        gm.offUntil = text == "O" and now + ns.POS_EXPIRE or nil
        gm.offRetry = nil
    elseif gm.offUntil then
        if now > gm.offUntil then gm.offUntil, gm.offRetry = nil, nil; return end
        if gm.offRetry and now < gm.offRetry then return end
        text = "O"
    end
    if not text or not C_ChatInfo or G.chatLocked() or not G.guildOK() then return end
    local refused = G.sendPaced("BULK", ns.POS_PREFIX, text, "GUILD")
    if text == "O" then
        if refused then
            gm.offRetry = now + ns.POS_EVERY
        else
            gm.offUntil, gm.offRetry = nil, nil
        end
    end
end

-- Every two seconds: forget silent members, share this character's position, and redraw the dots.
function G.mapTick()
    if not (db and G.gm) then return end
    local now = time()
    G.gm.expire(now)
    G.pvpPaused = db.ui.pauseInPvP and G.inPvP() or false
    if not G.practice then G.sendMapPosition(now) end
    if G.drag and G.queueWork("paint") then return end
    G.paintMap()
end

function G.paintMapHbd(pins, show, size)
    local hbd = LibStub and LibStub("HereBeDragons-2.0", true)
    local own = type(hbd) == "table" and not hbd:GetPlayerWorldPosition()
    return G.painter.hbd(pins, show, size, own), own
end

function G.paintMap()
    local now = time()
    local show = db.showGuildMap ~= false
    local size = db.ui.dotSize == "Small" and 7 or db.ui.dotSize == "Large" and 14 or 10
    local pins = G.libs().pins
    if G.mapPins and G.mapPins ~= pins then G.painter.clearHbd(G.mapPins) end
    G.mapPins, G.mapVia = nil, nil
    local nativeMini = true
    if pins and G.painter.hbd then
        -- Only retire native dots once the library has accepted this update.
        local ok, count, ownMini = pcall(G.paintMapHbd, pins, show, size)
        if ok and type(count) == "number" then
            G.mapPins, G.mapVia, nativeMini = pins, "HereBeDragons", ownMini
        else
            G.painter.clearHbd(pins)
        end
    end
    pcall(G.painter.canvas, "world", show and not G.mapPins and WorldMapFrame, size)
    pcall(G.painter.minimap, Minimap, show and nativeMini, math.max(6, size - 2))
    pcall(G.painter.canvas, "zone", show and BattlefieldMapFrame, math.max(6, size - 2))
    -- The gank map: where guild members were set upon or killed by enemy players, in the chosen time window.
    -- 0.252.0: with no map open there is nowhere to draw marks, so none are worked out. The dots left are still hidden.
    local seen, none = G.mapSeen(WorldMapFrame) or G.mapSeen(BattlefieldMapFrame), G.NO_MARKS
    local win = ns.GANK_WINDOWS[db.ui.gankWindow or 1] or ns.GANK_WINDOWS[1]
    local marks = seen and db.ui.gankMap ~= false and ns.gankMarks(db, now, win.seconds) or none
    pcall(G.painter.marks, "gank-world", WorldMapFrame, marks, size + 2)
    pcall(G.painter.marks, "gank-zone", BattlefieldMapFrame, marks, size)
    -- 0.88.0: the Crown of Bones on its holder, and the guild rally point.
    local relics = seen and G.crownMarks and G.crownMarks() or none
    pcall(G.painter.marks, "crown-world", WorldMapFrame, relics, size + 6)
    pcall(G.painter.marks, "crown-zone", BattlefieldMapFrame, relics, size + 4)
    -- 0.164.0: where the guild strikes together.
    local strike = seen and G.skMarks() or none
    pcall(G.painter.marks, "strike-world", WorldMapFrame, strike, size + 6)
    pcall(G.painter.marks, "strike-zone", BattlefieldMapFrame, strike, size + 4)
    -- Overlord's keeps and outposts, when Overlord runs: ours gold, Alliance blue, Horde red.
    local sites = seen and G.featureOn("warfront") and db.ui.overlordSites ~= false and G.wfSites and ns.warfrontMarks(G.wfSites, G.myGuild()) or none
    pcall(G.painter.marks, "sites-world", WorldMapFrame, sites, size + 4)
    pcall(G.painter.marks, "sites-zone", BattlefieldMapFrame, sites, size + 2)
    -- 0.84.0: UDL's banner on grounds held last week, and the optional pressure tint.
    local banners = seen and db.ui.groundBanners ~= false and G.featureOn("grounds") and ns.groundBanners(db, time()) or none
    pcall(G.painter.marks, "grounds-world", WorldMapFrame, banners, size + 8)
    pcall(G.painter.marks, "grounds-zone", BattlefieldMapFrame, banners, size + 6)
    -- 0.166.0: the roads into this week's grounds, gold while a member is near.
    local okRoads, roads
    if seen then okRoads, roads = pcall(G.rdMarks) end
    pcall(G.painter.marks, "roads-world", WorldMapFrame, okRoads and roads or none, size)
    pcall(G.painter.marks, "roads-zone", BattlefieldMapFrame, okRoads and roads or none, size)
    local heat = seen and db.ui.mapHeat == true and G.featureOn("pressure") and ns.groundHeat(db, time()) or none
    pcall(G.painter.marks, "heat-world", WorldMapFrame, heat, size + 10)
    pcall(G.painter.marks, "heat-zone", BattlefieldMapFrame, heat, size + 8)
    if G.drawTracker and (not G.driver or G.lastMap ~= G.gm or G.lastDots ~= G.gm.revision) then
        G.lastMap, G.lastDots = G.gm, G.gm.revision
        pcall(G.drawTracker, "mapmembers")
    end
end

function G.warfrontTick()
    if not G.featureOn("warfront") then G.wfSites, G.wfPrev = nil, nil; return end
    G.wfCount = (G.wfCount or 0) + 1
    if G.wfCount % 5 ~= 0 then return end
    local O = _G.Overlord
    if not ns.warfrontReady(O) then G.wfSites, G.wfPrev = nil, nil; return end
    local sites = ns.readWarfrontSites(O, _G.OverlordDB)
    if not sites then return end
    G.wfSites = sites
    local events, now = ns.warfrontChanges(G.wfPrev, sites, G.myGuild())
    G.wfPrev = now
    for _, e in ipairs(events) do pcall(G.warfrontEvent, e) end
    if G.drawTracker then pcall(G.drawTracker, "defend") end
end

function G.warfrontEvent(e)
    local s, guild = e.site, G.myGuild()
    if e.kind == "captured" then
        G.soulSound("legendary")
        G.notice("sightings", ("Black Ledger: %s took %s!"):format(guild, s.name))
        if G.warfrontPresent(s) then
            db.warfrontLog = type(db.warfrontLog) == "table" and db.warfrontLog or {}
            table.insert(db.warfrontLog, 1, {at = time(), name = s.name, kind = s.kind})
            while #db.warfrontLog > 100 do table.remove(db.warfrontLog) end
            -- Captures as evidence: a Proof Capture screenshot, for Inner Council to verify.
            if db.ui.warfrontProof ~= false then pcall(G.captureProof, G.pathQuest(function(q) return q.activity == "PvP" end), "Overlord: " .. s.name .. " captured") end
        end
    elseif e.kind == "attacked" then
        if db.ui.warfrontAlerts == false then return end
        local json = ns.buildWarfront(me, s, time())
        local _, alert = ns.noteWarfront(ns.warfrontAlerts, ns.decode(json), time())
        if alert then
            G.soulSound("revenant")
            pcall(G.bigAlert, ("DEFEND %s! Our %s is under attack."):format(s.name, ns.warfrontKindName(s.kind)), ns.lookColor(db.ui, "defend"))
            if courier and G.guildOK() then courier.broadcast(json) end
        end
    elseif e.kind == "lost" then
        G.notice("sightings", ("Black Ledger: %s lost %s."):format(guild, s.name))
    end
end

-- A guildmate's attack alert: members without Overlord hear it too.
function G.onWarfrontHeard(alert)
    if type(alert) ~= "table" or ns.sameName(alert.by or "", me) or db.ui.warfrontAlerts == false then return end
    G.soulSound("revenant")
    pcall(G.bigAlert, ("DEFEND %s! Our %s is under attack. Go from the Defend window."):format(alert.name, ns.warfrontKindName(alert.kind)), ns.lookColor(db.ui, "defend"))
    if G.drawTracker then pcall(G.drawTracker, "defend") end
end

-- In a battleground or arena, or flagged for PvP.
function G.inPvP()
    local kind = G.instanceKind()
    return kind == "pvp" or kind == "arena" or G.safeBool(UnitIsPVP, "player")
end

function G.setWantedCount(n)
    db.ui.wantedCount = n
    if views.worldpvp.mWanted then views.worldpvp.mWanted.page = 1 end
    refresh()
    -- 0.268.0: the press answers, also when the list is empty and nothing moves.
    local have = #ns.mostWanted(db, time(), db.ui.wantedAllTime, n)
    if have == 0 then status:SetText("Most Wanted is empty. Enemies who kill guildmates come onto it")
    elseif have < n then status:SetText(("Most Wanted has %s. See the table"):format(ns.plural(have, "name")))
    else status:SetText(("Most Wanted shows the top %d"):format(n)) end
end

-- A Black List poster: a dark card with light words. G.warsModern draws the card behind it.
function G.makePoster()
    local C = ns.MODERN_COLORS
    local p = CreateFrame("Frame", nil, views.wars)
    local function text(size, head, y, color)
        local fs = p:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
        fs:SetJustifyH("CENTER")
        if fs.SetWordWrap then fs:SetWordWrap(false) end
        G.face(fs, size, head)
        fs:SetTextColor(color[1], color[2], color[3])
        fs:SetPoint("TOPLEFT", p, "TOPLEFT", 6, y)
        fs:SetPoint("TOPRIGHT", p, "TOPRIGHT", -6, y)
        return fs
    end
    p.title, p.sub, p.name = text(15, true, -6, C.gold), text(9, true, -24, C.muted), text(13, true, -36, C.text)
    p.who, p.count = text(11, false, -52, C.muted), text(11, false, -78, C.gold)
    p.title:SetText("WANTED")
    if p.who.SetWordWrap then p.who:SetWordWrap(true) end
    if p.who.SetMaxLines then p.who:SetMaxLines(2) end
    p.who:SetHeight(24)
    if p.who.SetJustifyV then p.who:SetJustifyV("TOP") end
    p.bounty = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    p.bounty:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 1, 6)
    p.bounty:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -1, 6)
    p.bounty:SetHeight(20)
    p.bounty:SetText("Bounty")
    p.bounty:SetScript("OnClick", function(self)
        G.placeGuild = nil
        showView("placebounty")
        if UDLBlackLedgerBountyTarget and self.target then UDLBlackLedgerBountyTarget:SetText(self.target) end
    end)
    return p
end

function G.refreshWorldPvp()
    local now = time()
    local w = ns.warRecord(db)
    local all = db.ui.wantedAllTime
    ns.kosSettle(db)
    local wanted = ns.mostWanted(db, now, all, 10)
    G.wpHeading:SetText("Most Wanted")
    G.worldpvpModern(wanted)
    -- One Most Wanted list at a time: the table. Text only when there is nobody to show.
    local rows = {}
    -- An open call comes first: someone needs you now.
    local open = G.featureOn("rescuer") and G.rescueLines() or {}
    G.rescueGo = {}
    if #open > 0 then
        rows[#rows+1] = "Calls to Arms now:"
        for _, l in ipairs(open) do
            local line = safeText(l[1])
            rows[#rows+1] = "  " .. line
            if l[3] then G.rescueGo[line] = l[3] end
        end
        rows[#rows+1] = ""
    end
    if #wanted == 0 then
        rows[#rows+1] = (all and "All time" or "This week") .. ": the enemies who killed guild members most"
        rows[#rows+1] = "  Nobody yet. When a member dies to an enemy player, the guild's addons count it here."
        rows[#rows+1] = ""
    end
    for _, l in ipairs(G.kosRows(now)) do rows[#rows+1] = l end
    for _, l in ipairs(G.mercyRows()) do rows[#rows+1] = l end
    for _, l in ipairs(G.killRows()) do rows[#rows+1] = l end
    rows[#rows+1] = ""
    local week = ns.warTotals(db, now - 7 * 86400)
    local life = ns.warTotals(db, 0)
    rows[#rows+1] = "Your record:"
    rows[#rows+1] = ("  Last 7 days: %s, %s to enemy players. All told: %d and %d."):format(ns.plural(week.kills, "honorable kill"), ns.plural(week.pvpDeaths, "death"), life.kills, life.pvpDeaths)
    rows[#rows+1] = ("  Kill streak: %d now, best %d. A streak ends when you die."):format(w.streak, w.bestStreak)
    -- Private K/D: shown only here, on your own screen, never sent and never shown to anyone else.
    if G.featureOn("kd") and not db.ui.hideKD then
        local k = ns.kdStats(db, now)
        rows[#rows+1] = "  Your K/D, seen only by you: " .. ns.kdRatio(k.kills, k.deaths) .. " all time"
        for i, b in ipairs(k.weeks) do if i > 3 then break end; rows[#rows+1] = "    Week " .. ns.kdLine(b) end
        for i, b in ipairs(k.zones) do if i > 3 then break end; rows[#rows+1] = "    " .. ns.kdLine(b) end
        for i, b in ipairs(k.classes) do if i > 3 then break end; rows[#rows+1] = "    " .. ns.kdLine(b) end
    end
    -- Rivals: who killed you most, and whom you killed most, all time.
    local function rivalLine(title, list, verb)
        if #list == 0 then return end
        local parts = {}
        for _, r in ipairs(list) do parts[#parts+1] = ("%s (%d %s%s)"):format(safeText(r.name), r.n, verb, r.n == 1 and "" or "s") end
        rows[#rows+1] = "  " .. title .. table.concat(parts, ", ")
    end
    rivalLine("Killed you most: ", ns.rivals(db, "killedMe", 3), "death")
    rivalLine("You killed most: ", ns.rivals(db, "iKilled", 3), "kill")
    local deaths = {}
    for _, d in ipairs(w.deaths) do if d.killer then deaths[#deaths+1] = d end; if #deaths >= 5 then break end end
    if #deaths > 0 then
        rows[#rows+1] = "  Slain by:"
        for _, d in ipairs(deaths) do
            local lvl = tonumber(d.level) and (tonumber(d.level) < 0 and " ??" or (" " .. d.level)) or ""
            local tags = ns.tagText(d.tags)
            rows[#rows+1] = ("    %s%s in %s, %s%s%s"):format(safeText(d.killer), (d.class or lvl ~= "") and (" (" .. (d.class or "?") .. lvl .. ")") or "",
                safeText(d.zone or "?"), ns.displayDate(d.at, true), tags ~= "" and (". " .. tags) or "", d.how == "guess" and ". Best guess" or "")
        end
    end
    rows[#rows+1] = ""
    local notes = {}
    for name, text in pairs(w.notes or {}) do notes[#notes+1] = {name = name, text = text} end
    table.sort(notes, function(a, b) return a.name < b.name end)
    if #notes > 0 then
        rows[#rows+1] = "Your private notes (only you see these):"
        for _, n2 in ipairs(notes) do rows[#rows+1] = "  " .. safeText(n2.name) .. ": " .. safeText(n2.text) end
        rows[#rows+1] = ""
    end
    if G.featureOn("wardens") then
        rows[#rows+1] = "Wardens of the Veil:"
        for _, l in ipairs(G.wardenLines()) do rows[#rows+1] = "  " .. safeText(l) end
        rows[#rows+1] = ""
    end
    if G.featureOn("calls") then
        rows[#rows+1] = ("Calls to Arms you answered: %d. An answer is a kill in the caller's zone within 15 minutes."):format(ns.bonds(db).answered.total)
    end
    rows[#rows+1] = "Wanted enemies raise an alert when you see them (target, mouseover or nameplate). Use Call to Arms when you need help."
    rows[#rows+1] = "An enemy who killed you in the last hour raises a revenge alert, for you alone."
    rows[#rows+1] = "Your killer comes from the game's death recap. Without one, it is the enemy you were fighting, marked Best guess."
    for _, t in ipairs(ns.FIGHT_TAGS) do rows[#rows+1] = t.name .. ": " .. t.means .. "." end
    rows[#rows+1] = "Private note: type Name: your note (or just the note, with the enemy targeted), then select Private note. An empty note removes it."
    if G.featureOn("reviews") and #w.deaths > 0 then rows[#rows+1] = "  Ask for review of a death" end
    G.wpDetails(table.concat(rows, "\n"), function(text, seg)
        if text == "Ask for review of a death" then return function() G.openView("reviews") end end
        local caller = G.rescueGo and G.rescueGo[(tostring(text):gsub("^%s+", ""))]
        if caller then
            return function() status:SetText(safeText((tostring(select(2, pcall(G.imComing, caller))):gsub("^.-:%d+: ", "")))) end, "I'm coming", "Tells them you are on your way"
        end
        local fn, name, tip = G.mercyRowClick(text)
        if fn then return fn, name, tip end
        fn, name, tip = G.killRowClick(text)
        if fn then return fn, name, tip end
        fn, name, tip = G.kosRowClick(text)
        return fn, name, tip, G.worldpvpKosSeg(text, seg)   -- 0.240.0: the note at the right, Track beside it
    end)
    G.mercyButton:SetShown(G.mercyOnNow())
    G.kosAdd:SetShown((ns.kosHandOK(db, myRank()))); G.kosRemove:SetShown(myRank() == "Inner Council"); G.kosName:SetShown(true)
    G.kosRow()
    if G.wpBounty then G.wpBounty:SetShown(ns.canPlaceBounty(db, myRank())) end
    G.wpAllTime:SetText(all and "Show: all time" or "Show: this week")
end

function G.setKos(add)
    local raw = tostring(G.kosName:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    -- 0.142.0: Take off list also takes a guild's strikes off: <Guild>: reason.
    if not add and raw == "" and G.kosRemoveDone and G.pickNow() - G.kosRemoveDone.at < 0.4 then
        return G.kosRemoveDone.msg
    end
    local msg
    if not add and raw:find("^<") then
        msg = G.clearStrikes(raw)
    else
        local name, reason = G.kosFromText(raw, add)
        G.kosName:SetText("")
        msg = G.sendKos(add, name, reason)
    end
    G.kosClicked = nil
    if not add then G.kosRemoveDone = {at = G.pickNow(), msg = msg} end
    return msg
end

function G.kosIsKnownName(text)
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return false end
    local low = text:lower()
    if G.kosClicked and low == G.kosClicked:lower() then return true end
    if db and ns.kosFind(db, text) then return true end
    if db and ns.enemyNote(db, text) then return true end
    if G.kosLinks and G.kosLinks[low] then return true end
    local short = ns.shortName(text)
    if db and db.sights and db.sights[short:lower()] then return true end
    if db and ns.guildWar(db).enemies and ns.guildWar(db).enemies[short] then return true end
    if roster and ns.kosMate(text, roster) then return true end
    return false
end

-- Your own note on an enemy: "Name: note", or the note alone with the enemy targeted.
function G.saveEnemyNote()
    local text = (G.kosName:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" and G.kosNoteDone and G.pickNow() - G.kosNoteDone.at < 0.4 then
        return G.kosNoteDone.msg
    end
    local name, note = text:match("^([^:]+):%s*(.*)$")
    if not name then
        if text ~= "" and (G.kosIsKnownName(text) or not text:find("%s")) then
            name, note = text, ""
        else
            local target = G.enemyIn("target")
            if target then name, note = target, text elseif text ~= "" then name, note = text, "" end
        end
    end
    name = name and name:gsub("%s+$", "") or ""
    assert(name ~= "", "Type Name: your note, or target the enemy and type the note.")
    assert(note ~= "" or ns.enemyNote(db, name), "There is no note on " .. name .. ". Type Name: your note")
    local kept = ns.setEnemyNote(db, name, note)
    G.kosName:SetText("")
    G.kosClicked = nil
    refresh()
    local msg = kept and ("Note saved on " .. name .. ". Only you can see it.") or ("Note on " .. name .. " removed.")
    G.kosNoteDone = {at = G.pickNow(), msg = msg}
    return msg
end

-- Name: reason, or the reason alone with the enemy targeted. Removing needs the name only.
function G.kosFromText(text, needReason)
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local name, reason = text:match("^([^:]+):%s*(.*)$")
    if not name then
        if not needReason then
            if text ~= "" then
                name, reason = text, ""
            else
                local target = G.enemyIn("target")
                if target then name, reason = target, "" end
            end
        elseif text ~= "" and G.kosIsKnownName(text) then
            name, reason = text, ""
        else
            local target = G.enemyIn("target")
            if target then name, reason = target, text else name, reason = text, "" end
        end
    end
    name = (name or ""):gsub("%s+$", "")
    assert(name ~= "", "Type Name: reason, or target the enemy and type the reason.")
    if needReason then assert(reason and reason ~= "", "Add a reason: Name: reason.") end
    return name, reason
end

function G.sendKos(add, name, reason)
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(db.ui.kosSync ~= false, "Kill on Sight sync is off in Settings, Enemy intelligence. Turn it on to change the guild's list.")
    if not add then
        -- 0.255.0: a guildmate's name is hidden from the list, and Inner Council can still take it off.
        assert(myRank() ~= "Inner Council" or ns.kosFind(db, name) or ns.kosMate(name, roster), name .. " is not on the Kill on Sight list.")   -- a rank without the right is told that instead
    end
    local json = ns.buildKos(me, name, add, reason or "", ns.kosStamp(db, name, G.serverNow()))
    local kind, why = ns.receiveWar(db, json, ns.decode(json), me, me, roster, G.serverNow())
    assert(kind == "kos", tostring(why or "Not saved"):gsub("^%l", string.upper))
    courier.broadcast(json)
    refresh()
    name = why
    return G.heldAfter(add and (name .. " is on the guild's Kill on Sight list.") or (name .. " is off the Kill on Sight list."))   -- 0.263.0
end

function G.heartName()
    local v = db.ui.heartbeat or "soft"
    return (v == "off" and "Off") or (v == "medium" and "Medium") or (v == "loud" and "Loud") or "Soft"
end

function G.cycleHeart()
    db.ui.heartbeat = G.cycle(G.HEART_STEPS, db.ui.heartbeat or "soft")
    G.heartSync()
    if refresh then refresh() end
    return "Heartbeat: " .. G.heartName() .. "."
end

-- 0.240.0, the final look, step 5. War fronts: every place on one panel under the heads place, held by and
-- state, down to the foot of the screen. The pills pick ours or the contested ones. The first shows all, as before.
-- One place of the table: a keep or outpost of Overlord.
function G.wfSiteRow(s, guild)
    local e = {place = s.name .. " (" .. ns.warfrontKindName(s.kind) .. ")", note = "", ours = ns.sameGuild(s.holder, guild), contested = s.status == "in_progress", site = s}
    e.held = s.holder ~= "" and (s.holder .. (s.faction and (", " .. s.faction) or "")) or (s.status == "held" and "Not known" or "No one")
    e.state = (e.contested and "Contested") or (s.status == "held" and (e.ours and "Ours" or "Theirs")) or "Free"
    if e.contested and s.attacker ~= "" then e.note = (s.holder ~= "" and "Attacked by " or "Being taken by ") .. s.attacker end
    return e
end
-- One point of the current front.
function G.wfZoneRow(z)
    local word = tostring(z.status or ""):gsub("_", " ")
    local e = {place = z.name .. (z.capital and " (capital)" or ""), held = z.owner or "No one", note = "", contested = z.status == "in_progress"}
    e.state = (e.contested and "Contested") or ((z.status == "captured" or z.status == "held") and "Held") or (word:sub(1, 1):upper() .. word:sub(2))
    return e
end
-- 0.257.0: the button on a keep's or outpost's row: {words, what it does}. nil: a point of a front has no spot to show.
function G.wfAct(e)
    if not (e.site and G.featureOn("frontbuttons")) then return nil end
    if e.contested and ns.huntedSeat(roster, me) then return {"Rally here", function() return G.wfRally(e.site) end} end
    return {"Show on map", function() return G.wfShow(e.site) end}
end
function G.wfShow(s)
    local set = G.waypointTo({mapID = s.mapID, x = s.x, y = s.y, name = s.name})
    if not G.practice then G.showMap(s.mapID) end
    return set and set ~= "practice" and "A pin is set on " .. safeText(s.name) or safeText(s.name) .. " is on the map"
end
-- The guild rally point, on the place itself. The same record the Arch Lich and Officers send from where they stand.
function G.wfRally(s)
    assert(not G.heldInside(), "Guild messages wait inside an instance. Rally the guild once you are out")
    local said = G.setRally({zone = s.name, map = s.mapID, x = s.x, y = s.y})
    pcall(G.waypointTo, {mapID = s.mapID, x = s.x, y = s.y, name = s.name})
    return said
end
-- The world map on this zone. Not in combat: the game keeps its own windows then.
function G.showMap(mapID)
    if not (mapID and WorldMapFrame) or InCombatLockdown and InCombatLockdown() then return false end
    if WorldMapFrame.IsShown and not WorldMapFrame:IsShown() and ToggleWorldMap then pcall(ToggleWorldMap) end
    if WorldMapFrame.SetMapID then pcall(WorldMapFrame.SetMapID, WorldMapFrame, mapID) end
    return true
end
function G.wfWide(fs, words)
    fs:SetText(words)
    return (tonumber((fs:GetStringWidth())) or #words * 6.5) * 1.04
end
-- The words beside a place on its row: who holds it, the state chip, and a short note. e nil: the row is no place.
function G.wfRowLook(r, e, cols, actW)
    if r.wfGo then r.wfGo:Hide() end
    if not r.wfHeld then
        if not e then return end
        r.wfHeld = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        r.wfNote = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        r.wfChip = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        for _, fs in ipairs({r.wfHeld, r.wfNote, r.wfChip}) do
            fs:SetJustifyH("LEFT")
            if fs.SetWordWrap then fs:SetWordWrap(false) end
        end
        r.wfAt = r:CreateTexture(nil, "BACKGROUND")
        r.wfAt:SetPoint("TOPLEFT", r.wfChip, "TOPLEFT", -7, 3)
        r.wfAt:SetPoint("BOTTOMRIGHT", r.wfChip, "BOTTOMRIGHT", 7, -3)
        r.wfFill = ns.skinBox(r, r.wfAt, "BORDER", 2, "Fill")
        r.wfEdge = ns.skinBox(r, r.wfAt, "BORDER", 3, "EdgeSmall")
    end
    r.wfHeld:SetShown(e and true or false); r.wfNote:SetShown(e and true or false); r.wfChip:SetShown(e and true or false)
    r.wfEdge:SetShown(e and true or false)
    if not e then r.wfFill:SetShown(false); return end
    local C = ns.MODERN_COLORS
    local font, size, flags = r.text:GetFont()
    if type(font) == "string" then r.wfHeld:SetFont(font, size, flags); r.wfNote:SetFont(font, size, flags) end
    local placeW = math.max(40, cols[2] - 24)
    local heldW = math.max(40, cols[3] - cols[2] - 10)
    r.text:SetWidth(placeW)
    r.wfHeld:SetWidth(0)
    r.wfHeld:ClearAllPoints(); r.wfHeld:SetPoint("TOPLEFT", r, "TOPLEFT", cols[2], -3)
    r.wfChip:ClearAllPoints(); r.wfChip:SetPoint("LEFT", r, "LEFT", cols[3] + 7, 0)
    r.wfNote:ClearAllPoints(); r.wfNote:SetPoint("LEFT", r.wfChip, "RIGHT", 15, 0)
    r.wfHeld:SetText(safeText(e.held)); r.wfChip:SetText(e.state); r.wfNote:SetText(e.below and "" or safeText(e.note))
    if G.face and type(size) == "number" then
        local sz = math.floor(size + .5)
        local function heldWide() return tonumber(r.wfHeld.GetUnboundedStringWidth and r.wfHeld:GetUnboundedStringWidth() or r.wfHeld:GetStringWidth()) or 0 end
        while sz > 8 and heldWide() > heldW do sz = sz - 1; G.face(r.wfHeld, sz, false) end
    end
    r.wfHeld:SetWidth(heldW)
    r.wfHeld:SetTextColor(C.text[1], C.text[2], C.text[3]); r.wfNote:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    local look = G.WF_CHIPS[e.state] or {"divider", "muted"}
    local edge, words, fill = C[look[1]], C[look[2]], look[3] and C[look[3]]
    r.wfChip:SetTextColor(words[1], words[2], words[3])
    r.wfFill:Fit(G.lookRound(7)); r.wfEdge:Fit(G.lookRound(7))
    r.wfEdge:SetColor(edge[1], edge[2], edge[3], 1)
    if fill then r.wfFill:SetColor(fill[1], fill[2], fill[3], 1) end
    r.wfFill:SetShown(fill and true or false)
    if not e.act then return end
    if not r.wfGo then
        r.wfGo = G.lsButton(r, 18)
        r.wfGo.helpParent = views.warfront
        r.wfGo:SetScript("OnEnter", function(self) if G.buttonTip then pcall(G.buttonTip, self) end end)
        r.wfGo:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    r.wfGo.helpName = e.act[1]
    G.lsFit(r.wfGo, e.act[1], e.act[2])
    r.wfGo:SetWidth(actW - 8)
    r.wfGo:ClearAllPoints(); r.wfGo:SetPoint("TOPRIGHT", r, "TOPRIGHT", -6, -1)
end
function G.refreshWarfront()
    local view = views.warfront
    local M = view.mWf
    local area = _G.UDLBlackLedgerWarfrontScroll
    if not M then
        M = {heads = {}, pills = {}}
        M.back = CreateFrame("Frame", nil, view)
        M.fill = ns.skinBox(view, M.back, "BACKGROUND", 1, "Fill"):Section()
        M.edge = ns.skinBox(view, M.back, "BACKGROUND", 2, "Edge"):Section()
        for i, words in ipairs(G.WF_HEADS) do
            M.heads[i] = view:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
            M.heads[i]:SetText(words)
        end
        M.rule = view:CreateTexture(nil, "ARTWORK")
        M.rule:SetTexture("Interface\\Buttons\\WHITE8X8")
        M.rule:SetHeight(1)
        M.meter = view:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        M.meter:Hide()
        M.small = view:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        M.small:Hide()
        for i, p in ipairs(G.WF_PILLS) do
            local b = CreateFrame("Button", nil, view, "UIPanelButtonTemplate")
            b.key = p[1]
            b:SetText(p[2])
            b:SetScript("OnClick", function(self) G.wfPill = self.key; refresh() end)
            if G.skin then pcall(G.skin, b, view) end
            M.pills[i] = b
        end
        -- The "Open Overlord" button stands beside the pills.
        local b = G.wfOpen
        b.udlFit, b.udlFitSet = nil, nil
        b:ClearAllPoints()
        b:SetSize(120, 22); b:SetPoint("TOPRIGHT", view, "TOPRIGHT", 0, -2)
        view.mWf = M
    end
    local O, guild = _G.Overlord, G.myGuild()
    local ready = ns.warfrontReady(O) and true or false
    M.fill:SetShown(true); M.edge:SetShown(true)
    for _, b in ipairs(M.pills) do b:SetShown(ready) end
    G.wfOpen:SetShown(ready)
    local C = ns.MODERN_COLORS
    local pick = ready and G.wfPill or "all"
    -- The places. sites: keeps and outposts. zones: the points of the current front.
    local sites, zones, front = {}, {}, nil
    if ready then
        local sample = G.wfSites or ns.readWarfrontSites(O, _G.OverlordDB)
        for _, s in ipairs(sample or {}) do sites[#sites + 1] = G.wfSiteRow(s, guild) end
        local ok, f = pcall(ns.warfrontFront, O)
        if ok and f then
            front = f
            for _, z in ipairs(f.zones) do zones[#zones + 1] = G.wfZoneRow(z) end
        end
    end
    local shown = {}
    for _, e in ipairs(sites) do if pick == "all" or (pick == "ours" and e.ours) or (pick == "contested" and e.contested) then shown[#shown + 1] = e end end
    local mark = #shown
    for _, e in ipairs(zones) do if pick == "all" or (pick == "contested" and e.contested) then shown[#shown + 1] = e end end
    -- The columns are as wide as their widest words need, and no narrower than their share of the panel.
    local viewW = (tonumber((view:GetWidth())) or 0)
    if viewW < 300 then viewW = 552 end
    local W = viewW - 33
    local wide = {G.wfWide(M.meter, G.WF_HEADS[1]), G.wfWide(M.meter, G.WF_HEADS[2])}
    local chipW = math.ceil(G.wfWide(M.small, G.WF_HEADS[3] or "State")) + 20
    for _, e in ipairs(shown) do
        wide[1] = math.max(wide[1], G.wfWide(M.meter, e.place)); wide[2] = math.max(wide[2], G.wfWide(M.meter, e.held))
        chipW = math.max(chipW, math.ceil(G.wfWide(M.small, e.state)) + 20)
    end
    local actW = 0
    for _, e in ipairs(shown) do e.act = G.wfAct(e); if e.act then actW = math.max(actW, math.ceil(G.wfWide(M.meter, e.act[1])) + 30) end end
    W = math.max(200, W - actW)
    local cols = {18}
    local maxC3 = math.max(120, W - chipW)
    local maxC2 = math.max(70, maxC3 - 64)
    cols[2] = math.min(maxC2, math.max(math.floor(W * .36), math.ceil(18 + wide[1] + 16)))
    cols[3] = math.min(maxC3, math.max(math.floor(W * .64), math.ceil(cols[2] + wide[2] + 16)))
    -- A note too long for its row stands on a line of its own under the place.
    for _, e in ipairs(shown) do
        e.below = e.note ~= "" and cols[3] + 14 + G.wfWide(M.small, e.state) + 15 + G.wfWide(M.meter, e.note) > W - 8
    end
    local lines = {}
    local function put(from, to)
        for i = from, to do
            local e = shown[i]
            lines[#lines + 1] = G.WF_PLACE .. safeText(e.place) .. "|r"
            if e.below then lines[#lines + 1] = "    |cffc4b398" .. safeText(e.note) .. "|r" end
        end
    end
    local function say(words, muted) lines[#lines + 1] = (muted and G.WF_MUTED or G.WF_TEXT) .. words .. "|r" end
    local function gap() if #lines > 0 then lines[#lines + 1] = "" end end
    if not ready then
        say("Overlord is not running.")
        say("Install Overlord Forever to see its war fronts, keeps and outposts here.")
        say("The Black Ledger only reads what Overlord shows. It changes nothing in Overlord.", true)
    else
        put(1, mark)
        if mark == 0 then
            say((pick == "ours" and "We hold no keep or outpost now.") or (pick == "contested" and "No keep or outpost is contested now.") or "Overlord has no keeps or outposts to show yet.")
        end
        if front and (pick == "all" or #shown > mark) then
            gap()
            say(("Current front: %s. Alliance holds %d points, Horde %d."):format(safeText(front.name), front.held.Alliance, front.held.Horde))
            put(mark + 1, #shown)
        end
    end
    local active = ns.warfrontActive(ns.warfrontAlerts, time())
    if #active > 0 and pick ~= "ours" then
        gap()
        say("UNDER ATTACK NOW", true)
        for _, a in ipairs(active) do say(("%s, %d min ago, called by %s"):format(safeText(a.name), math.floor((time() - a.at) / 60), safeText(a.by))) end
    end
    if pick == "all" then
        gap()
        say("YOUR CAPTURES", true)
        local log = type(db.warfrontLog) == "table" and db.warfrontLog or {}
        if #log == 0 then say("None yet.") end
        for i, c in ipairs(log) do
            if i > 10 then break end
            say(("%s  %s (%s)"):format(ns.displayDate(c.at, true), safeText(c.name), ns.warfrontKindName(c.kind)))
        end
        gap()
        if ready then say("Read from Overlord " .. safeText(ns.warfrontVersion(O)) .. ". Overlord's own window has more.", true) end
        if db.ui.warfrontProof ~= false then
            say("When we take a site with you there, a Proof Capture screenshot is taken.", true)
            say("Inner Council verifies it. A capture alone earns no Favor.", true)
        else
            say("Capture proof is off in Settings, Maps and war fronts, so no screenshot is taken when we take a site.", true)
            say("A capture alone earns no Favor.", true)
        end
    end
    -- The pills, the panel, the heads and the list, from the top down.
    local openW = math.max(120, math.ceil(G.wfWide(M.meter, G.wfOpen:GetText() or "Open Overlord")) + 22)
    G.wfOpen:SetSize(openW, 22)
    local x = 0
    local need = {}
    for i, b in ipairs(M.pills) do need[i] = math.ceil(G.wfWide(M.meter, b:GetText() or "")) + 22 end
    need = G.evenWidths(need, viewW - openW - 6, 5)   -- 0.253.0: one width
    for i, b in ipairs(M.pills) do
        if ready then
            b:SetSize(need[i], 22)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", view, "TOPLEFT", x, -2)
            -- The open pill: the muted crimson face with a gold line. The crimson itself stays with a main action.
            local face, line = b.key == pick and C.soft or C.control, b.key == pick and C.gold or C.border
            if b.udlDark then b.udlDark:SetColor(face[1], face[2], face[3], 1); b.udlDarkEdge:SetColor(line[1], line[2], line[3], 1) end
            x = x + (tonumber((b:GetWidth())) or 80) + 5
        end
    end
    local heads = #shown > 0
    local panelTop = ready and -32 or -2
    local top = panelTop - (heads and 28 or 6)
    M.back:ClearAllPoints()
    M.back:SetPoint("TOPLEFT", view, "TOPLEFT", 0, panelTop)
    M.back:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, 2)
    M.fill:Fit(G.lookNow().card); M.edge:Fit(G.lookNow().card)
    M.fill:SetColor(C.panel[1], C.panel[2], C.panel[3], 1); M.edge:SetColor(C.divider[1], C.divider[2], C.divider[3], 1)
    for i, h in ipairs(M.heads) do
        h:SetShown(heads)
        h:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", view, "TOPLEFT", 3 + cols[i], panelTop - 9)
    end
    M.rule:SetShown(heads)
    M.rule:ClearAllPoints()
    M.rule:SetPoint("TOPLEFT", view, "TOPLEFT", 11, panelTop - 26)
    M.rule:SetPoint("RIGHT", view, "RIGHT", -39, 0)
    M.rule:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 1)
    if M.top ~= top then
        M.top = top
        area:ClearAllPoints()
        area:SetPoint("TOPLEFT", view, "TOPLEFT", 0, top)
        area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, 8)
    end
    G.wfDetails(table.concat(lines, "\n"))
    local n = 0
    for _, r in ipairs(G.wfDetails(nil, "rows")) do
        local e
        if r:IsShown() and type(r.raw) == "string" and r.raw:sub(1, #G.WF_PLACE) == G.WF_PLACE then n = n + 1; e = shown[n] end
        G.wfRowLook(r, e, cols, actW)
    end
end

function G.warCtx() return {db = db, now = time(), me = me, zone = G.zoneName(), G = G} end

function G.refreshWarRoom()
    local l = ns.warLayout(db.ui)
    if G.wrSize then G.wrSize:SetText(l.compact and "Panels: compact" or "Panels: full") end
    G.wrButtons()
    local drawn = G.lookNow().cards
    G.wrHeading:SetShown(not drawn); G.wrFlat:SetShown(not drawn); G.wrArea:SetShown(drawn)
    if drawn then return G.wrDraw() end
    G.wrHeading:SetText("War Room")
    -- 0.88.0: the Crown of Bones on the banner, above every panel.
    local banner = G.crownBanner and G.crownBanner()
    G.wrDetails((banner and (safeText(banner) .. "\n\n") or "") .. ns.warRoomText(db.ui, G.warCtx()), function(text)
        local key = G.warLinks[text]
        return G.warActs[text] or key and function() G.openView(key) end or nil
    end)
end

-- A panel's link line opens its screen.
function G.warPanel(p)
    if p.open then p.openText = "Open " .. (G.titles[p.open] or p.open); G.warLinks[p.openText] = p.open end
    return ns.addWarPanel(p)
end

function G.buildWarRoomSettings(ui)
    G.settingRow("War Room", true)
    G.settingRow("Pick the panels, their order and their size.")
    G.settingChoice("Panel size", "Full", function() local l = ns.warLayout(ui()); l.compact = not l.compact end,
        function() return "Compact shows two lines per panel", ns.warLayout(ui()).compact and "Compact" or "Full" end)
    local tileButtons = {}
    local _, rTiles = G.settingRow("Numbers on top, dim when off")
    for i, t in ipairs(ns.WAR_TILES) do
        tileButtons[i] = G.settingButton(rTiles, 160 + (i - 1) * 91, 88, t.short, function() ns.warTileFlip(ui(), t.key) end)
    end
    G.settingRefresh[#G.settingRefresh+1] = function()
        local off = ns.warLayout(ui()).tilesOff or {}
        for i, t in ipairs(ns.WAR_TILES) do G.piecePaint(tileButtons[i], t.short, not off[t.key]) end
    end
    G.warSettingRows = {}
    for i = 1, #ns.WAR_PANELS do
        local _, row = G.settingRow("")
        local show = G.settingButton(row, 300, 90, "On", function()
            local l = ns.warLayout(ui()); local k = l.order[i]; l.hidden[k] = not l.hidden[k] or nil
        end)
        local up = G.settingButton(row, 394, 60, "Up", function() ns.moveWarPanel(ui(), ns.warLayout(ui()).order[i], -1) end)
        local down = G.settingButton(row, 458, 60, "Down", function() ns.moveWarPanel(ui(), ns.warLayout(ui()).order[i], 1) end)
        G.warSettingRows[i] = {row = row, up = up, down = down}
        G.settingRefresh[#G.settingRefresh+1] = function()
            local l = ns.warLayout(ui())
            local p = ns.WAR_PANEL_BY[l.order[i]]
            G.settingLabels[row]:SetText(i .. ". " .. (p and p.title or ""))
            local word = G.switchWord(not (p and l.hidden[p.key]))
            show:SetText(word); G.switchPaint(show, word)
            up:SetEnabled(i > 1); down:SetEnabled(i < #ns.WAR_PANELS)
        end
    end
    G.settingChoice("My K/D", "On", function() ui().hideKD = not ui().hideKD end,
        function() return "Your kill-to-death ratio, on your own World PvP screen only", G.switchWord(not ui().hideKD) end)
end

function G.warData()
    if G.warSample then return G.warSample.wars, G.warSample.list, G.warSample.history end
    return ns.activeWars(db), ns.blacklistNow(db, time()), db.warHistory or {}
end

function G.warsFoot()
    local council = myRank() == "Inner Council"
    local busy = council and (G.formNow and G.formNow.wars ~= nil or (G.battleOn and G.battleOn() and G.battleMode)) and true or false
    local one = council and not busy and not (G.warMineButton and G.warMineButton:IsShown()) and true or false
    return busy and 124 or one and 40 or council and 64 or (G.warMineButton and G.warMineButton:IsShown()) and 40 or 4, council, busy, one
end

-- Black List posters: WANTED posters across the top, five to a row.
function G.drawBlackList(list)
    local width = tonumber(views.wars:GetWidth()) or 600
    if width < 300 then width = 600 end
    local cols, gap, h = 5, 8, 118
    -- Use the list's 26 for its scroll bar and 6 for the card inset.
    -- Keep the fractional column width so the final poster ends on the list.
    local w = (width - 26 - 6 - (cols - 1) * gap) / cols
    local total = math.min(#list, ns.BLACKLIST_MAX)
    local rawRows = math.ceil(total / cols)
    local viewH = tonumber(views.wars:GetHeight()) or 0
    local foot = G.warsFoot()
    local paged = rawRows > 1 and viewH > 0 and (viewH - (32 + rawRows * (h + gap) + 2) - foot) < 90
    local page = paged and (G.blPage == 2 and total > cols and 2 or 1) or 1
    G.blPage = page
    local fromIdx = paged and ((page - 1) * cols + 1) or 1
    local toIdx = paged and math.min(total, page * cols) or total
    for i = 1, ns.BLACKLIST_MAX do
        local e, p = (i >= fromIdx and i <= toIdx) and list[i] or nil, G.blPosters[i]
        if e then
            if not p then
                p = G.makePoster()
                G.blPosters[i] = p
            end
            local slot = paged and (i - fromIdx) or (i - 1)
            p:ClearAllPoints()
            p:SetPoint("TOPLEFT", views.wars, "TOPLEFT", (slot % cols) * (w + gap), -32 - math.floor(slot / cols) * (h + gap))
            p:SetSize(w, h)
            p.sub:SetText("BLACK LIST " .. G.ROMAN[i])
            p.name:SetText(safeText(e.name))
            -- 0.246.0: a long name is drawn smaller, then in the narrow font, so it stays on its poster.
            for _, f in ipairs({{13, true}, {12, true}, {11, true}, {12}, {11}, {10}, {9}}) do
                G.face(p.name, f[1], f[2])
                if (tonumber((p.name:GetStringWidth())) or 0) <= w - 12 then break end
            end
            p.who:SetText(safeText(e.reason))
            local slain = false
            for _, war in ipairs(ns.activeWars(db)) do if war.slain[e.name:lower()] then slain = true end end
            p.count:SetText(slain and "Slain in war" or "")
            p.bounty.target = e.name
            p.bounty:SetShown(ns.canPlaceBounty(db, myRank()))   -- 0.253.0: each time, as ranks and the placing rule change
            p:Show()
        elseif p then p:Hide() end
    end
    if paged then
        if not G.blPager then
            local b = CreateFrame("Button", nil, views.wars, "UIPanelButtonTemplate")
            b:SetSize(130, 22)
            b:SetScript("OnClick", function() G.blPage = G.blPage == 2 and 1 or 2; G.refreshWars() end)
            if G.skin then pcall(G.skin, b) end
            G.blPager = b
        end
        G.blPager:SetText(page == 1 and ("Show 6-" .. total .. " >") or "< Show 1-5")
        G.blPager:ClearAllPoints()
        G.blPager:SetPoint("TOPRIGHT", views.wars, "TOPRIGHT", -32, -32 - h - 4)
        G.blPager:Show()
        pcall(G.paintSkin, G.blPager)
    elseif G.blPager then
        G.blPager:Hide()
    end
    local rows = paged and 1 or rawRows
    local area = _G.UDLBlackLedgerWarsScroll
    if area then
        area:ClearAllPoints()
        local topY = rows > 0 and -(32 + rows * (h + gap) + (paged and 22 or 2)) or -26
        area:SetPoint("TOPLEFT", views.wars, "TOPLEFT", 0, topY)
        area:SetPoint("BOTTOMRIGHT", views.wars, "BOTTOMRIGHT", -26, foot)
    end
end

function G.warScoreLines(rows, w)
    local now, week = time(), G.warView.week
    local since = ns.shiftDay(date("%Y-%m-%d", now), -6)
    local function sum(s)
        if not week then return s.total end
        local n = 0
        for d, c in pairs(s.days) do if d >= since then n = n + c end end
        return n
    end
    local whole = week and " (whole war)" or ""
    rows[#rows+1] = ("<%s>%s:"):format(safeText(w.guild), week and ", this week" or "")
    rows[#rows+1] = ("  We %d, they %d. %s"):format(sum(w.us), sum(w.them), ns.warGoalText(w))
    rows[#rows+1] = "  " .. safeText(w.grievance)
    if G.warView.mine then
        rows[#rows+1] = ("  Your kills%s: %d. Your deaths%s: %d"):format(whole, w.us.members[me] or 0, whole, w.them.members[me] or 0)
    else
        local top = {}
        for _, m in ipairs(ns.topOf(w.us.members, 5)) do top[#top+1] = m.name .. " " .. m.n end
        if #top > 0 then rows[#rows+1] = "  Our killers" .. whole .. ": " .. table.concat(top, ", ") end
    end
    local zones = {}
    for _, z in ipairs(ns.topOf(w.us.zones, 3)) do zones[#zones+1] = z.name .. " " .. z.n end
    if #zones > 0 then rows[#rows+1] = "  Where" .. whole .. ": " .. table.concat(zones, ", ") end
    rows[#rows+1] = ("  Declared %s by %s. Ends %s"):format(ns.displayDate(w.declaredAt), safeText(w.by), ns.displayDate(w.ends))
end

function G.refreshWars()
    local wars, list, history = G.warData()
    local council = myRank() == "Inner Council"
    G.warsHeading:SetText("Wars" .. (G.warSample and " (sample)" or ""))
    G.drawBlackList(list)
    local rows = {}
    local season = ns.season(time())
    if #list == 0 then rows[#rows+1] = ("Black List, season %d: no names yet."):format(season.n) end
    rows[#rows+1] = ("Active wars, %d of %d:"):format(#wars, ns.WAR_MAX)
    if #wars == 0 then rows[#rows+1] = "  UDL is at war with no guild." end
    for _, w in ipairs(wars) do rows[#rows+1] = ""; G.warScoreLines(rows, w) end
    G.battleRows(rows)
    rows[#rows+1] = ""
    rows[#rows+1] = "War history:"
    if #history == 0 then rows[#rows+1] = "  No wars yet." end
    for i, h in ipairs(history) do
        if i > 8 then break end
        rows[#rows+1] = ("  <%s>: %s, us %d, them %d. %s"):format(safeText(h.guild), h.outcome, h.us, h.them, ns.displayDate(h.endedAt))
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Earns Souls. Favor only through a War Oath."
    if council then rows[#rows+1] = "Wars and Black List names need three seals: the Arch Lich and two Officers." end
    G.warsDetails(table.concat(rows, "\n"))
    for _, b in ipairs(G.warCouncilButtons or {}) do b:SetShown(council) end
    if G.warGoalButton then G.warGoalButton:SetText("Goal: " .. ns.WAR_GOALS[G.warGoal or "kills"]) end
    for _, b in ipairs({G.warMineButton, G.warWeekButton}) do b:SetShown(#wars > 0) end
    if G.warMineButton then G.warMineButton:SetText(G.warView.mine and "Show: mine" or "Show: everyone") end
    if G.warWeekButton then G.warWeekButton:SetText(G.warView.week and "Show: this week" or "Show: whole war") end
    G.battleShow(council)
end

function G.proposeWar(json, what)
    local ok, why = ns.checkWarRecord(db, ns.decode(json), time())
    assert(ok, tostring(why))
    G.propose(json, {}, what)
    G.formEnd("wars")
    refresh()
    return what .. " proposed. It takes effect once the Arch Lich and two Officers have sealed it under Seals."
end

-- What the guild's reports mean for the wars, and the alerts they raise.
function G.warHit(h)
    G.pvpEnsureHooks()
    if h.kind == "blacklist" then
        G.alert("blacklistkill", ("%s slew %s of the Black List!"):format(h.by, h.enemy), {subject = h.enemy})
        if ns.sameName(h.by, me) then
            local souls = ns.pveNum(db, "blacksouls")
            if G.soulsOn() and souls > 0 and ns.soulTimes(ns.souls(db), "blacklist|" .. ns.lowName(h.enemy), 1, G.serverNow()) then G.addBonusSouls(souls, true) end
            G.markEarned(ns.earnMark(db, "executioner", time(), h.enemy))
        end
    elseif h.kind == "warkill" then
        G.alert("warkill", ("%s killed %s. War on <%s>: us %d, them %d"):format(h.by, h.enemy, h.guild, h.us, h.them), {subject = h.guild})
    end
    if G.drawTracker then pcall(G.drawTracker, "war") end
end

function G.me() return me end

function G.announceWar(r, sealed)
    -- Heard days later, by who was away or when the seals took days: one plain line. Not for who placed the last seal.
    local made = tonumber(r.declaredAt) or tonumber(r.at) or time()
    if not sealed and time() - made > 86400 then
        if r.schema == "udl.war-declare" then G.notice("guild", ("Black Ledger: UDL is at war with <%s> since %s. %s"):format(tostring(r.guild), ns.displayDate(made), tostring(r.grievance)))
        elseif time() - (G.blackTold or 0) > 3600 then G.blackTold = time(); G.notice("guild", "Black Ledger: the Black List has changed. See Wars.") end
        return
    end
    if r.schema == "udl.war-declare" then
        G.alert("warhorn", ("UDL declares war on <%s>. %s"):format(tostring(r.guild), tostring(r.grievance)), {subject = r.id})
        G.notice("guild", ("Black Ledger: Inner Council declared war on <%s>. %s"):format(tostring(r.guild), tostring(r.grievance)))
    elseif r.schema == "udl.blacklist" then
        G.notice("guild", ("Black Ledger: %s %s the Black List."):format(tostring(r.name), r.op == "add" and "is on" or "is off"))
    end
end

function G.blacklistSeen(name)
    local e = ns.onBlacklist(db, name, time())
    if not e then return end
    G.alert("blacklistseen", ("Black List: %s is near you. %s"):format(e.name, e.reason), {subject = e.name})
    if courier and G.guildOK() and (G.blSent[e.name] or 0) < time() - 300 then
        G.blSent[e.name] = time()
        courier.broadcast(ns.buildBlacklistSeen(me, e.name, G.zoneName(), time()))
    end
end

-- Every 30 seconds: wars whose goal is met or whose time is up end on their own.
function G.warTickUi()
    if not db or (G.warTickAt or 0) > time() - 30 then return end
    G.warTickAt = time()
    for _, e in ipairs(ns.warTick(db, time())) do
        G.alert("warhorn", ("The war on <%s> ends: %s"):format(e.guild, e.outcome), {subject = e.guild .. e.outcome, voice = ""})
        G.notice("guild", ("Black Ledger: the war on <%s> ends: %s."):format(e.guild, e.outcome))
    end
end

-- Tag a kill the game showed without a guild name, for a war.
function G.tagKill(enemy, guild)
    assert(courier and G.guildOK(), G.guildWhy())
    local shortEnemy = ns.shortName(enemy)
    local e = db.guildWar and db.guildWar.enemies and db.guildWar.enemies[shortEnemy]
    assert(not (e and e.lastKillBg and ns.warBgOut(db, {bg = 1})), "Battleground kills are off in Settings, Wars")
    local killZone
    for _, u in ipairs(G.untagged or {}) do
        if ns.sameName(u.enemy, shortEnemy) then killZone = u.zone; break end
    end
    local json = ns.buildWarTag(me, enemy, guild, (killZone and killZone ~= "" and killZone) or G.zoneName(), time())
    local kind, why = ns.receiveWarTag(db, ns.decode(json), me, roster, time())
    assert(kind, tostring(why))
    courier.broadcast(json)
    for i = #(G.untagged or {}), 1, -1 do if ns.sameName(G.untagged[i].enemy, shortEnemy) then table.remove(G.untagged, i) end end
    return enemy .. " counted for the war on <" .. guild .. ">."
end

function G.buildWarSettings(ui)
    G.settingRow("Wars", true)
    G.settingChoice("Untagged kills", "On", function() ui().warTagAsk = ui().warTagAsk == false end,
        function() return "When the game shows no guild name, the War window offers to tag your kill", G.switchWord(ui().warTagAsk ~= false) end)
    G.settingChoice("Black List in General", "Off", function()
        assert(myRank() == "Inner Council", "Inner Council only")
        ui().blacklistGeneral = not ui().blacklistGeneral
    end, function() return "Inner Council may post the list in General. Other players can report it", ui().blacklistGeneral and "On" or "Off" end)
end

function G.groundData()
    if G.groundSample then return G.groundSample.list, G.groundSample.week, G.groundSample.pick end
    local server = G.serverNow()
    local list, week = ns.groundsNow(db, server)
    return list, week, select(3, ns.groundsFor(db, server))
end

function G.refreshGrounds()
    local list, week, pick = G.groundData()
    G.grHeading:SetText("Claimed Grounds" .. (G.groundSample and " (sample)" or ""))
    local rows = {("Week of %s. %s"):format(ns.displayDate(week), pick and pick.auto and "The addon chose the 3 busiest zones." or
        ("Picked by " .. safeText(pick and pick.by or "?") .. "."))}
    rows[#rows+1] = ("Held at week's end: %d more kills than deaths, by %d members."):format(ns.GROUND_HOLD.kills, ns.GROUND_HOLD.members)
    rows[#rows+1] = ""
    rows[#rows+1] = "This week:"
    local go = {}
    for _, st in ipairs(list) do
        local color = st.status == "Holding" and ns.hueText("good", "7fd17f") or st.status == "Slipping" and ns.hueText("bad", "ff4030") or "|cffd8cfc0"
        rows[#rows+1] = "\226\128\162 " .. color .. ns.groundLine(st) .. "|r"
        local top = {}
        for _, m in ipairs(ns.topOf(st.z.presence, 3)) do top[#top+1] = m.name .. " " .. m.n .. " min" end
        if st.kills + st.deaths > 0 or #top > 0 then rows[#rows+1] = ("    %s, %s%s"):format(ns.plural(st.kills, "kill"), ns.plural(st.deaths, "death"), #top > 0 and (". Present: " .. table.concat(top, ", ")) or "") end
        local roads, pin = G.rdLine(st.zone)
        if roads then
            rows[#rows+1] = "    " .. safeText(roads)
            go[safeText(roads)] = pin and function() status:SetText(safeText(pin())) end
        end
    end
    local server = G.serverNow()
    local held = G.groundSample and G.groundSample.held or ns.heldLastWeek(db, server)
    rows[#rows+1] = ""
    rows[#rows+1] = "Held last week:"
    rows[#rows+1] = #held > 0 and ("  " .. table.concat(held, ", ") .. ". UDL's banner is on the map. Kills there pay 25% of the soul's worth more.") or "  None."
    rows[#rows+1] = ""
    rows[#rows+1] = "Zone pressure, last 7 days:"
    local press = ns.pressureRank(db, server, 7 * 86400, 5)
    if #press == 0 then rows[#rows+1] = "  No sightings or fights yet." end
    for _, z in ipairs(press) do
        local busy = ns.busiestHours(ns.pressureHours(db, z.zone, server), 2)
        rows[#rows+1] = "  " .. ns.pressureLine(z) .. (#busy > 0 and (". Busiest " .. table.concat(busy, ", ")) or "")
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Minutes on a ground count outside instances, flagged for PvP, active in the last 5 minutes, up to 60 minutes a day."
    rows[#rows+1] = "Earns Souls. Favor only through a War Oath."
    G.grDetails(table.concat(rows, "\n"), function(line) return go[line] end)
    local council = myRank() == "Inner Council"
    for _, w in ipairs(G.groundCouncil or {}) do w:SetShown(council) end
    if G.heatButton then G.heatButton:SetText("Map heat: " .. G.onOff(db.ui.mapHeat == true)) end
end

function G.seasonMarkTitles(n)
    if ns.seasonMarkTitles then return ns.seasonMarkTitles(db, n) end
    local m = ns.marks(db)
    local here = type(m.seasons) == "table" and m.seasons[n] or nil
    if type(here) ~= "table" then return {} end
    local out = {}
    for _, def in ipairs(ns.MARKS) do
        local count = here[def.key] or 0
        if count > 0 then
            if def.kind == "tiers" then
                local tier = ns.markTier(def, m.counts[def.key] or 0)
                if tier > 0 then out[#out+1] = ns.TIER_NAMES[tier] .. " " .. def.name end
            else
                out[#out+1] = def.name
            end
            if def.kind == "season" or def.season then
                local sinfo = type(db.seasons) == "table" and db.seasons[n]
                local sname = sinfo and sinfo.name and tostring(sinfo.name):match("^Season of the (.+)$")
                if sname then out[#out+1] = def.name .. " of the " .. sname end
            end
        end
    end
    return out
end

function G.groundsTick()
    if not db or (G.groundsAt or 0) > time() - 60 then return end
    G.groundsAt = time()
    local now = time()
    -- Moving counts as active.
    local _, px, py = G.myMapSpot()
    if px and G.posLast and (math.abs(px - G.posLast[1]) + math.abs(py - G.posLast[2])) > 0.001 then G.lastActive = now end
    if px then G.posLast = {px, py} end
    if G.fight or G.inCombat or (UnitAffectingCombat and G.readableOr(UnitAffectingCombat("player"))) then G.lastActive = now end
    local server = G.serverNow()
    if G.featureOn("grounds") then
        local zone = G.zoneName()
        local inside = G.instanceKind() ~= nil
        local flag = G.safeVal(UnitIsPVP, "player")
        local flagOK = flag == true or db.ui.groundsZoneOnly == true
        local zones = ns.groundsFor(db, server)
        local on = false
        for _, z in ipairs(zones) do if z == zone then on = true end end
        if on and not inside and flagOK and (G.lastActive or 0) >= now - ns.PRESENCE_IDLE then
            local minutes = ns.addPresence(db, me, zone, server, ns.dayKey(server))
            if minutes then
                ns.noteFought(db, server)
                if courier and G.guildOK() and minutes % 5 == 0 then courier.broadcast(ns.buildPresence(me, ns.resetWeekStart(server), zone, minutes)) end
            end
        end
        -- Week's end: held or lost, and Landholder for each held ground you fought on.
        for _, r in ipairs(ns.groundsClose(db, me, server)) do
            if #r.held > 0 then G.alert("groundheld", "UDL held " .. table.concat(r.held, ", ") .. " last week. Banners are up.", {subject = r.week}) end
            for _ = 1, #r.mine do G.markEarned(ns.earnMark(db, "landholder", r.week)) end
        end
        -- Inner Council's addon announces the week's grounds when nobody picked, so every member counts the same three.
        local _, week, pick = ns.groundsFor(db, server)
        -- Not in the first minutes: a pick made while you were away may be on its way.
        G.groundsFrom = G.groundsFrom or now
        if pick.auto and not pick.sent and now - G.groundsFrom >= 180 and server - week > 600 and courier and G.guildOK() and roster[me] and (roster[me].seat == "Officer" or roster[me].seat == "Arch Lich") then
            pick.sent = true
            courier.broadcast(ns.buildGroundsPick(me, {pick.zones[1], pick.zones[2], pick.zones[3]}, server, true))
        end
    end
    pcall(G.fightTick, server)
    if G.featureOn("season") then
        ns.seasonInfo(db, ns.season(server).n)
        for _, n in ipairs(ns.seasonClose(db, server)) do
            local info = ns.seasonInfo(db, n)
            info.ceremony = ns.ceremonyText(db, n, G.seasonMarkTitles(n))
            G.notice("guild", ("Black Ledger: %s is ended. The season-end notice is drafted on War Season."):format(info.name))
        end
    end
end

function G.groundHit(h)
    if h.after == "Slipping" and h.before ~= "Slipping" then
        G.slipping[h.zone] = time()
        G.alert("slipping", h.zone .. " is slipping. Call to Arms from the Grounds window.", {subject = h.zone})
    end
    if G.drawTracker then pcall(G.drawTracker, "grounds") end
end

function G.markEarned(line)
    if not line then return end
    G.alert("markearned", "Prestige mark earned: " .. line, {subject = line})
end

function G.buildGroundSettings(ui)
    G.settingRow("Claimed Grounds and seasons", true)
    G.settingChoice("Ground banners", "On", function() ui().groundBanners = ui().groundBanners == false end,
        function() return "UDL's banner on the maps for grounds held last week", G.switchWord(ui().groundBanners ~= false) end)
    G.rdSettings()
    G.settingChoice("Map heat", "Off", function() ui().mapHeat = not ui().mapHeat end,
        function() return "A red tint on the maps where the fighting is", G.switchWord(ui().mapHeat == true) end)
    G.settingChoice("Minutes on a ground", "Needs PvP flag", function() ui().groundsZoneOnly = not ui().groundsZoneOnly end,
        function() return "If the game hides your PvP flag, count your minutes from the zone alone", ui().groundsZoneOnly and "Zone alone" or "Needs PvP flag" end)
end

-- 0.227.0: your title and frame stand with the Roster, where they show.
function G.rosterMine(ui)
    G.settingChoice("My title", "None", function() G.nextTitle() end,
        function() return "Your title, in guild tooltips. Pick from the marks you hold", ui().markTitle or "None" end)
    G.settingChoice("My frame", "None", function() status:SetText(safeText((tostring(select(2, pcall(G.framePick))):gsub("^.-:%d+: ", "")))) end,
        function() return G.frameText() end)
end

-- Pick the next of your titles, and tell the guild.
function G.nextTitle()
    local titles = ns.markTitles(db)
    table.insert(titles, 1, "None")
    local i = 1
    for k, t in ipairs(titles) do if t == (db.ui.markTitle or "None") then i = k end end
    local pick = titles[i % #titles + 1]
    db.ui.markTitle = pick ~= "None" and pick or nil
    G.titleSend()
    return "Title: " .. pick
end

function G.refreshSeason()
    local now = time()
    local cur = ns.season(now)
    local info = ns.seasonInfo(db, cur.n)
    G.ssHeading:SetText(safeText(info.name))
    local week = math.floor((ns.resetWeekStart(now) - cur.start) / ns.WEEK) + 1
    local rows = {("Week %d of 4. Ends %s."):format(week, ns.displayDate(cur.ends))}
    local have, need = ns.seasonProgress(db, cur.n)
    rows[#rows+1] = have and ("Goal: %s, %d of %d"):format(ns.SEASON_GOALS[info.goal], have, need) or "No season goal set yet."
    local r = ns.seasonRecord(db, cur.n)
    rows[#rows+1] = ""
    rows[#rows+1] = "The guild's record:"
    rows[#rows+1] = ("  Wars won %d, truces %d, stalemates %d"):format(r.won, r.truces, r.lost)
    rows[#rows+1] = ("  Grounds held %d, Black List slain %d, guild kills %d"):format(r.grounds, r.blacklist, r.kills)
    rows[#rows+1] = ""
    rows[#rows+1] = "Your record, seen only by you:"
    local t = ns.warTotals(db, cur.start)
    rows[#rows+1] = ("  %s, %s earned"):format(ns.plural(t.kills, "kill"), ns.plural(ns.earnedSince(ns.souls(db), cur.start), "Soul"))
    rows[#rows+1] = "  Title: " .. (db.ui.markTitle or "none")
    -- 0.205.0: your frame and marks first. What is still locked stands under its own headings.
    local frames = G.frameRows()
    if frames[1] then rows[#rows+1] = frames[1] end
    local lines = ns.markLines(db, cur.n)
    if #lines == 0 then rows[#rows+1] = "  No marks yet." end
    for _, l in ipairs(lines) do rows[#rows+1] = "  " .. l end
    local left = {}
    for _, def in ipairs(ns.MARKS) do if (ns.marks(db).counts[def.key] or 0) == 0 then left[#left+1] = def.name end end
    for i = 2, #frames do rows[#rows+1] = frames[i] end
    if #left > 0 then
        rows[#rows+1] = ""
        rows[#rows+1] = "Marks still to earn:"
        for i = 1, #left, 4 do rows[#rows+1] = "  " .. table.concat(left, ", ", i, math.min(i + 3, #left)) end
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Past seasons:"
    local past = 0
    for n = cur.n - 1, math.max(1, cur.n - 12), -1 do
        local s = type(db.seasons) == "table" and db.seasons[n]
        if s then
            past = past + 1
            local pr = ns.seasonRecord(db, n)
            rows[#rows+1] = ("  %s: wars won %d, grounds %d, kills %d"):format(safeText(s.name), pr.won, pr.grounds, pr.kills)
        end
    end
    if past == 0 then rows[#rows+1] = "  None yet." end
    rows[#rows+1] = ""
    rows[#rows+1] = "Marks are glory only. They never count as Favor."
    G.ssDetails(table.concat(rows, "\n"))
    local council = myRank() == "Inner Council"
    for _, w in ipairs(G.seasonCouncil or {}) do w:SetShown(council) end
    if G.seasonGoalButton then G.seasonGoalButton:SetText("Goal: " .. ns.SEASON_GOALS[G.seasonGoal]) end
    if G.ceremonyButton then
        local last = type(db.seasons) == "table" and db.seasons[cur.n - 1]
        G.ceremonyButton:SetShown(council and last and last.ceremony and not last.posted or false)
    end
end

-- Shield of the Fallen: killing an enemy who killed guildmates in the last minutes, or attacked one just now.
function G.shieldCheck(victim)
    local x = ns.shieldFor(victim, me, time(), ns.pveNum(db, "shieldminutes"))
    if not x then return end
    local souls = G.soulsOn() and not ns.soulsShut and ns.shieldPay(db, victim, #x.names, G.serverNow()) or 0
    souls = souls > 0 and G.addBonusSouls(ns.killBest(db, victim, G.killAt(victim), souls)) or 0
    local who = #x.names <= 2 and table.concat(x.names, " and ") or ("%s and %d more"):format(x.names[1], #x.names - 1)
    G.alert("shield", ("Shield of the Fallen: you avenged %s%s"):format(who, souls > 0 and ". " .. ns.plural(souls, "Soul") or ""), {subject = x.names[1]})
    -- The War Oaths ask for a kill within 2 minutes, so only that earns the mark.
    if x.quick then
        G.markEarned(ns.earnMark(db, "shield", time()))
    end
    pcall(G.claimRite, "answer")
    if courier and G.guildOK() then
        for _, member in ipairs(x.names) do courier.post(ns.buildAvenged(me, member, victim, G.serverNow()), {[member] = true}, "Shield of the Fallen") end
    end
end
-- You were avenged: a small share for the fallen, once a day.
function G.shieldFallen(rec)
    local souls = G.featureOn("shield") and ns.shieldFallen(db, rec, G.serverNow()) or 0
    return G.soulsPay("shieldfallen|" .. ns.dayKey(G.serverNow()), souls, "Shield of the Fallen", "all")
end

function G.buildValorSettings(ui)
    G.settingRow("Valor and reviews", true)
    G.settingChoice("Outnumbered sound", "On", function() ui().oddsSound = ui().oddsSound == false end,
        function() return "The sound on an outnumbered kill", G.switchWord(ui().oddsSound ~= false) end)
    G.settingChoice("Tips line", "On every enemy", function()
        local nextOf = {every = "kos", kos = "off", off = "every"}
        local v = nextOf[ui().tipLine or "every"]
        ui().tipLine = v ~= "every" and v or nil
    end,
        function() return "The top matchup tip on an enemy's tooltip", ui().tipLine == "off" and "Off" or ui().tipLine == "kos" and "Kill on Sight only" or "On every enemy" end)
end

function G.wbSelected()
    local list = ns.openWarbands(db)
    local id = G.picks and G.picks.warbands and G.picks.warbands.id
    if id ~= nil then
        for _, w in ipairs(list) do if w.id == id then return w end end
        return nil
    end
    return list[G.wbSel]
end

function G.wbSend(json)
    assert(courier and G.guildOK(), G.guildWhy())
    local k, why = ns.receiveWarband(db, ns.decode(json), me, roster, time())
    assert(k, tostring(why))
    courier.broadcast(json)
    refresh()
end

function G.myTourney(org)
    local best
    for _, t in pairs(ns.tourneys(db)) do
        if t.state ~= "Done" and t.state ~= "Cancelled" and not ns.tourneyOld(t, time()) and (not org or ns.sameName(t.organizer, me))
            and (not best or t.at > best.at or (t.at == best.at and tostring(t.id) > tostring(best.id))) then best = t end
    end
    return best
end
-- 0.255.0 (owner, Decide 221): the tournaments this member may call off, newest first. Their own, and for Inner Council
-- every one that is not over.
function G.cupsToCancel()
    local out, council = {}, myRank() == "Inner Council"
    for _, t in pairs(ns.tourneys(db)) do
        if t.state ~= "Done" and t.state ~= "Cancelled" and not ns.tourneyOld(t, time()) and (council or ns.sameName(t.organizer, me)) then out[#out+1] = t end
    end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return tostring(a.id) < tostring(b.id) end)
    return out
end
function G.cupCancel(t)
    assert(t and ns.tourneys(db)[t.id] == t and t.state ~= "Done" and t.state ~= "Cancelled", "That tournament is over already")
    G.tourneySend(ns.buildTourneyMove(me, t.id, "cancel"))
    return t.name .. " is cancelled. It has no winner."
end
-- One question before it happens, in the box where breaking a pact asks. Its answer is what the status line says.
function G.cupCancelPress()
    local list = G.cupsToCancel()
    assert(#list > 0, "No tournament to cancel")
    local rows, row, one = {}, nil, #list == 1
    local function add(text, fn)
        if not row or #row.buttons == 2 then row = {buttons = {}}; rows[#rows+1] = row end
        row.buttons[#row.buttons+1] = {text, fn, true}
    end
    for i, t in ipairs(list) do
        if i <= 9 then add(one and "Cancel it" or "Cancel " .. t.name, function() return G.cupCancel(t) end) end
    end
    add(one and "Keep it" or "Keep them", function() return "Nothing was cancelled" end)
    G.pveBox({key = "cupoff", title = "Cancel tournament", rows = function() return rows end,
        line = (one and list[1].name or "The one you pick") .. " ends now with no winner. No mark is given for it"})
    return ""
end
-- The newest tournament with open sign-ups that you are in, or are not in yet.
function G.cupOpen(joined)
    local best
    for _, t in pairs(ns.tourneys(db)) do
        local listed = false
        for _, f in ipairs(t.fighters) do listed = listed or ns.sameName(f, me) end
        if t.state == "Sign-ups" and listed == joined and not ns.tourneyOld(t, time())
            and (not best or t.at > best.at or (t.at == best.at and tostring(t.id) > tostring(best.id))) then best = t end
    end
    return best
end

function G.refreshDuels()
    G.pvpEnsureHooks()
    G.pvpCheckDb()
    local now = time()
    G.dgHeading:SetText("Duel Grounds")
    local st = ns.duelStats(db)
    local rows = {("Your practice record, seen only by you: %s, %d won. Streak %d, best %d."):format(ns.plural(st.fought, "duel"), st.won, st.streak, st.best)}
    for i, c in ipairs(st.classes) do if i <= 4 then rows[#rows+1] = ("  Against %ss: %d won, %d lost"):format(c.name, c.k, c.d) end end
    rows[#rows+1] = ""
    rows[#rows+1] = "Looking for a duel:"
    local asks = ns.duelAsks(db, now)
    if #asks == 0 then rows[#rows+1] = "  Nobody right now." end
    -- 0.240.0: "wants a Anyone" read wrong.
    for _, a in ipairs(asks) do rows[#rows+1] = a.class == "Anyone" and ("  %s wants a duel, %d min left"):format(safeText(a.name), a.left) or ("  %s wants a %s, %d min left"):format(safeText(a.name), a.class, a.left) end
    rows[#rows+1] = ""
    rows[#rows+1] = "Tournaments:"
    local any = false
    for _, t in pairs(ns.tourneys(db)) do
        if t.state ~= "Done" and t.state ~= "Cancelled" and not ns.tourneyOld(t, now) or (t.at or 0) > now - 7 * 86400 then
            any = true
            for _, l in ipairs(ns.tourneyLines(t)) do rows[#rows+1] = "  " .. safeText(l) end
        end
    end
    if not any then rows[#rows+1] = "  None. A Knight or Inner Council starts one." end
    rows[#rows+1] = ""
    rows[#rows+1] = "Battle drills and duel nights are Calendar events. Attendance is taken there."
    rows[#rows+1] = "Only duels between guildmates count. Favor only through a War Oath."
    G.dgDetails(table.concat(rows, "\n"))
    local org = G.reviewer()
    for _, w in ipairs(G.dgOrgWidgets or {}) do w:SetShown(org) end
    G.formDuels(org)
    -- The list takes the room the forms leave.
    local area = _G.UDLBlackLedgerDuelScroll
    if area then area:SetPoint("BOTTOMRIGHT", views.duels, "BOTTOMRIGHT", -26, G.duelsFoot(org, G.formNow.duels and 128 or (org or G.dgOff and G.dgOff:IsShown()) and 72 or 40)) end
    G.dgFormatBtn:SetText(G.dgFormat == "single" and "1 loss out" or "2 losses out")
    G.dgBestBtn:SetText("Best of " .. G.dgBest)
    G.dgAskBtn:SetText("Against: " .. (G.dgAskClass == 1 and "Anyone" or ns.ENEMY_CLASSES[G.dgAskClass - 1]))
    local t = G.myTourney(true)
    local m = G.openMatch(t)
    G.pickMark("duels_match", (t and m) and (t.id .. "|" .. m.id) or nil, 1)
    local joinCup = G.cupOpen(false)
    local quitCup = G.cupOpen(true)
    G.pickMark("duels_cup", joinCup and joinCup.id or nil, 1)
    G.pickMark("duels_quit", quitCup and quitCup.id or nil, 1)
    G.dgWinA:SetText(m and ("Won: " .. m.a) or "Won: first")
    G.dgWinB:SetText(m and ("Won: " .. m.b) or "Won: second")
end

-- 0.240.0: how much room the foot of Duel Grounds takes, so the list ends just above it. The open form sits right
-- above the buttons and the drill note button joins the organizer's line, so no empty band is left.
function G.duelsFoot(org, foot)
    local w, now, view = G.dgOrgWidgets, G.formNow.duels, views.duels
    if not (org and w and w[15]) then return foot end
    local busy = w[11]:IsShown() or w[14]:IsShown()
    local cupY = 64
    local noteY = busy and 72 or 38
    local function put(x, px, py) x:ClearAllPoints(); x:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", px, py) end
    put(G.dgName, 40, cupY); put(G.dgName.label, 0, cupY + 4)
    put(G.dgRule, 232, cupY); put(G.dgRule.label, 196, cupY + 4)
    put(G.dgPlace, 430, cupY); put(G.dgPlace.label, 390, cupY + 4)
    put(G.dgNote, 40, noteY); put(G.dgNote.label, 0, noteY + 4)
    put(w[15], now == nil and 610 or 466, (now == nil or not busy) and 35 or 69)
    if now == "cup" then return 94 end
    if now == "drill" then return busy and 102 or 68 end
    return foot
end

function G.tourneySend(json)
    assert(courier and G.guildOK(), G.guildWhy())
    local k, why = ns.receiveTourney(db, ns.decode(json), me, roster, time())
    assert(k, tostring(why))
    courier.broadcast(json)
    pcall(G.warReceived, k, why)
    refresh()
end

function G.buildFightSettings(ui)
    G.pvpEnsureHooks()
    G.settingRow("Fights", true)
    G.campSettings()
    G.paySettings()
    G.lateSettings()
    G.gbSettings()
    G.dangerSettings()
    G.settingChoice("Group invites", "All at once", function() ui().inviteOne = not ui().inviteOne end,
        function() return "Invites to a group, all at once or one for each click", ui().inviteOne and "One at a time" or "All at once" end)
    G.settingChoice("Named in the Chronicle", "On", function()
        ui().chronicleOut = not ui().chronicleOut
        if courier then local j = ns.buildOptOut(me, ui().chronicleOut, G.serverNow()); ns.receiveOptOut(db, ns.decode(j), me, roster); courier.broadcast(j) end
    end, function() return "The War Chronicle may name you", G.switchWord(not ui().chronicleOut) end)
    local savedLabel, saved = G.settingRow("Saved warbands")
    G.settingButton(saved, 300, 220, "Call the last one", function()
        local last = ns.lastWarband(db)
        assert(last, "Save a warband in Battlegrounds first. Save again to choose between older groups")
        G.wbSend(ns.buildWarband(me, last.name, last.bg, last.size, 0, G.serverNow()))
        local to = {}
        for _, m in ipairs(last.members) do if not ns.sameName(m.name, me) then to[m.name] = true end end
        if next(to) then courier.post(ns.buildFightNote(me, me .. " calls your warband " .. last.name .. " again. Join from Battlegrounds"), to, "Warband call") end
        return last.name .. " is called again."
    end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        local last = ns.lastWarband(db)
        savedLabel:SetText(last and ("Most recently saved: " .. safeText(last.name)) or "Save a warband in Battlegrounds first")
    end
end

function G.myEscort()
    for _, e in ipairs(ns.openEscorts(db, G.serverNow())) do if ns.sameName(e.by, me) then return e end end
end

function G.huntedTraitText(f)
    local t = ns.huntedTraits(f)
    return #t > 0 and table.concat(t, ", ") or nil
end

function G.refreshHunted()
    -- /bl test hunted shows a sample kept apart from the real ladder, which goes on counting meanwhile.
    local hdb = G.huntedSampleDb or db
    local h = ns.hunted(hdb)
    local rows, links = {}, {}
    if G.hu.show == "ossuary" then
        G.huHeading:SetText("The Ossuary")
        rows[#rows+1] = "Enemies UDL cast off the ladder. Bane skulls glow."
        if #h.skulls == 0 then rows[#rows+1] = "No skulls yet." end
        for i, s in ipairs(h.skulls) do
            if i > 30 then break end
            for k, l in ipairs(ns.skullLines(s)) do rows[#rows+1] = (k == 1 and "" or "  ") .. safeText(l) end
        end
    else
        G.huHeading:SetText(G.huntedSampleDb and "The Hunted: sample" or "The Hunted")
        local list = ns.huntedLadder(hdb)
        if #list == 0 then rows[#rows+1] = "No enemy has killed a member yet. Kills on us put them on the ladder." end
        local tier
        for i, f in ipairs(list) do
            if i > 40 then break end
            if f.tier ~= tier then tier = f.tier; rows[#rows+1] = ns.tierName(tier) .. ":" end
            local line = "  " .. safeText(ns.huntedLine(f, ns.crown(db).thief))
            rows[#rows+1] = line
            links[line] = f.name
            if G.hu.focus == f.name then
                local tr = G.huntedTraitText(f)
                if tr then rows[#rows+1] = "    Traits: " .. tr end
                if f.guild then rows[#rows+1] = "    Guild: <" .. safeText(f.guild) .. ">" end
                if f.lastKill then rows[#rows+1] = ("    Last kill: %s%s, %s"):format(safeText(f.lastKill.member), (f.lastKill.zone or "") ~= "" and (" in " .. safeText(f.lastKill.zone)) or "", ns.displayDate(f.lastKill.at, true)) end
                for k, sc in ipairs(f.scars) do if k <= 5 then rows[#rows+1] = "    " .. safeText(ns.scarLine(sc)) end end
                rows[#rows+1] = ("    Killing them earns %d bonus Souls"):format(ns.huntedSouls(f.tier))
            end
        end
        rows[#rows+1] = ""
        rows[#rows+1] = "Select a name for its traits and deaths. Only 3 Warlords and 1 Bane at a time."
    end
    G.huDetails(table.concat(rows, "\n"), function(text) local n = links[text]; return n and function() G.hu.focus = G.hu.focus ~= n and n or nil; refresh() end or nil end)
    G.huToggle:SetText(G.hu.show == "ossuary" and "Show: ladder" or "Show: Ossuary")
end

-- What the guild is told when the ladder moves. Every member's addon works it out from the same events.
function G.huntedHook(c, sender)
    if not G.featureOn("hunted") then return end
    local text = ns.huntedText(c)
    if c.kind == "rise" then
        local f = ns.hunted(db).foes[c.name]
        local tr = f and G.huntedTraitText(f)
        if c.to >= (db.ui.huntedRiseFrom or 2) then G.alert("huntedrise", text .. (tr and (". " .. tr) or ""), {subject = c.name .. c.to}) end
    elseif c.kind == "ended" or c.kind == "broken" then
        G.alert("huntedfall", text, {subject = c.name .. c.kind})
        if c.kind == "ended" and ns.sameName(sender, me) then G.markEarned(ns.earnMark(db, "nemesis", time(), c.name .. "|" .. ns.weekKey(time()))) end
    elseif c.kind == "skull" then
        G.alert("skull", text, {subject = c.name})
    end
    if G.drawTracker then pcall(G.drawTracker, "hunted") end
end

-- Bonus Souls for killing a ladder enemy: by their tier before the kill.
function G.huntedBonus(victim, tier)
    if not (tier and tier > 0 and G.soulsOn()) or ns.soulsShut then return nil end   -- 0.230.1: a kill that pays nothing uses no bonus room
    local bonus = G.addBonusSouls(ns.huntedSouls(tier))
    if bonus <= 0 then return nil end
    return ("%s %s slain: %d bonus Souls"):format(ns.tierName(tier), victim, bonus)
end

-- Other enemies the game showed near you just now: for Pack hunter and Lone wolf.
function G.huntedPack() return math.max(0, G.nearCount(ns.ODDS_WINDOW) - 1) end

-- A ladder enemy in sight: shared with the guild for traits, and an alert with what they do.
function G.huntedSighted(name, class, guild, wanted)
    if not G.huntedCounts() then return end
    local tier, f = ns.huntedTier(db, name)
    if tier == 0 then return end
    G.huSeen = G.huSeen or {}
    local key = ns.shortName(name)
    if (G.huSeen[key] or 0) > time() - 120 then return end
    G.huSeen[key] = time()
    if db.ui.huntedShare ~= false and not wanted then G.shareWar("seen", name, class, G.zoneName(), guild, nil, {pack = G.huntedPack()}) end
    if tier >= (db.ui.huntedNearFrom or 2) then
        local tr = G.huntedTraitText(f)
        G.alert("huntednear", ("%s %s near you%s"):format(ns.tierName(tier), ns.shortName(name), tr and (". " .. tr) or ""), {subject = key})
    end
end

-- The ladder on an enemy's tooltip: tier and traits.
function G.huntedTooltip(tt, unit)
    if not G.safeBool(UnitIsEnemy, "player", unit) then return end
    local name = G.enemyIn(unit)
    if not name then return end
    local tier, f = ns.huntedTier(db, name)
    if tier == 0 then return end
    local ep = ns.huntedEpithet(f)
    tt:AddLine(ns.tierName(tier) .. (ep and (", " .. ep) or "") .. (f.broken and ", cast down from Bane" or ""), .85, .3, .3)
    local tr = G.huntedTraitText(f)
    if tr then tt:AddLine(tr, .75, .65, .55, true) end
end

function G.buildHuntedSettings(ui)
    G.settingRow("The Hunted", true)
    local function step(k) return function() local v = (ui()[k] or 2) % 5 + 1; ui()[k] = v ~= 2 and v or nil end end
    G.settingChoice("Rise alerts", "From: Hunted", step("huntedRiseFrom"),
        function() return "Tell me when an enemy rises to this tier or higher", "From: " .. ns.tierName(ui().huntedRiseFrom or 2) end)
    G.settingChoice("Near alerts", "Near: Hunted", step("huntedNearFrom"),
        function() return "Warn me when a ladder enemy of this tier is near", "Near: " .. ns.tierName(ui().huntedNearFrom or 2) end)
    G.settingChoice("Ladder sightings", "On", function() ui().huntedShare = ui().huntedShare == false end,
        function() return "Tell the guild where you saw a ladder enemy, for traits", G.switchWord(ui().huntedShare ~= false) end)
    G.settingChoice("Battlegrounds", "Off", function() ui().huntedBg = not ui().huntedBg or nil end,
        function() return "Count battleground kills and deaths on the ladder", G.switchWord(ui().huntedBg == true) end)
end

-- Catch-up on login: ask the online Arch Lich and Officers for their ladder, once a session.
function G.huntedCatchUp()
    if G.practice or G.huntedAsked or not (G.featureOn("hunted") and courier and G.guildOK()) then return end
    if IsInInstance and select(1, IsInInstance()) then return end
    local to, n = {}, 0
    for name, m in pairs(roster) do
        if m.online and not ns.sameName(name, me) and ns.huntedSeat(roster, name) then to[name] = true; n = n + 1 end
    end
    if n == 0 then return end
    G.huntedAsked = true
    local h = ns.hunted(db)
    h.asked = time()
    courier.post(ns.buildHuntedAsk(me, h.latest, time()), to, "Hunted catch-up")
    return n
end

-- Battlegrounds count only when this member turns them on.
function G.huntedCounts()
    local kind = G.instanceKind()
    return not (kind == "pvp" or kind == "arena") or db.ui.huntedBg == true
end

-- Prizes you can lose (0.88.0): the Crown of Bones, the Phylactery and the Wraith Walk (Crown.lua).
-- The Crown lives on the War Room banner and Souls of the Slain; the Phylactery on Souls of the Slain and its
-- tracker; the Wraith Walk starts by itself on a death and speaks through the alert center. No new screen.
function G.crownDb() return G.crownSampleDb or db end

-- What the guild is told when the Crown moves or a Wraith sighting pays.
function G.crownHook(x, sender)
    local s, now = ns.souls(db), time()
    if x.kind == "assist" then
        if not G.featureOn("wraith") then return end
        local w = ns.wraith(db)
        w.assists = w.assists + 1
        local pays = G.soulsOn() and not G.soulsFull("bonus") and ns.soulTimes(s, "wraith|" .. x.enemy, ns.SOUL_SAME, G.serverNow())
        local got = pays and G.addBonusSouls(ns.WRAITH_SOULS, true) or 0
        G.alert("wraithassist", ns.crownText(x) .. (got > 0 and ": " .. ns.plural(got, "Soul") or ""), {subject = x.enemy})
        if w.assists >= ns.RESTLESS then G.markEarned(ns.earnMark(db, "restless", now)) end
        return
    end
    if not G.featureOn("crown") then return end
    local text = ns.crownText(x)
    if x.kind == "stolen" then G.alert("crownstolen", text, {subject = x.thief .. now})
    elseif x.kind == "lost" then G.alert("crownlost", text, {subject = x.thief .. now})
    elseif x.kind == "left" then G.notice("guild", "Black Ledger: " .. text .. ". The next kill by a member claims it.")
    else
        G.alert("crownheld", text, {subject = x.name .. x.kind .. now})
        if ns.sameName(x.name, me) then G.crownStatusAt = nil; pcall(G.crownStatus) end
    end
    if G.drawTracker then pcall(G.drawTracker, "crown"); pcall(G.drawTracker, "hunted") end
end

-- Map marks: gold on the holder where they share a position, bronze on the rally point.
function G.crownMarks()
    local out = {}
    if G.featureOn("crown") and db.ui.crownZoneOnly ~= true then
        local _, p = G.crownWhere(ns.crown(db))
        if type(p) == "table" then out[#out+1] = {mapID = p.mapID, x = p.x, y = p.y, color = {1, .82, .2}, label = "Crown of Bones: " .. tostring(ns.crown(db).holder)} end
    end
    local r = db.rally
    if r and G.featureOn("crown") then out[#out+1] = {mapID = r.map, x = r.x, y = r.y, color = {.85, .71, .42}, label = "Guild rally point"} end
    return out
end

-- The War Room banner: the Crown first, above every panel.
function G.crownBanner()
    if not G.featureOn("crown") then return nil end
    local c = ns.crown(G.crownDb())
    local where = G.crownWhere(c)
    return "Crown of Bones: " .. ns.crownLine(G.crownDb(), time()) .. (where and (", in " .. where) or "")
end

-- The holder's status: zone and glory, every five minutes, so members without positions still see where it is.
function G.crownStatus()
    if (G.crownStatusAt or 0) > time() - ns.CROWN_STATUS or db.ui.crownShare == false then return end
    if not (courier and G.guildOK()) then return end
    G.crownStatusAt = time()
    local c = ns.crown(db)
    local wk = ns.weekKey(time())
    courier.broadcast(ns.buildCrown(me, "status", {zone = G.zoneName(), glory = c.glory[wk] and c.glory[wk][ns.shortName(me)] or 0}, time()))
end

-- True for a Crown holder who is no longer in the guild. Never while the roster is not read, and never in practice.
function ns.crownGone(name)
    if G.practice or G.crownSampleDb or not (me and roster[me]) then return false end
    local n = 0
    for _ in pairs(roster) do n = n + 1 end
    -- A roster still coming in lacks members who are here: every row must be read first.
    if n < 2 or n < (GetNumGuildMembers and tonumber((GetNumGuildMembers())) or 0) then return false end
    for rname in pairs(roster) do if ns.sameName(rname, name) then return false end end
    return true
end

-- Every second: the Wraith Walk ends on revival. Every minute: the Crown.
function G.crownTick()
    if not (db and db.ui) then return end
    local now = time()
    if G.wraithWalk and UnitIsDeadOrGhost then
        local okD, dead = pcall(UnitIsDeadOrGhost, "player")
        if okD and G.readable(dead) and not dead then pcall(G.wraithFinish) end
    end
    if (G.crownAt or 0) > now - 60 then return end
    G.crownAt = now
    -- 0.254.0: this addon was running at this minute. A late record is judged only by an addon that was there (Pve.lua).
    pcall(ns.onMark, db, G.serverNow())
    if not G.featureOn("crown") then return end
    local lost = ns.crownTick(db, now)
    if lost then pcall(G.crownHook, lost) end
    local c = ns.crown(db)
    -- 0.254.0 (owner, Decide 208): a holder who is out of the guild for five minutes of this watch frees the Crown.
    if c.holder and ns.crownGone(c.holder) then
        if G.crownGoneName ~= c.holder then G.crownGoneName, G.crownGoneAt = c.holder, now end
        if now - G.crownGoneAt >= 300 then
            G.crownGoneName = nil
            pcall(G.crownHook, ns.crownLeft(db, now))
        end
    else
        G.crownGoneName = nil
    end
    if not ns.sameName(c.holder, me) then return end
    local inside = G.instanceKind() ~= nil
    local zoneInfo = C_PvP and C_PvP.GetZonePVPInfo or GetZonePVPInfo
    local pvpType = zoneInfo and select(2, pcall(zoneInfo)) or nil
    if not G.readable(pvpType) then pvpType = nil end
    local risky = ns.crownRisk(G.safeBool(UnitIsPVP, "player"), G.safeBool(IsResting), pvpType, inside)
    risky = risky and ns.crownLive(db, now, G.zoneName(), G.crownEnemyAt) ~= nil
    if ns.crownMinute(db, me, now, risky) == "glory" and G.soulsOn() and not G.soulsFull() then
        local s = ns.souls(db)
        if G.miAwake() and ns.soulTimes(s, "glory", ns.pveNum(db, "crownday"), G.serverNow()) then ns.earnSouls(s, ns.CROWN_SOULS, G.serverNow()) end
    end
    if (c.mine.reign or 0) >= ns.CROWN_MARK then G.markEarned(ns.earnMark(db, "crownbearer", now)) end
    pcall(G.crownStatus)
    if G.drawTracker then pcall(G.drawTracker, "crown") end
end

-- The Crown-thief: an alert when seen, a line on their tooltip, and a mark over their nameplate.
function G.crownThiefSeen(unit, name)
    if type(db.crown) ~= "table" or not db.crown.thief then return end
    if not G.featureOn("crown") then return end
    local c = ns.crown(db)
    if not (c.thief and ns.sameName(c.thief, name)) then return end
    G.alert("crownthief", ("Crown-thief %s is near you. Kill them to reclaim the Crown of Bones"):format(ns.shortName(name)), {subject = ns.shortName(name)})
end

function G.crownPlates()
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
    local c = ns.crown(db)
    local thief = G.featureOn("crown") and c.thief
    if not thief and not G.crownPlated then return end   -- 0.252.0: no thief, and no plate was ever marked
    if not thief then
        if G.crownMarked then
            for plate in pairs(G.crownMarked) do
                if plate.udlCrown then plate.udlCrown:SetShown(false) end
                G.crownMarked[plate] = nil
            end
        end
        for i = 1, 40 do
            local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, G.PLATE_UNITS[i])
            if ok and plate and not (plate.IsForbidden and plate:IsForbidden()) and plate.udlCrown then
                plate.udlCrown:SetShown(false)
            end
        end
        G.crownPlated = nil
        return
    end
    for i = 1, 40 do
        local unit = G.PLATE_UNITS[i]
        local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
        if ok and plate and not (plate.IsForbidden and plate:IsForbidden()) then
            local name = UnitExists and UnitExists(unit) and G.enemyIn(unit)
            local mark = name and ns.sameName(ns.shortName(name), ns.shortName(thief))
            if mark and not plate.udlCrown then
                G.crownPlated = true
                plate.udlCrown = plate:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
                plate.udlCrown:SetText("Crown-thief")
                plate.udlCrown:SetTextColor(ns.hue("warn", 1, .72, .25))
            end
            if mark then
                G.crownPlated = true
                G.crownMarked = G.crownMarked or {}
                G.crownMarked[plate] = true
                -- 0.253.0: over the coin or skull when one stands above the nameplate, never on it.
                local m = plate.udlMark
                plate.udlCrown:ClearAllPoints()
                plate.udlCrown:SetPoint("BOTTOM", m and m:IsShown() and m:GetPoint(1) == "BOTTOM" and m or plate, "TOP", 0, 2)
            elseif G.crownMarked then
                G.crownMarked[plate] = nil
            end
            if plate.udlCrown then plate.udlCrown:SetShown(mark and true or false) end
        end
    end
end

function G.crownTooltip(tt, unit)
    if not G.safeBool(UnitIsEnemy, "player", unit) then return end
    local name = G.enemyIn(unit)
    local c = ns.crown(db)
    if name and c.thief and ns.sameName(ns.shortName(c.thief), ns.shortName(name)) then
        local r, g, b = ns.hue("warn", 1, .72, .25)
        tt:AddLine("Crown-thief: kill them to reclaim the Crown of Bones", r, g, b, true)
    end
end

-- The guild rally point: set by the Arch Lich or an Officer where they stand.
-- at (0.257.0): {zone, map, x, y} of a place on War fronts. None: where you stand.
function G.setRally(at)
    assert(ns.huntedSeat(roster, me), "Only the Arch Lich and Officers set the rally point.")
    local map, x, y = G.myMapSpot()
    if at then map, x, y = at.map, at.x, at.y end
    assert(map, "Your position cannot be read here. Stand in the open world.")
    local json = ns.buildCrown(me, "rally", {zone = at and at.zone or G.zoneName(), map = map, x = x * 10000, y = y * 10000}, G.serverNow())
    ns.receiveCrown(db, ns.decode(json), me, roster, time())
    if courier and G.guildOK() then courier.broadcast(json) end
    return G.heldAfter(at and "Guild rally point set on " .. safeText(at.zone) .. "." or "Guild rally point set in " .. G.zoneName() .. ".")   -- 0.263.0
end

-- The Wraith Walk: from your death to your revival, every enemy you see is told to the guild as a Wraith sighting.
function G.wraithBegin(killer)
    if not G.featureOn("wraith") then return end
    local now = G.serverNow()
    if ns.wraithDeath(db, killer, now) then
        G.notice("sightings", ("Black Ledger: Wraith's Debt. %s has killed you %d times tonight. You will hear when they are near your corpse."):format(killer, ns.WRAITH_DEBT))
    end
    G.wraithWalk = {start = now, killer = ns.shortName(killer), zone = G.zoneName(), seen = {}, count = 0, assists = ns.wraith(db).assists}
    G.alert("wraithwalk", "You walk as a Wraith. Every enemy you see is told to the guild", {subject = tostring(now)})
    if G.drawTracker then pcall(G.drawTracker, "wraith") end
end

function G.wraithSee(unit, name, class, guild, source)
    local walk = G.wraithWalk
    if not walk then return end
    -- Only the dead see as a Wraith: alive again, the walk is over.
    if UnitIsDeadOrGhost then
        local okD, dead = pcall(UnitIsDeadOrGhost, "player")
        if okD and G.readable(dead) and not dead then return G.wraithFinish() end
    end
    if source == "nameplate" then
        G.can.ghostPlates = true
        db.ui.ghostPlatesSeen = G.serverNow()
        if db.ui.wraithPlates == false then return end
    end
    local now = G.serverNow()
    if not ns.wraithSaw(db, walk, name, class, now) then return end
    if db.ui.wraithShare ~= false then
        G.shareWar("seen", name, class, G.zoneName(), guild, nil, {wraith = 1})
        pcall(G.markGank, "wraith", name)
    end
    if ns.wraithDebt(db, name, now) then
        G.alert("wraithdebt", ("Wraith's Debt: %s is near your corpse"):format(ns.shortName(name)), {subject = ns.shortName(name)})
    end
    if G.drawTracker then pcall(G.drawTracker, "wraith") end
end

function G.wraithFinish()
    local walk = G.wraithWalk
    if not walk then return end
    G.wraithWalk = nil
    local now = G.serverNow()
    local mins = ns.wraithEnd(db, walk, now)
    local led = ns.wraith(db).assists - (walk.assists or 0)
    G.alert("wraithwalk", ("Your Wraith Walk ends: %d min, %d seen, %d led to a kill. Rejoin the fight or hold back"):format(mins, walk.count or 0, led),
        {subject = tostring(now)})
    if G.drawTracker then pcall(G.drawTracker, "wraith") end
end

-- One key sends the Wraith's word: how many, which classes, where. /bl wraith adds your own words.
function G.wraithSay(extra)
    assert(G.featureOn("wraith"), "The Wraith Walk is off in Settings, Feature switches.")
    local walk = G.wraithWalk
    local low = tostring(extra or ""):lower()
    if low == "rejoin" or low == "hold" then
        assert(courier and G.guildOK(), G.guildWhy())
        local text = low == "rejoin" and "Rejoining the fight" or "Holding back"
        courier.broadcast(ns.buildCrown(me, "wraith", {zone = G.zoneName(), text = text}, G.serverNow()))
        return text .. ". " .. G.toldGuild()
    end
    assert(walk, "You are not walking as a Wraith.")
    assert(courier and G.guildOK(), G.guildWhy())
    local now = G.serverNow()
    local text = ns.wraithWords(walk, G.zoneName(), now, extra)
    courier.broadcast(ns.buildCrown(me, "wraith", {zone = G.zoneName(), text = text}, now))
    return "Wraith word: " .. text .. ". " .. G.toldGuild()
end

function G.buildCrownSettings(ui)
    G.settingRow("Crown, Phylactery and Wraith Walk", true)
    G.settingChoice("Crown place", "Map and distance", function() ui().crownZoneOnly = not ui().crownZoneOnly or nil end,
        function() return "Where the Crown is shown. Zone only if positions are not shared", ui().crownZoneOnly and "Zone only" or "Map and distance" end)
    G.settingChoice("Crown status", "On", function() ui().crownShare = ui().crownShare == false end,
        function() return "While you hold the Crown, tell the guild your zone every 5 minutes", G.switchWord(ui().crownShare ~= false) end)
    G.settingChoice("Phylactery Souls", "20 Souls", function() ui().phylStake = (tonumber(ui().phylStake) or ns.PHYL_MAX) % ns.PHYL_MAX + 5; G.phylPick = nil end,
        function() return "How many Souls the Phylactery offers to hold at first", ns.plural(tonumber(ui().phylStake) or ns.PHYL_MAX, "Soul") end)
    G.settingChoice("Wraith eyes", "Nameplates too", function()
        -- 0.249.0: the old line always gave nil, so this could never be changed.
        if ui().wraithPlates == false then ui().wraithPlates = nil else ui().wraithPlates = false end
    end,
        function() return "What a Wraith sees. Target and mouseover only if ghosts see no nameplates", ui().wraithPlates == false and "Target and mouseover" or "Nameplates too" end)
    G.settingChoice("Wraith sightings", "On", function() ui().wraithShare = ui().wraithShare == false end,
        function() return "Tell the guild every enemy you see as a Wraith, with a pale map mark", G.switchWord(ui().wraithShare ~= false) end)
    G.riseSettings()
end

-- Bonds (0.89.0): Blood Pacts, Wardens of the Veil, the Lure and answered Calls to Arms (Bonds.lua). ---------------
function G.bondDb() return G.bondSampleDb or db end

-- A reward that comes once pays even for an enemy who paid 5 times today. That limit is for the soul and what repeats (0.197.0).
function G.addSoulsOnce(n)
    local shut = ns.soulsShut
    ns.soulsShut = nil
    local ok, err = pcall(G.addSouls, n)
    ns.soulsShut = shut
    if not ok then error(err, 0) end
    return err
end
function G.addSouls(n)
    if not (G.soulsOn() and n and n > 0) then return end
    local got = ns.earnSouls(ns.souls(db), n, G.serverNow())
    pcall(G.soulsDayCheck)
    if G.drawTracker then pcall(G.drawTracker, "souls") end
    return got
end
-- 0.253.0: the end of a line that tells of a payment. got: what was paid, which the day's top may have cut. Nothing paid, nothing said.
function G.soulsSaid(got) return (tonumber(got) or 0) > 0 and ". " .. ns.plural(got, "Soul") or "" end
-- 0.230.1: said once, whichever payment reaches the day's top.
function G.soulsDayCheck()
    local s, most = ns.souls(db), ns.soulMost("soulsday")
    if most <= 0 or ns.soulRoomUsed(s, "all") < most or s.room.told then return end
    s.room.told = true
    G.alert("soulsday", ("Today's Souls are earned: %d. More come at %s"):format(most, ns.dayTurn(G.serverNow())), {subject = "day" .. s.room.day})
end
-- The day is full, or this kind of earning is ("kills", "bonus", "runs"). A reward that comes once waits for tomorrow.
function G.soulsFull(key)
    if not G.soulsOn() then return false end
    local s = ns.souls(db)
    local function full(k, set) local most = ns.soulMost(set); return most > 0 and ns.soulRoomUsed(s, k) >= most end
    local week = ns.soulMost("soulsweek")
    if week > 0 and ns.earnedSince(s, ns.mondayStart(ns.mondayWeek(G.serverNow()))) >= week then return true end
    return full("all", "soulsday") or key ~= nil and full(key, key .. "day") or false
end
function G.soulsTodayLine()
    local s = ns.souls(db)
    local function part(k, set) local most = ns.soulMost(set); return most > 0 and ("%d of %d"):format(ns.soulRoomUsed(s, k), most) or "no limit" end
    local top = part("all", "soulsday")
    top = top == "no limit" and "no limit on Souls" or top .. " Souls"
    -- 0.254.0: and what waits for a day with room.
    local wait = ns.soulsOwed(s)
    local tail = wait > 0 and (" " .. ns.plural(wait, "Soul") .. (wait == 1 and " waits" or " wait") .. " for a day with room.") or ""
    local week = ns.soulMost("soulsweek")
    if week > 0 then
        local used = ns.earnedSince(s, ns.mondayStart(ns.mondayWeek(G.serverNow())))
        tail = (" This week: %d of %d Souls."):format(used, week) .. tail
    end
    if ns.soulMost("soulsday") <= 0 and ns.soulMost("killsday") <= 0 and ns.soulMost("bonusday") <= 0 and ns.soulMost("runsday") <= 0 then return "Today: no limit on Souls." .. tail end
    return ("Today: %s. Kills %s, kill bonuses %s, dungeons %s."):format(top, part("kills", "killsday"), part("bonus", "bonusday"), part("runs", "runsday")) .. tail
end
-- 0.230.0: kill bonuses share one top for the day, and so does what dungeons pay. Returns what was paid.
function G.addBonusSouls(n, once)
    if not (G.soulsOn() and n and n > 0) or (ns.soulsShut and not once) then return 0 end
    local s, now, most = ns.souls(db), G.serverNow(), ns.soulMost("bonusday")
    local fit = ns.soulRoomFit and ns.soulRoomFit(s, "bonus", n, most, now) or n
    if fit <= 0 then return 0 end
    local paid = (once and G.addSoulsOnce(fit) or not once and G.addSouls(fit)) or 0
    if paid > 0 then ns.soulRoom(s, "bonus", paid, most, now) end
    return paid
end
function G.addRunSouls(n)
    if not (G.soulsOn() and n and n > 0) then return 0 end
    local s, now, most = ns.souls(db), G.serverNow(), ns.soulMost("runsday")
    local fit = ns.soulRoomFit and ns.soulRoomFit(s, "runs", n, most, now) or n
    if fit <= 0 then return 0 end
    local paid = G.addSouls(fit) or 0
    if paid > 0 then ns.soulRoom(s, "runs", paid, most, now) end
    return paid
end
-- A stake of yours that comes back.
function G.returnSouls(n)
    if n and n > 0 then ns.returnSouls(ns.souls(db), n) end
    if G.drawTracker then pcall(G.drawTracker, "souls") end
end

function G.bondDraw()
    if not G.drawTracker then return end
    pcall(G.drawTracker, "pact"); pcall(G.drawTracker, "wardens"); pcall(G.drawTracker, "lure")
end

-- Send a bond: your own addon reads it first, then the guild.
function G.bondSend(kind, fields)
    assert(courier and G.guildOK(), "Not ready yet. Try again in a moment.")
    local now = G.serverNow()
    local json = ns.buildBond(me, kind, fields, now)
    local k, info = ns.receiveBond(db, ns.decode(json), me, roster, now, me)
    assert(k, tostring(info))
    courier.broadcast(json)
    pcall(G.onBondHeard, k, info, true)
    return k, info
end

-- Blood Pacts.
function G.pactMine() return ns.pactOf(db, me) end

function G.pactOffer(name)
    assert(G.featureOn("pacts"), "Blood Pacts are off in Settings, Feature switches.")
    name = G.rosterName(name)
    assert(name, "No guild member by that name. Offer a pact on My guild record")
    assert(not ns.sameName(name, me), "A pact needs a partner")
    local wait = ns.pactWait(db, me, time())
    assert(not wait, wait and ("You broke a pact. You may swear again in %s."):format(ns.plural(math.ceil(wait / 86400), "day")) or "")
    assert(not G.pactMine(), "You have a Blood Pact. One pact at a time.")
    local k = G.bondSend("pact", {to = name, since = G.serverNow()})
    return k == "bond-pact" and ("You and %s are sworn. Blood Pact begun."):format(name) or ("Blood Pact offered to %s. Their Black Ledger asks them."):format(name)
end

function G.pactAccept(name)
    local offers = ns.pactOffers(db, me, time())
    name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then name = offers[1] or "" end
    assert(name ~= "", "Nobody has offered you a Blood Pact.")
    return G.pactOffer(name)
end

function G.pactBreak()
    local p, partner = G.pactMine()
    assert(p, "You have no Blood Pact.")
    G.bondSend("unpact", {})
    G.vow = nil
    return ("Blood Pact with %s broken. You may swear again in 7 days."):format(partner)
end

function G.pactLines(compact)
    local b, now = G.bondDb(), time()
    local who = G.bondSampleDb and "You" or me
    local out = {}
    local p, partner = ns.pactOf(b, who)
    if p then
        local level, name, weeks = ns.pactLevel(p, now)
        out[#out+1] = ("Blood Pact with %s: %s, %s"):format(partner, name, ns.plural(weeks, "week"))
        out[#out+1] = ("Pact streak %d, best %d. Vows kept %d"):format(p.streak or 0, p.best or 0, p.vows or 0)
        local nxt = ns.PACT_LEVELS[level + 1]
        if nxt and not compact then out[#out+1] = ("%s at %d weeks"):format(nxt.name, nxt.weeks) end
    else
        local offers = ns.pactOffers(b, who, now)
        if #offers > 0 then out[#out+1] = ("%s offers you a Blood Pact"):format(table.concat(offers, ", "))
        else out[#out+1] = compact and "No Blood Pact. Offer one on My guild record" or "No Blood Pact yet" end
        local wait = ns.pactWait(b, who, now)
        if wait then out[#out+1] = ("You broke a pact. Swear again in %s"):format(ns.plural(math.ceil(wait / 86400), "day")) end
    end
    if G.vow and G.vow.till >= now then out[#out+1] = ("Vow of Vengeance: kill %s, %d s left"):format(G.vow.enemy, G.vow.till - now) end
    return out
end

function G.pactBoardLines(limit)
    local b, now, out = G.bondDb(), time(), {}
    for _, p in ipairs(ns.pactBoard(b, now, limit or 5)) do out[#out+1] = ns.pactLine(p, now) end
    return out
end

-- The sigil on a guildmate's tooltip.
function G.pactTooltip(tt, unit)
    local name = G.isGuildUnit(unit)
    if not name then return end
    local p, partner = ns.pactOf(db, name)
    if p then tt:AddLine(ns.streamText(("Blood Pact: %s with %s"):format(select(2, ns.pactLevel(p, time())), partner)), .86, .32, .28) end
end

-- Practice: the Blood Pact fights for one player, in six steps (0.260.0, /bl practice pact). The practice guildmate
-- swears, fights beside you, falls and avenges you. Every count, vow and Soul comes from the real code around this
-- walk, and all of it lands on the practice characters' records.

-- What the real bond code decides while fn runs: each change the character you play hears, with the Souls it paid
-- them, and the vow it opens for the guildmate. Practice drops a guildmate's vow once they have heard of the death.
function G.practicePactHear(P, mate, fn)
    local was, got = ns.bondHook, {}
    if not (P and G.practice == P) then got.err = "Practice is off."; return got end
    ns.bondHook = function(x, sender)
        local s = not P.acting and ns.souls(db)
        local held = s and s.held
        if was then was(x, sender) end
        if s then got[x.kind] = {x = x, paid = s.held - held, n = (got[x.kind] and got[x.kind].n or 0) + 1}
        elseif P.acting == mate and x.kind == "vowopen" and G.vow then got.mateVow = G.vow end
    end
    local ok, err = pcall(fn)
    ns.bondHook = was
    if not ok then got.err = err end
    return got
end
-- For one fight a practice character stands where the game says you stand: on the guild map, and in your zone on the
-- practice roster. So the real range check answers as it does for a partner beside you. on = false takes both back.
function G.practicePactNear(P, name, on)
    local m = P and G.practice == P and P.roster[name]
    if not m then return end
    m.zone = on and G.zoneName() or nil
    local map, x, y = G.myMapSpot()
    if G.gm then G.gm.receive(on and map and ns.encodePosition({mapID = map, x = x, y = y, class = m.classFile, level = m.level}) or "O", name, me, roster, time()) end
end
-- The guildmate kills as a pact partner. G.practiceMateKill shares a kill without the pact and vow marks, so this asks
-- the real G.bondKillExtra for them first. near: you stand beside them. vow: the vow the real code opened for them.
function G.practicePactMateKill(P, mate, e, near, vow)
    local player, zone = me, G.zoneName()
    return G.practiceAs(mate, function()
        local extra = {}
        G.vow = vow
        if near then G.practicePactNear(P, player, true) end
        pcall(G.bondKillExtra, e.name, extra)
        if near then G.practicePactNear(P, player, false) end
        ns.warKill(db, time(), e.name, e.class, zone, e.guild ~= "" and e.guild or nil, {})
        G.shareWar("kill", e.name, e.class, zone, e.guild, nil, extra)
        return extra
    end)
end
function G.practicePact()
    local P, step, n = G.practiceStep("pact", ns.PRACTICE_PACT, G.featureOn("pacts"), "Blood Pacts")
    if not P then return false, step end
    local mate, of, zone = ns.practiceMate(P.as.name), #ns.PRACTICE_PACT, G.zoneName()
    local ok, err, line = true, nil, nil
    -- to: the step the next /bl practice pact starts after. As a rule the same step comes again.
    local function stop(why, to) P.steps.pact.n = to or n - 1; return false, (tostring(why):gsub("^.-:%d+: ", "")) end
    local function hear(fn)
        local got = G.practicePactHear(P, mate, fn)
        if got.err then ok, err = false, got.err end
        return got
    end
    -- Practice only: the 7 days after a broken practice pact are lifted for the two of you, so the walk can repeat.
    -- Only the practice characters' records are touched, never your own.
    local function free()
        for _, d in pairs(P.dbs) do
            local broke = ns.bonds(d).broke
            broke[ns.shortName(me):lower()], broke[ns.shortName(mate):lower()] = nil, nil
        end
    end
    local kind = G.instanceKind()
    if kind == "pvp" or kind == "arena" then return stop("A Blood Pact counts fights outside battlegrounds and arenas. Walk this in the open world.") end
    G.practiceNoUndo()   -- what the walk sends goes at once, as every practice command does
    local p, partner = G.pactMine()
    if step ~= "swear" and not (p and ns.sameName(partner, mate)) then
        return stop(("You have no practice Blood Pact with %s. Type /bl practice pact to swear one."):format(mate), 0)
    end
    if step == "swear" then
        free()
        if p and not ns.sameName(partner, mate) then return stop(("You have a practice Blood Pact with %s. Type /bl pact break, then /bl practice pact."):format(partner)) end
        local theirs, other = ns.pactOf(db, mate)
        if theirs and not p then return stop(("%s has a practice Blood Pact with %s. /bl practice reset clears the practice records."):format(mate, other)) end
        line = ("you and %s are sworn already"):format(mate)
        if not p then
            -- The walk has the guildmate answer at once, by the deed that answers an offer two seconds later.
            local off = P.mateOff
            P.mateOff = true
            ok, err = pcall(function() G.pactOffer(mate); G.practiceTick() end)   -- your offer reaches every practice character
            P.mateOff = off
            if not ok then return stop(err) end
            if not G.pactMine() then G.practiceMateDo({deed = "pact", mate = mate, from = me, d = {}}); G.practiceTick() end   -- their oath reaches you
            if not G.pactMine() then return stop("The pact did not stand. Type /bl practice pact to offer it again.") end
            line = ("you offered %s a Blood Pact and they swore too"):format(mate)
        end
        G.openView("myrecord")
        line = ("%s. %s. My guild record and the Blood Pact tracker show it"):format(line, G.pactLines(true)[1])
    elseif step == "kill" then
        local e = ns.practiceEnemy("dawnbrand")
        G.practicePactNear(P, mate, true)
        if not G.memberNear(mate, ns.PACT_RANGE) then
            G.practicePactNear(P, mate, false)
            return stop(("The game gives no position here, so %s is not seen within %d yards. Set Bond range to Same zone in Settings, Pacts, Wardens and the Lure."):format(mate, ns.PACT_RANGE))
        end
        local marks
        local heard = hear(function()
            ok, err = G.practiceEnemy(e.name)
            if ok then ok, err = G.practiceKill() end
            G.practiceTick()   -- your report reaches every practice character
            -- The game credits the partner too. Their report of the same enemy inside ns.PACT_SAME seconds adds nothing.
            if ok then ok, marks = G.practicePactMateKill(P, mate, e, true); err = marks; G.practiceTick() end
        end)
        G.practicePactNear(P, mate, false)
        if ok == false then return stop(err) end
        if not (heard.pactkill and marks.pact == 1) then return stop("The kill did not count for the pact. One enemy counts once in 30 seconds. Type /bl practice pact again in a moment.") end
        line = ("you and %s killed %s side by side. Both reported it inside %d seconds and it counted %s. %s"):format(mate, e.name, ns.PACT_SAME,
            heard.pactkill.n == 1 and "once" or heard.pactkill.n .. " times", G.pactLines(true)[2])
    elseif step == "fall" then
        local e = ns.practiceEnemy("stillwater")
        local heard = hear(function()
            ok, err = G.practiceEnemy(e.name)
            -- The guildmate dies to it: a death on their practice record, shared as every death is.
            if ok then
                ok, err = G.practiceAs(mate, function()
                    ns.warDeath(db, time(), e.name, e.class, zone, true, e.guild ~= "" and e.guild or nil, {})
                    G.shareWar("death", e.name, e.class, zone, e.guild)
                end)
            end
            G.practiceTick()   -- it reaches you, and the real code opens your vow
        end)
        if ok == false then return stop(err) end
        if not (heard.vowopen and G.vow and ns.sameName(G.vow.enemy, e.name)) then return stop("No vow opened. Type /bl practice pact to try again.") end
        line = ("%s. %s"):format(ns.bondText(heard.vowopen.x), G.pactLines(true)[2])
    elseif step == "vow" then
        local v = G.vow
        if not (v and v.till >= time()) then return stop(("The %d seconds of the vow are over. Type /bl practice pact and %s falls again."):format(ns.PACT_VOW, mate), 2) end
        local paidToday = ns.soulTimesUsed(ns.souls(db), "vow|" .. v.enemy, G.serverNow()) > 0
        local heard = hear(function()
            if not (P.enemy and P.enemy.near and ns.sameName(P.enemy.name, v.enemy)) then ok, err = G.practiceEnemy(v.enemy) end
            if ok then ok, err = G.practiceKill() end
            G.practiceTick()   -- the guildmate hears that you kept it
        end)
        if ok == false then return stop(err) end
        if not heard.vow then return stop("The kill did not keep the vow. Type /bl practice pact again in a moment.") end
        local souls = heard.vow.paid
        line = ("Vow kept: %s is dead. %s. %s"):format(v.enemy, souls > 0 and ns.plural(souls, "Soul") .. " on your practice record"
            or paidToday and "No Souls this time, a vow pays once a day for each enemy" .. ". " .. ns.backAt(G.serverNow()) or "No Souls this time", G.pactLines(true)[2])
    elseif step == "avenged" then
        local e = ns.practiceEnemy("emberlock")
        -- The walk has the guildmate avenge you at once, with the vow the real code opens for them.
        local off = P.mateOff
        P.mateOff = true
        local heard = hear(function()
            ok, err = G.practiceEnemy(e.name)
            if ok then ok, err = G.practiceDeath() end
            G.practiceTick()   -- your death reaches them
        end)
        P.mateOff = off
        if ok == false then return stop(err) end
        local vow = heard.mateVow
        if not vow then return stop(("No vow opened for %s. Type /bl practice pact to try again."):format(mate)) end
        heard = hear(function()
            ok, err = G.practicePactMateKill(P, mate, e, false, vow)
            if P.enemy and P.enemy.name == e.name then P.enemy.near = false end
            G.practiceTick()   -- their kill reaches you, and the real code tells you the vow was kept
        end)
        if ok == false then return stop(err) end
        if not heard.vow then return stop(("%s did not keep the vow. Type /bl practice pact to try again."):format(mate)) end
        line = ("%s killed you. %s. %s"):format(e.name, ns.bondText(heard.vow.x), G.pactLines(true)[2])
    else
        ok, err = pcall(G.pactBreak)
        if not ok then return stop(err) end
        G.practiceTick()   -- every practice character hears it
        free()
        line = ("%s in the real game. Practice lifts that wait, so the walk can start over"):format((tostring(err):gsub("%.$", "")))
    end
    G.bondDraw()
    if frame:IsShown() then refresh() end
    return G.practiceTold("pact", n, of, line)
end

-- A kill: was the partner near, and does it keep a vow?
function G.bondKillExtra(victim, extra)
    if not G.featureOn("pacts") then return end
    local p, partner = G.pactMine()
    if not p then return end
    if G.memberNear(partner, ns.PACT_RANGE) then extra.pact = 1 end
    if G.vow and G.vow.till >= time() and ns.sameName(G.vow.enemy, victim) then extra.vow = 1; G.vow = nil end
end

-- A kill may answer a Call to Arms.
function G.bondOnKill(victim, zone)
    if not G.featureOn("calls") then return end
    local ikind = G.instanceKind()
    if ikind == "pvp" or ikind == "arena" or ikind == "party" or ikind == "raid" then return end
    local call = ns.answerCall(db, me, zone, victim, time())
    if not call then return end
    local souls = G.addBonusSouls(ns.CALL_SOULS, true)   -- 0.253.0: the line names what was paid, here and below
    pcall(G.whisperEvent, "call", {zone = zone, enemy = victim})
    G.alert("callanswered", ("You answered %s's Call to Arms: %s is dead%s"):format(call.by, victim, G.soulsSaid(souls)), {subject = call.by .. call.at})
end

function G.bondHook(x, sender)
    local b, now = ns.bonds(db), time()
    local m = b.mine
    if x.kind == "pactkill" then
        if not G.featureOn("pacts") then return end
        if ns.sameName(x.by, me) then m.pactKills = m.pactKills + 1 end
        if (ns.sameName(x.by, me) or ns.sameName(x.partner, me)) and x.streak % 5 == 0 then G.alert("pactstreak", ns.bondText(x), {subject = x.streak}) end
    elseif x.kind == "vowopen" then
        if G.featureOn("pacts") and ns.sameName(x.partner, me) then
            G.vow = {enemy = x.enemy, till = now + ns.PACT_VOW, victim = x.victim}
            G.alert("vow", ns.bondText(x), {subject = x.enemy .. now})
        end
    elseif x.kind == "vow" then
        if not G.featureOn("pacts") then return end
        if ns.sameName(x.by, me) then
            m.vows = m.vows + 1
            -- 0.230.0: a vow pays once a day for each enemy.
            local souls = G.soulsOn() and ns.soulTimes(ns.souls(db), "vow|" .. tostring(x.enemy), 1, G.serverNow()) and ns.killBest(db, x.enemy, G.killAt(x.enemy), ns.PACT_VOW_SOULS) or 0
            souls = G.addBonusSouls(souls, true)
            local pay = souls > 0 and ". " .. ns.plural(souls, "Soul") .. ". " .. ns.backAt(G.serverNow()) or ""
            G.alert("vowkept", ("Vow kept: %s is dead%s"):format(x.enemy, pay), {subject = x.enemy .. now})
        elseif ns.sameName(x.partner, me) then
            G.alert("vowkept", ns.bondText(x), {subject = x.enemy .. now})
        end
    elseif x.kind == "save" then
        if not G.featureOn("wardens") then return end
        if ns.sameName(x.warden, me) then
            m.saves = m.saves + 1
            table.insert(m.saveLog, 1, {caller = x.caller, at = now, how = x.how})
            while #m.saveLog > 80 do table.remove(m.saveLog) end
            local pays = ns.soulTimes(ns.souls(db), "save|" .. x.caller, ns.SOUL_PAIR, G.serverNow())
            local souls = pays and G.addBonusSouls(ns.WARDEN_SAVE_SOULS) or 0
            G.alert("wardensave", ("You saved %s%s"):format(x.caller, G.soulsSaid(souls)), {subject = x.caller .. now})
            local w = b.wardens[ns.shortName(me):lower()]
            if w and ns.wardenRank(w.saves) >= #ns.WARDEN_RANKS then G.markEarned(ns.earnMark(db, "keeper", now)) end
        elseif ns.sameName(x.caller, me) then
            G.alert("wardensave", ns.bondText(x), {subject = x.warden .. now})
        end
    elseif x.kind == "catch" then
        if not G.featureOn("lure") then return end
        local role = ns.lureRole(x.lure, me)
        if not role then return end
        local souls = (ns.sameName(x.by, me) and ns.LURE_CATCH_SOULS or 0) + (role == "bait" and ns.soulTimes(ns.souls(db), "bait|" .. x.enemy, ns.SOUL_SAME, G.serverNow()) and ns.LURE_BAIT_SOULS or 0)
        if ns.sameName(x.by, me) then m.catches = m.catches + 1 end
        souls = G.addBonusSouls(souls)
        G.alert("lurecatch", ns.bondText(x) .. G.soulsSaid(souls), {subject = x.enemy .. now})
        local tier = ns.huntedTier and ns.huntedTier(db, x.enemy) or 0
        if tier >= 3 then G.alert("trapsprung", ("Trap sprung: the Lure caught %s, a %s of The Hunted"):format(x.enemy, ns.HUNTED_TIERS[tier].name), {subject = x.enemy .. now}) end
    end
    G.bondDraw()
end

-- Records heard from the guild, or sent by you (own = true).
function G.onBondHeard(kind, r, own)
    local now = time()
    if kind == "bond-offer" then
        if G.featureOn("pacts") and G.rosterIsMe(r.to) then G.pactAsk(r.by) end
    elseif kind == "bond-pact" then
        if G.featureOn("pacts") and r.new and (G.rosterIsMe(r.a) or G.rosterIsMe(r.b)) then
            G.alert("pactoffer", ("Blood Pact sworn: %s and %s"):format(r.a, r.b), {subject = r.a .. r.b})
        end
    elseif kind == "bond-unpact" then
        if G.featureOn("pacts") and G.rosterIsMe(r.partner) then G.vow = nil; G.alert("pactoffer", ("%s broke your Blood Pact"):format(r.by), {subject = r.by .. now, voice = ""}) end
    elseif kind == "bond-warden-ask" then
        if G.featureOn("wardens") and not own and ns.huntedSeat(roster, me) then
            G.wardenAsk(r.by)
        end
    elseif kind == "bond-warden-seal" then
        -- 0.260.0: another seat holder answered. The question about this member closes here too.
        if G.askNow and G.askNow.key == "warden" and G.askNow.who and ns.sameName(G.askNow.who, r.member) then G.askDone("warden") end
        if G.featureOn("wardens") and G.rosterIsMe(r.member) then
            G.alert("wardenask", r.ok and ("%s approved you as a Warden of the Veil. Set your watch on the War Room"):format(r.by) or ("%s took you off the Wardens"):format(r.by), {subject = r.by .. now, voice = ""})
            if r.ok and G.handsOn() then G.handsAdd("watch", "Set your Warden watch", function() G.watchPick(); return true end) end
        end
    elseif kind == "bond-arrive" then
        if G.featureOn("wardens") then
            if ns.sameName(r.caller, me) then G.alert("wardenarrive", ("Warden %s is with you, %d s after your call"):format(r.warden, r.secs), {subject = r.warden .. now}) end
            if ns.sameName(r.warden, me) then
                ns.bonds(db).mine.answers = ns.bonds(db).mine.answers + 1
                local pays = r.fast and ns.soulTimes(ns.souls(db), "fast|" .. r.caller, ns.SOUL_PAIR, G.serverNow())
                local souls = pays and G.addBonusSouls(ns.WARDEN_FAST_SOULS) or 0
                G.alert("wardenarrive", ("You reached %s in %d s%s"):format(r.caller, r.secs, souls > 0 and ". Fast response: " .. ns.plural(souls, "Soul") or ""), {subject = r.caller .. now})
            end
        end
    elseif kind == "bond-save" then
        pcall(G.bondHook, {kind = "save", warden = r.warden, caller = r.caller, how = r.how, secs = r.secs})
    elseif kind == "bond-lure-open" then
        if G.featureOn("lure") and not own then
            G.alert("lureopen", ("%s opened a Lure at %s. Join it on the War Room"):format(r.leader, r.spot ~= "" and r.spot or r.zone), {subject = r.id})
        end
    elseif kind == "bond-lure-bite" then
        if G.featureOn("lure") and r.fresh and ns.lureRole(r.lure, me) == "snare" then
            G.alert("lurebite", G.lurePulse(r.lure), {subject = r.lure.id .. r.lure.bite.at})
        end
    end
    G.bondDraw()
end

-- Wardens of the Veil.
function G.watchShift()
    local now = time()
    local t = date("*t", now)
    local utcMin = math.floor((now % 604800) / 60)
    local locMin = ((t.wday - 1) * 24 + t.hour) * 60 + (t.min or 0)
    local diff = (utcMin - locMin) % (168 * 60)
    if diff > 84 * 60 then diff = diff - 168 * 60 end
    return math.floor(diff / 60 + 0.5) % 168
end

function G.wardenMine() return ns.bonds(db).wardens[ns.shortName(me):lower()] end

function G.wardenCmd(rest)
    assert(G.featureOn("wardens"), "The Wardens of the Veil are off in Settings, Feature switches.")
    local word, name = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    word = word:lower()
    if word == "join" then
        assert(not G.wardenMine(), "You are a Warden of the Veil.")
        G.bondSend("warden-ask", {})
        return "You asked to join the Wardens of the Veil. The Arch Lich or an Officer approves."
    elseif word == "leave" then
        assert(G.wardenMine(), "You are not a Warden.")
        G.bondSend("warden-leave", {})
        return "You left the Wardens of the Veil."
    elseif word == "approve" or word == "remove" then
        assert(ns.huntedSeat(roster, me), "Only the Arch Lich and Officers approve Wardens.")
        name = G.rosterName(name)
        assert(name, "Name a guild member, like /bl warden approve Morth")
        G.bondSend("warden-seal", {member = name, ok = word == "approve" and 1 or 0})
        return word == "approve" and (name .. " is a Warden of the Veil.") or (name .. " is off the Wardens.")
    end
    G.openView("warroom")
    return "Join, leave, approve and set a watch on the War Room, under Wardens of the Veil"
end

function G.watchSendNow(w)
    G.bondSend("watch", {hours = w.hours or ns.watchHex({}), till = w.till, saves = w.saves, answers = w.answers})
    G.watchSentAt = time()
end

function G.watchCmd(rest)
    assert(G.featureOn("wardens"), "The Wardens of the Veil are off in Settings, Feature switches.")
    local w = G.wardenMine()
    assert(w, "Only Wardens stand watches. Ask to join on the War Room")
    local text = tostring(rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return "Your watch: " .. ns.watchText(w.hours, G.watchShift()) .. ". Set it like /bl watch weekdays evening. /bl watch now, /bl watch off" end
    if text == "now" then
        w.till = G.serverNow() + ns.WARDEN_STAND
        G.watchSendNow(w)
        return "You are on watch for 2 hours."
    elseif text == "off" then
        w.hours, w.till = ns.watchHex({}), nil
        G.watchSendNow(w)
        return "Your watches are cleared."
    elseif text == "end" then
        w.till = nil
        G.watchSendNow(w)
        return "You stood down."
    end
    local days, block = {}, nil
    for word in text:gmatch("%S+") do
        if G.WATCH_DAYS[word:sub(1, 3)] or G.WATCH_DAYS[word] then
            for _, d in ipairs(G.WATCH_DAYS[word] or G.WATCH_DAYS[word:sub(1, 3)]) do days[#days+1] = d end
        else
            for _, bl in ipairs(ns.WATCH_BLOCKS) do if bl.key == word then block = word end end
        end
    end
    assert(#days > 0 and block, "Name days and a time, like /bl watch weekdays evening. Times: night, morning, afternoon, evening")
    local hours = ns.watchHours(w.hours)
    for h in pairs(ns.watchPick(days, block, G.watchShift())) do hours[h] = true end
    w.hours = ns.watchHex(hours)
    G.watchSendNow(w)
    return "Your watch: " .. ns.watchText(w.hours, G.watchShift())
end

function G.wardenLines(compact)
    local b, now, out = G.bondDb(), G.serverNow(), {}
    local on = ns.wardensOnWatch(b, now)
    out[#out+1] = #on > 0 and ("On watch now: " .. table.concat(on, ", ")) or "No Warden is on watch now"
    local soon = ns.wardensSoon(b, now, 8)
    if #soon > #on then out[#out+1] = "On watch in the next 8 hours: " .. table.concat(soon, ", ") end
    if compact then return out end
    for _, w in ipairs(ns.wardenBoard(b, 5)) do out[#out+1] = ns.wardenLine(w) end
    local mine = not G.bondSampleDb and G.wardenMine()
    if mine then out[#out+1] = "Your watch: " .. ns.watchText(mine.hours, G.watchShift()) .. ". Change it on the War Room"
    elseif not G.bondSampleDb then out[#out+1] = "Wardens answer Calls to Arms first. Ask to join on the War Room" end
    if G.bondSampleDb or ns.huntedSeat(roster, me) then
        local asks = ns.wardenAsks(b)
        if #asks > 0 then out[#out+1] = "Asking to join: " .. table.concat(asks, ", ") .. ". Approve on the War Room" end
    end
    return out
end

function G.wardenRoute(sender, c)
    if ns.sameName(c.by, me) then return nil end
    local how = G.featureOn("wardens") and db.ui.wardenFirst ~= false and ns.wardenFirst(db, c.by, me, G.serverNow(), roster) or nil
    local wait = how == "wait" and ns.WARDEN_FIRST or 0
    -- 0.144.0: Right rescuer. Your own turn, from the enemy's level and where everyone is.
    if G.featureOn("rescuer") then
        wait = ns.rescueWait(ns.rescueOrder(G.rescuePeople(c), c.enemy), me, how)
        if how ~= "watch" then how = wait > 0 and "wait" or nil end
    end
    if how == "wait" then
        -- A newer call from the same member takes the place of the one that was waiting.
        for i = #G.heldCalls, 1, -1 do if ns.sameName(G.heldCalls[i].by, c.by) then table.remove(G.heldCalls, i) end end
        G.heldCalls[#G.heldCalls+1] = {sender = sender, by = c.by, at = time(), wait = wait}
    end
    return how
end

-- Right rescuer (0.144.0, Rescue.lua). The level of the enemy you call about: your target, else the highest enemy near
-- you. nil when the game hides it.
function G.callEnemyLevel()
    if not G.featureOn("rescuer") then return nil end
    if G.enemyIn("target") then
        local level = G.intelLevel("target")
        return level and level > 0 and level or nil
    end
    local top
    for _, e in pairs(G.nearby or {}) do
        if type(e) == "table" and time() - (e.lastSeen or 0) <= 20 then
            local level = tonumber(e.level)
            if not level or level <= 0 then return nil end
            top = math.max(top or 0, level)
        end
    end
    return top
end

-- Yards between two spots {mapID, x, y}, also across maps of one continent. nil when the game cannot say.
function G.spotYards(a, b)
    if not (a and b and (a.mapID or 0) > 0 and (b.mapID or 0) > 0 and a.x and b.x and C_Map) then return nil end
    if a.mapID == b.mapID and C_Map.GetMapWorldSize then
        local ok, w, h = pcall(C_Map.GetMapWorldSize, a.mapID)
        if ok and G.readable(w) and w > 0 then return ns.yardsApart(w, h, a.x, a.y, b.x, b.y) end
    end
    if not C_Map.GetWorldPosFromMapPos then return nil end
    local function world(s)
        local continent, pos = ns.mapWorld(C_Map.GetWorldPosFromMapPos, CreateVector2D, s.mapID, s.x, s.y)
        local x, y = ns.mapXY(pos)
        return continent, x, y
    end
    local ca, ax, ay = world(a)
    local cb, bx, by = world(b)
    if not (ca and ca == cb and ax and bx) then return nil end
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

-- Everyone who could answer: online, outside instances and known to run the Black Ledger. You always count.
function G.rescuePeople(c)
    local spots, out = {}, {}
    for name, p in pairs(G.gm and G.gm.members or {}) do if p.mapID and p.class ~= "UDL_CALL" then spots[ns.shortName(name):lower()] = p end end
    for name, m in pairs(roster or {}) do
        local mine = ns.sameName(name, me)
        if not ns.sameName(name, c.by) and (mine or (m.online and not ns.instanceZone(m.zone) and (m.practice or ns.addonStatus(db, name) ~= nil))) then
            local spot = spots[ns.shortName(name):lower()]
            if mine then spot = G.gm and G.gm.myPosition() or nil end
            local zone = mine and G.zoneName() or m.zone
            out[#out+1] = {name = name, level = mine and G.intelLevel("player") or m.level, yards = G.spotYards(c, spot),
                zone = (c.zone or "") ~= "" and zone == c.zone}
        end
    end
    return out
end

-- The calls still open, newest first: yours, and those that have reached you.
function G.rescueCalls()
    local out = {}
    for _, c in pairs(db.calls or {}) do
        if c.got and time() - c.got <= ns.CALL_LASTS and time() >= c.got and (c.heard or ns.sameName(c.by, me)) then out[#out+1] = c end
    end
    table.sort(out, function(a, b) return a.got > b.got end)
    return out
end

-- One guildmate on the way, as the caller sees them: who, their level and how far. Follows them while they share their place.
function G.comingText(a)
    local level, zone
    for name, m in pairs(roster or {}) do if ns.sameName(name, a.by) then level, zone = m.level, m.zone end end
    local spot = a
    for name, p in pairs(G.gm and G.gm.members or {}) do if p.mapID and ns.sameName(name, a.by) then spot = p end end
    return ns.comingLine(a.by, level, ns.rescueFar(G.spotYards(spot, G.gm and G.gm.myPosition()), zone))
end

-- Tracker and World PvP lines: {text, color, caller}. The caller's name puts the I'm coming button on the line.
function G.rescueLines()
    if G.rescueSample then return G.rescueSample end
    local out = {}
    for _, c in ipairs(G.rescueCalls()) do
        if ns.sameName(c.by, me) then
            if not ns.callAnswered(c) then out[#out+1] = {"Your call is out. No answer yet"} end
            for _, a in ipairs(c.coming or {}) do out[#out+1] = {G.comingText(a), "gold"} end
        else
            local far = ns.rescueFar(G.spotYards(c, G.gm and G.gm.myPosition()), c.zone)
            local text = ns.shortName(c.by) .. (c.enemy and (", enemy " .. c.enemy) or "") .. ", " .. far
            local n = c.coming and #c.coming or 0
            if ns.callComing(c, me) then out[#out+1] = {"You are coming: " .. text, "gold"}
            else out[#out+1] = {text .. (n > 0 and (". %d coming"):format(n) or ""), n == 0 and "red" or nil, c.by} end
        end
    end
    return out
end

-- I'm coming: the caller is told who, their level and how far, and a waypoint points you there.
function G.imComing(name)
    assert(G.featureOn("rescuer"), "Right rescuer is off in Settings, Feature switches")
    assert(courier, "Not ready yet. Try again in a moment.")
    name = tostring(name or ""):match("^%s*(.-)%s*$")
    local pick
    for _, c in ipairs(G.rescueCalls()) do
        if not ns.sameName(c.by, me) and not pick and (name == "" or ns.sameName(c.by, name)) then pick = c end
    end
    assert(pick, name == "" and "No open Call to Arms has reached you" or ("No open Call to Arms from " .. name))
    assert(not ns.callComing(pick, me), "You already answered " .. ns.shortName(pick.by))
    local pos = not G.locationPaused() and G.gm and G.gm.myPosition() or nil
    local json = ns.buildCallAnswer(me, pick, pos)
    ns.receiveCommunity(db, json, ns.decode(json), me, me, roster)
    courier.broadcast(json)
    -- A practice guildmate's answer moves no waypoint of yours.
    local reply = "You answered " .. ns.shortName(pick.by) .. ". " .. G.toldGuild()
    if G.practice and G.practice.acting then return reply end
    local pin
    if (pick.mapID or 0) > 0 then
        local ok, where = pcall(G.waypointTo, {name = "Call: " .. ns.shortName(pick.by), mapID = pick.mapID, x = pick.x, y = pick.y})
        pin = ok and where
    end
    G.rescueDraw()
    return reply .. (pin == "practice" and ". Practice pin" or pin and ". Pin set" or ". No pin set")
end

function G.rescueDraw()
    if G.drawTracker then pcall(G.drawTracker, "rescue"); G.handsDraw() end
    if G.nav and G.nav.view == "worldpvp" and frame:IsShown() then G.refreshSoon() end
end

function G.onCallAnswer(a)
    if type(a) ~= "table" or not G.featureOn("rescuer") then return end
    if ns.sameName(a.to, me) then G.alert("callcoming", G.comingText(a), {subject = a.by .. time()}) end
    G.rescueDraw()
end

-- Practice: your practice guildmate calls to arms, 200 yards or so from you, so one player can press I'm coming.
function G.practiceCall()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.featureOn("rescuer") then return false, "Right rescuer is off in Settings, Feature switches." end
    local mate = ns.practiceMate(P.as.name)
    if not (P.enemy and P.enemy.near) then G.practiceEnemy("") end
    G.practiceShift = function(pos) return pos and pos.mapID and {mapID = pos.mapID, x = math.min(.99, pos.x + .02), y = pos.y} or pos end
    local ok, err = G.practiceAs(mate, G.callToArms)
    G.practiceShift = nil
    if not ok then return false, G.practiceSay(tostring(err):gsub("^.-:%d+: ", "")) end
    return true, G.practiceSay(mate .. " called to arms. Press I'm coming on the Call to Arms tracker, or type /bl coming.")
end

function G.wardenTick(now)
    -- Calls held for the Wardens.
    for i = #G.heldCalls, 1, -1 do
        local h = G.heldCalls[i]
        if now - h.at >= (h.wait or ns.WARDEN_FIRST) then
            table.remove(G.heldCalls, i)
            local arrived = false
            for _, c in ipairs(ns.bonds(db).calls) do
                if ns.sameName(c.by, h.by) and c.at >= h.at - 5 and next(c.arrived) then arrived = true end
            end
            -- Someone is coming: the rest are left in peace.
            if G.featureOn("rescuer") and ns.callAnswered(db.calls and db.calls[tostring(h.by):lower()]) then arrived = true end
            if not arrived then pcall(G.onCallNow, h.sender) end
        end
    end
    local w = G.wardenMine()
    if not (w and G.featureOn("wardens")) then return end
    -- Arriving: within 40 yards of where the call was made, or in its zone when positions are not shared.
    local b = ns.bonds(db)
    for _, c in ipairs(b.calls) do
        if not ns.sameName(c.by, me) and now - c.at <= ns.WARDEN_ANSWER and not c.arrived[ns.shortName(me):lower()] and not c.tried then
            local near, spot
            if db.ui.bondZoneOnly or not (c.map and c.x and c.y) then
                near = c.zone ~= "" and c.zone == G.zoneName()
            else
                spot = true
                local map, x, y = G.myMapSpot()
                local mw, mh = G.battleSize(c.map)
                local d = map == c.map and ns.yardsApart(mw, mh, x, y, c.x, c.y)
                near = d ~= nil and d ~= false and d <= ns.WARDEN_RANGE
            end
            if near then
                -- ok: arrived within 40 yards of the call's spot, which a fled save needs.
                -- 0.260.0: an arrival that could not be sent is tried again, not lost.
                c.tried = pcall(G.bondSend, "arrive", {to = c.by, ok = spot and 1 or nil}) or nil
            end
        end
    end
    -- The attacker fled: you arrived within 40 yards, three minutes passed, you saw an enemy player, and the caller lives.
    for i = #b.saves, 1, -1 do
        local s = b.saves[i]
        if ns.sameName(s.warden, me) and now - s.at >= ns.WARDEN_SAVE and not s.claimed then
            s.claimed = true
            if s.near and (G.crownEnemyAt or 0) >= s.at - 60 and not ns.savedLately(b, me, s.caller, now) then pcall(G.bondSend, "saved", {to = s.caller})
            else table.remove(b.saves, i) end
        end
    end
    -- Your watch and your counts, told again each hour so addons that were away catch up.
    if now - (G.watchSentAt or 0) >= 3600 and courier and G.guildOK() then
        G.watchSentAt = now
        pcall(G.watchSendNow, w)
    end
end

-- Practice (0.260.0): the Wardens of the Veil walked alone, in steps. You are made a Warden, stand watch, hear your
-- practice guildmate's Call to Arms first, arrive and save them. Then the roles turn and you see the caller's side.
-- Every record goes the real way: G.wardenCmd, G.watchCmd, G.callToArms, G.wardenTick, the kill and the receive code.
function G.practiceWarden()
    local P, step, n = G.practiceStep("warden", ns.PRACTICE_WARDEN, G.featureOn("wardens"), "Wardens of the Veil")
    if not P then return false, step end
    local of, who, mate, now, b = #ns.PRACTICE_WARDEN, me, ns.practiceMate(P.as.name), time(), ns.bonds(db)
    local key, mkey = ns.shortName(who):lower(), ns.shortName(mate):lower()
    local again = "The next /bl practice warden"
    -- to: the step the next /bl practice warden runs when this one cannot be done. Without it, this step again.
    local function stop(why, to)
        P.steps.warden.n = (to or n) - 1
        why = tostring(why):gsub("^.-:%d+: ", "")
        if why:find("answered already", 1, true) then why = "Leaving and asking again in the same second is not taken. Type /bl practice warden again" end
        why = "Practice: " .. why:gsub("^Practice: ", "")
        status:SetText(safeText(why))
        return false, why
    end
    local function done(line)
        G.bondDraw()
        if frame:IsShown() then refresh() end
        return G.practiceTold("warden", n, of, line)
    end
    -- What the real code tells you by alert while fn runs. What a practice guildmate would be told stays unsaid.
    local function told(fn)
        local real, got = G.alert, {}
        G.alert = function(k, text, opt)
            if not P.acting then got[k] = (got[k] and got[k] .. ". " or "") .. tostring(text) end
            return real(k, text, opt)
        end
        local ok, err = pcall(fn)
        G.alert = real
        return got, ok, err
    end
    if G.instanceKind() then return stop("The Wardens walk is for the open world only") end
    -- The seat holder who approves: the first who is neither you nor your practice guildmate.
    local seat
    for _, c in ipairs(ns.PRACTICE_CAST) do
        if not seat and c.name ~= who and c.name ~= mate and ns.huntedSeat(roster, c.name) then seat = c.name end
    end
    if (step == "watch" or step == "call" or step == "arrive" or step == "save") and not G.wardenMine() then
        return stop("You are not a Warden. " .. again .. " asks to join", 1)
    end
    if step == "join" then
        -- You ask, the request goes round, and a seat holder approves: both are the real commands.
        local asked, got, ok, err = not G.wardenMine(), {}, true, nil
        if asked then
            got, ok, err = told(function()
                G.wardenCmd("join")
                G.practiceTick()
                assert(G.practiceAs(seat, function() return G.wardenCmd("approve " .. who) end))
                G.practiceTick()
            end)
        end
        if not ok then return stop(err) end
        local w = G.wardenMine()
        if not w then return stop("The approval has not reached you. Type /bl practice warden again") end
        local _, rank = ns.wardenRank(w.saves)
        G.openView("warroom")
        return done(asked and ("you asked to join the Wardens of the Veil. %s. Your rank is %s"):format(got.wardenask or seat .. " approved you", rank)
            or ("you are a Warden of the Veil already, rank %s, so nothing was asked"):format(rank))
    elseif step == "watch" then
        local ok, err = pcall(G.watchCmd, "now")
        G.practiceTick()
        if not (ok and ns.onWatch(db, who, G.serverNow())) then return stop(ok and "The watch did not start. Type /bl practice warden again" or err) end
        G.openView("warroom")
        return done(("you stand watch for %s. The War Room and the Wardens tracker say: %s"):format(ns.plural(ns.WARDEN_STAND / 3600, "hour"), G.wardenLines(true)[1]))
    elseif step == "call" then
        if not ns.onWatch(db, who, now) then return stop("Your watch is over. " .. again .. " starts it again", 2) end
        if db.ui.wardenFirst == false then return stop("Wardens first is off in Settings, Pacts, Wardens and the Lure, so no call would reach you first. Turn it on, then type /bl practice warden") end
        local old = db.calls and db.calls[mkey]
        local since = old and old.heardAt and now - old.heardAt
        if since and since >= 0 and since < ns.ARMS_GAP then
            return stop(("%s called to arms less than %d seconds ago, and a second call that soon is not heard. Type /bl practice warden again in %s"):format(mate, ns.ARMS_GAP, ns.plural(ns.ARMS_GAP - since, "second")))
        end
        local last, ok, err = b.calls[1], nil, nil
        if G.featureOn("rescuer") then ok, err = G.practiceCall()
        else
            -- /bl practice call belongs to Right rescuer. With that switch off the guildmate calls the same way from here.
            if not (P.enemy and P.enemy.near) then G.practiceEnemy("") end
            G.practiceShift = function(pos) return pos and pos.mapID and {mapID = pos.mapID, x = math.min(.99, pos.x + .02), y = pos.y} or pos end
            ok, err = G.practiceAs(mate, G.callToArms)
            G.practiceShift = nil
        end
        if not ok then return stop(err) end
        G.practiceTick()
        local c, call = b.calls[1], db.calls and db.calls[mkey]
        if not c or c == last or not ns.sameName(c.by, mate) then return stop("The call did not reach you. Type /bl practice warden again in a moment") end
        if not (call and call.heard and ns.wardenFirst(db, mate, who, now, roster) == "watch") then return stop("The call was held back, so you did not hear it first. Type /bl practice warden again") end
        return done(("%s called to arms%s. You are on watch, so you heard it at once. %s"):format(mate, c.zone ~= "" and " from " .. c.zone or "",
            G.featureOn("rescuer") and ("With Right rescuer on, everyone else hears it in turns, %d to %d seconds later, unless someone is coming by then"):format(ns.RESCUE_HEAD, ns.RESCUE_LAST)
                or ("Everyone else hears it after %d seconds, if no Warden has arrived by then"):format(ns.WARDEN_FIRST)))
    elseif step == "arrive" then
        local c
        for _, x in ipairs(b.calls) do if not c and ns.sameName(x.by, mate) then c = x end end
        if not (c and now - c.at <= ns.WARDEN_ANSWER) then
            return stop(("No Call to Arms by %s from the last %d minutes is open. %s has %s call again"):format(mate, ns.WARDEN_ANSWER / 60, again, mate), 3)
        end
        local byZone = false
        local got = told(function()
            -- The real check as it stands: within 40 yards of the call's spot, or in its zone when no spot is known.
            if not c.arrived[key] then G.wardenTick(now) end
            if not c.arrived[key] and not c.tried then
                -- Practice cannot walk you to the spot. Bond range set to Same zone is the real way without one, for this one check.
                local was = db.ui.bondZoneOnly
                db.ui.bondZoneOnly = true
                pcall(G.wardenTick, now)
                db.ui.bondZoneOnly = was
                byZone = c.arrived[key] ~= nil
            end
        end)
        G.practiceTick()
        local secs, near = c.arrived[key], nil
        if not secs then
            return stop(("Your arrival was not counted. It needs you in %s, where %s called. %s has %s call again"):format(c.zone ~= "" and c.zone or "the caller's zone", mate, again, mate), 3)
        end
        for _, s in ipairs(b.saves) do if ns.sameName(s.warden, who) and ns.sameName(s.caller, mate) then near = s.near end end
        return done(("%s. %s. A kill within %d minutes of arriving is a save"):format(
            got.wardenarrive and "you arrived. " .. got.wardenarrive or ("your arrival was counted before this step, %d s after the call"):format(secs),
            byZone and ("The addon does not see you within %d yards of the call's spot, so practice counted it by zone, as Bond range set to Same zone does"):format(ns.WARDEN_RANGE)
                or near and ("You stood within %d yards of the call's spot"):format(ns.WARDEN_RANGE) or "It counted by zone",
            ns.WARDEN_SAVE / 60))
    elseif step == "save" then
        local s
        for _, x in ipairs(b.saves) do if ns.sameName(x.warden, who) and ns.sameName(x.caller, mate) and now - x.at <= ns.WARDEN_SAVE then s = x end end
        if not s then
            return stop(("No arrival of yours at a call by %s waits for a kill. It was over %d minutes ago, or the save is made. %s has %s call again"):format(mate, ns.WARDEN_SAVE / 60, again, mate), 3)
        end
        local ok, err = true, nil
        if not (P.enemy and P.enemy.near) then ok, err = G.practiceEnemy("") end
        if not ok then return stop(err) end
        local e, mine = P.enemy, b.mine
        local had, paidOut = mine.saves, ns.soulTimesUsed(ns.souls(db), "save|" .. mate, G.serverNow()) >= ns.SOUL_PAIR
        local got = told(function() ok, err = G.practiceKill() end)
        G.practiceTick()
        if not ok then return stop(err) end
        local said = got.wardensave
        if mine.saves == had or not said then return stop(("The kill of %s was not counted as a save. Type /bl practice warden to kill the next enemy"):format(e.name)) end
        if paidOut and not said:find("Soul", 1, true) then said = said .. (". No Souls this time: one caller pays the same Warden %d times a day"):format(ns.SOUL_PAIR) end
        return done(("you killed %s within %d minutes of arriving. %s"):format(e.name, ns.WARDEN_SAVE / 60, said))
    elseif step == "turn" then
        local sentAt, off, ok, err = G.watchSentAt, P.mateOff, true, nil
        -- Your practice guildmate joins as you did, and stands watch.
        if not ns.isWarden(P.dbs[mate], mate) then
            ok, err = G.practiceAs(mate, function() return G.wardenCmd("join") end)
            G.practiceTick()
            if ok then ok, err = G.practiceAs(seat, function() return G.wardenCmd("approve " .. mate) end) end
            G.practiceTick()
            -- You hold a seat and were asked too. Another seat holder has answered, so that question closes.
            if ns.huntedSeat(roster, who) then pcall(G.askDone, "warden") end
        end
        if ok then ok, err = G.practiceAs(mate, function() return G.watchCmd("now") end) end
        G.practiceTick()
        G.watchSentAt = sentAt
        if not ok then return stop(err) end
        if not (P.enemy and P.enemy.near) then G.practiceEnemy("") end
        local e, zone, got = P.enemy, G.zoneName(), nil
        P.mateOff = true   -- the walk plays the guildmate's part itself, so their usual answer stays out
        got, ok, err = told(function()
            assert(e and e.near, "No practice enemy is near")
            G.callToArms()   -- your own call, the real one
            G.practiceTick()
            local mine = db.calls and db.calls[key]
            assert(G.practiceAs(mate, function()
                local c = db.calls and db.calls[key]
                assert(c and mine and c.at == mine.at, "Your call has not reached " .. mate .. ". Type /bl practice warden again in a minute")
                -- The practice wire leaves the Wardens' book out, so the call is written into theirs as G.onCall does.
                ns.bondCallHeard(db, c.by, c.zone, time(), c.mapID and c.mapID > 0 and c or nil)
                assert(ns.wardenFirst(db, c.by, mate, time(), roster) == "watch", mate .. " is not on watch")
                local held = G.heldCalls
                G.heldCalls = {}   -- calls held for you are yours to hear, not theirs
                pcall(G.wardenTick, time())   -- the real arrival, as them
                G.heldCalls = held
                assert(ns.bonds(db).calls[1].arrived[mkey], mate .. " could not arrive")
            end))
            G.practiceTick()   -- the arrival reaches you
            local killed, why = G.practiceMateKill(mate, e, zone)
            assert(killed, why)
            e.near = false
            G.practiceTick()   -- and so does the kill
        end)
        P.mateOff, G.watchSentAt = off, sentAt
        if not ok then return stop(err) end
        local w = b.wardens[mkey]
        if not (got.wardenarrive and got.wardensave and w and (w.saves or 0) > 0) then return stop(mate .. " came, but the save did not reach your record. Type /bl practice warden again in a minute") end
        return done(("the roles turn. %s, now a Warden on watch, heard your Call to Arms first, came and killed %s. You were told: %s. %s"):format(mate, e.name, got.wardenarrive, got.wardensave))
    end
    -- leave: both of you leave the real way, so the next walk asks and is approved again.
    local ok, err = true, nil
    if G.wardenMine() then ok, err = pcall(G.wardenCmd, "leave") end
    if ok and ns.isWarden(P.dbs[mate], mate) then ok, err = G.practiceAs(mate, function() return G.wardenCmd("leave") end) end
    G.practiceTick()
    if not ok then return stop(err) end
    pcall(G.handsDrop, "watch", "Set your Warden watch")   -- the question a new Warden gets has nothing left to ask
    G.openView("warroom")
    return done(("you and %s left the Wardens of the Veil, so the next walk starts fresh. Your record keeps your saves as a Warden: %d. Type /bl practice warden to walk it again"):format(mate, b.mine.saves))
end

-- The Lure.
function G.lureMine() return ns.lureOf(db, me, time()) end

function G.lurePulse(l)
    local bite = l.bite or {}
    if not db.ui.bondZoneOnly and bite.map and bite.x and bite.y then
        local map, x, y = G.myMapSpot()
        local w, h = G.battleSize(bite.map)
        local d = map == bite.map and ns.yardsApart(w, h, x, y, bite.x, bite.y)
        if d then return ns.lurePulse(d, ns.bearing((bite.x - x) * w, (bite.y - y) * h), l.zone) end
    end
    return ns.lurePulse(nil, nil, l.zone)
end

function G.lureSpotHere()
    local sub = GetSubZoneText and GetSubZoneText() or ""
    return G.readable(sub) and sub or ""
end

function G.lureBite(enemy)
    local l, role = G.lureMine()
    assert(l and role == "bait", "Only the Bait of an open Lure is bitten.")
    if l.bite and (not enemy or l.bite.biters[ns.shortName(enemy)]) then return "The Snap is running." end
    local map, x, y = G.myMapSpot()
    G.bondSend("lure-bite", {id = l.id, enemy = enemy, map = map, x = x and x * 10000, y = y and y * 10000})
    return "Bitten. The Snares are called. 90 seconds."
end

function G.lureCmd(rest)
    assert(G.featureOn("lure"), "The Lure is off in Settings, Feature switches.")
    local word, arg = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    word, arg = word:lower(), arg:lower()
    local l, role = G.lureMine()
    if word == "open" then
        assert(not l, "You are in a Lure already")
        local map, x, y = G.myMapSpot()
        local _, info = G.bondSend("lure-open", {zone = G.zoneName(), spot = G.lureSpotHere(), bait = ns.lureBait(arg).key, map = map, x = x and x * 10000, y = y and y * 10000})
        local s = ns.lureSpot(db, info.zone, info.spot)
        return ("Lure opened here, Bait as %s. %s"):format(ns.lureBait(info.baitType).name, s and ns.lureSpotLine(s) or "A new spot")
    elseif word == "join" or word == "bait" or word == "snare" then
        local open = ns.luresOpen(db, time())
        local target = l or open[1]
        assert(target, "No Lure is open. Start one on the War Room")
        local want = (word == "bait" or arg == "bait") and "bait" or "snare"
        G.bondSend("lure-join", {id = target.id, role = want})
        local bt = ns.lureBait(target.baitType)
        return want == "bait" and ("You are the Bait, as %s. %s. Your bite calls the Snares"):format(bt.name, bt.tip) or "You are a Snare. Hide near the spot and wait for the bite"
    elseif word == "leave" then
        assert(l, "You are not in a Lure.")
        G.bondSend("lure-leave", {id = l.id})
        return "You left the Lure."
    elseif word == "bite" then
        return G.lureBite(UnitExists and UnitExists("target") and G.enemyIn("target") or nil)
    elseif word == "close" then
        assert(l and ns.sameName(l.leader, me), "Only the leader closes the Lure.")
        G.bondSend("lure-close", {id = l.id})
        return "Lure closed."
    end
    G.openView("warroom")
    return "The Lure: /bl lure open [gatherer, lowbie, straggler, fisher], join, bait, leave, bite, close"
end

function G.lureLines(compact)
    local b, now, out = G.bondDb(), time(), {}
    local open = ns.luresOpen(b, now)
    for i, l in ipairs(open) do
        if i > (compact and 1 or 3) then break end
        out[#out+1] = ns.lureLine(l, now)
        if l.reports and l.reports[1] and not compact then out[#out+1] = "  Last: " .. ns.lureReportLine(l.reports[1]) end
    end
    if #open == 0 then out[#out+1] = "No Lure is open. The War Room starts one where you stand" end
    if not compact then
        for _, s in ipairs(ns.lureSpots(b, 2)) do out[#out+1] = "  " .. ns.lureSpotLine(s) end
    end
    return out
end

-- The Bait is bitten when an enemy player turns on them: seen as their target, or combat starting with one targeted.
function G.lureWatch(now)
    local l, role = G.lureMine()
    if not (l and role == "bait") or db.ui.lureKeyOnly or not G.featureOn("lure") then return end
    -- 0.260.0: a dead Bait is not bitten again.
    if UnitIsDeadOrGhost and G.readableOr(UnitIsDeadOrGhost("player")) == true then return end
    for name, e in pairs(G.nearby or {}) do
        if type(e) == "table" and (e.targetingMe or 0) >= now - 3 and not (l.bite and l.bite.biters[ns.shortName(e.name or name)]) then
            pcall(G.lureBite, e.name or name)
        end
    end
end

function G.lureCombat()
    local name = UnitExists and UnitExists("target") and G.enemyIn("target") or nil
    if name then G.can.combatEnemy = true end
    local l, role = G.lureMine()
    if name and l and role == "bait" and not db.ui.lureKeyOnly and G.featureOn("lure") then pcall(G.lureBite, name) end
end

-- Practice (0.260.0): the Lure alone, in seven steps (ns.PRACTICE_LURE). You are the Bait. The practice guildmate and one
-- more practice character are the Snares, each with their own records. Every step runs the real command, bite, kill,
-- death and tick, and what it sends reaches the practice characters at once instead of a second later.
function G.practiceLure()
    local P, step, n = G.practiceStep("lure", ns.PRACTICE_LURE, G.featureOn("lure"), "The Lure")
    if not P then return false, step end
    local function stop(why, back) P.steps.lure.n = back or n - 1; return false, (tostring(why):gsub("^.-:%d+: ", "")) end
    local kind = G.instanceKind()
    if kind == "pvp" or kind == "arena" then return stop("The Lure is for the open world. A kill in a battleground or an arena is no catch.") end
    if kind then return stop("The Lure walk is for the open world only") end
    local mate, other = ns.practiceMate(P.as.name), P.as.name == "Sorrowin" and "Lichvane" or "Sorrowin"
    local l, role = G.lureMine()
    if step ~= "open" and not (l and (step == "roles" or role == "bait")) then return stop("Your practice Lure is closed, or you are not its Bait. Type /bl practice lure to start again.", 0) end
    local ok, err, line = true, nil, nil
    local noCatch = "That kill was no catch. Type /bl practice lure again in a moment."
    local function gave(got) return got > 0 and ns.plural(got, "Soul") or "no Souls: today's limit is reached, or Souls are off. Limit resets at " .. ns.dayTurn(G.serverNow()) end
    -- The practice enemy is dead or has left. One that stays keeps you in its target, and the watch calls the bite again.
    local function gone() if P.enemy then P.enemy.near = false; G.nearby[P.enemy.name] = nil end end
    -- A practice enemy turns on you. The watch that runs each second sees it and calls the bite. With Lure bite on Key only
    -- the watch does nothing and the key calls it. Pressed after the watch, the key only answers that the Snap is running.
    -- Then it looks away: one that kept you in its target would start a new Snap by itself when this one runs out.
    local function bite(word)
        local fine, why = G.practiceEnemy(word)
        if not fine then return false, why end
        local e = P.enemy
        e.targetingMe = true
        pcall(G.intelSee, G.PRACTICE_UNIT, "nameplate")
        pcall(G.lureWatch, time())
        e.targeted = true
        fine, why = pcall(G.lureCmd, "bite")
        e.targeted, e.targetingMe = false, false
        G.practiceTick()
        return fine, why
    end
    -- A member's addon ticks every second, and a practice character's does not. Here each one's tick runs: yours with its
    -- alert and Clean bonus, the Snares' the same in silence, and who is not in the Lure only counts it.
    local function ticks()
        pcall(G.bondTick)
        for _, name in ipairs({mate, other}) do G.practiceAs(name, G.bondTick) end
        for _, d in pairs(P.dbs) do ns.lureTick(d, time()) end
    end
    -- A Snap is over 90 seconds after its bite. No clock is touched: the bite and its catches move back together in every
    -- practice character's own records, as G.practiceApart moves deaths, and the ticks write the report. Returns the report
    -- and your Souls from it, or the report alone when the Snap had run out by itself.
    local function snapEnd()
        if not l.bite then return l.reports and l.reports[1] end
        for _, d in pairs(P.dbs) do
            local theirs = ns.bonds(d).lures[l.id]
            local b = theirs and theirs.bite
            local by = b and b.at + ns.LURE_SNAP - time() or 0
            if by > 0 then
                b.at = b.at - by
                for enemy, at in pairs(b.fell) do b.fell[enemy] = at - by end
            end
        end
        local had = ns.souls(db).held
        ticks()
        return l.reports and l.reports[1], ns.souls(db).held - had
    end
    local function bonus(r, got)
        if got > 0 then return "The Clean bonus paid you " .. ns.plural(got, "Soul") end
        return r.grade == "Clean" and not r.baitDied and "The Clean bonus paid " .. gave(0) or "No Clean bonus: " .. (r.baitDied and "the Bait died" or "a biter got away")
    end
    ticks()   -- a Snap that ran out since the last step has its report in every practice character's records
    if step == "open" then
        gone()
        if l then ok, err = pcall(G.lureCmd, ns.sameName(l.leader, me) and "close" or "leave") end   -- one from before
        if ok then ok, err = pcall(G.lureCmd, "open gatherer") end
        l = ok and G.lureMine()
        G.practiceTick()
        G.openView("warroom")
        line = l and "you opened a Lure where you stand. The War Room and the Lure tracker show it: " .. ns.lureLine(l, time())
    elseif step == "roles" then
        ok, err = pcall(G.lureCmd, "bait")
        for _, name in ipairs({mate, other}) do
            if ok then
                ok, err = G.practiceAs(name, function()
                    local old = G.lureMine()
                    if old and old.id ~= l.id then G.lureCmd(ns.sameName(old.leader, me) and "close" or "leave") end
                    return G.bondSend("lure-join", {id = l.id, role = "snare"})
                end)
            end
        end
        G.practiceTick()
        line = ("you are the Bait. %s and %s joined as Snares. The tracker says: %s"):format(mate, other, ns.lureLine(l, time()))
    elseif step == "bite" then
        ok, err = bite("dawnbrand")
        line = "Dawnbrand turned on you, so the Lure is bitten and the Snares are called. " .. ns.lureLine(l, time())
    elseif step == "snare" then
        if not l.bite then ok, err = bite("dawnbrand") end   -- the Snap ran out, so it bites again
        local foe, had = P.enemy and P.enemy.near and P.enemy or ns.practiceEnemy("dawnbrand"), ns.souls(db).held
        if ok then ok, err = G.practiceMateKill(mate, foe, G.zoneName()) end
        gone()
        G.practiceTick()
        if ok and not (l.bite and l.bite.fell[foe.name]) then ok, err = false, noCatch end
        line = ("%s killed %s inside the Snap, and that is a catch. As the Bait you got %s"):format(mate, foe.name, gave(ns.souls(db).held - had))
    elseif step == "catch" then
        ok, err = bite("stillwater")
        local mine, had = ns.bonds(db).mine, ns.souls(db).held
        local catches = mine.catches
        if ok then ok, err = G.practiceKill() end
        G.practiceTick()
        if ok and mine.catches == catches then ok, err = false, noCatch end
        line = ("Stillwater turned on you too, and you killed it inside the Snap: a catch of your own. Your Souls went from %d to %d: the catch, and all else the kill paid"):format(had, ns.souls(db).held)
    elseif step == "report" then
        local r, got = snapEnd()
        if not r then return stop("No Snap has run. Type /bl practice lure to start again.", 0) end
        line = got and ("the Snap ended. %s. %s. The Lure is set again"):format(ns.lureReportLine(r), bonus(r, got))
            or ("the Snap ran out by itself, and its report came then. %s. The Lure is set again"):format(ns.lureReportLine(r))
    else
        local off = P.mateOff
        P.mateOff = true   -- the guildmate would avenge you inside the Snap, and that catch would make it no Eaten Lure
        ok, err = bite("emberlock")
        if ok then ok, err = G.practiceDeath() end
        gone()
        G.practiceTick()
        P.mateOff = off
        if ok then
            local r, got = snapEnd()
            ok, err = pcall(G.lureCmd, "close")
            G.practiceTick()
            line = r and ("Emberlock bit and killed you, and no Snare struck. %s. %s. The Lure is closed"):format(ns.lureReportLine(r), bonus(r, got or 0))
        end
    end
    G.bondDraw()
    if frame:IsShown() then refresh() end
    if not (ok and line) then return stop(not ok and err or "The Lure did not open. Type /bl practice lure again.") end
    return G.practiceTold("lure", n, #ns.PRACTICE_LURE, line)
end

function G.bondTick()
    if not (db and db.ui and me) then return end
    local now = time()
    if G.vow and now > G.vow.till then G.vow = nil; G.bondDraw() end
    for _, r in ipairs(ns.lureTick(db, now)) do
        local mine = false
        for _, n in ipairs(r.members) do if ns.sameName(n, me) then mine = true end end
        if mine and G.featureOn("lure") then
            local m = ns.bonds(db).mine
            local bonus = r.grade == "Clean" and not r.baitDied and ns.soulTimes(ns.souls(db), "clean", ns.SOUL_SAME, G.serverNow())
            if r.grade == "Clean" then m.cleans = m.cleans + 1 end
            local souls = bonus and G.addBonusSouls(ns.LURE_CLEAN_SOULS) or 0
            G.alert("lurereport", ns.lureReportLine(r) .. G.soulsSaid(souls), {subject = r.id .. r.at})
            if m.cleans >= ns.LURE_MARK then G.markEarned(ns.earnMark(db, "spider", now)) end
        end
        G.bondDraw()
    end
    pcall(G.lureWatch, now)
    pcall(G.wardenTick, now)
    if (G.bondSlowAt or 0) > now - 60 then return end
    G.bondSlowAt = now
    -- Each minute: the pact's level, and its counts told again every half hour.
    local p, partner = G.pactMine()
    if p and G.featureOn("pacts") then
        if ns.pactLevel(p, now) >= #ns.PACT_LEVELS then G.markEarned(ns.earnMark(db, "unbroken", now)) end
        if now - (G.pactSentAt or 0) >= 1800 and courier and G.guildOK() then
            G.pactSentAt = now
            pcall(courier.broadcast, ns.buildBond(me, "pact", {to = partner, since = p.since, vows = p.vows, best = p.best}, G.serverNow()))
        end
    end
    -- A seat holder calls the Wardens' roll every two hours.
    if G.featureOn("wardens") and ns.huntedSeat(roster, me) and now - (G.rollSentAt or 0) >= 7200 and courier and G.guildOK() then
        G.rollSentAt = now
        local names = {}
        for _, w in pairs(ns.bonds(db).wardens) do names[#names+1] = w.name end
        table.sort(names)
        if #names > 0 then
            local snow, chunk = G.serverNow(), ""
            for _, wname in ipairs(names) do
                if chunk ~= "" and #chunk + 1 + #wname > 200 then
                    pcall(courier.broadcast, ns.buildBond(me, "warden-roll", {text = chunk}, snow))
                    chunk = wname
                else
                    chunk = chunk == "" and wname or (chunk .. "," .. wname)
                end
            end
            if chunk ~= "" then pcall(courier.broadcast, ns.buildBond(me, "warden-roll", {text = chunk}, snow)) end
        end
    end
    G.bondDraw()
end

function G.buildBondSettings(ui)
    G.settingRow("Pacts, Wardens and the Lure", true)
    G.settingChoice("Bond range", "40 yards", function() ui().bondZoneOnly = not ui().bondZoneOnly or nil end,
        function() return "How near a pact partner, a call or a bite must be. Same zone if positions are not shared", ui().bondZoneOnly and "Same zone" or "40 yards" end)
    G.settingChoice("Wardens first", "On", function() ui().wardenFirst = ui().wardenFirst == false end,
        function() return "Wardens on watch hear a Call to Arms first. Everyone hears it after 30 seconds if none arrives", G.switchWord(ui().wardenFirst ~= false) end)
    G.settingChoice("Lure bite", "Automatic", function() ui().lureKeyOnly = not ui().lureKeyOnly or nil end,
        function() return "How the Bait calls the Snares. Key only if combat with an enemy is not seen", ui().lureKeyOnly and "Key only" or "Automatic" end)
end

function G.bossCompute(active, mutate)
    local places, lists = {}, ns.markLists()
    for name, def in pairs(lists) do if not def.hunt or ns.huntLive() then places[#places+1] = name end end
    -- Dungeons first, then the battleground hunt's races.
    table.sort(places, function(a, b)
        local ha, hb = lists[a].hunt ~= nil, lists[b].hunt ~= nil
        if ha ~= hb then return hb end
        return a < b
    end)
    if #places == 0 then return nil end
    local placeIdx, bossIdx = G.bossPick.place or 1, G.bossPick.boss or 1
    -- In a battleground, the picker starts on the hunt.
    if G.inBattleground() and not G.bossPick.inHunt then
        bossIdx = 1
        for i, name in ipairs(places) do if lists[name].hunt then placeIdx = i; break end end
        if mutate then G.bossPick.inHunt, G.bossPick.place, G.bossPick.boss = true, placeIdx, bossIdx end
    elseif not G.inBattleground() and mutate then
        G.bossPick.inHunt = nil
    end
    -- Inside a listed dungeon, the picker starts on it (and updates Lower -> Upper if an Upper boss falls).
    local inside = active and ns.dungeonName(active.place, active.bosses)
    local curPlace = places[(placeIdx - 1) % #places + 1]
    if inside and (G.bossPick.run ~= active.start or (G.bossPick.inside ~= inside and not G.bossPick.manual and curPlace == G.bossPick.inside)) then
        bossIdx = 1
        for i, name in ipairs(places) do if name == inside then placeIdx = i end end
        if mutate then G.bossPick.run, G.bossPick.inside, G.bossPick.manual, G.bossPick.place, G.bossPick.boss = active.start, inside, nil, placeIdx, bossIdx end
    end
    placeIdx = (placeIdx - 1) % #places + 1
    if mutate then G.bossPick.place = placeIdx end
    local place, list = places[placeIdx], {}
    for _, b in ipairs(lists[place].bosses) do if ns.canMarkBoss(place, b) then list[#list+1] = b end end
    if #list == 0 then return place, nil end
    bossIdx = (bossIdx - 1) % #list + 1
    if mutate then G.bossPick.boss = bossIdx end
    return place, list[bossIdx]
end

function G.bossTarget(active)
    G.pvpEnsureHooks()
    G.pvpCheckDb()
    local place, boss = G.bossCompute(active, true)
    G.pickMark("boss_mark", (place and boss) and (place .. "|" .. boss .. "|" .. (ns.bossNeeded(db, place, boss) and "1" or "0")) or nil, 1)
    return place, boss
end

-- A Knight or Inner Council member in a listed dungeon, grouped with an Initiate or Squire: the marking duty.
function G.markingDuty(d)
    if not (d and ns.MARKER_RANKS[myRank() or ""]) then return nil end
    if G.inBattleground() then
        if not ns.huntLive() then return nil end
        local members = {}
        for name, rank in pairs(G.groupRanks()) do if rank == "Initiate" or rank == "Squire" then members[#members+1] = name end end
        table.sort(members)
        return #members > 0 and {hunt = true, members = members} or nil
    end
    local p = ns.dungeonProgress(d)
    if not p then return nil end
    local a, members = ns.runs(d).active, {}
    for _, n in ipairs(a.with) do
        local r = a.ranks and a.ranks[n]
        if r == "Initiate" or r == "Squire" then members[#members+1] = n end
    end
    if #members == 0 then return nil end
    return {progress = p, members = members}
end

function G.markBoss()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(ns.MARKER_RANKS[myRank() or ""], "Only Knights and Inner Council mark a boss not needed")
    local function applyMark(place, boss)
        assert(place and boss, "No boss to mark")
        local needed = not ns.bossNeeded(db, place, boss)
        local old = ns.bossRules(db)[ns.bossRuleKey(place, boss)]
        local json = ns.buildBossRule(place, boss, needed, me, math.max(time(), (old and old.at or 0) + 1))
        local kind, why = ns.receiveBossRule(db, json, ns.decode(json), me, roster)
        assert(kind == "boss-rule", why or "Not saved")
        courier.broadcast(json)
        -- Guild messages wait while inside an instance: guildmates in the group get the mark by whisper at once.
        local group = {}
        for _, name in ipairs(G.groupGuildmates()) do group[name] = true end
        if next(group) then courier.post(json, group, "Boss mark") end
        refresh()
        return boss .. (needed and " counts again in " or " is not needed in ") .. place .. ". " .. G.toldGuild() .. "."
    end
    local place, boss = G.bossCompute(ns.runs(db).active, false)
    if G.picks and G.picks.boss_mark and G.picks.boss_mark.id ~= nil then
        local rows = (place and boss) and {{place = place, boss = boss, id = place .. "|" .. boss .. "|" .. (ns.bossNeeded(db, place, boss) and "1" or "0")}} or {}
        return G.pvpGuard("boss_mark", rows, 1, function(x) return x.id end, function(x)
            return applyMark(x.place, x.boss)
        end)
    end
    return applyMark(place, boss)
end

-- The dungeon the group is forming for: named in a group member's looking for group note.
function G.questDungeonGuess()
    for _, name in ipairs(G.questGroup()) do
        local e = db.lfg and db.lfg[ns.shortName(name)]
        if e and e.expires > time() then
            local note = G.placeKey(e.note)
            for place in pairs(ns.DUNGEON_BOSSES) do if note:find(G.placeKey(place), 1, true) then return place end end
        end
    end
end

function G.questCmd(rest)
    local word, arg = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    if word == "share" then return G.questShareAll() end
    if word == "before" then
        assert(G.featureOn("beforeyougo"), "Before you go is off in Settings, Feature switches.")
        assert(G.featureOn("questie"), "Questie quest givers is off in Settings, Feature switches.")
        local found
        for place in pairs(ns.DUNGEON_BOSSES) do if arg ~= "" and G.placeKey(place):find(G.placeKey(arg), 1, true) then found = found or place end end
        assert(found, "Name a dungeon, like /bl groupquests before deadmines")
        local ok, why = G.beforeYouGo(found, true)
        assert(ok, why == "questlog" and "Your quest log is not readable right now" or "Questie is not installed or does not share its data")
        G.openView("runs")
        return "Before you go: " .. found
    end
    if word == "turnin" then
        assert(G.featureOn("turnin"), "Turn-in reminder is off in Settings, Feature switches.")
        assert(G.featureOn("questie"), "Questie quest givers is off in Settings, Feature switches.")
        local ok, why = G.turnInReminder(true)
        assert(ok, why == "questlog" and "Your quest log is not readable right now" or "Questie is not installed or does not share its data")
        return "Turn-in reminder shown"
    end
    local lines, matches = G.questLines()
    for _, l in ipairs(lines) do print("|cffbb9a6eBlack Ledger:|r " .. l) end
    for _, m in ipairs(matches) do print(("|cffbb9a6eBlack Ledger:|r %s: %s also on it"):format(m.title, table.concat(m.names, ", "))) end
    return (#lines + #matches) == 0 and "No group quests and no guildmates on your quests" or ("%d group quest line%s, %d guild match%s"):format(#lines, #lines == 1 and "" or "s",
        #matches, #matches == 1 and "" or "es")
end

-- The Banner.
function G.bannerSend(kind)
    assert(courier and not G.bfSample, "Not ready yet. Try again in a moment.")
    assert(G.featureOn("banner"), "The Banner is off in Settings, Feature switches.")
    assert(not G.instanceKind(), "The Banner is for the open world")
    assert(G.guildOK(), G.guildWhy())
    local now = G.serverNow()
    local json = ns.buildBanner(kind, me, now)
    local k, why = ns.receiveBanner(db, json, ns.decode(json), me, roster, now)
    assert(k and k ~= "banner-old", why or "Nothing to do")
    if kind == "raise" or kind == "lower" then pcall(G.mapTick) end
    courier.broadcast(json)
    G.onBannerHeard(k)
    return k
end

function G.bannerToggle()
    local b = ns.bannerNow(db, G.serverNow())
    if b and (ns.sameName(b.by, me) or myRank() == "Inner Council") then
        G.bannerSend("lower")
        return "The Banner is lowered"
    end
    assert(ns.bannerRank(roster, me), "Only Knights and Inner Council raise the Banner")
    G.bannerSend("raise")
    return "Your Banner is up for 30 minutes. " .. (G.pvpPaused and "Map sharing is paused in PvP" or "Your place shows on the Guild Map while it is up")
end

function G.lyScan()
    local now = time()
    local grouped = {}
    for _, n in ipairs(G.groupNames()) do
        local _, rk = ns.rosterEntry(roster, n)
        grouped[rk or ns.shortName(n)] = true
    end
    local near = {}
    if not G.instanceKind() then
        for who, p in pairs(G.gm and G.gm.members or {}) do
            local m, rk = ns.rosterEntry(roster, who)
            local name = rk or ns.shortName(who)
            if m and p.mapID and not grouped[name] and now - (p.at or 0) <= 60 then
                local yards = G.bfWhere(name)
                if yards and yards <= ns.LAYER_YARDS then near[name] = {since = G.lyNear[name] and G.lyNear[name].since or now, yards = yards} end
            end
        end
    end
    G.lyNear = near
    -- 0.190.2: a nameplate or target that stays in view sends no new event, so each is read again.
    if next(near) then
        pcall(G.lyNote, "target", true)
        for i = 1, 40 do pcall(G.lyNote, "nameplate" .. i, true) end
    end
    return near
end

function G.lySuspects()
    if G.bfSample then return G.bfSample.suspects or {} end
    if not (db and G.featureOn("samelayer")) or not G.lyCanTell() then return {} end
    return ns.layerSuspects(G.lyNear, G.lySeen, time())
end

function G.lyAsking()
    if G.bfSample then return G.bfSample.asks or {} end
    local out, now = {}, time()
    for name, at in pairs(G.lyAsks) do if now - at <= ns.LAYER_ASK_KEEP then out[#out+1] = name else G.lyAsks[name] = nil end end
    table.sort(out)
    return out
end

function G.campMine(c)
    return c and ns.campSuggest(c.pieces, G.campSkills()) or {}
end

function G.campSend(kind, t)
    assert(courier and not G.bfSample, "Not ready yet. Try again in a moment.")
    assert(G.featureOn("warcamp"), "The War Camp is off in Settings, Feature switches.")
    assert(G.guildOK(), G.guildWhy())
    local now = G.serverNow()
    local json = ns.buildCamp(kind, me, t, now)
    local k, why = ns.receiveCamp(db, json, ns.decode(json), me, roster, now)
    assert(k and k ~= "camp-old", why or "No War Camp is planned")
    courier.broadcast(json)
    G.onCampHeard(k)
    return k
end

-- /bl camp plan 60 Cooking fire; Alchemy still. Minutes from now, then the pieces. No pieces means the standard list.
function G.campPlan(text)
    local mins, list = tostring(text or ""):match("^%s*(%d*)%s*(.-)%s*$")
    mins = math.max(1, math.min(tonumber(mins) or 60, ns.CAMP_AHEAD / 60))
    local pieces = ns.campPieces(list)
    if #pieces == 0 then pieces = ns.CAMP_PIECES end
    local now = G.serverNow()
    local r = db.rally
    local map, x, y = G.myMapSpot()
    local t = {id = ns.shortName(me) .. "-" .. now, at = now + mins * 60, pieces = pieces,
        place = r and (r.zone ~= "" and ("the rally point, " .. r.zone) or "the rally point") or G.zoneName(), map = r and r.map or map, x = r and r.x or x, y = r and r.y or y}
    G.campSend("plan", t)
    return ("War Camp planned at %s, in %d min, with %s. %s"):format(t.place, mins, ns.plural(#pieces, "piece"), G.toldGuild())
end

function G.campToggle(piece)
    local c = assert(ns.campNow(db, G.serverNow()), "No War Camp is planned")
    local i = tonumber(piece)
    if not i then
        local want = tostring(piece or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        assert(want ~= "", "Name the piece, like /bl camp bring cooking")
        for n, p in ipairs(c.pieces) do if not i and p:lower():find(want, 1, true) then i = n end end
    end
    assert(i and c.pieces[i], "The camp has no such piece")
    local mine = c.bring[i] and c.bring[i][ns.shortName(me)]
    G.campSend(mine and "drop" or "bring", {id = c.id, piece = i})
    return mine and ("You no longer bring the " .. c.pieces[i]) or ("You bring the " .. c.pieces[i])
end

function G.bfTick()
    if not (db and db.ui and me) then return end
    local now = time()
    pcall(G.bannerArrow)
    if (G.bfTickAt or 0) > now - 5 then return end
    G.bfTickAt = now
    local snow = G.serverNow()
    local b = db.banner
    if b and not b.down and not b.endTold and snow >= b.at + ns.BANNER_SECONDS then
        b.endTold = true
        if G.drawTracker then pcall(G.drawTracker, "banner") end
    end
    if G.featureOn("samelayer") then
        pcall(G.lyScan)
        for _, s in ipairs(G.lySuspects()) do
            if (G.lyTold[s.name] or 0) < now - ns.LAYER_GAP then
                G.lyTold[s.name] = now
                G.alert("samelayer", ("%s is %d yards away but not in sight: likely another layer. The Same layer tracker asks for an invite"):format(s.name, math.floor(s.yards + 0.5)), {subject = s.name})
            end
        end
        if G.drawTracker then pcall(G.drawTracker, "samelayer") end
    end
    local c = G.featureOn("warcamp") and ns.campNow(db, snow)
    if c and not c.soon and c.at - snow <= 600 and c.at > snow - 60 then
        c.soon = true
        G.alert("warcamp", ("The War Camp at %s starts %s. %d of %d pieces covered"):format(c.place, ns.campWhen(c, snow), ns.campCovered(c), #c.pieces), {subject = c.id .. "soon"})
    end
end

function G.bfCmd(word, rest)
    rest = tostring(rest or "")
    local sub, arg = rest:match("^%s*(%S*)%s*(.-)%s*$")
    local sl = sub:lower()
    if word == "banner" then
        if sl == "" then
            for _, l in ipairs(ns.bannerLines(ns.bannerNow(db, G.serverNow()), G.serverNow(), me, G.bfWhere(db.banner and db.banner.by or ""))) do print("|cffbb9a6eBlack Ledger:|r " .. l) end
            return "Knights and Inner Council: /bl banner raise, /bl banner lower. /bl banner arrow hides or shows the arrow"
        end
        if sl == "arrow" then db.ui.bannerArrowOff = not db.ui.bannerArrowOff or nil; pcall(G.bannerArrow); return db.ui.bannerArrowOff and "The Banner arrow is hidden" or "The Banner arrow shows" end
        local b = ns.bannerNow(db, G.serverNow())
        if sl == "raise" and b then error(ns.sameName(b.by, me) and "Your Banner is already up" or "Another Banner is already up", 0) end
        if sl == "lower" then
            assert(b, "No Banner is up")
            assert(ns.sameName(b.by, me) or myRank() == "Inner Council", "Only the bearer or Inner Council can lower the Banner")
        end
        assert(sl == "raise" or sl == "lower", "Type /bl banner raise or /bl banner lower")
        return G.bannerToggle()
    end
    if word == "layer" then
        if sl == "invite" then return G.layerInvite(arg ~= "" and arg or nil) end
        if sl == "manual" then db.ui.layerManual = not db.ui.layerManual or nil; return db.ui.layerManual and "Same layer? only asks when you tell it to" or "Same layer? watches for guildmates you cannot see" end
        return G.layerAsk(rest:gsub("^%s+", ""):gsub("%s+$", ""))
    end
    if sl == "plan" then return G.campPlan(arg) end
    if sl == "bring" or sl == "drop" then return G.campToggle(arg) end
    if sl == "strike" then local c = assert(ns.campNow(db, G.serverNow()), "No War Camp is planned"); G.campSend("strike", {id = c.id}); return "The War Camp is called off" end
    if sl == "go" then local c = assert(ns.campNow(db, G.serverNow()), "No War Camp is planned"); assert(c.pin and G.waypointTo(c.pin), "The camp has no place on the map"); return "Waypoint set to the War Camp" end
    local c = ns.campNow(db, G.serverNow())
    for _, l in ipairs(ns.campLines(c, G.serverNow(), false, G.campMine(c))) do print("|cffbb9a6eBlack Ledger:|r " .. l) end
    return "/bl camp plan 60 and pieces split with ; plans one. /bl camp bring and a piece ticks it. /bl camp go, /bl camp strike"
end

-- 0.98.0 (Match.lua): Proof that confirms itself, Oaths that find you and The last word. --------------------
-- Proof lives on the evidence a member attaches and on the Deeds screen. The Oath suggestion lives on Home and
-- Plan my Path. The last word lives on Souls of the Slain, a tracker, the enemy tooltip and the alert center.
function G.pfDb() return G.pfSample or db end

-- Proof that confirms itself: what Attach game log says about its match lines.
function G.mtAttachNote(lines)
    local n = 0
    for _, l in ipairs(lines or {}) do if l:find("^%[BL%-MATCH ") then n = n + 1 end end
    if n == 0 then return "" end
    return (" %d matched by guildmates' records. Matching is not verification."):format(n)
end

function G.mtRecent()
    local out = {}
    for i = #(db.log or {}), 1, -1 do
        local e = db.log[i]
        if (e.kind == "kills" or e.kind == "boss") and #out < 8 then
            local names = ns.matchFor(db, e, me)
            out[#out+1] = ("%s. %s"):format(e.detail, #names > 0 and ("Matched by " .. table.concat(names, ", ")) or "No match yet")
        end
    end
    return out
end

-- Oaths that find you.
function G.ofSkip()
    local skip, done = {}, {}
    for id, on in pairs(db.planChoices or {}) do if on then skip[id] = true end end
    for _, id in ipairs(db.path and db.path.quests or {}) do skip[id] = true end
    for id, j in pairs(db.judgments or {}) do if type(j) == "table" and j.status == "Verified" then skip[id] = true; done[id] = true end end
    return skip, done
end

function G.oathFound()
    if G.pfSample then return G.pfSample.oath end
    if not (db and me and G.featureOn("oathfind")) then return nil end
    local rank = G.pathRank()
    if rank ~= "Initiate" and rank ~= "Squire" then return nil end
    local skip, done = G.ofSkip()
    return (ns.oathFindToday(db, rank, G.serverNow(), G.today(), skip, done))
end

function G.oathHintLine()
    local f = G.oathFound()
    if not f then return nil end
    local pane = G.TREE_PANES[G.treePane(f.activity)]
    return "|cffe8c27aOath for you:|r " .. safeText(ns.oathFindLine(f)) .. (pane and (" It is under " .. safeText(pane.title) .. ".") or "")
end

function G.oathAlert()
    local f = G.oathFound()
    if not f or G.pfSample or db.oathFind.alerted == db.oathFind.day then return end
    db.oathFind.alerted = db.oathFind.day
    G.alert("oathfind", ns.oathFindLine(f) .. " Plan my Path shows it", {subject = f.id .. tostring(db.oathFind.day)})
end

function G.lwKiller()
    local d = ns.warRecord(db).deaths[1]
    if d and d.killer and d.killer ~= "" and d.pvp ~= false and time() - (d.at or 0) < ns.LASTWORD_SECONDS then return ns.shortName(d.killer) end
end

function G.lwDraw()
    if G.drawTracker then pcall(G.drawTracker, "lastword") end
    if G.nav and G.nav.view == "souls" and frame:IsShown() then pcall(refresh) end
end

function G.lwSend(kind, t)
    assert(courier and not G.pfSample, "Not ready yet. Try again in a moment.")
    assert(G.guildOK(), G.guildWhy())
    local now = G.serverNow()
    local json = ns.buildLastWord(kind, me, t, now)
    local k, rec = ns.receiveLastWord(db, ns.decode(json), me, roster, now, me)
    assert(k and k ~= "lastword-old", type(rec) == "string" and rec or "Nothing to do")
    courier.broadcast(json)
    return k, rec
end

-- Settle your own last word: an avenger took the stake, or the Souls return.
function G.lwSettle(force)
    local rec = ns.lastWordMine(db, me)
    if not rec then return nil end
    local now = G.serverNow()
    local s = ns.souls(db)
    if rec.claim then
        rec.settled, rec.ended = true, true
        G.alert("lastword", ("%s killed %s for you and took your %d Souls"):format(rec.claim.by, rec.enemy, rec.stake), {subject = rec.id .. "paid"})
        G.lwDraw()
        return "paid"
    end
    local waited = rec.session == G.lwSession or (G.lwAskedAt and time() - G.lwAskedAt >= 60)
    if force or now >= rec.at + ns.LASTWORD_SECONDS or (rec.session ~= G.lwSession and waited) then
        rec.settled = true
        if not rec.ended then
            local ok = pcall(G.lwSend, "end", {id = rec.id})
            rec.ended = true
            if not ok then G.lwEndOwed = rec.id end
        end
        -- Paid back. Kept so that a kill from before this moment, heard later from the avenger, takes it again.
        rec.back, rec.endedAt = true, now
        ns.returnSouls(s, rec.stake)
        -- 0.253.0: taken back by hand, the command's own answer is the one line.
        if not force then G.alert("lastword", ("Nobody killed %s for you in time. Your %d Souls return"):format(rec.enemy, rec.stake), {subject = rec.id .. "back"}) end
        G.lwDraw()
        return "back"
    end
end

function G.lwLeave(text)
    assert(G.featureOn("lastword"), "The last word is off in Settings, Feature switches.")
    assert(G.soulsOn(), "Souls are off in Settings, Souls of the Slain.")
    assert(not G.instanceKind(), "The last word is for the open world")
    local now = G.serverNow()
    local stake, enemy = ns.lastWordArgs(text, db.ui.lastWordStake)
    if stake == nil and type(enemy) == "string" then assert(false, enemy) end
    local seenStake, seenEnemy = false, false
    for word in tostring(text or ""):gmatch("%S+") do
        if tonumber(word) and not seenStake then
            seenStake = true
        elseif not seenEnemy then
            seenEnemy = true
        else
            assert(false, "Type one stake and the enemy's first name only (e.g. /bl lastword 10 Name)")
        end
    end
    enemy = enemy or G.lwKiller()
    assert(enemy, "The game named no killer. Type /bl lastword 20 and their name")
    enemy = ns.shortName(enemy)
    enemy = enemy:sub(1, 1):upper() .. enemy:sub(2)
    assert(stake >= ns.LASTWORD_MIN and stake <= ns.LASTWORD_MAX, "Stake 5 to 25 Souls")
    assert(not ns.rosterEntry(roster, enemy), "That is a guild member")
    pcall(G.lwSettle)
    local mine = ns.lastWordMine(db, me)
    assert(not mine, mine and ("Your last word on " .. mine.enemy .. " still stands. /bl lastword end takes it back") or "")
    local s = ns.souls(db)
    assert(s.held >= stake, ("You have %s"):format(ns.plural(s.held, "Soul")))
    -- 0.230.0: one last word a day. Counted only once it is left, so a refused try costs nothing (0.230.1).
    assert(ns.soulTimesUsed(s, "lastword", now) < 1, "One last word a day. Leave the next one at " .. ns.dayTurn(now))
    local _, rec = G.lwSend("stake", {enemy = enemy, stake = stake})
    ns.soulTimes(s, "lastword", 1, now)
    ns.spendSouls(s, stake)
    rec.mine, rec.session = true, G.lwSession
    db.ui.lastWordStake = stake
    G.lwDraw()
    return ("Your last word is left: %d Souls to whoever kills %s in the open world. It ends in 24 hours or when you next log in"):format(stake, enemy)
end

function G.lastWordLines()
    if not G.featureOn("lastword") then return {} end
    local d, now, out = G.pfDb(), G.serverNow(), {}
    for _, r in ipairs(ns.lastWordList(d, now, me)) do
        out[#out+1] = {ns.lastWordLine(r, now, me), ns.sameName(r.by, me) and "gold" or nil}
    end
    return out
end

function G.pfCheckLines(out)
    local k = G.lwKiller()
    out[#out+1] = k and ("  The last word: the game named your last killer, %s. /bl lastword 20 stakes on them."):format(k)
        or "  The last word: the game has named no killer yet. Type the name: /bl lastword 20 and a name."
end

function G.pfTick()
    if not (db and db.ui and me) then return end
    local now = time()
    if (G.pfTickAt or 0) > now - 5 then return end
    G.pfTickAt = now
    G.pfLoadedAt = G.pfLoadedAt or now
    pcall(G.lwPayDue)   -- 0.228.0: a payment that is due is made even with the switch off since
    local mine = ns.lastWordMine(db, me)
    if G.lwEndOwed and courier and G.guildOK() then
        pcall(courier.broadcast, ns.buildLastWord("end", me, {id = G.lwEndOwed}, G.serverNow()))
        G.lwEndOwed = nil
    end
    if mine and mine.session ~= G.lwSession and not G.lwAskedAt and courier and G.guildOK() then
        G.lwAskedAt = now
        pcall(courier.broadcast, ns.buildLastWord("ask", me, {id = mine.id}, G.serverNow()))
    end
    if mine then pcall(G.lwSettle) end
    if G.featureOn("lastword") then
        -- Once a login: tell the guild again of the kills you were paid for, so an owner who was away hears.
        if not G.lwRetold and courier and G.guildOK() then
            G.lwRetold = true
            local snow = G.serverNow()
            for _, r in pairs(ns.lastWords(db).all) do
                if r.paidMe and r.claim and ns.sameName(r.claim.by, me) and snow < r.at + 2 * ns.LASTWORD_SECONDS then
                    pcall(courier.broadcast, ns.buildLastWord("claim", me, {id = r.id, at = r.claim.at}, snow))
                end
            end
        end
        if (G.pfDrawAt or 0) <= now - 60 then G.pfDrawAt = now; if G.drawTracker then pcall(G.drawTracker, "lastword") end end
    end
    if now - G.pfLoadedAt >= 30 then pcall(G.oathAlert) end
end

function G.pfCmd(word, rest)
    rest = tostring(rest or "")
    local sub = rest:match("^%s*(%S*)")
    if word == "lastword" then
        if sub == "" then
            local lines = G.lastWordLines()
            for _, l in ipairs(lines) do print("|cffbb9a6eBlack Ledger:|r " .. l[1]) end
            return (#lines == 0 and "No last word stands. " or "") .. "/bl lastword 20 stakes 20 Souls on your killer. Add a name to pick the enemy. /bl lastword end takes yours back"
        end
        if sub == "end" then
            assert(ns.lastWordMine(db, me), "You have no last word standing")
            local stake = ns.lastWordMine(db, me).stake
            return G.lwSettle(true) == "paid" and "Your last word was already avenged" or ("Your last word is taken back. Your %d Souls return"):format(stake)
        end
        return G.lwLeave(rest)
    end
    if word == "oath" then
        assert(G.featureOn("oathfind"), "Oath suggestion is off in Settings, Feature switches.")
        if sub == "hide" then
            if db.oathFind then db.oathFind.hidden = true end
            if frame:IsShown() then pcall(refresh) end
            return "Today's Oath suggestion is hidden. Another may come " .. ns.nextOathTime(G.realmNow(), G.serverNow())
        end
        local f = G.oathFound()
        return f and (ns.oathFindLine(f) .. " Swear it in Plan my Path. /bl oath hide hides it")
            or "No Oath to suggest today. One comes when a week of kills, bosses or travel fits an Oath at your rank"
    end
    assert(G.featureOn("proofmatch"), "Matched proof is off in Settings, Feature switches.")
    local lines = G.mtRecent()
    for _, l in ipairs(lines) do print("|cffbb9a6eBlack Ledger:|r " .. l) end
    return (#lines == 0 and "No kills or bosses in your game log yet. " or "") .. "Attach game log adds a match line under each entry guildmates' records bear out. Matching is not verification"
end

function G.mkKindFor(unit)
    if G.mkSample and unit == "target" then return G.mkSample, "ROGUE", G.mkSample == "strikes" and (G.mkSampleN or 2) or 0 end
    if not (db and db.ui and G.featureOn("platemarks")) then return nil end
    if not (G.safeBool(UnitExists, unit) and G.safeBool(UnitIsPlayer, unit) and G.safeBool(UnitIsEnemy, "player", unit)) then return nil end
    local name = G.safeVal(UnitName, unit)
    if type(name) ~= "string" or name == "" then return nil end
    -- 0.142.0: the guild as the game shows it now, for its strikes.
    local guild = G.plateGuild(unit)
    local kind = ns.plateKind(db, db.ui, name, time(), G.today(), G.mkFlags(), guild)
    if not kind then return nil end
    local n = 0
    if G.featureOn("strikes") and ns.markConf(db.ui, "strikes").on then n = select(2, ns.strikeTip(db, name, guild)) or 0 end
    local ok, _, class = pcall(UnitClass or error, unit)
    return kind, ok and G.readable(class) and class or nil, n
end

-- Paint one mark: its icon, size, tint and glow. cap keeps the Settings preview inside its row.
-- n: the strikes of the enemy's guild, which color the guild mark.
function G.mkPaint(tex, glow, kind, class, cap, n)
    local c = ns.markConf(db.ui, kind)
    local path, coords = ns.markTexture(c, class, CLASS_ICON_TCOORDS)
    tex:SetTexture(path)
    if tex.SetTexCoord then
        if coords then tex:SetTexCoord(coords[1], coords[2], coords[3], coords[4]) else tex:SetTexCoord(0, 1, 0, 1) end
    end
    local size = cap and math.min(cap, c.size) or c.size
    tex:SetSize(size, size)
    local rgb = ns.markTint(c)
    if kind == "strikes" and not rgb then rgb = ns.strikeLook(db.ui, n or 1) end
    tex:SetVertexColor(rgb and rgb[1] or 1, rgb and rgb[2] or 1, rgb and rgb[3] or 1, 1)
    if glow then
        glow:SetShown(c.glow and true or false)
        glow:SetSize(size * 1.8, size * 1.8)
        local g = rgb or {1, .82, .2}
        glow:SetVertexColor(g[1], g[2], g[3], 1)
    end
    return c
end

-- The number of strikes beside a mark, always shown with the color.
function G.mkCount(parent, tex, n)
    local t = parent.udlCount
    if not n or n < 1 then if t then t:Hide() end return end
    if not t then
        t = parent:CreateFontString(nil, "OVERLAY", "UDLFontNumber")
        parent.udlCount = t
    end
    t:ClearAllPoints()
    t:SetPoint("LEFT", tex, "RIGHT", 1, 0)
    local rgb = ns.strikeLook(db.ui, n)
    t:SetTextColor(rgb[1], rgb[2], rgb[3])
    t:SetText(tostring(n))
    t:Show()
end

function G.mkMake(parent)
    local tex = parent:CreateTexture(nil, "OVERLAY")
    local glow = parent:CreateTexture(nil, "ARTWORK")
    glow:SetTexture(G.MK_GLOW)
    if glow.SetBlendMode then glow:SetBlendMode("ADD") end
    glow:SetPoint("CENTER", tex, "CENTER", 0, 0)
    glow:Hide()
    return tex, glow
end

-- Every nameplate in sight again, after a setting changed or a name joined a list.
function G.mkRepaint()
    if not (db and db.ui) then return end
    for i = 1, 40 do
        local unit = G.PLATE_UNITS[i]
        if UnitExists and UnitExists(unit) then pcall(G.muPlate, unit) end
    end
    pcall(G.muTargetMark)
end

-- A typed spell or item name: its icon, from whatever the game answers.
function G.mkResolve(text)
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return nil end
    local function good(v) return G.readable(v) and (type(v) == "number" or (type(v) == "string" and v ~= "")) and v or nil end
    local tex
    if C_Spell and C_Spell.GetSpellTexture then local ok, t = pcall(C_Spell.GetSpellTexture, text); tex = ok and good(t) or nil end
    if not tex and GetSpellTexture then local ok, t = pcall(GetSpellTexture, text); tex = ok and good(t) or nil end
    if not tex and GetSpellInfo then local ok, _, _, t = pcall(GetSpellInfo, text); tex = ok and good(t) or nil end
    local instant, full = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant, C_Item and C_Item.GetItemInfo or GetItemInfo
    if not tex and instant then local ok, _, _, _, _, t = pcall(instant, text); tex = ok and good(t) or nil end
    if not tex and full then local ok, _, _, _, _, _, _, _, _, _, t = pcall(full, text); tex = ok and good(t) or nil end
    return tex, text
end

function G.mkTyped(kind, text)
    local c = assert(ns.markConf(db.ui, kind), "No such mark. Try kos, spared, wanted, bounty, blacklist, hunted, crownthief or strikes")
    local tex, clean = G.mkResolve(text)
    assert(tex, "The game knows no spell or item by that name. An item must have been seen this session")
    c.icon, c.tex, c.label = "typed", tex, clean
    G.mkRepaint()
    return ns.MARK_KIND[kind].name .. " mark icon: " .. clean
end

-- The full enemy card: race, guild, history, stealth and targeting on the Nearby enemies tracker and the Enemy
-- intelligence screen. Range and likely spec only when the game answers. Never an enemy the game does not show.
function G.ecAuraName(unit, i)
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        local ok, data = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
        if not ok then return nil, "closed" end
        if data == nil then return nil, "end" end
        if not (type(data) == "table" and G.readable(data.name)) then return nil, "secret" end
        return data.name
    end
    if UnitBuff then
        local ok, name = pcall(UnitBuff, unit, i)
        if not ok then return nil, "closed" end
        if name == nil then return nil, "end" end
        if not G.readable(name) then return nil, "secret" end
        return name
    end
    return nil, "closed"
end

function G.ecRead(e, unit, fresh)
    local now = time()
    if UnitRace then
        local ok, race = pcall(UnitRace, unit)
        if ok and G.readable(race) and type(race) == "string" and race ~= "" then e.race = race end
    end
    if fresh and ns.openBountiesOn and #ns.openBountiesOn(db, e.name, G.today()) > 0 then pcall(G.ecBountyNear, e, unit == "target")
    elseif fresh then pcall(G.outsideNear, e) end
    if not G.featureOn("enemycard") then return end
    if InCombatLockdown and InCombatLockdown() or G.inCombat then return end
    -- Range: the game answers two distances, out of combat only.
    if CheckInteractDistance and ns.cardPieceOn(db.ui, "range") then
        local okN, near = pcall(CheckInteractDistance, unit, 3)
        local okM, mid = pcall(CheckInteractDistance, unit, 4)
        if okN and okM and G.readable(near) and G.readable(mid) then
            G.can.enemyRange = "readable"
            e.range, e.rangeAt = ns.rangeWord(near and true or false, mid and true or false), now
        else
            G.can.enemyRange = "closed"
        end
    end
    -- Likely spec: a buff that gives it away. Read at most every 5 seconds for each enemy.
    if ns.cardPieceOn(db.ui, "spec") and now - (e.auraAt or 0) >= 5 then
        e.auraAt = now
        for i = 1, 16 do
            local name, why = G.ecAuraName(unit, i)
            if not name then
                if why == "secret" or why == "closed" then G.can.enemyAuras = why end
                break
            end
            G.can.enemyAuras = "readable"
            local spec = ns.specSign(name)
            if spec then e.spec = spec; G.can.enemySpecs = (G.can.enemySpecs or 0) + 1 end
        end
    end
end

function G.ecCard(e)
    local ge = ns.guildWar(db).enemies[e.name]
    local with = G.coOf(e.name)
    e.company = #with > 0 and ns.companyNames(with, 2) or nil
    return ns.enemyCard(e, ge, db.ui, time())
end

-- The same enemy on a card: what they are under the name, and one chip for the reason to act.
function G.ecRow(e, more)
    local cls = e.class and (e.class:sub(1, 1) .. e.class:sub(2):lower()) or "Unknown class"
    local level = tonumber(e.level)
    local race = e.race and G.featureOn("enemycard") and ns.cardPieceOn(db.ui, "race") and (e.race .. " ") or ""
    local tier = G.featureOn("hunted") and ns.huntedTier(db, e.name) or 0
    local on = ns.openBountiesOn(db, e.name, G.today())
    local gold = 0
    for _, b in ipairs(on) do gold = gold + (tonumber(b.gold) or 0) end
    local chip = e.kos and "Kill on Sight" or #on > 0 and ("Bounty %d"):format(gold) or tier > 0 and ns.tierName(tier) or e.band == "Deadly" and "Deadly" or nil
    return {name = e.name, class = e.class, chip = chip, red = e.kos or e.band == "Deadly",
        sub = ("%s%s %s, %s"):format(race, cls, level and (level < 0 and "??" or level) or "?", (e.band or "Low"):lower()) .. (more and (", " .. more:gsub("^%s+", "")) or "")}
end

-- The tracker's lines: one for each enemy, and a second under it when the card has more to say.
function G.ecLines(limit)
    local out = {}
    local full = G.featureOn("enemycard")
    for _, e in ipairs(G.intelList or {}) do
        if #out >= limit then break end
        local color = (e.kos or e.band == "Deadly") and "red" or e.band == "High" and "gold" or nil
        if full then
            local first, second = G.ecCard(e)
            out[#out+1] = {first, color, card = G.ecRow(e, second)}
            -- With cards the second line is on the card, so the tracker leaves this one out.
            if second and #out < limit then out[#out+1] = {second, under = true} end
        else
            out[#out+1] = {ns.enemyLine(e), color, card = G.ecRow(e)}
        end
    end
    return out
end

-- Outside bounties (0.140.0): the Bounty Hunter addon's open bounties, read at most once a minute and kept in memory only.
-- Its two list functions are called and nothing else of it is touched. Missing, changed or not ready: no rows and no error.
function G.outsideRead(force)
    local o = G.outside
    local now = G.serverNow()
    if o.sampleTill and now < o.sampleTill then return end
    if not force and o.at and now - o.at < 60 and now >= o.at then return end
    o.at, o.rows, o.byName, o.sampleTill = now, {}, {}, nil
    if not G.featureOn("outside") then o.state = "off"; return end
    if G.practice then o.state = "practice"; return end
    local other = _G.BountyHunter
    if type(other) ~= "table" then o.state = "missing"; return end
    if type(other.GoldList) ~= "function" and type(other.GlobalList) ~= "function" then o.state = "unreadable"; return end
    local ok, parsed = ns.otherCall("bountyhunter", function()
        local lists, heard = {}, 0
        for _, name in ipairs({"GoldList", "GlobalList"}) do
            if type(other[name]) == "function" then
                local callOk, list = pcall(other[name], other)
                if callOk and type(list) == "table" then heard = heard + 1; lists[#lists+1] = list end
            end
        end
        if heard == 0 then return false end
        local rowsOk, rows, odd = pcall(ns.outsideBounties, lists, now)
        if not rowsOk or (#rows == 0 and (odd or 0) > 0) then return false end
        return {rows = rows, odd = odd}
    end)
    if not ok or type(parsed) ~= "table" then o.state = "changed"; return end
    o.rows, o.odd, o.state = parsed.rows, parsed.odd, "read"
    for _, r in ipairs(o.rows) do
        if r.ends > now then
            local key = ns.bountyName(r.target)
            o.byName[key] = o.byName[key] or {}
            local bucket = o.byName[key]
            bucket[#bucket+1] = r
        end
    end
end

function G.outsideTick()
    if G.inCombat then return end
    local was = G.outside.at
    G.outsideRead()
    -- An open Bounties screen follows the list.
    if G.outside.at ~= was and G.nav and G.nav.view == "bounties" and frame:IsShown() and G.outside.state == "read" then G.refreshSoon() end
end

-- What is open now: the list is up to a minute old, so an ended one is left out here too.
function G.outsideOpen()
    G.outsideRead()
    local out, now = {}, G.serverNow()
    if not G.featureOn("outside") or G.practice then return out end
    for _, r in ipairs(G.outside.rows or {}) do if r.ends > now then out[#out+1] = r end end
    return out
end

function G.outsideLines(most)
    local rows, lines, now = G.outsideOpen(), {}, G.serverNow()
    if #rows == 0 then return lines end
    lines[1] = ("\nOutside bounties, %d open. From the Bounty Hunter addon, only shown here:"):format(#rows)
    for i, r in ipairs(rows) do
        if i > most then lines[#lines+1] = ("  and %d more in Bounty Hunter"):format(#rows - most); break end
        lines[#lines+1] = ("  Outside: %s - %s - placed by %s - %s"):format(safeText(r.target), ns.copperText(r.copper), safeText(r.placer), ns.outsideLeft(r.ends, now))
    end
    lines[#lines+1] = "Claims and gold are settled in Bounty Hunter. No Souls, marks or Favor for these."
    return lines
end

-- An enemy near you with an outside bounty: the bounty alert that already exists, said as Outside.
function G.outsideNear(e)
    if not G.featureOn("outside") or G.practice then return end
    local entry = (G.outside.byName or {})[ns.bountyName(e.name)]
    if not entry then return end
    local now, r = G.serverNow(), nil
    if entry.ends then
        if entry.ends > now then r = entry end
    else
        for _, row in ipairs(entry) do
            if row.ends > now then r = row; break end
        end
    end
    if not r then return end
    local text = ("Outside bounty: %s is near you. %s from %s"):format(safeText(r.target), ns.copperText(r.copper), safeText(r.placer))
    local shown = G.alert("bountynear", text, {subject = e.name, force = e.sample})
    if shown and db.ui.bigAlerts and not ns.alertConf(db.ui, "bountynear").banner then pcall(G.bigAlert, text) end
    return shown
end

function G.outsideCheckLine()
    G.outsideRead(true)
    local o = G.outside
    if o.state == "off" then return "Outside bounties: off in Settings, Feature switches." end
    if o.state == "practice" then return "Outside bounties: not shown in practice." end
    if o.state == "missing" then return "Outside bounties: the Bounty Hunter addon is not loaded, so none show." end
    if o.state == "changed" then return "Outside bounties: Bounty Hunter's lists could not be read, so none show. It may have changed." end
    return ("Outside bounties: %d open read from Bounty Hunter.%s"):format(#(o.rows or {}), (o.odd or 0) > 0 and (" %d could not be read."):format(o.odd) or "")
end

-- A targeted bounty already gets its sighting line in chat, so this alert keeps to banner and sound then.
function G.ecBountyNear(e, targeted)
    local text = ("Bounty: %s is near you. A bounty is on their head"):format(e.name)
    local c = ns.alertConf(db.ui, "bountynear")
    local shown = G.alert("bountynear", text, {subject = e.name, force = e.sample, noChat = targeted})
    if shown and db.ui.bigAlerts and not c.banner then pcall(G.bigAlert, text) end
    return shown
end

-- The login splash: a small window over the game, shown once a day for each character unless set otherwise.
function G.spInfo()
    if G.spSample then return G.spSample end
    local fav = ns.favorSummary(db)
    local info = {guild = "Undead Lords", name = me, rank = ns.rankShown(myRank(), roster[me] and roster[me].seat), youView = db.path and "favor" or nil,
        favor = fav and fav.total, target = fav and fav.target and fav.target.total, waiting = {}}
    local counts = G.badgeCounts()
    for _, key in ipairs(ns.NOW_ORDER) do
        if (counts[key] or 0) > 0 then info.waiting[#info.waiting+1] = {G.titles[key] or key, counts[key], key} end
    end
    local ok, step = pcall(G.whatNow)
    info.step = ok and step or nil
    local wars = ns.activeWars(db)
    local crown = ns.crown and ns.crown(db)
    if wars[1] and G.featureOn("wars") then
        info.news = {text = ("War with <%s>: us %d, them %d"):format(wars[1].guild, wars[1].us.total, wars[1].them.total), view = "wars"}
    elseif crown and crown.holder and G.featureOn("crown") then
        info.news = {text = ns.shortName(crown.holder) .. " holds the Crown of Bones", view = "warroom"}
    elseif crown and crown.thief and G.featureOn("crown") then
        info.news = {text = "The Crown of Bones is stolen by " .. ns.shortName(crown.thief), view = "warroom"}
    end
    -- The added lines: each is read on its own, so one that cannot be read is left out and the rest still show.
    for key, read in pairs(G.SP_READ) do
        if ns.splashPieceOn(db.ui, key) then
            local ok, d = pcall(read)
            if ok and type(d) == "table" then info[key] = d end
        end
    end
    return info
end

-- A screen opens from the splash only when this member has it.
function G.spView(key) if key == "settings" then return key end return key and cards[key] and cards[key]:IsShown() and key or nil end

function G.spRow(f, i)
    local r = f.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, f.listBody)
    r:SetHeight(18)
    r.text = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
    r.text:SetPoint("LEFT", 0, 0)
    r.text:SetWidth(426)
    r.text:SetJustifyH("LEFT")
    if r.text.SetWordWrap then r.text:SetWordWrap(true) end
    r:SetScript("OnClick", function(self)
        local view, open = self.view, self.open
        G.spHide()
        if open then pcall(open) elseif view then pcall(G.openView, view) end
    end)
    f.rows[i] = r
    return r
end

function G.spMake()
    if G.spFrame then return G.spFrame end
    local f = CreateFrame("Button", "UDLBlackLedgerSplash", UIParent)
    f:SetSize(480, 150)
    if f.SetFrameStrata then f:SetFrameStrata("HIGH") end
    if f.SetClampedToScreen then f:SetClampedToScreen(true) end
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints(f)
    f.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    G.modernTint(f.bg, ns.MODERN_COLORS.ground, .94)
    f.emblem = f:CreateTexture(nil, "ARTWORK")
    f.emblem:SetTexture("Interface\\AddOns\\UDLBlackLedger\\Media\\Emblem64.tga")
    f.emblem:SetSize(44, 44)
    f.emblem:SetPoint("TOPLEFT", 12, -12)
    f.title = f:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge")
    f.title:SetTextColor(.86, .79, .69)
    f.sub = f:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
    f.sub:SetPoint("TOPLEFT", 66, -36)
    f.sub:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    f.sub:SetJustifyH("LEFT")
    f.sub:SetTextColor(ns.UDL.muted[1], ns.UDL.muted[2], ns.UDL.muted[3])
    G.listWindow(f, "UDLBlackLedgerSplashScroll")
    f.rows = {}
    for i = 1, #ns.SPLASH_PIECES - 1 do G.spRow(f, i) end
    f:SetScript("OnClick", function() G.spHide() end)
    f:Hide()
    G.spFrame = f
    return f
end

function G.spHide()
    G.spUntil, G.spFadeEnd = nil, nil
    if G.spFrame then G.spFrame:Hide(); if G.spFrame.SetAlpha then G.spFrame:SetAlpha(1) end end
    G.spSample = nil
end

-- Draw and show it. Returns the lines shown.
function G.spShow(given, again)
    local c = ns.splashConf(db.ui)
    local lines = given or ns.splashLines(db.ui, G.spInfo())
    if #lines == 0 then return lines end
    local f = G.spMake()
    f.lines = lines
    local size, place, color = ns.splashPick(ns.SPLASH_SIZES, c.size), ns.splashPick(ns.SPLASH_PLACES, c.place), ns.splashPick(ns.SPLASH_COLORS, c.color).rgb
    local emblem = lines[1].kind == "title"
    f.emblem:SetShown(emblem)
    f.title:SetShown(emblem)
    f.title:ClearAllPoints()
    f.title:SetPoint("TOPLEFT", 66, -24)
    if emblem then f.title:SetText(ns.streamText(lines[1].text)) end
    local carded = G.lookNow().cards and c.cards ~= false
    if not carded then G.spPlain(f) end
    local top, y, n = emblem and 64 or 12, 0, 0
    for i = emblem and 2 or 1, #lines do
        n = n + 1
        local r, line = G.spRow(f, n), lines[i]
        if r then
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 14, y)
            r:SetPoint("TOPRIGHT", -14, y)
            r.text:SetText(ns.streamText(line.text))
            r.text:SetTextColor(color[1], color[2], color[3])
            r.view, r.open = line.view, line.open
            r:Show()
            local high = math.max(18, (tonumber((r.text:GetStringHeight())) or 14) + 4)
            r:SetHeight(high)
            y = y - high
        end
    end
    for i = n + 1, #f.rows do f.rows[i]:Hide() end
    if carded then G.spCards(f, lines, color)
    else G.spFooter(f, 480, top, -y) end
    f:ClearAllPoints()
    f:SetPoint(place.point, UIParent, place.point, 0, place.y)
    if f.SetScale then f:SetScale(size.scale) end
    if f.SetAlpha then f:SetAlpha(1) end
    pcall(G.lookSplash, f)
    f:Show()
    if again then return lines end   -- drawn again with fewer lines: no sound, and it leaves when it would have
    pcall(G.motionIn, f, true)
    G.spUntil, G.spFadeEnd = time() + c.seconds, nil
    if c.sound ~= "none" then pcall(G.playSound, c.sound) end
    return lines
end

function G.spTick()
    if not (db and db.ui and me) or G.guildGone then return end
    local now = time()
    G.spStart = G.spStart or now
    -- When this character was last in the game, for Since you were away. Read once, then kept fresh.
    local c = ns.splashConf(db.ui)
    if G.spAwaySince == nil then G.spAwaySince = tonumber(c.seenAt) or false end
    c.seenAt = now
    -- At login: once the roster is known, a few seconds in, and never in combat.
    if not G.spTried and roster[me] and now - G.spStart >= 6 and not (G.inCombat or (InCombatLockdown and InCombatLockdown())) then
        G.spTried = true
        if ns.splashDue(db.ui, G.today(), G.featureOn("splash")) then G.spLoginShown = true; pcall(G.spShow); G.haulHeld, ns.haul(db).last = ns.haul(db).last, nil end
    end
    if G.spFadeEnd and now >= G.spFadeEnd then G.spHide() end
    if G.spUntil and now >= G.spUntil then
        G.spUntil = nil
        if UIFrameFadeOut and G.spFrame then pcall(UIFrameFadeOut, G.spFrame, 1, 1, 0); G.spFadeEnd = now + 1 else G.spHide() end
    end
end

-- Shared: the tick, the check lines, the commands, the samples and the Settings rows.
function G.mkTick()
    pcall(G.spTick)
    if not (db and db.ui) then return end
    local now = time()
    if G.mkSampleUntil and now >= G.mkSampleUntil then G.mkSample, G.mkSampleUntil = nil, nil; pcall(G.muTargetMark) end
    -- 0.142.0: names whose days are over leave by themselves.
    if (G.kosTickAt or 0) <= now - 60 or (G.kosTickAt or 0) > now then
        G.kosTickAt = now
        pcall(ns.kosSettle, db)
        if G.featureOn("platemarks") then pcall(G.mkRepaint) end
    end
end

function G.mkCheckLines(out)
    out[#out+1] = (G.can.enemyRange == "readable" and "  Enemy range: readable out of combat. The enemy card shows it.")
        or (G.can.enemyRange == "closed" and "  Enemy range: closed here. The enemy card leaves it out.")
        or "  Enemy range: not tried yet. Stand near an enemy player out of combat and check again."
    out[#out+1] = ((G.can.enemyAuras == "readable" and "  Enemy buffs: readable out of combat. ")
        or (G.can.enemyAuras == "secret" and "  Enemy buffs: secret here. Likely spec comes from casts alone. ")
        or (G.can.enemyAuras == "closed" and "  Enemy buffs: closed here. Likely spec comes from casts alone. ")
        or "  Enemy buffs: not tried yet. Target an enemy player out of combat and check again. ")
        .. ("%d likely specs read."):format(G.can.enemySpecs or 0)
end

function G.mkCmd(word, rest)
    rest = tostring(rest or "")
    if word == "splash" then
        assert(G.featureOn("splash"), "The login splash is off in Settings, Feature switches.")
        local piece = ns.splashPieceFind(rest:match("^%s*(.-)%s*$"))
        if piece then return "Login splash, " .. (piece.full or piece.name) .. ": " .. G.onOff(ns.splashPieceFlip(db.ui, piece.key)) end
        if rest:match("^%s*lines%s*$") then
            local parts = {}
            for _, p in ipairs(ns.SPLASH_PIECES) do parts[#parts+1] = p.key .. " " .. G.onOff(ns.splashPieceOn(db.ui, p.key)) end
            return "Splash lines: " .. table.concat(parts, ", ") .. ". /bl splash and a line turns it on or off"
        end
        assert(rest:match("^%s*$"), "No such splash line. /bl splash lines lists them")
        local lines = G.spShow()
        assert(#lines > 0, "Every line of the splash is turned off in Settings, Login splash")
        return "The login splash shows. A click closes it"
    end
    if word == "card" then
        local piece = rest:lower():match("^%s*(.-)%s*$")
        for _, p in ipairs(ns.CARD_PIECES) do
            if p.key == piece or p.name:lower() == piece then
                local on = ns.cardPieceFlip(db.ui, p.key)
                if G.drawTracker then pcall(G.drawTracker, "nearby") end
                return "Enemy card, " .. p.name .. ": " .. G.onOff(on)
            end
        end
        local parts = {}
        for _, p in ipairs(ns.CARD_PIECES) do parts[#parts+1] = p.key .. " " .. G.onOff(ns.cardPieceOn(db.ui, p.key)) end
        return "Enemy card pieces: " .. table.concat(parts, ", ") .. ". /bl card and a piece turns it on or off"
    end
    local kind, what, more = rest:match("^%s*(%S*)%s*(%S*)%s*(.-)%s*$")
    kind, what = kind:lower(), what:lower()
    if kind == "reset" or (kind == "" and what == "") then
        if kind == "reset" then ns.markReset(db.ui); G.mkRepaint(); return "Every nameplate mark is back to its first look: the skull and the coin" end
        for _, k in ipairs(ns.MARK_KINDS) do
            local c = ns.markConf(db.ui, k.key)
            print(("|cffbb9a6eBlack Ledger:|r %s (%s): %s, %s, size %d, %s, tint %s, glow %s"):format(k.name, k.key, G.onOff(c.on), ns.markIconName(c), c.size, c.place, c.tint, G.onOff(c.glow)))
        end
        return "/bl mark kos icon skull, size 28, place left, tint red, glow, off or reset"
    end
    local line, why = ns.markSet(db.ui, kind, what, more)
    if not line and why == "typed" then return G.mkTyped(kind, more) end
    assert(line, why)
    G.mkRepaint()
    return line
end

function G.buildSightSettings(ui)
    local function redraw() pcall(G.mkRepaint) end
    G.settingRow("Login splash", true)
    local function sp() return ns.splashConf(ui()) end
    G.settingChoice("Login splash", "Once a day", function() sp().when = ns.cycleNext(ns.SPLASH_WHEN, sp().when, "key") end,
        function() return "A short splash when this character logs in", sp().when == "off" and "Never" or ns.splashPick(ns.SPLASH_WHEN, sp().when).name end)
    G.settingChoice("Splash time", "8 seconds", function() sp().seconds = ns.cycleNext(ns.SPLASH_SECONDS, sp().seconds) end,
        function() return "It fades by itself, or on a click", sp().seconds .. " seconds" end)
    G.settingChoice("Splash size", "Normal", function() sp().size = ns.cycleNext(ns.SPLASH_SIZES, sp().size, "key") end,
        function() return "Splash size", ns.splashPick(ns.SPLASH_SIZES, sp().size).name end)
    G.settingChoice("Splash place", "Top", function() sp().place = ns.cycleNext(ns.SPLASH_PLACES, sp().place, "key") end,
        function() return "Where on the screen it shows", ns.splashPick(ns.SPLASH_PLACES, sp().place).name end)
    G.settingChoice("Splash sound", "No sound", function() sp().sound = ns.cycleNext(ns.SPLASH_SOUNDS, sp().sound, "key"); if sp().sound ~= "none" then pcall(G.playSound, sp().sound) end end,
        function() return "A sound when it shows", ns.splashPick(ns.SPLASH_SOUNDS, sp().sound).name end)
    G.settingChoice("Splash color", "Bone", function() sp().color = ns.cycleNext(ns.SPLASH_COLORS, sp().color, "key") end,
        function() return "The color of its lines", ns.splashPick(ns.SPLASH_COLORS, sp().color).name end)
    -- One button for each line, six to a row.
    local lineButtons, rLines, _ = {}, nil, nil
    for i, p in ipairs(ns.SPLASH_PIECES) do
        local col = (i - 1) % 6
        if col == 0 then _, rLines = G.settingRow(i == 1 and "Splash lines" or i == 7 and "Dim is off" or "") end
        lineButtons[i] = G.settingButton(rLines, 100 + col * 77, 75, p.name, function() ns.splashPieceFlip(ui(), p.key) end)
    end
    G.settingChoice("Splash rows", "Cards", function() local c = ns.splashConf(ui()); c.cards = c.cards == false end,
        function() return "Each line on its own card, or plain lines", ns.splashConf(ui()).cards ~= false and "Cards" or "Lines" end)
    G.settingChoice("Quiet night", "Under 5 online", function() ui().quietUnder = ns.cycleNext(ns.QUIET_UNDER, G.ldUnder()) end,
        function() return "Quiet night: three things to do alone when few are online", "Under " .. G.ldUnder() .. " online" end)
    local _, rShow = G.settingRow("See it now")
    G.settingButton(rShow, 300, 220, "Show the splash", function() assert(#G.spShow() > 0, "Every line of the splash is turned off") end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        for i, p in ipairs(ns.SPLASH_PIECES) do G.piecePaint(lineButtons[i], p.name, ns.splashPieceOn(ui(), p.key)) end
    end

    G.settingRow("Nearby enemies card", true)
    local cardButtons = {}
    local _, rCard1 = G.settingRow("Pieces, dim if off")
    local _, rCard2 = G.settingRow("Range and spec need the game's answer")
    for i, p in ipairs(ns.CARD_PIECES) do
        local row, slot = i <= 5 and rCard1 or rCard2, i <= 5 and i or i - 5
        local x = i <= 5 and (106 + (slot - 1) * 90) or (376 + (slot - 1) * 90)
        cardButtons[i] = G.settingButton(row, x, 88, p.name, function() ns.cardPieceFlip(ui(), p.key); if G.drawTracker then pcall(G.drawTracker, "nearby") end end)
    end
    G.settingRefresh[#G.settingRefresh+1] = function()
        for i, p in ipairs(ns.CARD_PIECES) do G.piecePaint(cardButtons[i], p.name, ns.cardPieceOn(ui(), p.key)) end
    end

    G.settingRow("Nameplate marks", true)
    G.mkPreviews = {}
    for _, k in ipairs(ns.MARK_KINDS) do
        local _, row = G.settingRow(k.name)
        local function conf() return ns.markConf(ui(), k.key) end
        local host, first = G.settingHost(row)
        local holder = CreateFrame("Frame", nil, host)
        holder:SetSize(26, 26)
        holder:SetPoint("TOPLEFT", host, "TOPLEFT", 88, -5 - (row - first) * 30)
        local tex, glow = G.mkMake(holder)
        tex:SetPoint("CENTER", holder, "CENTER", 0, 0)
        G.mkPreviews[k.key] = {tex = tex, glow = glow}
        local bOn = G.settingButton(row, 138, 40, "On", function() conf().on = not conf().on; redraw() end)
        local bIcon = G.settingButton(row, 216, 96, "Skull", function() local c = conf(); c.icon = ns.cycleNext(ns.markIconList(), c.icon); redraw() end)
        local bSize = G.settingButton(row, 314, 54, "Size 22", function() local c = conf(); c.size = ns.cycleNext(ns.MARK_SIZES, c.size); redraw() end)
        local bPlace = G.settingButton(row, 370, 50, "Above", function() local c = conf(); c.place = ns.cycleNext(ns.MARK_PLACES, c.place, "key"); redraw() end)
        local bTint = G.settingButton(row, 422, 56, "No tint", function() local c = conf(); c.tint = ns.cycleNext(ns.MARK_TINTS, c.tint, "key"); redraw() end)
        local bGlow = G.settingButton(row, 480, 56, "No glow", function() local c = conf(); c.glow = not c.glow; redraw() end)
        G.settingRefresh[#G.settingRefresh+1] = function()
            local c = conf()
            bOn:SetText(G.switchWord(c.on)); G.switchPaint(bOn, G.switchWord(c.on))
            bIcon:SetText(ns.markIconName(c))
            bSize:SetText("Size " .. c.size)
            bPlace:SetText(ns.splashPick(ns.MARK_PLACES, c.place).name)
            bTint:SetText(ns.splashPick(ns.MARK_TINTS, c.tint).name)
            bGlow:SetText(c.glow and "Glow" or "No glow")
            -- The live preview: the mark as it will sit on a nameplate, shown on a Rogue for Their own class.
            pcall(G.mkPaint, tex, glow, k.key, "ROGUE", 26, 2)
            if tex.SetAlpha then tex:SetAlpha(c.on and 1 or .25) end
        end
    end
    local _, rName = G.settingRow("Icon by name")
    local host, first = G.settingHost(rName)
    local box = CreateFrame("EditBox", "UDLBlackLedgerMarkName", host, "InputBoxTemplate")
    box:SetSize(170, 22)
    box:SetPoint("TOPLEFT", host, "TOPLEFT", 150, -7 - (rName - first) * 30)
    if box.SetAutoFocus then box:SetAutoFocus(false) end
    G.mkNameBox, G.mkNameKind = box, "kos"
    local bKind = G.settingButton(rName, 328, 130, "For Kill on Sight", function() G.mkNameKind = ns.cycleNext(ns.MARK_KINDS, G.mkNameKind, "key") end)
    G.settingButton(rName, 460, 76, "Use icon", function()
        local ok, line = pcall(G.mkTyped, G.mkNameKind, box:GetText())
        print("|cffbb9a6eBlack Ledger:|r " .. tostring(line):gsub("^.-:%d+: ", ""))
        if ok then box:SetText("") end
    end)
    G.settingChoice("Reset the marks", "Reset", function() ns.markReset(ui()); redraw(); return "The skull and coin are back." end,
        function() return "Type a spell or item name above. Reset puts the skull and coin back", "Reset" end)
    G.settingRefresh[#G.settingRefresh+1] = function() bKind:SetText("For " .. ns.MARK_KIND[G.mkNameKind].name) end
end

-- 0.89.0: Wardens on watch hear a call first; everyone else 30 seconds later if no Warden arrived.
function G.onCall(sender)
    local c = db.calls and db.calls[tostring(sender):lower()]
    if not c then return end
    c.got = time()
    pcall(ns.bondCallHeard, db, c.by, c.zone, time(), c.mapID and c.mapID > 0 and c or nil)
    local how = G.wardenRoute and G.wardenRoute(sender, c)
    if how == "wait" then return end
    return G.onCallNow(sender, how == "watch")
end

function G.closeSelected(status)
    assert(courier, "Not ready yet. Try again in a moment.")
    local function closeOne(b)
        assert(b and not b.guildwide and b.status == "Open" and not b.claim, "No open bounty selected")
        local json = ns.closeBounty(b.json, status, me, G.serverNow())
        local kind, why = ns.receiveBounty(db, json, ns.decode(json), me, me, roster)
        assert(kind, why)
        courier.broadcast(json)
        refresh()
        return "The bounty on " .. safeText(b.target) .. " is " .. status:lower() .. "."
    end
    if G.picks and G.picks.bounties_close then
        return G.pvpGuard("bounties_close", G.boardRows(), G.bounty, G.bountyId, closeOne)
    end
    return closeOne(G.boardRows()[G.bounty])
end

-- Inner Council (an Officer or the Arch Lich) opens or closes bounty placing to Recruits, Initiates and Squires.
function G.setBountyRule(open)
    assert(courier, "Not ready yet. Try again in a moment.")
    assert((roster[me] and roster[me].rank) == "Inner Council", "Only Inner Council sets who may place bounties")
    local json = ns.buildBountyRule(me, open, math.max(time(), (ns.bountyRule(db).at or 0) + 1))
    ns.receiveBounty(db, json, ns.decode(json), me, me, roster)
    courier.broadcast(json)
    refresh()
    return (open and "Recruits, Initiates and Squires may now place bounties. " or "Only Knights and Inner Council may place bounties now. ") .. G.toldGuild() .. "."
end

-- 0.142.0: automatic Kill on Sight, guild strikes and the automatic bounty (Strikes.lua) ------------------------------

-- A duel with this enemy under way, or one that ended as you fell. A request alone is no duel.
function G.inDuel(name, at)
    local d = G.duel
    if not d then return false end
    local mine = not d.who or ns.kosLow(d.who) == ns.kosLow(name)
    if not mine then return false end
    if d.ended then return math.abs(d.ended - at) <= 5 end
    return d.started ~= nil and at - d.started <= 900
end
function G.onDuelEvent(event, who)
    if event == "DUEL_FINISHED" then
        G.duel = {who = G.duel and not G.duel.ended and G.duel.who or nil, at = time(), ended = time()}
    elseif event == "DUEL_REQUESTED" or event == "DUEL_TO_THE_DEATH_REQUESTED" then
        G.duel = {who = G.readable(who) and who or nil, at = time()}
    elseif not G.duel or G.duel.ended then
        G.duel = {at = time(), started = time()}
    else
        G.duel.started = G.duel.started or time()
    end
end
-- The countdown line in chat says a duel starts, also when you asked for it.
function G.duelCountdown(text)
    local form = _G.DUEL_COUNTDOWN
    if not (G.readable(text) and type(text) == "string" and type(form) == "string") then return end
    local want = form:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%d", "%%d+")
    if text:find("^" .. want) then G.onDuelEvent("countdown") end
end

-- An enemy player's surname, for the Armory link. WoW: Forever gives it where other games give the realm.
function G.enemySurname(unit)
    for _, fn in ipairs({UnitFullName or false, UnitName}) do
        if fn then
            local ok, _, sur = pcall(fn, unit)
            if ok and G.readable(sur) and type(sur) == "string" and sur ~= "" then return sur end
        end
    end
end
-- An enemy is seen: their spelling, surname and guild settle what waited for them.
function G.kosSaw(unit, name, class, guild)
    local e = ns.warRecord(db).enemies[ns.shortName(name)]
    local sur = G.enemySurname(unit)
    if e and sur then e.sur = sur; G.can.surnames = (G.can.surnames or 0) + 1 end
    if ns.kosSpell(db, name) then ns.kosSettle(db) end
    if not ns.guildWaits(db, name) then return end
    if guild and guild ~= "" then
        G.shareWar("seen", name, class, G.zoneName(), guild)
        return
    end
    -- No guild shown. The game may still be loading it, so only a second look ten seconds later settles it.
    if not GetGuildInfo then return end
    local ok, raw = pcall(GetGuildInfo, unit)
    if not ok or raw ~= nil then return end
    G.guildless = G.guildless or {}
    local key = ns.kosLow(name)
    local was = G.guildless[key]
    if not was then G.guildless[key] = time()
    elseif time() - was >= 10 then
        G.guildless[key] = nil
        G.shareWar("seen", name, class, G.zoneName(), nil, nil, {noguild = 1})
    end
end

-- A strike count in its color: "2 strikes".
function G.strikeText(n)
    local rgb = ns.strikeLook(db.ui, n)
    return ("|cff%02x%02x%02x%s|r"):format(math.floor(rgb[1] * 255 + .5), math.floor(rgb[2] * 255 + .5), math.floor(rgb[3] * 255 + .5), ns.strikeWord(n))
end

-- What a counted death did, told once: the name, the strike and the bounty in one line.
function G.onKosDeath(info)
    if info.db ~= db or (G.practice and G.practice.acting) then return end
    if info.late then
        if info.strikes > 0 and G.featureOn("strikes") then
            G.notice("sightings", ("Black Ledger: %s is in <%s>. That guild now has %s."):format(info.name, info.guild, ns.strikeWord(info.strikes)))
        end
        return
    end
    local parts = {}
    if info.listed and G.featureOn("autokos") then parts[#parts+1] = info.fresh and "Kill on Sight" or "still Kill on Sight" end
    if info.strikes > 0 and G.featureOn("strikes") then parts[#parts+1] = ("strike %d for <%s>"):format(info.strikes, info.guild) end
    if info.bounty and G.featureOn("autobounty") then parts[#parts+1] = ("a bounty of %d Souls"):format(info.bounty.souls) end
    if #parts == 0 then return end
    local text = ("%s killed %s in %s: %s"):format(info.name, info.victim, info.zone ~= "" and info.zone or "the open world", table.concat(parts, ", "))
    if G.featureOn("autokos") then G.alert("autokos", text, {subject = info.name .. info.victim .. time()}) else G.notice("sightings", "Black Ledger: " .. text .. ".") end
    pcall(G.mkRepaint)
end

-- The buttons beside the name box stand side by side, whichever of them this rank has.
function G.kosRow()
    local row, x, which = {{G.kosAdd, 134}, {G.kosRemove, 134}, {G.noteButton, 114}, {G.mercyButton, 82}}, 162, ""
    for i, b in ipairs(row) do if b[1]:IsShown() then which = which .. i end end
    if G.kosRowWas == which then return end
    G.kosRowWas = which
    for _, b in ipairs(row) do
        if b[1]:IsShown() then
            b[1]:ClearAllPoints()
            b[1]:SetPoint("BOTTOMLEFT", views.worldpvp, "BOTTOMLEFT", x, 41)
            x = x + b[2]
        end
    end
end

-- The names a screen lists, newest first, and the line about the older ones.
function G.kosNames()
    local kos, names = ns.guildWar(db).kos, {}
    for name in pairs(kos) do names[#names+1] = name end
    table.sort(names, function(a, b)
        local x, y = tonumber(kos[a].at) or 0, tonumber(kos[b].at) or 0
        if x ~= y then return x > y end
        return a < b
    end)
    local over = #names - ns.KOS_SHOWN
    for i = #names, ns.KOS_SHOWN + 1, -1 do names[i] = nil end
    return names, over > 0 and ("  %d older name%s on the list. Search finds them, and they still raise the alert"):format(over, over == 1 and " is" or "s are") or nil
end

-- World PvP: the names and the guilds, each a line. A click on a name opens its Armory link.
function G.kosRows(now)
    ns.kosSettle(db)
    local rows, clock = {}, G.serverNow()
    local kos = ns.guildWar(db).kos
    local names, more = G.kosNames()
    G.kosLinks = {}
    G.seenSweep()
    rows[#rows+1] = "Kill on Sight:"
    if G.seenSample then rows[#rows+1] = "  Dawnbrand: a sample. Seen in Durotar 3 hours ago by Morth" end
    for _, name in ipairs(names) do
        local k = kos[name]
        rows[#rows+1] = "  " .. safeText(name) .. (k.note ~= "" and (": " .. safeText(k.note)) or "") .. (k.auto
            and (", %s. Automatic"):format(ns.displayDate(k.at, true))
            or "  (added by " .. safeText(k.by) .. ")") .. G.seenText(name)
        G.kosLinks[name:lower()] = name
    end
    if more then rows[#rows+1] = more end
    if #names == 0 then rows[#rows+1] = "  Nobody on the list." end
    if G.featureOn("strikes") then
        local board = ns.strikeBoard(db)
        rows[#rows+1] = ""
        rows[#rows+1] = "Guild strikes:"
        for i, s in ipairs(board) do
            if i > 8 then break end
            rows[#rows+1] = ("  <%s> %s. Last: %s killed %s, %s"):format(safeText(s.name), G.strikeText(s.n), safeText(s.last.e), safeText(s.last.v), ns.displayDate(s.last.at)) .. G.gbBeside(s.name)
            G.kosLinks["<" .. s.name:lower() .. ">"] = "<" .. s.name .. ">"
        end
        if #board == 0 then rows[#rows+1] = "  No guild has a strike." end
        G.gbNoStrike(rows)
        for _, c in ipairs(G.clearedLately(clock)) do rows[#rows+1] = c end
    end
    rows[#rows+1] = ""
    return rows
end
-- Guilds taken off in the last 30 days: who, when and why.
function G.clearedLately(now)
    local list, out = {}, {}
    for _, c in pairs(ns.kosBook(db).clears) do if c.at > now - 30 * 86400 then list[#list+1] = c end end
    table.sort(list, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.name < b.name end)
    for i, c in ipairs(list) do
        if i > 3 then break end
        out[#out+1] = ("  <%s> taken off by %s, %s: %s"):format(safeText(c.name), safeText(c.by), ns.displayDate(c.at), safeText(c.note))
    end
    return out
end
-- A click on a name opens its Armory link and types the name below. A click on a guild types it for its removal.
function G.kosRowClick(text)
    local plain = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local guild = plain:match("^%s*(<.->)")
    local name
    if guild then
        name = G.kosLinks and G.kosLinks[guild:lower()]
    elseif G.kosLinks then
        local head = (plain:match("^%s*([^:,]+)") or ""):gsub("%s%s.*$", ""):gsub("%s+$", "")
        name = G.kosLinks[head:lower()] or G.kosLinks[(plain:match("^%s*([^:%s]+)") or ""):lower()]
    end
    if not name or plain:find("taken off by", 1, true) then return nil end
    if guild then
        if myRank() ~= "Inner Council" or ns.strikes(db, name) == 0 then
            if not (G.gbOnNow() and ns.canPlaceBounty(db, myRank())) then return nil end
            return function() G.gbForm(name) end, "Bounty", "Opens Place Bounty with this guild filled in"
        end
        return function() G.kosClicked = name; G.kosName:SetText(name .. ": "); status:SetText("Type the reason, then select Take off list.") end, "Take off", "Types this guild below. Add a reason, then Take off list"
    end
    return function() G.kosClicked = name; G.kosName:SetText(name); G.openArmory(name) end, "Armory", "The Armory link. Works for level 10 and up"
end
-- Inner Council takes a guild's strikes off, with a reason.
function G.clearStrikes(text)
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council takes a guild's strikes off")
    local guild, reason = tostring(text or ""):match("^%s*<(.-)>%s*:?%s*(.-)%s*$")
    assert(guild and guild ~= "", "Type <Guild name>: reason")
    assert(reason ~= "", "Add a reason: <" .. guild .. ">: reason")
    assert(ns.strikes(db, guild) > 0, "<" .. guild .. "> has no strikes")
    local json = ns.buildStrikeClear(me, guild, reason, ns.clearStamp(db, guild, G.serverNow()))
    local kind, why = ns.receiveKos(db, json, ns.decode(json), me, me, roster)
    assert(kind == "strike-clear", why or "Not saved")
    courier.broadcast(json)
    G.kosName:SetText("")
    pcall(G.mkRepaint)
    refresh()
    return "<" .. guild .. "> is back to 0 strikes. " .. G.toldGuild() .. "."
end

-- The Armory link in the copy box.
function G.openArmory(name)
    local eu = db.ui.armoryRegion == "eu" or (db.ui.armoryRegion ~= "us" and GetCurrentRegion and G.readableOr(select(2, pcall(GetCurrentRegion))) == 3)
    local url = ns.armoryUrl(name, ns.surnameOf(db, name), eu)
    if not url then
        local line = "The Armory needs the surname of " .. name .. ". Target them once and it is kept"
        status:SetText(safeText(line))
        return nil, line
    end
    G.exportParts = {url}
    G.showExport(1, {title = function() return "Armory: " .. name end, help = function() return "Press Ctrl+C, then paste it in your web browser. Works for level 10 and up." end})
    return url
end

function G.kosRuleTry(hand)
    local ok, why = pcall(G.setKosRule, hand)
    status:SetText(ok and (G.toldGuild() .. ".") or safeText((tostring(why):gsub("^.-:%d+: ", ""))))
end

-- Settings: your own colors and Armory region, and the guild's rule, which Inner Council sets.
function G.kosSettings(ui)
    G.settingChoice("Who adds names", "Inner Council only", function()
        local at = 1
        for i, h in ipairs(ns.KOS_HANDS) do if h.key == ns.kosRule(db).hand then at = i end end
        G.kosRuleTry(ns.KOS_HANDS[at % #ns.KOS_HANDS + 1].key)
    end, function()
        local rule = ns.kosRule(db)
        local text
        for _, h in ipairs(ns.KOS_HANDS) do if h.key == rule.hand then text = h.name end end
        return "Guild rule: who adds names by hand" .. (rule.by and (", set by " .. rule.by) or ""), text
    end)
    for i, look in ipairs(ns.STRIKE_LOOKS) do
        G.settingChoice(ns.strikeWord(i), look.name, function()
            ui().strikeColors = type(ui().strikeColors) == "table" and ui().strikeColors or {}
            ui().strikeColors[i] = ns.cycleNext(ns.STRIKE_COLORS, ui().strikeColors[i] or look.key, "key")
            pcall(G.mkRepaint)
        end, function() return "Color for " .. ns.strikeWord(i) .. (i == 3 and " or more" or ""), (select(2, ns.strikeLook(ui(), i))) end)
    end
    G.settingChoice("Armory region", "Automatic", function()
        ui().armoryRegion = ui().armoryRegion == nil and "us" or ui().armoryRegion == "us" and "eu" or nil
    end, function() return "Armory links open", ui().armoryRegion == "us" and "Americas" or ui().armoryRegion == "eu" and "Europe" or "Automatic" end)
    if type(ns.findExtra) == "function" and not G.pvpWrappedFindExtra then
        G.pvpWrappedFindExtra = true
        local prevFindExtra = ns.findExtra
        ns.findExtra = function(d)
            local items = prevFindExtra(d)
            local g = ns.guildWar and ns.guildWar(d)
            if not (g and type(g.kos) == "table") then return items end
            local seen = {}
            for _, it in ipairs(items) do
                if it.kind == "Enemy" and it.key then seen[it.key] = true end
            end
            for name in pairs(g.kos) do
                if not seen[name] then
                    seen[name] = true
                    items[#items + 1] = {text = name, label = name .. ": Kill on Sight", kind = "Enemy", key = name}
                end
            end
            return items
        end
    end
end

-- The rule for everyone, set by any one of Inner Council.
function G.setKosRule(hand)
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council sets this for the guild")
    local rule = ns.kosRule(db)
    local json = ns.buildKosRule(me, hand, math.max(G.serverNow(), rule.at + 1))
    local kind, why = ns.receiveKos(db, json, ns.decode(json), me, me, roster)
    assert(kind == "kos-rule", why or "Not saved")
    courier.broadcast(json)
    refresh()
end

-- The automatic bounty on the Bounties screen.
function G.autoPays(b)
    local _, gold = ns.bountyPledges(b, b.claim ~= nil)
    return (b.souls or 0) .. " Souls" .. (gold > 0 and (" and %d gold"):format(gold) or "")
end
function G.autoBountyMore(b)
    local out = {"Automatic: opened by a kill on a member. Closes when claimed, or when the name is taken off by hand."}
    for _, p in ipairs(ns.bountyPledges(b, b.claim ~= nil)) do
        out[#out+1] = ("  %s pledged %d gold%s"):format(safeText(p.by), p.gold, b.claim and (p.paid and ", paid" or ", not yet paid") or "")
    end
    if b.claim and ns.myPledge(b, me) and not ns.myPledge(b, me).paid and not ns.sameName(b.claims[b.claim].hunter, me) then
        out[#out+1] = ("  Mail %s your %d gold, then select Mark paid."):format(safeText(b.claims[b.claim].hunter), ns.myPledge(b, me).gold)
    end
    return out
end
function G.pledge(gold, b)
    assert(courier, "Not ready yet. Try again in a moment.")
    local function doPledge(picked)
        assert(picked and picked.auto and picked.status == "Open" and not picked.claim, "Choose an open automatic bounty first")
        local n = tonumber(gold)
        assert(n and n == math.floor(n) and n >= 0 and n <= ns.BOUNTY_MAX_GOLD, "Pledge a whole number of gold. 0 takes your pledge back")
        local old = picked.pledges[ns.kosLow(me)]
        local json = ns.buildPledge(me, picked.id, n, math.max(G.serverNow(), old and old.at + 1 or 0))
        local kind, why = ns.receiveKos(db, json, ns.decode(json), me, me, roster)
        assert(kind == "bounty-pledge", why or "Not saved")
        courier.broadcast(json)
        if G.pledgeBox then G.pledgeBox:SetText("") end
        refresh()
        local _, all = ns.bountyPledges(picked)
        return n == 0 and "Your pledge is taken back." or ("You pledged %d gold on %s. %d gold in all. Mail it to the hunter after the claim."):format(n, safeText(picked.target), all)
    end
    if not b and G.picks and G.picks.bounties_pledge then
        return G.pvpGuard("bounties_pledge", G.boardRows(), G.bounty, G.bountyId, doPledge)
    end
    return doPledge(b or G.boardRows()[G.bounty])
end

-- What arrives about names, guilds and pledges.
function G.kosHeard(kind, reason)
    if kind == "strike-clear" and type(reason) == "table" and reason.new and not ns.sameName(reason.by, me) then
        G.notice("sightings", ("Black Ledger: %s took the strikes off <%s>. %s."):format(reason.by, tostring(reason.guild):gsub("[<>]", ""), tostring(reason.note)))
        pcall(G.mkRepaint)
    elseif kind == "bounty-claim" then
        for _, b in pairs(db.bounties or {}) do
            local c = b.auto and b.claim == reason and b.claims[reason]
            local p = c and ns.myPledge(b, me)
            if p and not p.paid and not ns.sameName(c.hunter, me) then
                G.alert("pledgedue", ("%s claimed %s. Mail them your %d gold, then select Mark paid on Bounties"):format(c.hunter, b.target, p.gold), {subject = b.id})
            end
        end
        pcall(G.mkRepaint)
    end
end

-- Your own names, removals, deaths and pledges of the last week, once at login: members who were away get them from you.
function G.kosTell()
    if not (db and courier and roster[me] and G.guildOK() and db.ui.kosSync ~= false) then return nil end
    local json = ns.buildKosMine(db, me)
    if json then courier.broadcast(json) end
    return json
end

function G.kosCheckLine()
    local n = G.can.surnames or 0
    return n > 0 and "  Armory links: the game gives enemy surnames, so links can be made."
        or "  Armory links: no enemy surname read yet. Target an enemy player and check again."
end

-- Practice: one step each time, in order. The practice Knight or Officer pledges too, and an Officer takes the guild off.
function G.practiceKos()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if G.instanceKind() then return false, "The Kill on Sight walk is for the open world only." end
    -- Each practice character walks from the start.
    if P.kosWho ~= P.as.name then P.kosWho, P.kosStep = P.as.name, 0 end
    local step = (P.kosStep or 0) % #ns.PRACTICE_KOS + 1
    P.kosStep = step
    local deed = ns.PRACTICE_KOS[step]
    local ok, err = true, nil
    local mate = ns.practiceMate(P.as.name)
    local line
    if deed == "death" then
        local off = P.mateOff
        P.mateOff = true
        ok, err = G.practiceEnemy(step == 2 and "stillwater" or "dawnbrand")
        if ok then ok, err = G.practiceDeath() end
        P.mateOff = off
        line = ("Step %d of 6: %s against <Silver Oath>. See World PvP and Bounties"):format(step, ns.strikeWord((ns.strikes(db, "Silver Oath"))))
    elseif deed == "pledge" then
        local b = ns.kosOpenBounty(db, "Dawnbrand")
        if not b then return false, G.practiceSay("no bounty on Dawnbrand is open. Turn Automatic bounties on and start again.") end
        ok, err = pcall(G.pledge, 10, b)
        if ok then
            ok, err = G.practiceAs(mate, function() return G.pledge(5, assert(ns.kosOpenBounty(db, "Dawnbrand"), "The bounty has not reached them yet. Type /bl practice kos again")) end)
        end
        line = ("Step 4 of 6: you pledged 10 gold and %s pledged 5"):format(mate)
    elseif deed == "claim" then
        local before = ns.souls(db).held
        ok, err = G.practiceEnemy("dawnbrand")
        if ok then ok, err = G.practiceKill() end
        if ok then ok, err = pcall(G.huntSacrifice) end
        line = ("Step 5 of 6: you killed and sacrificed Dawnbrand. The claim closed the bounty. Your Souls went from %d to %d"):format(before, ns.souls(db).held)
    else
        local act = function() return G.clearStrikes("<Silver Oath>: practice peace") end
        if myRank() == "Inner Council" then ok, err = pcall(act) else ok, err = G.practiceAs("Graveth", act) end
        line = "Step 6 of 6: an Officer took <Silver Oath> off. It is back to 0 strikes"
    end
    if frame:IsShown() then refresh() end
    if ok == false then P.kosStep = step - 1; return false, G.practiceSay(tostring(err):gsub("^.-:%d+: ", "")) end
    return true, G.practiceSay(line .. (step < #ns.PRACTICE_KOS and ". Next: /bl practice kos" or "."))
end

-- Premade check (0.146.0, Premade.lua). ------------------------------------------------------------------------------------
-- In a battleground: who stands on the other side, from the scoreboard when the game shows it, and always from nameplates
-- and targets (G.intelSee). One alert a match, and the number to the group.
function G.likelyTick()
    if not (db and me) or G.practice or not G.featureOn("likely") then return end
    if (G.likelyAt or 0) > time() - 5 then return end
    G.likelyAt = time()
    local book = ns.likelyBook(db)
    if G.instanceKind() ~= "pvp" then
        if G.likelyNow and not G.likelyNow.sample then G.likelyNow = nil; G.likelyDraw() end
        if book.now and (book.now.over or time() - book.now.last > ns.LIKELY_BACK) then ns.likelyClose(db, time()) end
        return
    end
    local winner = G.bgWinner()
    local ended = G.matchOver or G.recapDone or type(winner) == "number"
    if book.now and book.now.over then
        if ended then return end
        ns.likelyClose(db, time())
        if G.likelyNow and not G.likelyNow.sample then G.likelyNow = nil; G.likelyDraw() end
    end
    ns.likelyStart(db, G.zoneName(), time())
    local side = ({Horde = 0, Alliance = 1})[G.safeVal(UnitFactionGroup, "player") or ""]
    local _, rows = G.scoreRows()
    for _, r in ipairs(rows) do if side and tonumber(r.faction) and r.faction ~= side then ns.likelySaw(db, r.name, time()) end end
    G.likelyLook()
    if ended then book.now.over = true end
end

-- An enemy the game shows on a nameplate, target or mouseover.
function G.likelySee(name)
    if G.practice or not G.featureOn("likely") or G.instanceKind() ~= "pvp" then return end
    local cur = ns.likelyBook(db).now
    if cur and not cur.over then ns.likelySaw(db, name, time()) end
end

function G.likelyLook()
    local n = ns.likelyCount(db)
    if n < ns.likelyMin(db.ui) then return nil end
    if G.likelyNow and G.likelyNow.mine then G.likelyNow.n = math.max(n, G.likelyNow.n); return n end
    if not G.likelyNow then G.likelyShow(n) end
    G.likelyNow.mine, G.likelyNow.n = true, math.max(n, G.likelyNow.n)
    if not G.practice then G.groupSend(ns.likelyText(n)) end
    return n
end
function G.likelyShow(n)
    G.likelyNow = {n = n, at = time()}
    G.alert("likely", ns.likelyLine(n), {subject = tostring(time())})
    G.likelyDraw()
end
function G.likelyDraw() if G.drawTracker then pcall(G.drawTracker, "warband") end end

-- A guildmate in the same battleground worked it out first.
function G.likelyHeard(n, sender)
    if not G.featureOn("likely") or ns.sameName(ns.shortName(sender), ns.shortName(me)) or not G.inGuild(ns.shortName(sender)) then return nil end
    if G.instanceKind() ~= "pvp" or G.likelyNow then return nil end
    if (tonumber(n) or 0) < ns.likelyMin(db.ui) then return nil end
    G.likelyShow(n)
    return n
end

-- One click tells the whole group in chat, for those without the addon.
function G.likelyTell()
    assert(G.featureOn("likely"), "Premade check is off in Settings, Feature switches")
    local p = assert(G.likelyNow, "No likely premade here")
    assert(not p.told, "Your group was told already")
    local line = ns.likelyLine(p.n)
    if G.practice or p.sample then p.told = true; return "In a real match your group would read: " .. line end
    local channel = assert(G.groupChannel(), "You are not in a group")
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    local ok = send and pcall(send, line .. ". It is a guess.", channel)
    if not ok then return "Could not send to group chat" end
    p.told = true
    G.likelyDraw()
    return "Your group was told"
end
function G.likelyRow()
    local p = G.likelyNow
    if not (p and G.featureOn("likely")) then return nil end
    return {ns.likelyLine(p.n), "red", not p.told and "premade" or nil, "Tell"}
end

-- Practice: a first match against six players, then the same six again.
function G.practicePremade()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.featureOn("likely") then return false, "Premade check is off in Settings, Feature switches." end
    local now = time()
    db.likely, G.likelyNow = nil, nil
    for i = 1, 2 do
        ns.likelyStart(db, "Warsong Gulch", now - (i == 1 and 3600 or 0))
        for _, name in ipairs(ns.PRACTICE_LIKELY) do ns.likelySaw(db, name, now - (i == 1 and 3600 or 0)) end
        if i == 1 then ns.likelyClose(db, now) end
    end
    local n = G.likelyLook()
    if not n then return true, G.practiceSay(("6 enemies came back, and your setting asks for %d. Lower it in Settings, Enemy intelligence."):format(ns.likelyMin(db.ui))) end
    return true, G.practiceSay(("%d enemies from an earlier match stand together again. The Warband tracker shows it, with Tell."):format(n))
end
function G.likelySettings()
    G.settingChoice("Premade check", "5 players", function() db.ui.likelyMin = ns.cycleNext(ns.LIKELY_CHOICES, ns.likelyMin(db.ui)) end,
        function() return "How many known together make a likely premade. Raise it for large battlegrounds", ns.likelyMin(db.ui) .. " players" end)
end

-- Guild battles (0.147.0, Battle.lua). -------------------------------------------------------------------------------------
function G.battleOn() return G.featureOn("guildbattles") end
function G.battleDraw()
    if G.drawTracker then pcall(G.drawTracker, "war") end
    if G.nav and (G.nav.view == "wars" or G.nav.view == "calendar") and frame:IsShown() then pcall(refresh) end
end
function G.battleVisible(list)
    local out = {}
    for i = 1, math.min(6, #list) do out[i] = list[i] end
    return out
end
function G.battleSubKeys() return {"wars_accept", "wars_copy", "wars_off", "wars_rematch"} end
function G.battleKeep(list)
    local vis = G.battleVisible(list or ns.battleList(db))
    G.battleSel = G.pvpSyncPick("wars_battle", G.battleSubKeys(), vis, G.battleSel or 1, function(b) return b.id end)
    return vis
end
function G.battleAct(tag, b, fn, opts)
    if b ~= nil then return fn(b) end
    if G.picks and G.picks[tag] then
        return G.pvpGuard(tag, G.battleVisible(ns.battleList(db)), G.battleSel, function(x) return x.id end, fn, opts)
    end
    return fn(assert(G.battleSelected(), "No guild battle yet"))
end
function G.battleSelected()
    local list = ns.battleList(db)
    local n = math.min(6, #list)
    if n == 0 then return nil, 0 end
    G.battleSel = math.max(1, math.min(G.battleSel or 1, n))
    return list[G.battleSel], n
end
function G.battleTell(b)
    if courier and (G.guildOK() or G.practice) then courier.broadcast(ns.buildBattle(b, me)) end
end
-- The start as server seconds, from realm date and time.
function G.battleStart(when)
    local now = G.serverNow()
    return (now - now % 60) + (ns.whenToMinutes(when) - ns.whenToMinutes(G.realmNow())) * 60
end

-- My spot: the zone and the point you stand on.
function G.battleSpotClearIfMoved()
    local f = G.battleForm
    if f and f.spot and f.spot.zone and G.battlePlaceBox then
        local cur = tostring(G.battlePlaceBox:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
        local orig = tostring(f.spot.zone):gsub("^%s+", ""):gsub("%s+$", ""):lower()
        if cur ~= orig then
            f.spot = nil
            f.radius = 0
        end
    end
end
function G.battleSpot()
    local map, x, y = G.myMapSpot()
    local zone = G.zoneName()
    G.battleForm.spot = map and {map, x, y, zone = zone} or nil
    G.battlePlaceBox:SetText(zone)
    if G.battlePlaceBox and not G.battlePlaceHooked and G.battlePlaceBox.HookScript then
        G.battlePlaceHooked = true
        pcall(G.battlePlaceBox.HookScript, G.battlePlaceBox, "OnTextChanged", G.battleSpotClearIfMoved)
    end
    if not map then G.battleForm.radius = 0; return "The game does not say where you stand. The whole zone is used" end
    if G.battleForm.radius == 0 then G.battleForm.radius = 200 end
    return ("%s, %.1f, %.1f"):format(zone, x * 100, y * 100)
end
function G.battleWrite()
    assert(G.battleOn(), "Guild battles is off in Settings, Feature switches")
    assert(myRank() == "Inner Council", "Inner Council writes a challenge")
    G.battleSpotClearIfMoved()
    local f, spot = G.battleForm, G.battleForm.spot or {}
    local when = tostring(G.battleWhenBox:GetText()):gsub("^%s+", ""):gsub("%s+$", "")
    assert(ns.validWhen(when), "Write the start like 2027-01-31 20:00, realm time")
    local b = ns.newBattle({by = me, guild = G.battleGuildBox:GetText(), zone = G.battlePlaceBox:GetText(), map = spot[1], x = spot[2], y = spot[3], radius = f.radius,
        when = when, start = G.battleStart(when), minutes = f.minutes, team = f.team, rules = G.battleRulesBox:GetText(), now = G.serverNow()})
    b.tally = {}
    ns.battles(db)[b.id] = b
    for i, x in ipairs(ns.battleList(db)) do if x == b then G.battleSel = i end end
    G.pvpUserPick("wars_battle", G.battleSubKeys())
    G.battleTell(b)
    G.battleDraw()
    G.battleCopy(b)
    return "Challenge written. Copy it, post it, and mark it accepted when they answer"
end
function G.battleCopy(b)
    return G.battleAct("wars_copy", b, function(picked)
        G.exportParts = {ns.battleChallenge(picked)}
        G.showExport(1)
        return "Press Ctrl+C, then paste it into Discord"
    end, {allowRepeat = true})
end
-- Any one Inner Council member. It goes on the Calendar for sign-ups at once.
function G.battleAccept(b)
    return G.battleAct("wars_accept", b, function(picked)
        assert(myRank() == "Inner Council", "Inner Council marks it accepted")
        assert(picked.status == "Challenge", "This battle is " .. ns.BATTLE_WORDS[picked.status]:lower())
        assert(G.serverNow() < picked.start, "Its start has passed. Use Rematch")
        picked.status, picked.accepter, picked.at = "Accepted", ns.shortName(me), math.max(picked.at + 1, G.serverNow())
        G.battleTell(picked)
        local json = ns.buildEvent({id = "EV-" .. picked.id, organizer = me, kind = "Other", place = picked.zone, title = "Guild battle: <" .. picked.guild .. ">", startsAt = picked.when, size = picked.team,
            notes = ("%s, %d minutes. %sSend a scout first to check the layer."):format(ns.battlePlace(picked), picked.minutes, picked.rules ~= "" and ("Rules: " .. picked.rules .. ". ") or "")})
        ns.receiveCalendar(db, json, ns.decode(json), me, me, roster)
        G.announced[ns.decode(json).id] = true
        if courier then courier.broadcast(json) end
        G.battleDraw()
        return G.heldAfter("Accepted. Members sign up on the Calendar")   -- 0.263.0
    end)
end
function G.battleOff(b)
    return G.battleAct("wars_off", b, function(picked)
        assert(myRank() == "Inner Council", "Inner Council calls it off")
        assert(picked.status ~= "Off" and G.serverNow() < picked.start, "Only a battle to come can be called off")
        picked.status, picked.at = "Off", math.max(picked.at + 1, G.serverNow())
        G.battleTell(picked)
        local e = db.events and db.events["EV-" .. picked.id]
        if e and not e.cancelled then
            local json = ns.cancelEvent(e.json, me)
            ns.receiveCalendar(db, json, ns.decode(json), me, me, roster)
            if courier then courier.broadcast(json) end
        end
        G.battleDraw()
        return "Called off"
    end)
end
-- The same terms a week later, ready to change and write.
function G.battleRematch(b)
    return G.battleAct("wars_rematch", b, function(picked)
        assert(myRank() == "Inner Council", "Inner Council writes a challenge")
        G.battleMode = true
        G.battleForm = {radius = picked.radius, minutes = picked.minutes, team = picked.team, spot = picked.radius > 0 and {picked.map, picked.x, picked.y, zone = picked.zone} or nil}
        local when = picked.when
        repeat when = ns.shiftDay(when, 7) until when > G.realmNow()
        G.battleGuildBox:SetText(picked.guild); G.battlePlaceBox:SetText(picked.zone); G.battleWhenBox:SetText(when); G.battleRulesBox:SetText(picked.rules)
        if G.nav and G.nav.view ~= "wars" then G.openView("wars") else refresh() end
        return "Rematch: the same terms on " .. ns.displayDate(when, true) .. ". Change what you like, then Write challenge"
    end)
end

-- Scoring ----------------------------------------------------------------------------------------------------------
function G.battleSize(map)
    if C_Map and C_Map.GetMapWorldSize then
        local ok, w, h = pcall(C_Map.GetMapWorldSize, map)
        if ok and w and h and w > 0 and h > 0 then return w, h end
    end
    return nil, nil
end
-- The battle you stand in now. at and spot: when and where, for a death read a moment later.
function G.battleHere(at, spot, zone)
    if not (db and G.battleOn()) or G.instanceKind() then return nil end
    return ns.battleAt(db, zone or G.zoneName(), spot or {G.myMapSpot()}, at or G.serverNow(), G.battleSize)
end
-- From G.shareWar, before a kill or death is sent. A death in the place and time of an accepted battle carries battle = 1,
-- which ns.deathCounts refuses: no Kill on Sight name, no strike and no automatic bounty come of it.
function G.battleNote(kind, enemy, guild, extra)
    if kind ~= "kill" and kind ~= "death" then return nil end
    local at = kind == "death" and extra.stamp or G.serverNow()
    local b, inside = G.battleHere(at, kind == "death" and extra.spot or nil, kind == "death" and extra.zone or nil)
    if not b then return nil end
    if kind == "death" and inside ~= false then extra.battle = 1 end
    if ns.battleFact(b, me, kind, enemy, guild, at, inside == true and (kind == "kill" or extra.guess == 0)) then
        G.battleSendAt = G.battleSendAt or time() + 10
        G.battleDraw()
    end
    return b
end
function G.battleSend(b)
    if not (courier and (G.guildOK() or G.practice)) or not (b.tally and b.tally[ns.shortName(me):lower()]) then return end
    courier.broadcast(ns.buildTally(b, me))
end
-- Presence, the scout reminder, tallies and the final score. Every 5 seconds.
function G.battleTick()
    if not (db and me) or not G.battleOn() or (G.battleTickAt or 0) > time() - 5 then return end
    G.battleTickAt = time()
    local now = G.serverNow()
    ns.battleTrim(db, now)
    local here, inside = G.battleHere()
    if here and inside and not (here.tally and here.tally[ns.shortName(me):lower()]) then ns.battleMine(here, me, now); G.battleSend(here); G.battleDraw() end
    if here and G.battleSendAt and time() >= G.battleSendAt then G.battleSendAt = nil; G.battleSend(here) end
    for _, b in ipairs(ns.battleList(db)) do
        if b.status == "Accepted" then
            local mine = b.tally and b.tally[ns.shortName(me):lower()]
            if now >= b.start - ns.BATTLE_SCOUT and now < b.start and not b.scouted then
                b.scouted = true
                G.alert("battlesoon", ("Guild battle with <%s> in %s. Send a scout first to check the layer"):format(b.guild, ns.plural(math.ceil((b.start - now) / 60), "minute")), {subject = b.id})
            end
            -- Each addon waits its own few seconds, so the guild channel is not flooded at the end.
            if mine and not mine.done and now > ns.battleEnds(b) + (#ns.shortName(me) * 3) % 20 and not G.instanceKind() then
                ns.battleDone(b, me, now)
                G.battleSendAt = nil
                G.battleSend(b)
                G.battleDraw()
            end
            if not b.told and ns.battleState(b, now) == "Final" then G.battleFinal(b) end
        end
    end
end
function G.battleFinal(b)
    local us, them, reports = ns.battleScore(b)
    b.told = us .. ":" .. them
    if reports == 0 then return end
    -- Inner Council's addons keep the count to pass on to members who were away.
    if myRank() == "Inner Council" then b.res = ("%d:%d:%d"):format(us, them, reports) end
    G.alert("battleover", ns.battleResult(b), {subject = b.id})
    G.battleDraw()
end
-- A battle or a tally arrived. A late one after the final score corrects it, and says so once more.
function G.onBattle(kind, id)
    local b = ns.battles(db)[id]
    if not b or not G.battleOn() then return end
    -- 0.253.0: who wrote the challenge hears an answer of someone else too.
    if kind == "battle" and b.start > G.serverNow() then
        if b.status == "Challenge" and ns.sameName(b.by, me) then return G.battleDraw() end
        if b.status == "Challenge" then G.notice("guild", ("Black Ledger: Inner Council challenges <%s> to a guild battle, %s."):format(b.guild, ns.battleWhen(b) .. G.ownText(b.when)))
        elseif b.status == "Accepted" then G.alert("battlenew", ("<%s> accepted our guild battle: %s. Sign up on the Calendar"):format(b.guild, ns.battleWhen(b) .. G.ownText(b.when)), {subject = b.id})
        else G.notice("guild", ("Black Ledger: the guild battle with <%s> is called off."):format(b.guild)) end
    elseif kind == "battle-tally" and b.told and ns.battleState(b, G.serverNow()) == "Final" then
        local us, them, reports = ns.battleScore(b)
        if b.told ~= us .. ":" .. them then
            b.told = us .. ":" .. them
            if myRank() == "Inner Council" then b.res = ("%d:%d:%d"):format(us, them, reports) end
            G.notice("guild", "Black Ledger: a late report came in. " .. ns.battleResult(b) .. ".")
        end
    end
    G.battleDraw()
end
-- Someone came online: Inner Council passes on the battles, and everyone their own tally, for two weeks.
function G.battleCatchUp()
    if not G.battleOn() then return end
    local now, council = G.serverNow(), myRank() == "Inner Council"
    for _, b in ipairs(ns.battleList(db)) do
        if now < ns.battleEnds(b) + 14 * 86400 then
            if council then G.battleTell(b) end
            if b.status == "Accepted" and now >= b.start then G.battleSend(b) end
        end
    end
end

-- The Wars screen: the battles, newest first, and one form that takes the place of the war form.
function G.battleRows(rows)
    if not G.battleOn() then return end
    local list = G.battleSample or ns.battleList(db)
    if not G.battleSample then G.battleKeep(list) end
    rows[#rows+1] = ""
    rows[#rows+1] = "Guild battles:"
    if #list == 0 then rows[#rows+1] = "  None yet. Inner Council sets the guild, the place and the time." end
    local sel = G.battleMode and not G.battleSample and G.battleSelected() or nil
    for i, b in ipairs(list) do
        if i > 6 then break end
        for k, l in ipairs(ns.battleLines(b, G.serverNow(), G.ownText(b.when))) do rows[#rows+1] = (k == 1 and (b == sel and "> " or "  ") or "    ") .. safeText(l) end
    end
end
function G.battleShow(council)
    G.pvpEnsureHooks()
    local mode = council and G.battleOn() and G.battleMode or false
    for _, w in ipairs(G.warCouncilButtons or {}) do w:SetShown(council and not mode) end
    for _, w in ipairs(G.battleWidgets) do w:SetShown(mode) end
    if G.blPostButton then G.blPostButton:SetShown(council and not mode and db.ui.blacklistGeneral == true) end
    G.battleModeButton:SetShown(council and G.battleOn())
    G.battleModeButton:SetText(mode and "Back to wars" or "Guild battles")
    G.blackOpen:Hide(); G.warsCancel:Hide()
    if not mode then G.formWars(council) return end
    G.battleSpotClearIfMoved()
    G.battleKeep()
    local f = G.battleForm
    -- An empty start shows how to write one: tomorrow evening.
    if G.battleWhenBox:GetText() == "" then G.battleWhenBox:SetText(ns.shiftDay(G.realmNow(), 1):sub(1, 10) .. " 20:00") end
    G.battleAreaButton:SetText(ns.battleArea(f.radius))
    G.battleLengthButton:SetText(f.minutes .. " min")
    G.battleTeamButton:SetText(f.team .. " a side")
    local b, n = G.battleSelected()
    local now = G.serverNow()
    G.battleNextButton:SetShown(n > 1)
    G.battleAcceptButton:SetShown(b ~= nil and b.status == "Challenge" and now < b.start)
    G.battleCopyButton:SetShown(b ~= nil and b.status == "Challenge" and now < b.start)
    G.battleOffButton:SetShown(b ~= nil and b.status ~= "Off" and now < b.start)
    G.battleRematchButton:SetShown(b ~= nil and (b.status == "Off" or now >= b.start))
end
-- The War tracker's first line while a battle is near, being fought or just over.
function G.battleTrack()
    if not (db and G.battleOn()) then return nil end
    if G.battleSample then return {"<Silver Oath>: us 12, them 9. Our count", "gold"} end
    local now = G.serverNow()
    for _, b in ipairs(ns.battleList(db)) do
        local s = ns.battleState(b, now)
        if s == "Now" or s == "Late" or (s == "Final" and now < ns.battleEnds(b) + 1800) then
            local us, them = ns.battleScore(b)
            return {("<%s>: us %d, them %d. %s"):format(b.guild, us, them, s == "Late" and "Late reports" or "Our count"), "gold"}
        elseif s == "Accepted" and b.start - now <= 3600 then
            return {("<%s>: battle in %d min. Send a scout first"):format(b.guild, math.ceil((b.start - now) / 60)), "gold"}
        end
    end
end
-- /bl battle opens the screen. /bl battle copy, accept, off and rematch do what they say.
function G.battleCmd(rest)
    assert(G.battleOn(), "Guild battles is off in Settings, Feature switches")
    local word = tostring(rest or ""):lower():match("^%s*(%S*)")
    local fn = ({copy = G.battleCopy, accept = G.battleAccept, off = G.battleOff, rematch = G.battleRematch})[word]
    if fn then return fn() end
    G.battleMode = myRank() == "Inner Council" or nil
    G.openView("wars")
    return "Guild battles are listed on Wars"
end

-- Practice: write a challenge, accept it, fight, hear a late report, and read the result.
function G.practiceBattle()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.battleOn() then return false, "Guild battles is off in Settings, Feature switches." end
    if P.battleWho ~= P.as.name then P.battleWho, P.battleStep = P.as.name, 0 end
    P.battleStep = (P.battleStep or 0) % #ns.PRACTICE_BATTLE + 1
    local step, mate, now = ns.PRACTICE_BATTLE[P.battleStep], ns.practiceMate(P.as.name), G.serverNow()
    local b = P.battle and ns.battles(db)[P.battle]
    if step ~= "challenge" and not b then P.battleStep, step = 1, "challenge" end
    local line
    local foe = ns.PRACTICE_ENEMIES[1]
    if step == "challenge" then
        db.guildBattles = {}
        local start = now + 1200
        local when = ns.shiftDay(G.realmNow(), 0)
        local mins = ns.whenToMinutes(when) + 20
        when = when:sub(1, 10) .. (" %02d:%02d"):format(math.floor(mins % 1440 / 60), mins % 60)
        if mins % 1440 < 20 then when = ns.shiftDay(when, 1) end
        b = ns.newBattle({by = mate, guild = foe.guild, zone = "Hillsbrad Foothills", radius = 0, when = when, start = start, minutes = 30, team = 10, rules = "No outside help", now = now})
        b.tally = {}
        ns.battles(db)[b.id], P.battle = b, b.id
        G.exportParts = {ns.battleChallenge(b)}
        G.showExport(1)
        line = "Inner Council wrote a challenge to <" .. foe.guild .. ">. The copy box holds the text for Discord"
    elseif step == "accept" then
        b.status, b.accepter, b.at = "Accepted", mate, b.at + 1
        local json = ns.buildEvent({id = "EV-" .. b.id, organizer = mate, kind = "Other", place = b.zone, title = "Guild battle: <" .. b.guild .. ">", startsAt = b.when, size = b.team, notes = "Send a scout first to check the layer."})
        ns.receiveCalendar(db, json, ns.decode(json), mate, me, roster)
        line = "they accepted. It is on the Calendar for sign-ups, and a scout goes first to check the layer"
    elseif step == "fight" then
        b.start, b.status = now - 60, "Accepted"
        ns.battleFact(b, me, "kill", foe.name, foe.guild, now - 40, true)
        ns.battleFact(b, me, "death", foe.name, foe.guild, now - 20, true)
        ns.battleFact(b, me, "kill", "Emberlock", "", now - 10, true)
        ns.battleMine(b, mate, now)
        local death = {kind = "death", guess = 0, stamp = now, battle = 1}
        line = "one kill and one death count. A kill of an enemy without that guild does not" .. (not ns.deathCounts(death) and ", and the death adds no strike" or "")
    elseif step == "late" then
        b.start = now - b.minutes * 60 - 200
        ns.battleDone(b, me, now)
        line = "the time is up, and the score waits for " .. mate .. "'s report"
    else
        b.start = now - b.minutes * 60 - 200
        b.status = "Accepted"
        ns.battleMine(b, mate, now).list = {{k = "k", e = "Stillwater", t = 300}}
        ns.battleDone(b, mate, now)
        line = ns.battleResult(b) .. ". The War Chronicle has it, and Inner Council has Rematch"
    end
    G.battleDraw()
    if G.nav and G.nav.view ~= "wars" and cards.wars and cards.wars:IsShown() then pcall(G.openView, "wars") end
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.battleStep, #ns.PRACTICE_BATTLE, line) .. (P.battleStep < #ns.PRACTICE_BATTLE and " Next: /bl practice battle" or ""))
end

-- Battleground jobs (0.150.0, Jobs.lua). On the Battlegrounds screen and the Warband tracker. --------------------------------
function G.jobsOn() return db and me and G.featureOn("warbands") and G.featureOn("bgjobs") or false end
function G.jobBand() return G.jobSample or ns.warbandOf(db, me) end
function G.jobLead(w) return w ~= nil and ns.sameName(w.leader, me) end
function G.jobDraw()
    if G.drawTracker then pcall(G.drawTracker, "warband") end
    if G.nav and G.nav.view == "battlegrounds" and frame:IsShown() then pcall(refresh) end
end
function G.jobMine()
    assert(G.jobsOn(), "Battleground jobs are off in Settings, Feature switches")
    local w = assert(ns.warbandOf(db, me), "Join or start a warband first")
    assert(G.jobLead(w), "Only the warband's leader gives jobs")
    return w
end
function G.jobGive(name, text)
    local w = G.jobMine()
    local who, job = ns.giveJob(w, me, name, text)
    G.jobFor = nil
    G.jobDraw()
    return job and (who .. ": " .. job .. ". Press Send jobs when all are set") or who .. " has no job"
end
function G.jobSend()
    local w = G.jobMine()
    assert(G.practiceOpen() or not G.instanceKind(), "Send jobs before the match. Guild messages wait in here")
    assert(ns.jobCount(w) > 0, "Give a job first")
    local to, n = {}, 0
    for _, m in ipairs(w.members) do if not ns.sameName(m.name, me) then to[m.name] = true; n = n + 1 end end
    if n > 0 then assert(courier, "Not ready yet. Try again in a moment.") end
    w.jobsAt = math.max((w.jobsAt or 0) + 1, time())
    if n > 0 then courier.post(ns.buildJobs(me, w, w.jobsAt), to, "Battleground jobs") end
    w.jobsSent, w.did, w.played = ns.jobKey(w), nil, nil
    G.jobDraw()
    return ("Jobs sent to %d member%s"):format(n, n == 1 and "" or "s")
end
-- Only that member is told, and only of a tick. There is no mark for a job not done.
function G.jobDid(name)
    local w = G.jobMine()
    assert(w.played, "Tick jobs after the match")
    assert(G.practiceOpen() or not G.instanceKind(), "Guild messages wait in here. Tick them outside")
    assert(ns.jobOf(w, name), name .. " had no job")
    if not ns.sameName(name, me) then assert(courier, "Not ready yet. Try again in a moment.") end
    local k = ns.shortName(name):lower()
    w.did = w.did or {}
    w.did[k] = not w.did[k] or nil
    w.didAt = math.max((w.didAt or 0) + 1, time())
    if not ns.sameName(name, me) then courier.post(ns.buildDid(me, w, name, w.did[k], w.didAt), {[name] = true}, "Battleground job") end
    G.jobDraw()
    return w.did[k] and (name .. " did their job. Only they are told") or name .. " is no longer ticked"
end
function G.jobSave(name)
    local w = G.jobMine()
    local l = ns.saveJobs(db, w, name and name ~= "" and name or w.name)
    G.jobDraw()
    return ("%s is saved with %s"):format(l.name, ns.plural(#l.jobs, "job"))
end
function G.jobFind(name)
    for i, l in ipairs(ns.jobLists(db)) do if l.name:lower() == tostring(name):lower() then return l, i end end
    error("No saved list is named " .. tostring(name))
end
function G.jobUse(name)
    local w = G.jobMine()
    local n, left = ns.useJobs(w, me, (G.jobFind(name)))
    G.jobDraw()
    return ("%s given%s. Press Send jobs"):format(ns.plural(n, "job"), left > 0 and (", %d left over"):format(left) or "")
end
function G.jobDrop(name)
    local l, i = G.jobFind(name)
    table.remove(ns.jobLists(db), i)
    G.jobDraw()
    return l.name .. " is removed"
end
function G.onJobs(kind, what)
    if not G.jobsOn() then return end
    if kind == "warband-jobs" and what ~= "" then G.alert("bgjob", "Your job in the battleground: " .. what)
    elseif kind == "warband-did" and what == true then G.alert("bgjobdone", "Your warband's leader says you did your job") end
    G.jobDraw()
end
-- The match is over when you leave the battleground you entered with your band.
function G.jobTick()
    if not G.jobsOn() then return end
    local w = ns.warbandOf(db, me)
    if not (w and w.jobs and next(w.jobs)) then return end
    if G.instanceKind() == "pvp" then w.inMatch = true
    elseif w.inMatch then
        w.inMatch, w.played = nil, true
        if G.jobLead(w) then G.alert("bgjobtick", "Match over. You may tick who did their job on Battlegrounds") end
        G.jobDraw()
    end
end
function G.warbandCount(w)
    local n, seen = 0, {}
    for _, m in ipairs(w and w.members or {}) do
        local id = ns.shortName(m.name):lower()
        if not seen[id] then seen[id], n = true, n + 1 end
    end
    return n
end
-- The Warband tracker: your job first, then the others.
function G.jobTrack(out, max)
    local w = G.jobsOn() and G.jobBand()
    if not (w and w.jobs and next(w.jobs)) then return false end
    local mine = ns.jobOf(w, me)
    if mine then out[#out+1] = {"Your job: " .. mine .. (w.did and w.did[ns.shortName(me):lower()] and ". Done" or ""), "gold"} end
    if G.jobLead(w) and w.jobsSent ~= ns.jobKey(w) and not w.played then out[#out+1] = {"Jobs are not sent yet", "red", "send", "Send"} end
    for _, r in ipairs(ns.jobRows(w)) do
        if #out >= max then break end
        if not ns.sameName(r.name, me) then
            local tick = G.jobLead(w) and w.played and r.job and not r.did
            out[#out+1] = {r.name .. ": " .. (r.job or "no job") .. (G.jobLead(w) and r.did and ". Done" or ""), nil, tick and ("did:" .. r.name) or nil, tick and "Did it" or nil}
        end
    end
    return true
end
function G.jobLine(what)
    local kind, name = tostring(what):match("^(%a+):?(.*)$")
    if kind == "send" then return G.jobSend() end
    if kind == "did" then return G.jobDid(name) end
    return G.likelyTell()
end
-- The Battlegrounds screen: the leader's list.
function G.jobScreen(rows, go)
    local w = G.jobsOn() and G.jobBand()
    if G.wbName and G.wbName.label then G.wbName.label:SetText(w and G.jobFor and "Job" or "Name") end
    if not w then return end
    local function put(line, fn)
        line = safeText(line)
        rows[#rows+1] = "\226\128\162 " .. line
        go[line] = function() status:SetText(safeText(fn())); refresh() end
    end
    if not G.jobLead(w) then
        if not (w.jobs and next(w.jobs)) then return end
        rows[#rows+1] = "Jobs for " .. safeText(w.name) .. ":"
        for _, r in ipairs(ns.jobRows(w)) do if r.job then rows[#rows+1] = "  " .. safeText(r.name .. ": " .. r.job) end end
        rows[#rows+1] = ""
        return
    end
    rows[#rows+1] = w.played and "Jobs (select who did theirs):" or "Jobs (select a member):"
    for _, r in ipairs(ns.jobRows(w)) do
        if w.played then
            if r.job then put((r.did and "[x] " or "[  ] ") .. r.name .. ": " .. r.job, function() return G.jobDid(r.name) end) end
        else
            put(r.name .. ": " .. (r.job or "no job"), function() G.jobFor = G.jobFor ~= r.name and r.name or nil; return "Pick a job for " .. r.name end)
            if G.jobFor == r.name then
                for _, j in ipairs(ns.jobsFor(w.bg)) do put(j .. ", for " .. r.name, function() return G.jobGive(r.name, j) end) end
                put("Give the job typed in the Job box below", function()
                    local text = G.wbName:GetText()
                    assert(text and text:match("%S"), "Type the job in the Job box first")
                    G.wbName:SetText("")
                    return G.jobGive(r.name, text)
                end)
                if r.job then put("Take the job back from " .. r.name, function() return G.jobGive(r.name, "") end) end
            end
        end
    end
    if w.played then put("Give jobs for the next match", function() w.played, w.did, w.jobsSent = nil, nil, nil; G.jobDraw(); return "Jobs are open again" end)
    elseif ns.jobCount(w) > 0 then
        if w.jobsSent ~= ns.jobKey(w) then put("Send jobs now, before the match", G.jobSend) else rows[#rows+1] = "  Jobs sent. Check Battlegrounds for assignments" end
        put("Save these jobs as " .. w.name, function() return G.jobSave() end)
    end
    if not w.played then for _, l in ipairs(ns.jobLists(db)) do put(("Use saved jobs: %s, %s"):format(l.name, ns.plural(#l.jobs, "job")), function() return G.jobUse(l.name) end) end end
    rows[#rows+1] = ""
end
-- /bl jobs, /bl jobs send, save NAME, use NAME, remove NAME. /bl job Morth Guard our flag.
function G.jobsCmd(rest)
    local word, arg = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    word = word:lower()
    if word == "send" then return G.jobSend() elseif word == "save" then return G.jobSave(arg) elseif word == "use" then return G.jobUse(arg)
    elseif word == "remove" then return G.jobDrop(arg) elseif word == "did" then return G.jobDid(arg) end
    local w = assert(G.jobsOn() and ns.warbandOf(db, me), "Join or start a warband first")
    for _, r in ipairs(ns.jobRows(w)) do print("|cffbb9a6eBlack Ledger:|r " .. r.name .. ": " .. (r.job or "no job") .. ".") end
    return "Jobs for " .. w.name
end
function G.jobCmd(rest)
    local trimmed = tostring(rest or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local name, text = trimmed:match("^([^:]+):%s*(.-)$")
    if name then
        name = name:gsub("%s+$", "")
    else
        local w = ns.warbandOf(db, me)
        local lowT = trimmed:lower()
        local bestLen = 0
        for _, m in ipairs(w and w.members or {}) do
            local ml = tostring(m.name or ""):lower()
            if #ml > bestLen and lowT:sub(1, #ml) == ml then
                local nextCh = trimmed:sub(#ml + 1, #ml + 1)
                if nextCh == "" or nextCh:match("%s") then
                    bestLen = #ml
                    name = m.name
                    text = trimmed:sub(#ml + 1):gsub("^%s+", "")
                end
            end
        end
        if not name then
            name, text = trimmed:match("^(%S+)%s*(.-)$")
        end
    end
    assert(name and name ~= "", "Type a name and a job, like /bl job Morth Guard our flag")
    return G.jobGive(name, text)
end
-- Practice: give jobs in a band of two, tick them after the match, then be the member who is told.
function G.practiceJobs()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.jobsOn() then return false, "Battleground jobs or Warbands is off in Settings, Feature switches." end
    if P.jobWho ~= P.as.name then P.jobWho, P.jobStep = P.as.name, 0 end
    P.jobStep = (P.jobStep or 0) % #ns.PRACTICE_JOBS + 1
    local step, mate, now, line = ns.PRACTICE_JOBS[P.jobStep], ns.practiceMate(P.as.name), time(), nil
    local function band(leader, other)
        local w = {id = "WB-practice-" .. leader:lower(), leader = leader, name = "Night Fangs", bg = "Warsong Gulch", size = 10, startsAt = 0, at = now,
            members = {{name = leader, role = "Damage"}, {name = other, role = "Healer"}}, waiting = {}, record = {won = 0, lost = 0}, open = true}
        db.warbands = {[w.id] = w}
        return w
    end
    if step == "give" then
        band(me, mate)
        G.jobFor = mate
        line = ("you lead Night Fangs with %s. On Battlegrounds pick a job for each, then Send jobs"):format(mate)
    elseif step == "after" then
        local w = ns.warbandOf(db, me)
        if not (w and G.jobLead(w)) then w = band(me, mate) end
        if ns.jobCount(w) == 0 then ns.giveJob(w, me, mate, "Heal the carrier"); ns.giveJob(w, me, me, "Guard our flag") end
        w.jobsSent, w.inMatch = ns.jobKey(w), true
        G.jobTick()
        line = "the match is over. Tick who did their job. Only they are told"
    elseif step == "told" then
        local w = band(mate, me)
        ns.giveJob(w, mate, me, "Carry the flag"); ns.giveJob(w, mate, mate, "Escort the carrier")
        G.onJobs(ns.receiveJobs(db, ns.decode(ns.buildJobs(mate, w, now)), mate, me, roster))
        line = mate .. " gave you a job. See Battlegrounds or the Warband tracker when shown"
    else
        local w = ns.warbandOf(db, me)
        if not w or G.jobLead(w) then w = band(mate, me); ns.giveJob(w, mate, me, "Carry the flag") end
        G.onJobs(ns.receiveJobs(db, ns.decode(ns.buildDid(mate, w, me, true, now + 1)), mate, me, roster))
        line = mate .. " ticked your job. Nobody else sees it"
    end
    G.jobDraw()
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.jobStep, #ns.PRACTICE_JOBS, line) .. (P.jobStep < #ns.PRACTICE_JOBS and " Next: /bl practice jobs" or ""))
end

-- Bring me there (0.150.0, Bringme.lua). On your event in the Calendar and on the Same layer tracker. ------------------------
function G.bmOn() return db and db.ui and me and G.featureOn("bringme") or false end
function G.bmDraw()
    if G.drawTracker then pcall(G.drawTracker, "samelayer") end
    if G.nav and G.nav.view == "calendar" and frame:IsShown() then pcall(refresh) end
end
function G.bmMinutes(e)
    local b = db.guildBattles and db.guildBattles[tostring(e.id):match("^EV%-(.+)$") or ""]
    if b then return b.minutes end
    -- A guild hunt and a contest have their own end.
    return tonumber(e.from) and tonumber(e.to) and (e.to - e.from) / 60 or nil
end
function G.bmIsOn(e) return ns.eventOn(e, G.realmNow(), e and G.bmMinutes(e)) end
-- The event being held now: the one you signed up for first, else the first to start.
function G.bmEvent()
    local best
    for id, e in pairs(db.events or {}) do
        if G.bmIsOn(e) then
            local s = db.signups and db.signups[id] and db.signups[id][tostring(me):lower()]
            local rank = (s and s.status == "Coming" and "0" or "1") .. (e.from and "1" or "0") .. e.startsAt .. id   -- a long hunt never hides a meeting
            if not best or rank < best.rank then best = {rank = rank, e = e} end
        end
    end
    return best and best.e or nil
end
-- Are you there? By the place it names, or because you said so.
function G.bmThere(e)
    if G.instanceKind() or not e then return false end
    if ns.bringBook(db).here[e.id] then return true end
    return ns.placeMatches(e.place, G.zoneName(), G.readableOr(_G.GetSubZoneText and _G.GetSubZoneText()) or "")
end
function G.bmHere(e)
    e = assert(e or G.bmEvent(), "No guild event is on now")
    local h = ns.bringBook(db).here
    h[e.id] = not h[e.id] or nil
    G.bmDraw()
    return h[e.id] and "You are at " .. e.title .. ". Members can ask you for an invite" or "You are no longer marked as there"
end
-- Can you invite one more? "full" means the group has no room. nil means the game lets only your leader invite.
function G.bmRoom()
    local n = G.groupSize()
    if n >= ((IsInRaid and IsInRaid()) and 40 or 5) then return "full" end
    if n > 1 and not G.practice then
        local lead = G.readableOr(UnitIsGroupLeader and UnitIsGroupLeader("player")) or G.readableOr(_G.UnitIsGroupAssistant and _G.UnitIsGroupAssistant("player"))
        if not lead then return nil end
    end
    return "room"
end
function G.bmAsk(e)
    assert(G.bmOn(), "Bring me there is off in Settings, Feature switches")
    e = assert(e or G.bmEvent(), "No guild event is on now")
    assert(G.bmIsOn(e), "That event is not on now")
    assert(G.practiceOpen() or not G.instanceKind(), "Guild messages wait in here. Go outside first")
    assert(G.practice or G.groupSize() <= 1, "Leave your group first, then you can be invited")
    local b, now = ns.bringBook(db), G.serverNow()
    assert(not (b.mine and now - b.mine.at < ns.BRING_GAP), "You asked a moment ago")
    assert(courier and (G.practice or G.guildOK()), G.guildWhy())
    b.mine = {event = e.id, at = now, full = {}}
    courier.broadcast(ns.buildBring(me, "ask", e.id, now))
    G.bmDraw()
    return "Asked those already at " .. e.title .. " for an invite"
end
function G.bmStop()
    local b = ns.bringBook(db)
    assert(b.mine, "You asked nobody")
    if b.mine.layer then G.bmReply("stop", {event = "", layer = b.mine.layer, by = b.mine.who, at = b.mine.at}) end
    local layer = b.mine.layer
    b.mine = nil
    if not layer and courier then courier.broadcast(ns.buildBring(me, "stop", "", G.serverNow())) end
    G.bmDraw()
    return "You stopped asking"
end
-- Your click sends the invite and tells everyone it is answered.
function G.bmInvite(name)
    local a = assert(ns.bringBook(db).asks[tostring(name or ""):lower()], "That ask is over")
    assert(not a.answered, (a.answered or "Someone") .. " already sent the invite")
    local room = G.bmRoom()
    if room == "full" then
        a.said = true
        G.bmReply("full", a)
        G.askDone("bringme"); G.bmDraw()
        return "Your group is full. " .. a.by .. (a.layer and " is told" or " is told, and the others are asked")
    end
    assert(room, "Only your group's leader can invite")
    local msg = G.practice and ("In the real game this invites " .. a.by) or G.questInvite(a.by)
    a.answered, a.when = ns.shortName(me), G.serverNow()
    G.bmReply("sent", a)
    G.askDone("bringme"); G.bmDraw()
    return msg
end
function G.bmIgnore(name)
    ns.bringBook(db).asks[tostring(name or ""):lower()] = nil
    G.askDone("bringme"); G.bmDraw()
    return "Ignored. Nobody is told"
end
function G.bmAskable(on)
    if on == nil then on = db.ui.bringOff == true end
    db.ui.bringOff = not on or nil
    if db.ui.bringOff then G.askDone("bringme") end
    G.bmDraw()
    return on and "Members can ask you for an invite at events" or "You are not asked for invites at events"
end
function G.onBring(r)
    if type(r) ~= "table" or not (G.bmOn() or G.glOn()) then return end
    local b = ns.bringBook(db)
    if G.glHeard(r, b) then G.bmDraw() return end
    if (r.kind == "stop" or (r.kind == "sent" and not r.mine)) and G.glOn() then G.askDone("bringme"); G.bmDraw(); return end
    local layer = r.mine and b.mine and b.mine.layer
    if not (layer and G.glOn() or G.bmOn()) then return end
    if r.kind == "ask" and not ns.sameName(r.by, me) then
        local a, e = b.asks[r.by:lower()], db.events and db.events[r.event]
        local room = e and not db.ui.bringOff and G.bmThere(e) and G.bmRoom()
        if not room then b.asks[r.by:lower()] = nil
        elseif room == "full" then
            -- No room here: say so at once, so they know the others are asked.
            b.asks[r.by:lower()] = nil
            courier.broadcast(ns.buildBring(me, "full", r.event, G.serverNow(), a.by, a.at))
        else
            local line = ("%s asks to be brought to %s"):format(r.by, e.title)
            G.alert("bringask", line .. ". The Same layer tracker has Invite", {subject = "bring" .. r.by})
            G.askOne({key = "bringme", title = "Bring me there", line = line, buttons = {{"Invite", function() return G.bmInvite(r.by) end},
                {"Not now", function() return G.bmIgnore(r.by) end}, {"Never ask me", function() return G.bmAskable(false) end}}})
        end
    elseif r.kind == "sent" and r.mine then G.alert(layer and "layeranswer" or "bringsent", r.by .. " sent you an invite. Accept it in the game's box", {subject = r.by})
    elseif r.kind == "full" then G.alert(layer and "layeranswer" or "bringfull", ns.bringLine(b.mine), {subject = r.by})
    elseif r.kind == "sent" or r.kind == "stop" then G.askDone("bringme") end
    G.bmDraw()
end
-- Rows for the Same layer tracker.
function G.bmRows()
    if G.bmSample then return G.bmSample end
    if not (G.bmOn() or G.glOn()) or G.instanceKind() then return {} end
    local out, b = {}, ns.bringBook(db)
    for _, a in pairs(b.asks) do
        if a.answered then out[#out+1] = {("%s: answered by %s"):format(a.by, a.answered)}
        else out[#out+1] = {a.by .. (a.layer and " asks to come to your layer" or " asks for an invite"), "gold", "invite:" .. a.by, "Invite"} end
    end
    local e = G.bmOn() and G.bmEvent() or nil
    if b.mine then
        out[#out+1] = {ns.bringLine(b.mine), b.mine.sent and "gold" or nil, "stop:", b.mine.sent and "Clear" or "Stop"}
        if not b.mine.sent and not b.mine.layer and next(b.mine.full) and G.serverNow() - b.mine.at >= ns.BRING_GAP then out[#out+1] = {"Ask the others again", nil, "ask:", "Ask"} end
    elseif e and G.groupSize() <= 1 and not ns.sameName(e.organizer, me) then
        out[#out+1] = {e.title .. " is on now", "gold", "ask:", "Bring me"}
    end
    return out
end
function G.bmLine(what)
    local kind, name = tostring(what):match("^(%a+):?(.*)$")
    local fn = ({invite = G.bmInvite, stop = G.bmStop, ignore = G.bmIgnore, ask = function() return G.bmAsk() end})[kind]
    assert(fn, "Nothing to do here")
    return fn(name)
end
function G.bmTick()
    if not (G.bmOn() or G.glOn()) then return end
    local b = ns.bringBook(db)
    if next(b.asks) or b.mine then ns.bringTrim(db, G.serverNow()); if G.drawTracker then pcall(G.drawTracker, "samelayer") end end
    for id in pairs(b.here) do if not G.bmIsOn(db.events and db.events[id]) then b.here[id] = nil end end
end
-- /bl bringme asks. here, stop, off and on do what they say. invite NAME answers an ask.
function G.bmCmd(rest)
    local word, arg = tostring(rest or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if word == "here" then return G.bmHere() elseif word == "stop" then return G.bmStop() elseif word == "off" then return G.bmAskable(false) elseif word == "on" then return G.bmAskable(true)
    elseif word == "invite" then return G.bmInvite(arg) end
    return G.bmAsk()
end
-- Practice: ask, hear a group is full, get the invite, then be the one who is asked, twice.
function G.practiceBring()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.bmOn() then return false, "Bring me there is off in Settings, Feature switches." end
    if P.bringWho ~= P.as.name then P.bringWho, P.bringStep = P.as.name, 0 end
    P.bringStep = (P.bringStep or 0) % #ns.PRACTICE_BRING + 1
    local step, mate, now = ns.PRACTICE_BRING[P.bringStep], ns.practiceMate(P.as.name), G.serverNow()
    local other = mate == "Bonewick" and "Mournel" or "Bonewick"
    if ns.sameName(other, me) then other = "Mournel" end
    local b, line = ns.bringBook(db), nil
    local id = "EV-practice-ritual"
    if not (db.events and db.events[id] and G.bmIsOn(db.events[id])) then
        local json = ns.buildEvent({id = id, organizer = mate, kind = "Other", place = "Deathknell", title = "Ritual at Deathknell", startsAt = G.realmNow(), size = 10, notes = "Practice"})
        ns.receiveCalendar(db, json, ns.decode(json), mate, me, roster)
    end
    local function hear(who, kind, to, ask, late) G.onBring(select(2, ns.receiveBring(db, ns.decode(ns.buildBring(who, kind, id, now + (late or 0), to, ask)), who, me, roster, now))) end
    local function mine() if not b.mine then b.mine = {event = id, at = now, full = {}} end return b.mine.at end
    if step == "ask" then
        b.mine, b.asks = nil, {}
        line = "Ritual at Deathknell is on now. Press Bring me there on the Calendar or the Same layer tracker"
    elseif step == "full" then
        hear(other, "full", me, mine())
        line = other .. "'s group is full, so the others are asked"
    elseif step == "sent" then
        hear(mate, "sent", me, mine())
        line = mate .. " clicked Invite. You accept it in the game's own box"
    elseif step == "asked" then
        b.mine, b.here[id] = nil, true
        hear(other, "ask")
        line = "now you are there, and " .. other .. " asks you. Press Invite, Not now or Never ask me"
    else
        b.here[id] = true
        if not b.asks[other:lower()] or b.asks[other:lower()].answered then hear(other, "ask") end
        hear(mate, "sent", other, b.asks[other:lower()] and b.asks[other:lower()].at or 0)
        line = mate .. " was first. You see it was answered"
    end
    G.bmDraw()
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.bringStep, #ns.PRACTICE_BRING, line) .. (P.bringStep < #ns.PRACTICE_BRING and " Next: /bl practice bringme" or ""))
end

-- Leader calls (0.151.0, Calls.lua). The Leader calls tracker has the buttons, and the call itself shows large on the screen. ---
function G.leadOn() return db and me and G.featureOn("leadcalls") or false end
function G.leadBook()
    G.lead = G.lead or {shows = 0}
    return G.lead               -- last: when the last call was given. allow: the leader's word on assistants, and whose word it is
end
function G.leadClosed() return (G.practice and G.practice.callInside) or G.instanceKind() ~= nil end
-- "leader", "assistant" or nil. A name the game hides counts as neither.
function G.leadRole(unit)
    if G.leadSample then return "leader" end
    if G.practice then return unit == "player" and (G.practice.callRole or nil) or nil end
    if not G.groupChannel() then return nil end
    if UnitIsGroupLeader and G.readableOr(UnitIsGroupLeader(unit)) then return "leader" end
    if _G.UnitIsGroupAssistant and G.readableOr(_G.UnitIsGroupAssistant(unit)) then return "assistant" end
    return nil
end
function G.leadUnit(name)
    local raid = IsInRaid and IsInRaid()
    for i = 1, raid and 40 or 4 do
        local unit = (raid and "raid" or "party") .. i
        local n = UnitName and UnitName(unit)
        if G.readable(n) and n and ns.sameName(ns.shortName(n), ns.shortName(name)) then return unit end
    end
    return nil
end
function G.leadAllowed()
    if G.practice then return true end
    if G.leadRole("player") == "leader" then return ns.callConf(db.ui).allow == true end
    local a = G.leadBook().allow
    local unit = a and G.leadUnit(a.by)
    return a ~= nil and a.on == true and unit ~= nil and G.leadRole(unit) == "leader"
end
function G.leadMay() return G.leadOn() and ns.callMay(G.leadRole("player"), G.leadAllowed()) end
function G.leadDraw() if G.drawTracker then pcall(G.drawTracker, "leadcalls") end end

function G.leadMake(name)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(false)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.text = f:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge")
    return f
end
-- down: so many lines lower than a call. tint: the color of a kind that is no leader call.
function G.leadPaint(f, kind, text, down, tint)
    local c = ns.callConf(db.ui)
    local size = ns.pickOf(ns.CALL_SIZES, c.size) or ns.CALL_SIZES[2]
    local place = ns.pickOf(ns.CALL_PLACES, c.place) or ns.CALL_PLACES[2]
    local screenW = tonumber(UIParent and UIParent.GetWidth and UIParent:GetWidth()) or 1024
    local maxTextW = math.max(160, math.min(900, math.floor(screenW - size.px * 2 - 24)))
    f:SetSize(math.min(900, math.max(200, math.floor(screenW - 16))), size.px * 1.5)
    f:ClearAllPoints()
    f:SetPoint(place.point, UIParent, place.point, 0, place.y - (down or 0) * size.px * 1.6)
    f.text:ClearAllPoints()
    f.text:SetPoint("CENTER", f, "CENTER", size.px * .75, 0)
    f.text:SetFont((G.fontFiles()) or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size.px, "OUTLINE")
    if f.text.SetJustifyH then f.text:SetJustifyH("CENTER") end
    if f.text.SetWordWrap then f.text:SetWordWrap(true) end
    local key = c.color == "call" and (ns.CALL_BY[kind] and ns.CALL_BY[kind].color or tint or "bone") or c.color
    local rgb = (ns.pickOf(ns.ALERT_COLORS, key) or ns.ALERT_COLORS[2]).rgb or ns.ALERT_COLORS[2].rgb
    f.text:SetTextColor(rgb[1], rgb[2], rgb[3])
    f.text:SetWidth(0)
    f.text:SetText(ns.streamText(safeText(text)))
    local rawW = tonumber(f.text.GetUnboundedStringWidth and f.text:GetUnboundedStringWidth()) or tonumber(f.text.GetStringWidth and f.text:GetStringWidth()) or 0
    if rawW > maxTextW or rawW == 0 then
        f.text:SetWidth(maxTextW)
    else
        f.text:SetWidth(math.ceil(rawW) + 4)
    end
    local textH = tonumber(f.text.GetStringHeight and f.text:GetStringHeight()) or 0
    f:SetHeight(math.max(size.px * 1.5, textH + 8))
    f.icon:SetSize(size.px * 1.25, size.px * 1.25)
    f.icon:ClearAllPoints()
    f.icon:SetPoint("RIGHT", f.text, "LEFT", -size.px * .3, 0)
    f.icon:SetTexture(ns.callIcon(kind))
end
-- The call on the screen: icon and words, never color alone. A new one takes its place, and each fades by itself.
function G.leadShow(kind, text)
    local c, b, f = ns.callConf(db.ui), G.leadBook(), G.leadFrame
    f = f or G.leadMake("UDLBlackLedgerLeaderCall")
    G.leadFrame = f
    G.leadPaint(f, kind, text)
    f:SetAlpha(1)
    f:Show()
    b.shows = b.shows + 1
    local mine = b.shows
    local function at(secs, fn) if C_Timer and C_Timer.After then C_Timer.After(secs, function() if b.shows == mine then fn() end end) end end
    at(c.secs - .6, function() f:SetAlpha(.6) end)
    at(c.secs - .3, function() f:SetAlpha(.3) end)
    at(c.secs, function() f:Hide() end)
end

function G.leadCall(n)
    assert(G.leadOn(), "Leader calls are off in Settings, Feature switches")
    assert(not G.leadClosed(), "Leader calls work in the open world only. Group messages wait in here")
    local call
    local low = tostring(n or ""):lower()
    for _, c in ipairs(ns.callList(db.ui)) do
        if c.n == tonumber(n) or c.kind == low or c.text:lower():gsub("%s", "") == low:gsub("%s", "") then call = call or c end
    end
    assert(call, "No such call. Type /bl call for the list")
    assert(G.leadSample or G.practice or G.groupChannel(), "Join a group first")
    local role = G.leadRole("player")
    assert(role, "Only the group's leader gives calls")
    assert(ns.callMay(role, G.leadAllowed()), "Your leader has not let assistants call")
    local b, now, clock = G.leadBook(), G.serverNow(), GetTime and GetTime() or time()
    assert(not b.clock or clock - b.clock >= ns.CALL_GAP, "One call every " .. ns.CALL_GAP .. " seconds")
    if not (G.leadSample or G.practice) then
        local sent, why = G.groupSend(ns.callText(call.kind, call.text, now))
        assert(sent, "Not sent: " .. tostring(why))
    end
    b.clock, b.last, b.mine = clock, now, {text = call.text, at = now}
    G.leadShow(call.kind, call.text)
    G.alert("leadercall", call.text, {force = false})
    G.leadDraw()
    return "Called: " .. call.text
end
-- For members without the Black Ledger. Always a click of its own.
function G.leadPost()
    local b = G.leadBook()
    local m = b.mine
    assert(ns.callConf(db.ui).post, "Turn on Offer each call in group chat in Settings first")
    assert(m and G.serverNow() - m.at <= ns.CALL_POST, "Give a call first")
    b.mine = nil
    if G.practice or G.leadSample then
        print("|cffbb9a6ePractice group chat:|r " .. m.text .. "!")
    else
        local channel = assert(G.groupChannel(), "You are not in a group")
        G.chatLine(m.text .. "!", channel)
    end
    G.leadDraw()
    return "Posted in group chat"
end
-- A call or the leader's word on assistants, heard from the group.
function G.leadHeard(rec, sender)
    if not G.leadOn() or G.instanceKind() or ns.sameName(ns.shortName(sender), ns.shortName(me)) then return false end
    if not G.inGuild(ns.shortName(sender)) then return false end
    local unit, b = G.leadUnit(sender), G.leadBook()
    local role = unit and G.leadRole(unit)
    if rec.allow ~= nil then
        if role ~= "leader" then return false end
        b.allow = {by = ns.shortName(sender), on = rec.allow}
        G.leadDraw()
        return true
    end
    if not ns.callMay(role, G.leadAllowed()) then return false end
    return G.leadTake(rec, sender)
end
function G.leadTake(rec, sender)
    local b = G.leadBook()
    if not ns.callTake(rec, b.last, G.serverNow()) then return false end
    b.last, b.clock, b.from = rec.at, GetTime and GetTime() or time(), ns.shortName(sender)
    G.leadShow(rec.kind, rec.text)
    G.alert("leadercall", ns.shortName(sender) .. ": " .. rec.text)
    return true
end
-- The leader's addon tells the raid when assistants may call, again when someone joins, and when it is taken back.
function G.leadTick()
    if not G.leadOn() or G.practice or G.leadClosed() or not (IsInRaid and IsInRaid()) or G.leadRole("player") ~= "leader" then return end
    local b, on = G.leadBook(), ns.callConf(db.ui).allow == true
    local key = (on and "on " or "off ") .. G.groupSize()
    if b.told == key or (not on and not (b.told or ""):find("^on")) or time() - (b.toldAt or 0) < 5 then return end
    if G.groupSend(ns.callAllowText(on)) then b.told, b.toldAt = key, time() end
end
function G.leadRows()
    if not (G.leadSample or G.leadMay()) then return {} end
    local out, b = {}, G.leadBook()
    if G.leadClosed() then
        out[1] = {"Messages wait in here", "red"}
        for _, c in ipairs(ns.callList(db.ui)) do out[#out+1] = {c.text, nil, "closed:", "Outside only"} end
        return out
    end
    for _, c in ipairs(ns.callList(db.ui)) do out[#out+1] = {c.text, nil, "call:" .. c.n, "Call"} end
    if b.mine and ns.callConf(db.ui).post and G.serverNow() - b.mine.at <= ns.CALL_POST then
        out[#out+1] = {"Say " .. b.mine.text .. " in chat", "gold", "post:", "Post"}
    end
    return out
end
function G.leadLine(what)
    local kind, n = tostring(what):match("^(%a+):(.*)$")
    if kind == "post" then return G.leadPost() end
    if kind == "closed" then error("Leader calls work in the open world only. Group messages wait in here") end
    return G.leadCall(tonumber(n))
end
-- /bl call and a call's name or number. own 1 to 4 and words, icon 1 to 4, assistants, post.
function G.leadCmd(rest)
    rest = tostring(rest or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local word, more = rest:match("^(%S*)%s*(.*)$")
    word = word:lower()
    local c = ns.callConf(db.ui)
    if word == "" then
        for _, l in ipairs(ns.callList(db.ui)) do print(("|cffbb9a6eBlack Ledger:|r %d %s"):format(l.n, l.text)) end
        return "Type /bl call and a name or number, or set a key in the game's Options, Keybindings, The Black Ledger"
    end
    if word == "own" then
        local i, text = more:match("^(%d+)%s*(.*)$")
        local o = ns.callSetOwn(db.ui, i, text)
        G.saveShared(); G.leadDraw(); if G.refreshSettings then pcall(G.refreshSettings) end
        return o and ("Your call %s is %s"):format(i, o.text) or ("Your call %s is empty"):format(i)
    end
    if word == "assistants" then c.allow = not c.allow or nil; G.saveShared(); G.leadDraw(); return c.allow and "Raid assistants may call" or "Only you call" end
    if word == "post" then
        if G.leadBook().mine and c.post then return G.leadPost() end
        c.post = not c.post or nil
        G.saveShared(); G.leadDraw()
        return c.post and "After each call the tracker offers to post it in group chat" or "Calls are not offered for chat"
    end
    return G.leadCall(tonumber(word) or rest)
end
function G.leadSettings()
    local function conf() return ns.callConf(db.ui) end
    G.settingRow("Leader calls", true)
    G.settingChoice("Call text size", "Large", function() conf().size = ns.nextPick(ns.CALL_SIZES, conf().size) end,
        function() return "How large a call shows", (ns.pickOf(ns.CALL_SIZES, conf().size) or ns.CALL_SIZES[1]).name end)
    G.settingChoice("Call place", "Upper middle", function() conf().place = ns.nextPick(ns.CALL_PLACES, conf().place) end,
        function() return "Where a call shows", (ns.pickOf(ns.CALL_PLACES, conf().place) or ns.CALL_PLACES[1]).name end)
    G.settingChoice("Call time", "4 seconds", function() conf().secs = ns.cycleNext(ns.CALL_SECS, conf().secs) end,
        function() return "How long a call stays before it fades", conf().secs .. " seconds" end)
    G.settingChoice("Call color", "Each its own", function()
        local list = {{key = "call"}}
        for i = 2, #ns.ALERT_COLORS do list[#list+1] = ns.ALERT_COLORS[i] end
        conf().color = ns.nextPick(list, conf().color)
    end, function() return "The words' color. The icon and words always show", conf().color == "call" and "Each its own" or (ns.pickOf(ns.ALERT_COLORS, conf().color) or ns.ALERT_COLORS[1]).name end)
    G.settingChoice("Try a call", "Try a call", function() G.leadShow("attack", "Attack"); G.playSound(ns.alertSound(db.ui, "leadercall") or "horn") end,
        function() return "Its sound is set in the Alert center, Leader calls", "Try a call" end)
    G.settingChoice("Assistants may call", "No", function() conf().allow = not conf().allow or nil end,
        function() return "While you lead a raid, assistants may call too", G.switchWord(conf().allow) end)
    G.settingChoice("Offer each call in group chat", "No", function() conf().post = not conf().post or nil end,
        function() return "A Post button after each call, for members without the addon", G.switchWord(conf().post) end)
    -- Your own calls: a box each, and their icon.
    G.leadBoxes = {}
    for i = 1, ns.CALL_OWN do
        local label, row = G.settingRow("Your call " .. i)
        local host, first = G.settingHost(row)
        local box = CreateFrame("EditBox", "UDLBlackLedgerOwnCall" .. i, host, "InputBoxTemplate")
        box:SetSize(150, 20)
        box:SetAutoFocus(false)
        box:SetMaxLetters(ns.CALL_LETTERS)
        box:SetPoint("TOPLEFT", host, "TOPLEFT", 306, -8 - (row - first) * 30)
        local function save(fromEnter)
            local prev = conf().own[tostring(i)] and conf().own[tostring(i)].text or ""
            local ok, err = pcall(function()
                ns.callSetOwn(db.ui, i, box:GetText() or "")
                G.saveShared()
                G.leadDraw()
            end)
            if not ok then
                status:SetText(safeText(ns.plainError(err) or ""))
            else
                local cur = conf().own[tostring(i)] and conf().own[tostring(i)].text or ""
                if cur ~= prev or fromEnter then status:SetText("") end
            end
        end
        box:SetScript("OnEnterPressed", function(self) save(true); self:ClearFocus(); G.refreshSettings() end)
        box:SetScript("OnEscapePressed", function(self) self:ClearFocus(); G.refreshSettings() end)
        box:SetScript("OnEditFocusLost", function() save(false); G.refreshSettings() end)
        G.leadBoxes[i] = box
        local b = G.settingButton(row, 464, 94, "Skull", function()
            local o = conf().own[tostring(i)]
            assert(o, "Write the call and press Enter first")
            o.icon = o.icon % 8 + 1
        end)
        G.settingRefresh[#G.settingRefresh+1] = function()
            local o = conf().own[tostring(i)]
            label:SetText("Your call " .. i .. (o and ". Set its key in the game's Keybindings" or ". Write it and press Enter"))
            if not (box.HasFocus and box:HasFocus() == true) then box:SetText(o and o.text or "") end
            b:SetText(o and ns.RAID_MARKS[o.icon] or "Icon")
        end
    end
end

function G.practiceCalls()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.leadOn() then return false, "Leader calls are off in Settings, Feature switches." end
    -- 0.264.0: said in words. Before, this walk stopped with a Lua error inside a dungeon.
    if G.leadClosed() then return false, "Leader calls work in the open world only. Leave the dungeon first." end
    if P.callWho ~= P.as.name then P.callWho, P.callStep = P.as.name, 0 end
    P.callStep = (P.callStep or 0) % #ns.PRACTICE_CALLS + 1
    local step, mate, b, line = ns.PRACTICE_CALLS[P.callStep], ns.practiceMate(P.as.name), G.leadBook(), nil
    P.callInside = nil
    b.clock, b.last = nil, nil
    if step == "lead" then
        P.callRole = "leader"
        line = "you lead a practice group. Press Call beside Attack on the Leader calls tracker"
    elseif step == "replace" then
        G.leadCall(1); b.clock = nil; G.leadCall(2)
        line = "Attack, then Fall back took its place. Each fades by itself"
    elseif step == "assistant" then
        P.callRole = "assistant"
        line = "you are an assistant and your leader lets you call. Press Call beside Regroup"
    elseif step == "member" then
        P.callRole = nil
        G.leadTake({at = G.serverNow(), kind = "hide", text = "Hide"}, mate)
        line = mate .. " leads and called Hide. A member has no buttons"
    else
        P.callRole, P.callInside = "leader", true
        line = "you lead inside a battleground. The buttons say Outside only"
    end
    G.leadDraw()
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.callStep, #ns.PRACTICE_CALLS, line) .. (P.callStep < #ns.PRACTICE_CALLS and " Next: /bl practice calls" or ""))
end

-- Game tests of 0.151.0. The fight test waits for your next open world fight, sends one line and times it.
function G.fightTest()
    assert(G.featureOn("gametests"), "Game tests are off in Settings, Feature switches")
    assert(not G.practice, "This needs the real game. Type /bl practice end first")
    assert(not G.instanceKind(), "Do this one in the open world")
    assert(G.groupChannel(), "Join a group first")
    G.fightArmed = time()
    return "Ready. Fight anything within 10 minutes and the answer comes by itself"
end
function G.ftTick()
    if not G.fightArmed then return end
    if time() - G.fightArmed > 600 or G.practice then G.fightArmed = nil; return end
    if G.instanceKind() or not G.groupChannel() or not (UnitAffectingCombat and G.readableOr(UnitAffectingCombat("player"))) then return end
    G.fightArmed = nil
    G.groupTestSend("openfight")
end
-- Every currency number is looked at, a few hundred at a time.
function G.rankInfo(id)
    local get = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo
    if not (get and id) then return nil end
    local ok, info = pcall(get, id)
    if ok and type(info) == "table" and G.readable(info.name) and type(info.name) == "string" then return info end
    return nil
end
function G.rankFind()
    local id = tonumber(db.rankCurrency)
    if id and G.rankInfo(id) and ns.rankNamed(G.rankInfo(id).name) then return id end
    for i = 1, ns.RANK_IDS do
        local info = G.rankInfo(i)
        if info and ns.rankNamed(info.name) then db.rankCurrency = i; return i end
    end
    return nil
end
function G.rankTest()
    assert(G.featureOn("gametests"), "Game tests are off in Settings, Feature switches")
    assert(not G.practice, "This needs the real game. Type /bl practice end first")
    local function say(t) print("|cffbb9a6eBlack Ledger:|r " .. t .. ".") end
    local id = G.rankFind()
    local have, cap, kind
    if id then
        local info = G.rankInfo(id)
        have, cap, kind = ns.rankFrom(info)
        say(("%s, currency %d: %d of %s, %s"):format(info.name, id, have, cap and tostring(cap) or "no cap shown", kind == "week" and "each week" or kind == "season" and "season total" or "cap not readable"))
    else say("No currency is named Rank Points") end
    -- Anything else the game caps by the week, to compare with its own PvP window.
    local n = 0
    for i = 1, ns.RANK_IDS do
        local info = G.rankInfo(i)
        if info and i ~= id and (tonumber(info.maxWeeklyQuantity) or 0) > 0 and n < 5 then
            n = n + 1
            say(("Also capped each week: %s, currency %d, %d of %d"):format(info.name, i, tonumber(info.quantityEarnedThisWeek) or 0, info.maxWeeklyQuantity))
        end
    end
    local h, m = UnitHonor and G.readableOr(UnitHonor("player")), UnitHonorMax and G.readableOr(UnitHonorMax("player"))
    if tonumber(h) and tonumber(m) then say(("The honor bar: %d of %d"):format(h, m)) end
    G.gameNote("rankcap", cap ~= nil, cap)
    return cap and "Rank points and the cap were read. Compare them with the game's PvP window" or "The cap was not read. Copy these lines into Notes"
end

-- Debt of Mercy (0.153.0, Mercy.lua). On World PvP beside Kill on Sight, on nameplates and on the enemy's tooltip. ---------
function G.mercyOnNow() return db and me and G.featureOn("mercy") or false end
function G.mercyDraw() if G.nav and G.nav.view == "worldpvp" and frame:IsShown() then pcall(refresh) end end
function G.mercyGet(name)
    if not G.mercyOnNow() then return nil end
    return ns.mercyOn(db, name, G.serverNow(), G.today())
end
-- Spare the enemy in your target, for a reason.
function G.mercyGive(name, why, class)
    assert(G.mercyOnNow(), "Debt of Mercy is off in Settings, Feature switches")
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(G.practiceOpen() or not G.instanceKind(), "Open world only. Guild messages wait in here")
    assert(name, "Target an enemy player first")
    why = tostring(why or ""):gsub("^%s+", ""):gsub("%s+$", "")
    assert(why ~= "", "Add a reason")
    assert(#why <= ns.MERCY_REASON_MAX, ns.MERCY_REASON_MAX .. " letters at most")
    local now, k = G.serverNow(), ns.shortName(name):lower()
    local m = G.mercyGet(name)
    assert(not m, m and (m.name .. " is spared already, by " .. m.by) or "")
    local blocked = ns.mercyBlocked(db, name, now, G.today())
    assert(not blocked, ns.shortName(name) .. " " .. tostring(blocked) .. ", so nobody can spare them")
    assert(ns.mercyCount(db, me, now, k) < ns.MERCY_EACH, "You spare 3 enemies already. Take one back first")
    -- After an end, a new mark is always dated later.
    for _, e in ipairs({ns.mercyBook(db).ends[k] or false, ns.mercyBook(db).ends[k .. "|" .. ns.shortName(me):lower()] or false}) do if e then now = math.max(now, e.at + 1) end end
    local json = ns.buildMercy(me, ns.shortName(name), why, class, now)
    local kind, err = ns.receiveMercy(db, json, ns.decode(json), me, roster, now, G.today())
    assert(kind == "mercy", err or "Not saved")
    courier.broadcast(json)
    G.askDone("mercy")
    G.mercyDraw()
    return ns.shortName(name) .. " is spared for 1 day. " .. G.toldGuild()   -- 0.263.0: it waits inside a dungeon
end
-- The Spare button: the reason typed in the box, or a choice of three.
function G.mercyPress(text)
    assert(G.mercyOnNow(), "Debt of Mercy is off in Settings, Feature switches")
    local name, class = G.enemyIn("target")
    assert(name, "Target an enemy player first")
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text ~= "" then return G.mercyGive(name, text, class) end
    local blocked = ns.mercyBlocked(db, name, G.serverNow(), G.today())
    assert(not blocked, ns.shortName(name) .. " " .. tostring(blocked) .. ", so nobody can spare them")
    local buttons = {}
    for i, why in ipairs(ns.MERCY_REASONS) do buttons[i] = {why, function() return G.mercyGive(name, why, class) end} end
    if G.askOne({key = "mercy", title = "Debt of Mercy", line = "Spare " .. ns.shortName(name) .. " for 1 day. Why?", buttons = buttons}) then
        return "Choose why, or type a reason in the box and select Spare again"
    end
    return "Type a reason in the box, then select Spare again"
end
function G.mercyBack(name)
    assert(courier, "Not ready yet. Try again in a moment.")
    local m = assert(G.mercyGet(name), tostring(name) .. " is not spared")
    assert(ns.mercyMayEnd(m, me, myRank()), "Only " .. m.by .. ", Knights and Inner Council take this back")
    local json = ns.buildMercyEnd(me, m.name, math.max(G.serverNow(), m.at))
    ns.receiveMercy(db, json, ns.decode(json), me, roster, G.serverNow(), G.today())
    courier.broadcast(json)
    G.mercyDraw()
    return m.name .. " is no longer spared"
end
function G.onMercy(kind, m)
    if type(m) == "table" and G.mercyOnNow() and not ns.sameName(m.by, me) then
        if kind == "mercy" then G.alert("mercy", ("%s spares %s for 1 day: %s"):format(m.by, m.name, m.why), {subject = m.name})
        else G.alert("mercyover", ("%s took back the mercy on %s"):format(m.by, m.name), {subject = m.name}) end
    end
    G.mercyDraw()
end
-- A spared enemy killed a member: the mark is over at once.
function G.onMercyDeath(info)
    if info.db ~= db or not G.mercyOnNow() then return end
    G.alert("mercyover", ("%s killed %s. The mercy of %s is over"):format(info.name, info.victim, info.giver), {subject = info.name})
    G.mercyDraw()
end
function G.mercyTell()
    if not G.mercyOnNow() or not courier then return end
    for _, json in ipairs(ns.myMercyRecords(db, me, G.serverNow())) do courier.broadcast(json) end
end
-- World PvP: the list, each line with Take back for those who may.
function G.mercyRows()
    if not G.mercyOnNow() then return {} end
    local out, now = {"Spared:"}, G.serverNow()
    for _, m in ipairs(ns.mercyList(db, now, G.today())) do out[#out+1] = ("  %s, by %s: %s. %s"):format(safeText(m.name), safeText(m.by), safeText(m.why), ns.mercyLeft(m, now)) end
    if #out == 1 then out[2] = "  Nobody. Target an enemy player and select Spare." end
    out[#out+1] = ""
    return out
end
function G.mercyRowClick(text)
    if not G.mercyOnNow() then return nil end
    local name, by = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^%s*([^,]+), by ([^:]+): ")
    local m = name and G.mercyGet(name)
    if not m or not ns.sameName(m.by, by) or not ns.mercyMayEnd(m, me, myRank()) then return nil end
    return function()
        local ok, msg = pcall(G.mercyBack, m.name)
        status:SetText(safeText((tostring(msg):gsub("^.-:%d+: ", ""))))
    end, "Take back", "Ends this mercy for the whole guild"
end
function G.mercyCmd(rest)
    local word, name = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    if word:lower() == "back" then return G.mercyBack(name) end
    if word:lower() == "list" then
        assert(G.mercyOnNow(), "Debt of Mercy is off in Settings, Feature switches")
        for _, l in ipairs(G.mercyRows()) do if l ~= "" then print("|cffbb9a6eBlack Ledger:|r " .. l) end end
        return "/bl spare back and a name takes one back"
    end
    return G.mercyPress(rest)
end
function G.practiceMercy()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.mercyOnNow() then return false, "Debt of Mercy is off in Settings, Feature switches." end
    if P.mercyWho ~= P.as.name then P.mercyWho, P.mercyStep = P.as.name, 0 end
    P.mercyStep = (P.mercyStep or 0) % #ns.PRACTICE_MERCY + 1
    local step, mate, b, line = ns.PRACTICE_MERCY[P.mercyStep], ns.practiceMate(P.as.name), ns.mercyBook(db), nil
    local ok, err = true, nil
    if step == "give" then
        b.marks, b.ends = {}, {}
        -- A second round starts clean: the last round's killing put Emberlock on Kill on Sight.
        for _, d in pairs(P.dbs) do
            local deaths = ns.kosBook(d).deaths
            for i = #deaths, 1, -1 do if ns.sameName(deaths[i].e, "Emberlock") then table.remove(deaths, i) end end
            ns.guildWar(d).kos.Emberlock = nil
        end
        ok, err = G.practiceEnemy("emberlock")
        if ok then ok, err = pcall(G.mercyGive, "Emberlock", "Fair fight", "Mage") end
        line = "you spare Emberlock: Fair fight. The mark is on the nameplate and the tooltip, and the list is on World PvP"
    elseif step == "mate" then
        local json = ns.buildMercy(mate, "Ashford", "Helped me", "Priest", G.serverNow())
        local kind, m = ns.receiveMercy(db, json, ns.decode(json), mate, roster, G.serverNow(), G.today())
        if kind then G.onMercy(kind, m) end
        line = mate .. " spares Ashford: Helped me. Honoring it is your choice, and nothing is lost if you attack"
    elseif step == "refused" then
        local g = ns.guildWar(db)
        local was = g.kos.Dawnbrand
        g.kos.Dawnbrand = was or {by = mate, note = "Practice", at = time()}
        local fine, why = pcall(G.mercyGive, "Dawnbrand", "Let me live", "Paladin")
        ok, err = not fine, "it was allowed"
        g.kos.Dawnbrand = was
        line = "refused. " .. tostring(why):gsub("^.-:%d+: ", "")
    elseif step == "back" then
        if G.mercyGet("Emberlock") then ok, err = pcall(G.mercyBack, "Emberlock") end
        line = "you took Emberlock's mercy back. The end is dated, so the old mark cannot return"
    else
        b.ends = {}
        ok, err = G.practiceEnemy("emberlock")
        if ok and not G.mercyGet("Emberlock") then ok, err = pcall(G.mercyGive, "Emberlock", "Let me live", "Mage") end
        if ok then ok, err = G.practiceDeath() end
        line = "you spared Emberlock and they killed you. The mercy ended at once, and Kill on Sight took over"
    end
    G.mercyDraw()
    if not ok then return false, G.practiceSay("that step failed: " .. tostring(err):gsub("^.-:%d+: ", "")) end
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.mercyStep, #ns.PRACTICE_MERCY, line) .. (P.mercyStep < #ns.PRACTICE_MERCY and " Next: /bl practice spare" or ""))
end

-- A friendly line to a stranger you helped (0.156.0, Ads.lua). Open world only, and never without a click. -----------------------
-- A friendly player outside the guild in one of the slots the game shows: their name, whether they fight, and whether the game hid it.
function G.strangerIn(unit)
    if not (G.safeBool(UnitExists, unit) and G.safeBool(UnitIsPlayer, unit) and G.safeBool(UnitIsFriend, "player", unit)) then return nil end
    local name = G.safeVal(UnitName, unit)
    if type(name) ~= "string" or name == "" or ns.sameName(name, me) or G.inGuild(name) then return nil end
    local ours, theirs = G.safeVal(UnitFactionGroup, "player"), G.safeVal(UnitFactionGroup, unit)
    if ours ~= nil and theirs ~= nil and ours ~= theirs then return nil end
    local okF, fights = pcall(UnitAffectingCombat or function() end, unit)
    local okD, dead = pcall(UnitIsDeadOrGhost or function() end, unit)
    if not okF then fights = nil end
    if not okD then dead = nil end
    local hidden = not (G.readable(fights) or fights == nil) or not (G.readable(dead) or dead == nil)
    return ns.shortName(name), G.readableOr(fights) == true or G.readableOr(dead) == true, hidden
end
function G.strangerSee(unit)
    if not db or not me or type(unit) ~= "string" or not (unit == "target" or unit == "mouseover" or unit:find("^nameplate%d")) or G.instanceKind() then return end
    local name, hurt, hidden = G.strangerIn(unit)
    if not name then return end
    if (hurt or hidden) and time() - (G.strangerNoted or 0) >= 20 then
        G.strangerNoted = time()
        G.gameNote("stranger", hurt == true)
    end
    if hurt and G.meetOn() then
        G.strangers = G.strangers or {}
        G.strangers[name:lower()] = {name = name, at = time()}
    end
end
-- You killed an enemy player in the open world. Was a stranger of your side in a fight beside you?
function G.helpedKill(victim)
    if not G.meetOn() or G.instanceKind() then return end
    G.kills = G.kills or {}
    table.insert(G.kills, 1, {name = ns.shortName(victim), zone = G.zoneName(), at = time()})
    if #G.kills > 3 then G.kills[4] = nil end
    local s = ns.helpedWho(db, G.strangers or {}, time())
    if s then G.helpedWait = {name = s.name, at = time()}; G.helpedTry() end
end
function G.helpLine() local t = ns.adTrim(db.ui.helpLine); return t ~= "" and t or ns.HELP_LINE end
-- The box waits until your own fight is over, two minutes at most.
function G.helpedTry()
    local w = G.helpedWait
    if not w then return end
    if time() - w.at > 120 or ns.helpedBefore(db, w.name) then G.helpedWait = nil return end
    if G.inCombat then return end
    if G.helpedAsk(w.name) then G.helpedWait = nil end
end
function G.helpedAsk(name, clicked)
    local box = G.askOne({key = "helped", waited = clicked, title = "You helped " .. name, line = "Whisper: " .. G.helpLine(),
        buttons = {{"Send", function() return G.helpedSend(name) end}, {"Not now", function() G.askDone("helped"); return "Nothing was sent" end}}})
    -- Once for each stranger, whatever the answer.
    if box then ns.helpedNote(db, name, G.serverNow()) end
    return box
end
function G.helpedSend(name)
    if G.practice then G.practiceSay("you whisper " .. name .. ": " .. G.helpLine()) else assert(G.sendChat(G.helpLine(), "WHISPER", nil, name), "Chat is not available right now") end
    ns.helpedNote(db, name, G.serverNow())
    local b = ns.adBook(db)
    b.kind = type(b.kind) == "table" and b.kind or {}
    for k, at in pairs(b.kind) do if at < G.serverNow() - 3600 then b.kind[k] = nil end end
    b.kind[ns.shortName(name):lower()] = G.serverNow()
    G.askDone("helped")
    return "Sent to " .. name
end
-- The kill line: for ten minutes, one click offers the line to the friendly stranger in your target.
function G.killNow()
    local k = G.meetOn() and G.kills and G.kills[1]
    return k and time() - k.at <= 600 and k or nil
end
function G.helpedClick()
    assert(G.killNow(), "No enemy player was killed in the last 10 minutes")
    local name = G.practice and G.practice.stranger or G.strangerIn("target")
    assert(name, "Target the player you helped, then select it again")
    assert(not ns.helpedBefore(db, name), "You already offered " .. name .. " a line")
    assert(G.helpedAsk(name, true), "Another question is open, or you are still in combat")
    return "Select Send to whisper " .. name
end
function G.helpedRows()
    local k = G.killNow()
    return k and {{"Killed " .. k.name .. ". Did it save someone?", "gold", "helped", "Send"}} or {}
end
function G.killRows()
    if not G.meetOn() or not G.kills or #G.kills == 0 then return {} end
    local out = {"Your last open world kills:"}
    for _, k in ipairs(G.kills) do out[#out+1] = ("  Killed %s in %s, %d min ago"):format(safeText(k.name), safeText(k.zone), math.floor((time() - k.at) / 60)) end
    out[#out+1] = ""
    return out
end
function G.killRowClick(text)
    -- History is read-only. Only the live tracker offers the preview.
    return nil
end

-- Game tests for recruiting (0.156.0). /bl gametest guild reads the guild of each group member. The other two run by themselves.
function G.noGuildTest()
    assert(G.featureOn("gametests"), "Game tests are off in Settings, Feature switches")
    assert(not G.practice, "This needs the real game. Type /bl practice end first")
    assert(G.groupSize() > 1, "Join a group with a player who has no guild first")
    local none, hidden, read = {}, 0, 0
    for i = 1, math.min(40, G.groupSize()) do
        local unit = (IsInRaid and IsInRaid() and "raid" or "party") .. i
        if UnitExists(unit) and not ns.sameName(G.readableOr(UnitName(unit)) or me, me) and (not UnitIsVisible or G.readableOr(UnitIsVisible(unit)) ~= false) then
            local ok, guild = pcall(GetGuildInfo, unit)
            if not ok or not (guild == nil or G.readable(guild)) then hidden = hidden + 1
            elseif guild == nil or guild == "" then none[#none+1] = ns.shortName(UnitName(unit)); print("|cffbb9a6eBlack Ledger:|r " .. none[#none] .. ": no guild.")
            else read = read + 1; print("|cffbb9a6eBlack Ledger:|r " .. ns.shortName(UnitName(unit)) .. ": <" .. safeText(guild) .. ">.") end
        end
    end
    if #none > 0 then G.gameNote("noguild", true, #none) elseif hidden > 0 then G.gameNote("noguild", false) end
    if G.playFacts and hidden == 0 then pcall(G.actionSeen, "guild", #none) end
    if #none + hidden + read == 0 then return "Nobody in your group is near enough to read" end
    if #none == 0 then return hidden > 0 and "Blocked: the game hides the guild of " .. hidden or "Everyone near you has a guild. Try with a player who has none" end
    return "Works if the names above are right. Tell Inner Council if one is wrong"
end
function G.whisperTest(sender)
    if G.instanceKind() then return end
    local r = db.gameTest and db.gameTest.whisper
    if r and (r.yes or 0) >= 3 then
        if G.playFacts and not G.practice then
            if G.readable(sender) and tostring(sender) ~= "" then G.can.whisperExtraYes = (G.can.whisperExtraYes or 0) + 1
            else G.can.whisperExtraNo = (G.can.whisperExtraNo or 0) + 1 end
        end
        return
    end
    G.gameNote("whisper", G.readable(sender) and tostring(sender) ~= "")
end

-- Once a second, from G.SCANS: the waits on the screen, the friendly line that waits for your fight, and the practice readers.
function G.adTick()
    if not (db and me) then return end
    pcall(G.helpedTry)
    local s, now = db.sermon, time()
    if s and now - (s.at or 0) > 3600 then db.sermon = nil; G.sermonDraw(); s = nil end
    if s and G.practice and s.lead and now - s.at >= 2 then
        local l = s.lead[s.done + 1]
        if l and not ns.sameName(l.who, me) then
            G.practiceSay(l.who .. (l.emote and " emotes: " or " says: ") .. l.text)
            local kind = ns.receiveSermon(db, ns.decode(ns.buildSermonCue(l.who, s.id, s.done + 1)), l.who, me, roster, now)
            G.onSermon(kind, s)
        end
    end
    if (G.adAt or 0) > now - 15 then return end
    G.adAt = now
    pcall(G.adDraw)
end
function G.meetSettings()
    G.settingRow("Recruiting", true)
    local label, row = G.settingRow("Your line to a stranger you helped. Empty puts the first one back")
    local host, first = G.settingHost(row)
    local box = CreateFrame("EditBox", "UDLBlackLedgerHelpLine", host, "InputBoxTemplate")
    box:SetSize(380, 20)
    G.settingRow("")
    box:SetPoint("TOPLEFT", host, "TOPLEFT", 12, -8 - (row + 1 - first) * 30)
    box:SetAutoFocus(false)
    box:SetMaxLetters(120)
    local function keep() local t = ns.adTrim(box:GetText()); db.ui.helpLine = t ~= "" and t ~= ns.HELP_LINE and t or nil; G.saveShared(); box:SetText(G.helpLine()) end
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEnterPressed", function() keep(); box:ClearFocus() end)
    box:SetScript("OnEditFocusLost", keep)
    G.settingRefresh[#G.settingRefresh+1] = function() if not box:HasFocus() then box:SetText(G.helpLine()) end end
    G.pvpRecruitSettings()
end
function G.practiceMeet()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.meetOn() then return false, "Meet new players is off in Settings, Feature switches." end
    if not G.mayAd() then return false, "Play as a Knight or an Officer: /bl practice knight." end
    if P.meetWho ~= P.as.name then P.meetWho, P.meetStep = P.as.name, 0 end
    P.meetStep = (P.meetStep or 0) % #ns.PRACTICE_MEET + 1
    local step, mate, b, line = ns.PRACTICE_MEET[P.meetStep], ns.practiceMate(P.as.name), ns.adBook(db), nil
    local ok, err = true, nil
    if step == "wait" then
        db.ads = nil; b = ns.adBook(db)
        local json = ns.buildAdPost(mate, "Trade", G.zoneName(), G.serverNow() - 60)
        ns.receiveAds(db, json, ns.decode(json), mate, me, roster, G.serverNow())
        ok, err = pcall(G.postRecruit, 8, "General")
        G.openView("recruitment")
        line = mate .. " posted to Trade a minute ago, and you to General. Both show when they are ready again"
    elseif step == "nights" then
        local json = ns.buildAdSetup("Graveth", "nights", {on = true, text = "Tuesday and Thursday, 8 PM ET"}, math.max(G.serverNow(), (b.nights.at or 0) + 1))
        ns.receiveAds(db, json, ns.decode(json), "Graveth", me, roster, G.serverNow() + 1)
        G.openView("recruitment")
        line = "Graveth turned Guild nights on. Messages 8 and 9 now carry them, before Whisper me"
    elseif step == "tonight" then
        local json = ns.buildEvent({organizer = mate, kind = "Dungeon", place = "Stratholme: Main Gate", startsAt = ns.shiftDay(G.realmNow(), 1), size = 5, id = "EV-practice-meet"})
        ns.receiveCalendar(db, json, ns.decode(json), mate, me, roster)
        G.openView("recruitment")
        line = "a dungeon is on the Calendar. Tonight's ad is ready at the top. Change its words before you post it"
    elseif step == "seat" then
        P.seat = {place = "Stratholme", role = "Healer", open = 1}
        b.posts = {}
        G.openView("lfg")
        line = "your group needs a healer. Select Offer the seat in LFG on this screen, or Offer on the tracker"
    elseif step == "sermon" then
        P.seat = nil
        ok, err = pcall(G.sermonStart, "A practice Sermon", ns.PRACTICE_SCENE, {P.as.name, mate})
        line = "you have part 1. Select Say it on the Sermon tracker. " .. mate .. " answers"
    else
        P.stranger = "Krag"
        b.helped.krag = nil
        ok, err = G.practiceEnemy("dawnbrand")
        G.strangers = {krag = {name = "Krag", at = time()}}
        G.helpedKill("Dawnbrand")
        line = "you killed Dawnbrand beside Krag, a stranger. The box offers one friendly line"
    end
    if frame:IsShown() then refresh() end
    if G.drawTrackers then pcall(G.drawTrackers) end
    if not ok then return false, G.practiceSay(tostring(err):gsub("^.-:%d+: ", "")) end
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.meetStep, #ns.PRACTICE_MEET, line) .. (P.meetStep < #ns.PRACTICE_MEET and " Next: /bl practice meet" or ""))
end
function G.practiceTalk()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.talkOn() then return false, "Play as a Knight or an Officer, with Talk with new players on: /bl practice knight." end
    if P.talkWho ~= P.as.name then P.talkWho, P.talkStep = P.as.name, 0 end
    P.talkStep = (P.talkStep or 0) % #ns.PRACTICE_TALK + 1
    local step, mate, b, line = ns.PRACTICE_TALK[P.talkStep], ns.practiceMate(P.as.name), ns.talkBook(db), nil
    local now = G.serverNow()
    local function krag() return G.talkGet("Krag") or G.talkAdd("Krag", "an ad", "Warrior", 32) end
    local ok, err = pcall(function()
        G.recruitTab = "interested"
        if step == "whisper" then
            b.people, b.asked = {}, {}
            roster.Krag, roster.Wulfgar = nil, nil   -- 0.253.0: a second walk meets them as strangers again
            ns.adBook(db).last = now
            G.talkHeard("Krag", "Warrior")
            line = "Krag, a stranger, whispered you after your ad. The box asks once: add them to Interested?"
        elseif step == "claim" then
            krag()
            local dura = {by = mate, name = "Dura", class = "Priest", level = 28, status = "New", recruiter = "", added = now - 7200, changed = now - 7200, from = "an ad"}
            ns.receiveInterested(db, ns.decode(ns.buildInterested(dura)), mate, me, roster, now)
            G.talkPick = "Krag"
            if not G.talkMine(G.talkGet("Krag")) then G.talkDo("take") end
            line = "you have Krag now. Dura came from " .. mate .. " and has waited 2 h"
        elseif step == "fit" then
            local e = krag(); G.talkPick = "Krag"
            if not G.talkMine(e) then G.talkDo("take") end
            G.talkDo("ask", ns.TALK_ASKS[1])
            local json = ns.buildEvent({organizer = mate, kind = "Dungeon", place = "Stratholme: Main Gate", startsAt = ns.shiftDay(G.realmNow(), 1), size = 5, id = "EV-practice-meet"})
            ns.receiveCalendar(db, json, ns.decode(json), mate, me, roster)
            if not ns.ticked(G.talkGet("Krag").enjoy, "Dungeons") then G.talkDo("enjoy", "Dungeons") end
            line = "the first question is sent, and you ticked Dungeons. The next dungeon on the Calendar is suggested"
        elseif step == "reply" then
            krag(); G.talkPick = "Krag"
            if not G.talkMine(G.talkGet("Krag")) then G.talkDo("take") end
            G.talkDo("reply", ns.TALK_REPLIES[3])
            line = "How ranks work is sent. Our nights shows only while Guild nights are on"
        elseif step == "friend" then
            krag(); G.talkPick = "Krag"
            if not G.talkGet("Dura") then G.talkAdd("Dura", "by hand", "Priest", 28); G.talkPick = "Krag" end
            if not G.talkMine(G.talkGet("Krag")) then G.talkDo("take") end
            if G.talkGet("Krag").friends == "" then G.talkDo("link"); G.talkSelect("Dura") end
            line = "Dura is a friend of Krag. They now share your name and one first event"
        elseif step == "joined" then
            krag()
            roster.Krag = {name = "Krag", rank = "Recruit", online = true, level = 32, class = "Warrior"}
            ns.talkJoin(db, roster, now)
            G.talkPick = "Dura"
            line = "Krag took the invite. The roster marked them Joined by itself"
        elseif myRank() == "Inner Council" then
            b.past, db.pastAsked = {}, nil
            G.talkBuild()
            G.pastAdd("Wulfgar, Knight, Ultima Online\nMorwen, Officer, the first years")
            roster.Wulfgar = {name = "Wulfgar", rank = "Recruit", online = true, level = 12, class = "Warrior"}
            G.talkFold = "past"
            G.pastBack()
            line = "Wulfgar is back. The box offers a welcome in guild chat that names their history"
        else line = "past members are for Inner Council. Play as an Officer to see them" end
    end)
    G.openView("recruitment")
    if not ok then return false, G.practiceSay(tostring(err):gsub("^.-:%d+: ", "")) end
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.talkStep, #ns.PRACTICE_TALK, line) .. (P.talkStep < #ns.PRACTICE_TALK and " Next: /bl practice talk" or ""))
end

-- 0.160.0: the War Room as the approved mockup shows it: numbers on top, then a card for each panel in two columns.
-- With Bone, Flat or section cards off it stays the list it was.
function G.wrRow(i)
    local r = G.wrRows[i]
    if r then return r end
    r = CreateFrame("Button", nil, G.wrHost)
    r.left = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
    r.left:SetPoint("TOPLEFT", 0, -3)
    r.left:SetJustifyH("LEFT")
    r.left:SetJustifyV("TOP")
    r.right = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
    r.right:SetJustifyH("RIGHT")
    r.chip = r:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
    r.chip:SetPoint("TOPRIGHT", -8, -5)
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetAllPoints(r)
    r.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
    r.hl:SetVertexColor(.83, .72, .55, .10)
    r:SetScript("OnClick", function(self) if self.act then self.act() elseif self.open then G.openView(self.open) end end)
    r:SetScript("OnEnter", function(self)
        if not ((self.open or self.act) and self.tip and GameTooltip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
        GameTooltip:AddLine(self.tip, .95, .90, .82, true)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    G.wrRows[i] = r
    return r
end

-- One line of a card. row: {left, right = , chip = }, or a plain text. Returns its height.
function G.wrPut(r, row, x, y, width, look)
    local U = ns.UDL
    if type(row) ~= "table" then row = {row} end
    local function say(fs, text, font, size, c)
        G.face(fs, size, font == "head")
        fs:SetText(text and safeText(ns.streamText and ns.streamText(text) or text) or "")
        fs:SetTextColor(c[1], c[2], c[3])
        fs:SetShown(text ~= nil)
    end
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", G.wrHost, "TOPLEFT", x, -y)
    r:SetWidth(width)
    -- 0.249.0: a card whose home is this screen has nothing to open, so it is no button here.
    r.open, r.tip, r.act = row.open ~= "warroom" and row.open or nil, row.tip, row.act
    r:EnableMouse(r.open ~= nil or r.act ~= nil)
    local head = row.head
    say(r.left, row[1], head and look.head or look.text, look.size - (head and 1 or 0), head and (G.theme().accentText or G.theme().accent) or U.text)
    -- 0.253.0: a name too long to stand beside its chip takes the whole line, and the chip's word follows it.
    local words, chip = row[1], row.chip
    if chip then
        local most = 0
        for word in tostring(words):gmatch("%S+") do
            say(r.left, word, look.text, look.size, U.text)
            most = math.max(most, tonumber((r.left:GetStringWidth())) or 0)
        end
        say(r.chip, chip, look.head or look.text, math.max(8, look.size - 3), U.gold)
        if most > width - (tonumber((r.chip:GetStringWidth())) or 0) - 22 then words, chip = words .. ", " .. chip, nil end
        say(r.left, words, look.text, look.size, U.text)
    end
    say(r.chip, chip, look.head or look.text, math.max(8, look.size - 3), U.gold)
    G.lookPill(r, r.chip, chip ~= nil)
    local taken = 0
    if chip then taken = (tonumber((r.chip:GetStringWidth())) or #chip * 7) + 22 end
    say(r.right, row.right, look.text, look.size - 1, row.gold and U.gold or U.muted)
    r.right:ClearAllPoints()
    r.right:SetPoint("TOPRIGHT", -taken, -4)
    if row.right then
        local with = taken + (tonumber((r.right:GetStringWidth())) or #row.right * 6) + 8
        if width - with < 90 then
            say(r.left, words .. ", " .. row.right, look.text, look.size, U.text)
            say(r.right, nil, look.text, look.size - 1, U.muted)
        else taken = with end
    end
    r.left:SetWidth(math.max(40, width - taken))
    local h = math.max(18 - G.near(2), (tonumber((r.left:GetStringHeight())) or 14) + 5 - G.near(2))
    r:SetHeight(h)
    r:Show()
    return h
end

function G.wrTile(i)
    local t = G.wrTiles[i]
    if t then return t end
    t = {n = G.wrHost:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge"), name = G.wrHost:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")}
    G.wrTiles[i] = t
    return t
end

function G.wrDraw()
    local ui, ctx = db.ui, G.warCtx()
    local room = tonumber((G.wrArea:GetWidth())) or 0
    if room < 200 then room = 510 end
    local W, gap, y, U = room - 6, 8, 2, ns.UDL
    G.wrHost:SetWidth(W + 4)
    local look = {head = "head", text = "text", size = (tonumber(ui.textSize) or 13)}
    local cards, used = 0, 0
    local function card(x, top, w, h)
        cards = cards + 1
        local c = G.lookCard(G.wrHost, cards)
        c.at:ClearAllPoints()
        c.at:SetPoint("TOPLEFT", G.wrHost, "TOPLEFT", x, -top)
        c.at:SetPoint("BOTTOMRIGHT", G.wrHost, "TOPLEFT", x + w, -top - h)
    end
    -- The numbers.
    local tiles = ns.warTilesShown(ui)
    local w = #tiles > 0 and (W - gap * (#tiles - 1)) / #tiles or 0
    for i, def in ipairs(tiles) do
        local t, x = G.wrTile(i), (i - 1) * (w + gap)
        local ok, n = pcall(def.value, ctx)
        for _, fs in ipairs({t.n, t.name}) do fs:ClearAllPoints(); fs:Show() end
        G.face(t.n, 21); G.face(t.name, math.min(look.size - 1, #tiles > 4 and 12 or 14))
        t.n:SetPoint("TOPLEFT", G.wrHost, "TOPLEFT", x + 10, -y - 7)
        t.name:SetPoint("TOPLEFT", G.wrHost, "TOPLEFT", x + 10, -y - 30)
        t.n:SetText(ok and tostring(n) or "?"); t.n:SetTextColor(U.gold[1], U.gold[2], U.gold[3])
        t.name:SetText(def.name); t.name:SetTextColor(U.muted[1], U.muted[2], U.muted[3])
        card(x, y, w, 50)
    end
    for i = #tiles + 1, #G.wrTiles do G.wrTiles[i].n:Hide(); G.wrTiles[i].name:Hide() end
    if #tiles > 0 then y = y + 50 + gap end
    -- The panels, each on its card, in the shorter column.
    local two = W >= 400
    local lw = two and math.floor((W - gap) * 1.25 / 2.25) or W
    local cols = {{x = 0, w = lw, y = y}, two and {x = lw + gap, w = W - lw - gap, y = y} or nil}
    local compact = ns.warLayout(ui).compact
    for _, p in ipairs(ns.warPanelsShown(ui)) do
        local col = cols[2] and cols[2].y < cols[1].y and cols[2] or cols[1]
        local ok, rows = pcall(p.rows or p.lines, ctx, compact)
        if not ok then rows = {"Could not read this panel."} else rows = G.warPress(p.key, rows) end
        local top, limit = col.y, compact and 2 or 6
        used = used + 1
        local at = top + 5
        at = at + G.wrPut(G.wrRow(used), {p.title, head = true, open = p.open, tip = p.openText, right = p.open and p.open ~= "warroom" and ">" or nil}, col.x + 10, at, col.w - 18, look) + 1
        -- 0.228.0: a row you can press is never cut off, since it is the only place for that step.
        local show, cut = {}, 0
        for i, row in ipairs(rows or {}) do
            if i <= limit or (type(row) == "table" and row.act ~= nil) then show[#show+1] = row else cut = cut + 1 end
        end
        if cut > 0 then table.insert(show, math.min(limit, #show) + 1, {("%d more. %s"):format(cut, p.more or "On its screen.")}) end
        for _, row in ipairs(show) do
            used = used + 1
            at = at + G.wrPut(G.wrRow(used), row, col.x + 10, at, col.w - 18, look)
        end
        card(col.x, top, col.w, at + 5 - top)
        col.y = at + 5 + gap
    end
    if #ns.warPanelsShown(ui) == 0 then
        used = used + 1
        y = y + G.wrPut(G.wrRow(used), "Every War Room panel is hidden. Show them in Settings, War Room.", 10, y, W - 20, look)
    end
    for i = used + 1, #G.wrRows do local r = G.wrRows[i]; r:Hide(); r.left:SetText(""); r.right:SetText(""); r.chip:SetText(""); r.open, r.act = nil, nil end
    G.lookCardsHide(G.wrHost, cards + 1)
    G.wrHost:SetHeight(math.max(1, y, cols[1].y, cols[2] and cols[2].y or 0))
    G.wrArea:UpdateScrollChildRect()
end

-- The two bottom buttons the mockup has come first. The Phylactery leaves with its switch.
function G.wrButtons()
    local x = 0
    for _, b in ipairs(G.wrRowButtons) do
        local on = (b.item ~= G.wrPhyl or G.phylOn()) and (not b.feature or G.featureOn(b.feature))
        b.item:SetShown(on)
        if on then
            b.item:ClearAllPoints()
            b.item:SetPoint("BOTTOMLEFT", views.warroom, "BOTTOMLEFT", x, 5)
            x = x + b.width + 4
        end
    end
end

-- The splash's lines as cards, a heading and its fact beside it.
function G.spCards(f, lines, rgb)
    local wide, colon, top, y, n = 600, 158, 12, 0, 0
    local first, name = 1, nil
    if lines[1].kind == "title" then
        first, top = 2, 64
        local you = lines[2] and lines[2].kind == "you" and lines[2] or nil
        if you then
            first, name = 3, you.text:match("^([^,%.]+)")
            f.title:SetText(ns.streamText("Welcome back, " .. name))
            f.sub:SetText(ns.streamText((you.text:gsub("^[^,%.]+[,%.]? ?", ""))))
        else f.sub:SetText("") end
        G.face(f.title, 18, true); f.title:SetTextColor(.86, .79, .69)
        f.title:SetPoint("TOPLEFT", 66, you and -14 or -24)
        G.face(f.sub, 13); f.sub:SetTextColor(ns.UDL.muted[1], ns.UDL.muted[2], ns.UDL.muted[3])
        f.sub:SetJustifyH("LEFT")
        f.sub:SetWidth(wide - 80)
        if you then
            local subH = tonumber((f.sub:GetStringHeight())) or 14
            if subH > 18 then top = math.max(top, 36 + math.ceil(subH) + 8) end
        end
    end
    f.sub:SetShown(first == 3)
    local U = ns.UDL
    for i = first, #lines do
        n = n + 1
        local r, line = f.rows[n], lines[i]
        if r then
            local h, body = ns.splashSplit(line)
            r.text:SetText(ns.streamText(line.text))
            r.text:Hide()
            if not r.head then
                r.head = r:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
                r.head:SetPoint("LEFT", 10, 0)
                r.head:SetWidth(colon - 14)
                r.head:SetJustifyH("LEFT")
                if r.head.SetWordWrap then r.head:SetWordWrap(true) end
                r.body = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
                r.body:SetPoint("LEFT", colon, 0)
                r.body:SetWidth(wide - 26 - 24 - colon - 10)
                r.body:SetJustifyH("LEFT")
            end
            G.face(r.head, 11, true); G.face(r.body, 13)
            r.head:SetText(h); r.head:SetTextColor(U.gold[1], U.gold[2], U.gold[3]); r.head:Show()
            r.body:SetText(ns.streamText(body)); r.body:SetTextColor(rgb[1], rgb[2], rgb[3]); r.body:Show()
            local high = math.max(14, tonumber((r.body:GetStringHeight())) or 14, tonumber((r.head:GetStringHeight())) or 14) + 8
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 12, y)
            r:SetPoint("TOPRIGHT", -12, y)
            r:SetHeight(high)
            r.view, r.open = line.view, line.open
            r:Show()
            local c = G.lookCard(f.listBody, n)
            f.lookCards = f.listBody.lookCards
            c.at:ClearAllPoints()
            c.at:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
            c.at:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, 0)
            y = y - high - 4
        end
    end
    G.lookCardsHide(f, n + 1)
    for i = n + 1, #f.rows do f.rows[i]:Hide() end
    G.spFooter(f, wide, top, -y)
end

-- Keep the same buttons below the scrolling list in both views.
function G.spFooter(f, wide, top, tall)
    if not f.go then
        f.go = G.menuButton(f, "Open the Ledger", 140, function() G.spHide(); if not frame:IsShown() then frame:Show() end; if refresh then pcall(refresh) end end)
        f.shut = G.menuButton(f, "Close", 140, function() G.spHide() end)
        f.shut:SetPoint("LEFT", f.go, "RIGHT", 6, 0)
    end
    f.go:ClearAllPoints()
    local visible = G.fitListWindow(f, wide, top, tall, 34, true)
    f.go:SetPoint("TOPLEFT", 12, -top - visible - 4)
    f.go:Show(); f.shut:Show()
    f:SetSize(wide, top + visible + 34)
end
-- Back to plain lines: what only the cards use is put away.
function G.spPlain(f)
    if f.lookCards then G.lookCardsHide(f, 1) end
    f.sub:Hide()
    if UDLFontNormalLarge then f.title:SetFontObject(UDLFontNormalLarge) end
    f.title:SetTextColor(.86, .79, .69)
    for _, r in ipairs(f.rows) do
        r:SetHeight(18)
        r.text:Show()
        if r.head then r.head:Hide(); r.body:Hide() end
    end
end

-- Rise together (0.164.0, Rise.lua). On the Wraith Walk tracker. -------------------------------------------------------------
function G.riseOn() return db and db.ui and me and G.featureOn("risetogether") or false end
function G.riseDraw() if G.drawTracker then pcall(G.drawTracker, "wraith") end end
-- Dead or not, released or not, and whether the game says you are in reach of your body.
function G.riseMe()
    if G.practice then return G.practice.riseDead ~= nil, G.practice.riseDead ~= "dead", G.practice.riseDead == "back" end
    if not (UnitIsDeadOrGhost and G.readableOr(UnitIsDeadOrGhost("player")) == true) then return false end
    local ghost = UnitIsGhost and G.readableOr(UnitIsGhost("player")) == true
    return true, ghost, G.riseReach
end
-- Your body's place, from the game, or the place where you fell.
function G.riseBody(m)
    local pos = ns.gameObject(C_DeathInfo and C_DeathInfo.GetCorpseMapPosition, m.mapID)
    local x, y = ns.mapXY(pos)
    if x and x > 0 and y > 0 then m.x, m.y = x, y; G.can.corpseSpot = true end
    return m
end
function G.riseState()
    local _, ghost, reach = G.riseMe()
    if not ghost then return "dead" end
    if reach ~= nil then return reach and "back" or "run" end
    if G.riseHand then return "back" end
    local map, x, y = G.myMapSpot()
    local d = map and G.spotYards({mapID = map, x = x, y = y}, G.riseBody(G.rise))
    return d and d <= ns.RISE_REACH and "back" or "run"
end
function G.riseWait()
    local ok, n = pcall(GetCorpseRecoveryDelay or error)
    return ok and G.readable(n) and tonumber(n) or 0
end
function G.riseSay(kind, more)
    local r = {}
    for k, v in pairs(G.rise) do r[k] = v end
    for k, v in pairs(more or {}) do r[k] = v end
    local now = G.serverNow()
    local json = ns.buildRise(me, kind, r, now)
    local ok, why = ns.receiveRise(db, ns.decode(json), me, roster, now)
    if ok and courier and G.guildOK() then
        courier.broadcast(G.locationPaused() and ns.buildRise(me, kind, r, now, true) or json)
    end
    return ok, why
end
function G.riseList() return G.rise and ns.riseNear(db, G.rise, G.serverNow(), G.spotYards) or {} end
function G.riseEnd()
    if G.rise then G.riseSay("up") end
    G.rise, G.riseReach, G.riseHand, G.riseShown = nil, nil, nil, nil
    G.riseDraw()
end
-- Once a second. Quiet unless you are dead in the open world.
function G.riseTick()
    if not G.riseOn() then G.rise = nil; return end
    local dead = G.riseMe()
    if not dead or G.instanceKind() then if G.rise then G.riseEnd() end return end
    if not G.rise then
        local map, x, y = G.myMapSpot()
        if not map then return end
        G.rise, G.riseHand = {mapID = map, x = x, y = y, zone = G.zoneName()}, nil
    end
    local r, state, now = G.rise, G.riseState(), G.serverNow()
    if state ~= r.state or now - (r.told or 0) >= ns.RISE_TELL then
        r.state, r.told = state, now
        G.riseSay(state, {wait = G.riseWait()})
        if state == "back" then
            local n, all = ns.riseBack(G.riseList())
            if n == all and all > 1 then G.alert("riseready", ("All %d are back at their bodies. Count down on the Wraith Walk tracker"):format(all), {subject = tostring(all)}) end
        end
    end
    local c = G.riseCount()
    if c then
        local left = c.ends - now
        local shown = left > 0 and left or 0
        if shown ~= G.riseShown then
            G.riseShown = shown
            pcall(G.leadShow, shown > 0 and "wait" or "attack", shown > 0 and ("Rise in " .. shown) or "RISE")
            if shown == 0 and db.ui.riseSound ~= false then G.soulSound("rush") end
        end
    end
    G.riseDraw()
end
-- The countdown that is yours: somebody who fell near you started it.
function G.riseCount()
    if not G.rise then return nil end
    local b, now, list = ns.riseBook(db), G.serverNow(), G.riseList()
    local near = {}
    for _, m in ipairs(list) do near[ns.shortName(m.name):lower()] = true end
    local best
    for _, c in pairs(b.counts or {}) do
        if c and now <= c.ends + 3 and near[ns.shortName(c.by):lower()] and (not best or c.ends < best.ends) then best = c end
    end
    if best then return best end
    local c = b.count
    if c and now <= c.ends + 3 and near[ns.shortName(c.by):lower()] then return c end
    return nil
end
function G.riseStart()
    assert(G.riseOn(), "Rise together is off in Settings, Feature switches")
    if G.riseSample then return "Sample: nothing is sent" end
    assert(G.rise, "You are not dead in the open world")
    assert(not G.riseCount(), "A countdown runs already")
    assert(G.rise.state == "back", "Get back to your body first")
    local list, now = G.riseList(), G.serverNow()
    local ends = ns.riseEnds(list, now, tonumber(db.ui.riseSecs) or 10)
    local ok, why = G.riseSay("count", {ends = ends})
    assert(ok, tostring(why or "Could not start countdown"))
    G.riseShown = nil
    G.riseDraw()
    return ("Rise in %d s. Everyone clicks Resurrect at zero"):format(ends - now)
end
function G.riseStop()
    local c = G.riseCount()
    assert(G.rise and c and ns.sameName(c.by, me), "You started no countdown")
    local ok, why = G.riseSay("stop")
    assert(ok, tostring(why or "Could not stop countdown"))
    G.riseShown = nil
    G.riseDraw()
    return "Countdown stopped"
end
-- By hand, when the game does not say you are in reach.
function G.riseHere()
    assert(G.rise, "You are not dead in the open world")
    G.riseHand = true
    pcall(G.riseTick)
    return "You are back at your body"
end
-- The living hear the time too: those in the same zone, and those who answered a Call to Arms from one of the dead.
function G.riseLiving(c)
    if db.ui.riseLiving == false or G.rise or G.instanceKind() or ns.sameName(c.by, me) then return false end
    local names, near = {c.by}, c.zone ~= "" and c.zone == G.zoneName()
    for _, m in ipairs(ns.riseNear(db, c, G.serverNow(), G.spotYards)) do
        if not ns.sameName(m.name, c.by) and m.state == "back" then names[#names+1] = m.name end
    end
    for _, call in pairs(db.calls or {}) do
        for _, n in ipairs(names) do if ns.sameName(call.by, n) and ns.callComing(call, me) then near = true end end
    end
    if not near then return false end
    G.alert("riseliving", ns.riseTold(names, math.max(0, c.ends - G.serverNow()), c.zone), {subject = c.by .. c.ends})
    return true
end
function G.onRise(r)
    if type(r) ~= "table" or not G.riseOn() then return end
    if r.kind == "count" then G.riseShown = nil; pcall(G.riseLiving, r.spot) end
    G.riseDraw()
end
-- Tracker lines: {text, color, what the button does, the button}. Nothing when you lie alone.
function G.riseRows()
    if G.riseSample then return G.riseSample end
    if not (G.riseOn() and G.rise) then return {} end
    local list, now = G.riseList(), G.serverNow()
    if #list < 2 then return {} end
    local n, all = ns.riseBack(list)
    local c, out = G.riseCount(), {}
    if c then
        local left = c.ends - now
        out[1] = {left > 0 and ("Rise in %d s. Click Resurrect at zero"):format(left) or "Rise now. Click Resurrect", "red", ns.sameName(c.by, me) and left > 0 and "stop" or nil, "Stop"}
    else out[1] = {("Rise together: %d of %d back"):format(n, all), "gold", G.rise.state == "back" and "count" or nil, "Count"} end
    for _, m in ipairs(list) do if #out < 6 then out[#out+1] = {ns.riseLine(m, now), m.state ~= "back" and "red" or nil} end end
    return out
end
function G.riseCmd(rest)
    local word = tostring(rest or ""):lower():match("^%s*(%S*)")
    if word == "stop" then return G.riseStop() end
    if word == "here" then return G.riseHere() end
    return G.riseStart()
end
function G.riseSettings()
    G.settingChoice("Rise together", "10 seconds", function() db.ui.riseSecs = G.cycle(ns.RISE_SECS, tonumber(db.ui.riseSecs) or 10) end,
        function() return "How long your countdown is, so everyone resurrects together", (tonumber(db.ui.riseSecs) or 10) .. " seconds" end)
    G.settingChoice("Tell the living", "On", function() db.ui.riseLiving = db.ui.riseLiving == false end,
        function() return "Hear when guildmates near you are about to rise", G.switchWord(db.ui.riseLiving ~= false) end)
end
function G.practiceRise()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.riseOn() then return false, "Rise together is off in Settings, Feature switches." end
    if P.riseWho ~= P.as.name then P.riseWho, P.riseStep = P.as.name, 0 end
    P.riseStep = (P.riseStep or 0) % #ns.PRACTICE_RISE + 1
    local step, mate, line = ns.PRACTICE_RISE[P.riseStep], ns.practiceMate(P.as.name), nil
    local function hear(who, kind) if G.rise then G.onRise(select(2, ns.receiveRise(db, ns.decode(ns.buildRise(who, kind, G.rise, G.serverNow())), who, roster, G.serverNow()))) end end
    local other = ns.sameName(P.as.name, "Bonewick") and "Mournel" or "Bonewick"
    if step == "dead" then
        G.rise = nil
        local rb = ns.riseBook(db)
        rb.members, rb.count, rb.counts = {}, nil, {}
        P.riseDead = "dead"
        G.riseTick()
        if not G.rise then G.rise = {mapID = 1424, x = .5, y = .5, zone = "Practice", state = "dead"}; G.riseSay("dead") end
        hear(mate, "run"); hear(other, "dead")
        line = ("you, %s and %s fell in one place. The Wraith Walk tracker shows who is back"):format(mate, other)
    elseif step == "run" then
        P.riseDead = "run"; G.riseTick(); hear(mate, "back"); hear(other, "run")
        line = "you released and run. " .. mate .. " is back already"
    elseif step == "back" then
        P.riseDead = "back"; hear(other, "back"); hear(mate, "back"); G.riseTick()
        line = "all three are back. Press Count on the tracker"
    else
        P.riseDead = "back"; G.riseTick()
        if not G.riseCount() then pcall(G.riseStart) end
        C_Timer.After(14, function() if G.practice == P then P.riseDead = nil; pcall(G.riseTick) end end)
        line = "the countdown runs. In the real game you click Resurrect at zero"
    end
    G.riseDraw()
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.riseStep, #ns.PRACTICE_RISE, line) .. (P.riseStep < #ns.PRACTICE_RISE and " Next: /bl practice rise" or ""))
end

-- Strike together (0.164.0, Strike.lua). On the Guild Map and the Banner tracker. ------------------------------------------
function G.skOn() return db and db.ui and me and G.featureOn("strike") or false end
function G.skDb() return G.skSample or db end
function G.skNow() return G.skOn() and ns.strikeNow(G.skDb(), G.serverNow()) or nil end
function G.skDraw(trackerOnly)
    if G.drawTracker then pcall(G.drawTracker, "banner") end
    if not trackerOnly and G.nav and G.nav.view == "guildmap" and frame:IsShown() then G.refreshSoon() end
end
function G.skLeads(s) return s and (ns.sameName(s.by, me) or myRank() == "Inner Council") or false end
-- Your group: guildmates in it and you. The slowest decides, and the one who is furthest away.
function G.skGroup()
    local names, seen = {ns.shortName(me)}, {[ns.shortName(me):lower()] = true}
    if G.practice then return names end
    for _, n in ipairs(G.groupGuildmates()) do
        local s = ns.shortName(n)
        local k = s:lower()
        if s ~= "" and not seen[k] then seen[k] = true; names[#names+1] = s end
    end
    return names
end
function G.skWay(s)
    if G.skSample then return G.skSample.secs, G.skSample.yards end
    local far, slow
    local names = G.skGroup()
    for i, name in ipairs(names) do
        local spot, level
        if i == 1 then
            local map, x, y = G.myMapSpot()
            spot, level = map and {mapID = map, x = x, y = y}, G.intelLevel("player")
        else
            for who, p in pairs(G.gm and G.gm.members or {}) do if p.mapID and ns.sameName(who, name) then spot, level = p, p.level end end
        end
        local d = G.spotYards(s, spot)
        if d then far = math.max(far or 0, d) end
        -- Only your own pace is known to you. Anyone else in the group goes by level.
        local v = (i == 1 or level) and ns.strikeSpeed(i == 1 and db.ui.strikePace or nil, level)
        if v then slow = math.min(slow or v, v) end
    end
    return ns.strikeSecs(far, slow or ns.STRIKE_ON_FOOT), far, #names
end
function G.skSend(kind, s)
    assert(courier and not G.skSample, "Sample: nothing is sent")
    assert(G.skOn(), "Strike together is off in Settings, Feature switches")
    assert(not G.instanceKind(), "A strike is for the open world")
    assert(G.practice or G.guildOK(), G.guildWhy())
    local now = G.serverNow()
    local json = ns.buildStrike(kind, me, s, now)
    local k, why = ns.receiveStrike(db, json, ns.decode(json), me, roster, now)
    assert(k, why or "No strike is called")
    courier.broadcast(json)
    G.onStrike(why)
end
-- Your map pin when you set one, else where you stand. minutes: until the strike.
function G.skMark(minutes)
    assert(G.skOn(), "Strike together is off in Settings, Feature switches")
    assert(ns.bannerRank(roster, me), "Only Knights and Inner Council call a strike")
    local map, x, y = G.myMapSpot()
    local pin
    if ns.gameObject(C_Map and C_Map.HasUserWaypoint) then
        local p = ns.gameObject(C_Map.GetUserWaypoint)
        local px, py = ns.mapXY(type(p) == "table" and p.position)
        if px and G.readable(p.uiMapID) then map, x, y, pin = p.uiMapID, px, py, true end
    end
    assert(map and x and y, "Set a pin on your map first")
    local now = G.serverNow()
    local mins = math.max(ns.STRIKE_MIN, math.min(ns.STRIKE_MAX, math.floor(tonumber(minutes) or ns.STRIKE_USUAL)))
    local info = C_Map and C_Map.GetMapInfo and select(2, pcall(C_Map.GetMapInfo, map))
    local place = pin and type(info) == "table" and info.name or G.zoneName()
    local id = ns.shortName(me) .. "-" .. now
    -- A strike is named by its second. One called off in this second cannot be called again under the same name.
    assert(not (type(db.strike) == "table" and db.strike.id == id), "You called a strike off this second. Select Strike again")
    G.skSend("mark", {id = id, mapID = map, x = x, y = y, place = place ~= "" and place or "the marked spot", land = now + mins * 60})
    local called = ns.strikeNow(db, now)
    if called then pcall(G.skSend, "join", G.skJoin(called)) end
    return ("Strike called at your %s in %d min. Each group sees when to leave"):format(pin and "map pin" or "place", mins)
end
function G.skJoin(s)
    local secs, _, n = G.skWay(s)
    return {id = s.id, secs = secs, n = n or 1, mates = G.skGroup()}
end
function G.skToggle(want)
    local s = G.skNow()
    local now = G.pickNow()
    if want == "off" then
        assert(s, "No strike is called")
        G.skSend("off", s)
        G.skLastToggle = {at = now, active = false, msg = "The strike is called off"}
        return "The strike is called off"
    end
    local onMap = G.nav and G.nav.view == "guildmap" and G.skButton and G.skButton:IsVisible()
    if onMap and G.skLastToggle and now - G.skLastToggle.at < 0.4 and (s ~= nil) == G.skLastToggle.active then
        return G.skLastToggle.msg
    end
    if onMap then
        local label = G.skButton:GetText()
        if label == "Strike" and s then
            refresh()
            return "A strike is active already"
        elseif label == "End strike" and not s then
            refresh()
            return "No strike is called"
        end
    end
    if s and G.skLeads(s) then
        G.skSend("off", s)
        G.skLastToggle = {at = now, active = false, msg = "The strike is called off"}
        return "The strike is called off"
    end
    local msg = G.skMark()
    G.skLastToggle = {at = now, active = true, msg = msg}
    return msg
end
function G.skAdd(minutes)
    local s = assert(G.skNow(), "No strike is called")
    assert(G.skLeads(s), "Only its leader or Inner Council moves a strike")
    if minutes == nil or minutes == "" then
        minutes = 5
    else
        local n = tonumber(minutes)
        assert(n and n == n and math.abs(n) < math.huge, "Type how many minutes to move the strike, like /bl strike add 5")
        minutes = n
    end
    local now = G.serverNow()
    G.skSend("move", {id = s.id, land = math.max(now + 30, s.land + minutes * 60)})
    return "Strike in " .. ns.strikeMins(ns.strikeNow(db, now).land - now)
end
function G.skIn(want)
    local s = assert(G.skNow(), "No strike is called")
    if G.skSample then return "Sample: nothing is sent" end
    local key = ns.shortName(me):lower()
    local joined = s.joins[key] ~= nil
    local now = G.pickNow()
    if want then
        G.skLastIn = nil
    elseif G.skLastIn and G.skLastIn.id == s.id and now - G.skLastIn.at < 0.4 and joined == G.skLastIn.joined then
        return G.skLastIn.msg
    end
    if want == "out" or (not want and joined) then
        if not joined then return "You are not in the strike" end
        G.skSend("leave", s)
        local msg = "You are out of the strike"
        if not want then G.skLastIn = {id = s.id, at = now, joined = false, msg = msg} end
        return msg
    end
    if joined then return "You are in the strike already" end
    G.skSend("join", G.skJoin(s))
    pcall(G.waypointTo, {name = "Strike: " .. s.place, mapID = s.mapID, x = s.x, y = s.y})
    local msg = "You are in. The tracker says when to leave"
    if not want then G.skLastIn = {id = s.id, at = now, joined = true, msg = msg} end
    return msg
end
-- Once a second, and only while a strike is called.
function G.skTick()
    local s = not G.skSample and G.skNow()
    if not s then if G.skWas then G.skWas = nil; G.skDraw() end return end
    G.skWas = s.id
    local now, mine = G.serverNow(), s.joins[ns.shortName(me):lower()]
    if mine and not G.instanceKind() then
        local secs, _, n = G.skWay(s)
        local sizeChanged = (n or 1) ~= (mine.n or 1)
        local timeChanged = secs and math.abs(secs - math.max(0, (mine.secs or 0) - (now - mine.at))) > 30
        if now - mine.at >= 60 and s.land > now and (timeChanged or sizeChanged) then pcall(G.skSend, "join", G.skJoin(s)) end
        if secs and secs > 15 and s.land - now - secs <= 0 and s.land > now and s.goTold ~= s.land then
            s.goTold = s.land
            G.alert("strikeleave", "Leave now for " .. s.place .. ". " .. ns.strikeMins(secs) .. " on the way", {subject = s.id .. s.land})
            pcall(G.leadShow, "attack", "Leave now")
        end
        if s.land <= now and s.hitTold ~= s.land then
            s.hitTold = s.land
            if now - s.land < 20 then pcall(G.leadShow, "attack", "STRIKE") end
        end
    end
    G.skDraw(true)
end
function G.onStrike(r)
    if type(r) ~= "table" or not G.skOn() then return end
    local s = db.strike
    if r.kind == "mark" and s and not ns.sameName(r.by, me) and s.land > G.serverNow() then
        local secs = G.skWay(s)
        G.alert("strike", ("%s calls a strike at %s. %s"):format(s.by, s.place, (ns.strikeWhen(s, secs, G.serverNow()))), {subject = s.id})
    elseif r.kind == "off" and s then G.alert("strike", "The strike at " .. s.place .. " is called off", {subject = s.id .. "off"})
    elseif r.kind == "move" and s and s.joins[ns.shortName(me):lower()] then G.alert("strike", ("The strike at %s is now in %s"):format(s.place, ns.strikeMins(math.max(0, s.land - G.serverNow()))), {subject = s.id .. s.land}) end
    G.skDraw()
end
function G.skRows(max)
    local s, out = G.skNow(), {}
    if not s then return out end
    local function add(...) if #out < max then out[#out+1] = {...} end end
    local now = G.serverNow()
    local leads, mine = G.skLeads(s), s.joins[ns.shortName(me):lower()]
    local secs, yards = G.skWay(s)
    add(("Strike at %s, by %s"):format(s.place, s.by), "gold", "skgo", "Pin")
    local when, color = ns.strikeWhen(s, secs, now)
    add(when, color, mine and "skin_out" or "skin_in", mine and "Out" or "I'm in")
    if yards then add(("%d yards in a straight line. An estimate"):format(math.floor(yards + .5))) end
    local joins, short = ns.strikeJoins(s, now)
    if leads then
        if s.land > now then add(short > 0 and ("The slowest is %d min late"):format(short) or #joins .. " said they are in", short > 0 and "red" or nil, "skadd", "+5 min") end
        for _, j in ipairs(joins) do add(ns.strikeJoinLine(j), j.late and "red" or nil) end
    elseif #joins > 0 then
        local seen, myParty, myPartyN, total = {}, {}, 0, 0
        for _, m in ipairs(G.skGroup()) do myParty[m:lower()] = true end
        for _, j in ipairs(joins) do
            local raw = s.joins and s.joins[j.name:lower()]
            if raw and type(raw.mates) == "table" and #raw.mates > 0 then
                local added = false
                for _, m in ipairs(raw.mates) do
                    local k = ns.shortName(tostring(m)):lower()
                    if k ~= "" and not seen[k] then seen[k] = true; total = total + 1; added = true end
                end
                if added and j.n > #raw.mates then total = total + (j.n - #raw.mates) end
            end
        end
        for _, j in ipairs(joins) do
            local raw = s.joins and s.joins[j.name:lower()]
            if not (raw and type(raw.mates) == "table" and #raw.mates > 0) then
                local jk = ns.shortName(j.name):lower()
                if myParty[jk] then
                    myPartyN = math.max(myPartyN, j.n or 1)
                elseif not seen[jk] then
                    seen[jk] = true
                    total = total + (j.n or 1)
                end
            end
        end
        if myPartyN > 0 then
            local already = 0
            for k in pairs(myParty) do if seen[k] then already = already + 1 end end
            total = total + math.max(0, myPartyN - already)
        end
        add(("%d member%s in"):format(total, total == 1 and "" or "s"))
    end
    return out
end
function G.skLine(what)
    if what == "skin_in" then return G.skIn("in") end
    if what == "skin_out" then return G.skIn("out") end
    if what == "skin" then return G.skIn() end
    if what == "skadd" then return G.skAdd(5) end
    local s = assert(G.skNow(), "No strike is called")
    if not G.waypointTo({name = "Strike: " .. s.place, mapID = s.mapID, x = s.x, y = s.y}) then
        return "Could not set a map pin for the strike"
    end
    return "The strike is on your map"
end
function G.skMarks()
    local s = G.skNow()
    return s and {{mapID = s.mapID, x = s.x, y = s.y, color = {ns.hue("bad", .9, .15, .1)}, label = ("Strike at %s, by %s"):format(s.place, s.by)}} or {}
end
function G.skCmd(rest)
    local word, more = tostring(rest or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if word == "in" or word == "out" then return G.skIn(word) end
    if word == "add" then
        if more ~= "" then assert(tonumber(more), "Type how many minutes to move the strike, like /bl strike add 5") end
        return G.skAdd(more ~= "" and more or 5)
    end
    if word == "off" then
        local s = assert(G.skNow(), "No strike is called")
        assert(G.skLeads(s), "Only its leader or Inner Council calls off a strike")
        return G.skToggle("off")
    end
    if tonumber(word) then return G.skMark(word) end
    local s = G.skNow()
    if not s then return "No strike is called. Set a map pin, then type /bl strike 10 to call one in 10 minutes" end
    for _, r in ipairs(G.skRows(8)) do print("|cffbb9a6eBlack Ledger:|r " .. r[1]) end
    return "/bl strike in joins. add 5 moves it, off calls it off"
end
function G.skSettings()
    G.settingChoice("Strike together", "By level", function()
        local keys = {}
        for i, p in ipairs(ns.STRIKE_PACES) do keys[i] = p.key end
        db.ui.strikePace = G.cycle(keys, db.ui.strikePace or "level")
        G.skDraw()
    end, function() return "How fast you travel, for the time to leave", (ns.pickOf(ns.STRIKE_PACES, db.ui.strikePace or "level") or ns.STRIKE_PACES[1]).name end)
end
function G.practiceStrike()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.skOn() then return false, "Strike together is off in Settings, Feature switches." end
    if P.skWho ~= P.as.name then P.skWho, P.skStep = P.as.name, 0 end
    P.skStep = (P.skStep or 0) % #ns.PRACTICE_STRIKE + 1
    local step, mate, now, line = ns.PRACTICE_STRIKE[P.skStep], ns.practiceMate(P.as.name), G.serverNow(), nil
    local map, x, y = G.myMapSpot()
    map, x, y = map or 1424, x or .5, y or .5
    local function hear(kind, s) G.onStrike(select(2, ns.receiveStrike(db, ns.buildStrike(kind, mate, s, now), ns.decode(ns.buildStrike(kind, mate, s, now)), mate, roster, now))) end
    local function mark(by) hear("mark", {id = by .. "-" .. now, mapID = map, x = math.min(.98, x + .12), y = y, place = "Tarren Mill", land = now + 480}) end
    if step == "mark" or not ns.strikeNow(db, now) then
        db.strike = nil
        mark(mate)
        line = mate .. " calls a strike in 8 minutes. The Banner tracker says when to leave. Press I'm in"
        P.skStep = 1
    elseif step == "join" then
        if not db.strike.joins[ns.shortName(me):lower()] then pcall(G.skIn) end
        line = "you are in, and the spot is pinned on your map"
    elseif step == "late" then
        hear("move", {id = db.strike.id, land = now + 900})
        line = mate .. " moved the strike to 15 minutes, for a group further away"
    elseif step == "go" then
        db.strike.land, db.strike.goTold = now + math.max(16, G.skWay(db.strike) or 60), nil
        G.skTick()
        line = "it is time to leave"
    else
        db.strike = nil
        line = ns.bannerRank(roster, me) and "now set a pin on your map and press Strike on the Guild Map" or "only Knights and Inner Council call one. Play Duskhelm to try it"
    end
    G.skDraw()
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.skStep, #ns.PRACTICE_STRIKE, line) .. (P.skStep < #ns.PRACTICE_STRIKE and " Next: /bl practice strike" or ""))
end

-- Runs with (0.164.0, Company.lua). On the Nearby enemies card, the enemy's record and Enemy intelligence. -----------------
function G.coOn() return db and db.ui and G.featureOn("runswith") or false end
function G.coOf(name) return G.coOn() and ns.companyOf(db, name, time()) or {} end
-- An enemy the game just showed. fresh: they were not in sight before.
function G.coSaw(name, fresh)
    if not G.coOn() or G.instanceKind() then return end
    if fresh or (G.coAt or {})[name] ~= math.floor(time() / 10) then
        G.coAt = G.coAt or {}
        G.coAt[name] = math.floor(time() / 10)
        if ns.companySaw(db, name, G.nearby, time()) > 0 then G.coNew = (G.coNew or 0) + 1; if G.coNew % 50 == 0 then ns.companyTrim(db, time()) end end
    end
    if not fresh then return end
    local away = {}
    for _, w in ipairs(G.coOf(name)) do
        local here = false
        for _, e in pairs(G.nearby) do if ns.sameName(e.name, w.name) and time() - (e.lastSeen or 0) <= ns.INTEL_EXPIRE then here = true end end
        if not here then away[#away+1] = w end
    end
    if #away > 0 then G.alert("runswith", ("%s is near. Usually runs with %s"):format(ns.shortName(name), ns.companyNames(away, 2)), {subject = ns.shortName(name)}) end
end
function G.coCmd(rest)
    assert(G.coOn(), "Runs with is off in Settings, Feature switches")
    local name = tostring(rest or ""):match("^%s*(%S*)")
    if name:lower() == "clear" then db.company = nil; return "Who runs with whom is forgotten" end
    if name ~= "" then
        local list = G.coOf(name)
        for _, w in ipairs(list) do print(("|cffbb9a6eBlack Ledger:|r %s, %d days together"):format(w.name, w.n)) end
        return #list > 0 and (name .. " runs with " .. ns.companyNames(list, 3)) or "Nobody known yet. It takes 3 different days together"
    end
    local n, sure = 0, 0
    for _, e in pairs(ns.company(db)) do n = n + 1; if #ns.companyOf(db, e.name, time()) > 0 then sure = sure + 1 end end
    return ("%s seen in company, %d of them known to run with someone. /bl runswith and a name shows one"):format(ns.plural(n, "enemy", "enemies"), sure)
end
function G.practiceCompany()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.coOn() then return false, "Runs with is off in Settings, Feature switches." end
    local a, b, now = ns.PRACTICE_ENEMIES[1].name, ns.PRACTICE_ENEMIES[2].name, time()
    db.company = nil
    for d = ns.COMPANY_DAYS, 1, -1 do ns.companySaw(db, a, {x = {name = a, lastSeen = now - d * 86400}, y = {name = b, lastSeen = now - d * 86400}}, now - d * 86400) end
    for k, e in pairs(G.nearby) do if ns.practiceEnemy(e.name) then G.nearby[k] = nil end end
    G.practiceEnemy(a:lower())
    return true, G.practiceSay(("you saw %s and %s together on 3 days. Now %s is near, and the card says who usually comes along."):format(a, b, a))
end

-- /blackledger check: what the three of them need from the game.
function G.fieldCheckLine()
    local parts = {}
    parts[1] = G.can.corpseSpot and "your body's place is read" or C_DeathInfo and "your body's place not read yet, die in the open world and release" or "your body's place is not shared, so where you fell is used"
    parts[2] = G.riseSeen and "the game says when you are in reach" or "reach not seen yet, /bl rise here says it by hand"
    return "  Rise and strike together: " .. table.concat(parts, "; ") .. "."
end

-- PvP cards (0.166.0, Vows.lua). On the Bone Deck and the Souls tracker. ---------------------------------------------------
function G.vwOn() return db and db.ui and G.featureOn("pvpcards") and (G.soulsOn() or ns.vowBook(db).hand ~= nil) or false end
function G.vwHand() return G.vwOn() and (G.vwSample or ns.vowBook(db).hand) or nil end
function G.vwDraw()
    if G.drawTracker then pcall(G.drawTracker, "souls") end
    if G.nav and G.nav.view == "bonedeck" and frame:IsShown() then pcall(refresh) end
end
function G.vwBroke(keys)
    for _, k in ipairs(keys) do
        local h = ns.vowBook(db).hand
        G.alert("cardbroke", ("%s broke: %s. Nothing is lost"):format(ns.VOW_CARD_BY[k].name, h and h.broken[k] or "its rule"))
    end
    if #keys > 0 then G.vwDraw() end
end
function G.vwTick()
    if not (db and db.ui) then return end
    local b, now = ns.vowBook(db), G.serverNow()
    if G.vwOn() and ns.vowOffer(db, now) == nil and G.vwOffered then G.vwOffered = nil; G.vwDraw() end
    local h = b.hand
    if not h then return end
    local nightWas = ns.vowHas(ns.vowKept(h, h.seen or now), "night")
    G.vwBroke(ns.vowTick(h, {group = G.groupSize() > 0, town = IsResting and IsResting() == true, inside = G.instanceKind() ~= nil}, now))
    if G.vwOn() and not nightWas and ns.vowHas(ns.vowKept(h, now), "night") then G.alert("cardkept", "Long Night kept: one hour outside"); G.vwDraw() end
    if G.vwOn() and now - h.at > ns.VOW_LASTS then G.vwEnd() end
end
-- Your kill, after its Souls. Returns a line for the kill's own announcement.
function G.vwKill(level, gain)
    if G.instanceKind() then return nil end
    local h = G.vwOn() and not G.vwSample and ns.vowBook(db).hand
    if not h then return nil end
    if level then G.can.levelSeen = true end
    local how, broke = ns.vowKill(h, level, G.intelLevel("player"), gain)
    G.vwDraw()
    if broke then G.vwBroke({broke}) end
    if how == "low" then return "PvP cards: too far below you to count" end
    if how == "unknown" then return "PvP cards: the game hid their level, so it does not count" end
    return ("PvP cards: kill %d"):format(h.kills)
end
function G.vwTake(cards)
    assert(G.vwOn(), "PvP cards is off in Settings, Feature switches")
    if G.vwSample then return "Sample: nothing changes" end
    cards = cards or ns.vowBook(db).draft
    assert(not G.instanceKind(), "PvP cards are for open-world PvP")
    assert(not (ns.vowHas(cards, "alone") and G.groupSize() > 0), "Lone Grave is for hunting alone. Leave your group first")
    assert(not (ns.vowHas(cards, "night") and G.instanceKind()), "Long Night starts outside")
    local h = ns.vowStart(db, cards, G.serverNow())
    G.askDone("pvpcards")
    G.vwDraw()
    return "You hold " .. ns.vowNames(h.cards) .. ". Good hunting"
end
function G.vwEnd()
    assert(G.vwOn(), "PvP cards is off in Settings, Feature switches")
    if G.vwSample then return "Sample: nothing changes" end
    local r = ns.vowEnd(db, G.serverNow())
    local full, waits = false, ""
    if r.souls > 0 then
        local want = r.souls
        r.souls, waits = G.soulsPay("pvpcards|" .. tostring(r.at), want, "PvP cards", "all")
        full = r.souls <= 0 and waits == "" and G.soulsOn()
        if G.soulsOn() then G.soulSound("legendary") end
    end
    G.vwDraw()
    return ns.vowRecordLine(r) .. (waits ~= "" and waits or r.souls > 0 and "" or full and ". Today's Souls are earned" .. ". " .. ns.backAt(G.serverNow()) or r.late and ". Today's hands are paid" .. ". " .. ns.backAt(G.serverNow()) or r.kills < ns.VOW_MIN and (". A hand pays from %d kills"):format(ns.VOW_MIN) or "")
end
function G.vwOffer()
    assert(G.vwOn(), "PvP cards is off in Settings, Feature switches")
    if G.vwSample then return "Sample: nothing is sent" end
    assert(G.practiceOpen() or not G.instanceKind(), "Guild messages wait in here. Go outside first")
    assert(courier, "Not ready yet. Try again in a moment.")
    local b, cards, to, n = ns.vowBook(db), {}, {}, 0
    for _, k in ipairs(b.hand and b.hand.cards or b.draft) do if not ns.VOW_CARD_BY[k].solo then cards[#cards+1] = k end end
    assert(#cards > 0, "Pick a card your group can keep")
    for _, name in ipairs(G.groupGuildmates()) do to[name] = true; n = n + 1 end
    assert(n > 0, "No guildmates in your group")
    courier.post(ns.buildVows(me, cards, G.serverNow()), to, "PvP cards")
    return ("Offered to %d guildmate%s. Each takes them or not"):format(n, n == 1 and "" or "s")
end
function G.onVows(o)
    if type(o) ~= "table" or not G.vwOn() or ns.vowBook(db).hand then return end
    local line = o.by .. " offers PvP cards: " .. ns.vowNames(o.cards)
    G.vwOffered = true
    G.alert("cardoffer", line .. ". Answer on the Bone Deck", {subject = o.by})
    G.askOne({key = "pvpcards", title = "PvP cards", line = line, buttons = {{"Take them", function() return G.vwTake(o.cards) end},
        {"Not now", function() ns.vowBook(db).offer = nil; G.askDone("pvpcards"); G.vwDraw(); return "Nobody is told" end}}})
    G.vwDraw()
end
function G.vwSide() G.bd.pvp = not G.bd.pvp or nil; if G.bdScroll then pcall(G.bdScroll) end refresh() end
-- The Bone Deck screen while it shows the PvP cards.
function G.vwScreen()
    local b, now, h = ns.vowBook(db), G.serverNow(), G.vwHand()
    local rows, go = {}, {}
    local function pick(text, fn) text = safeText(text); rows[#rows+1] = "\226\128\162 " .. text; go[text] = fn end
    G.bdHeading:SetText("Bone Deck: PvP cards" .. (G.vwSample and " (sample)" or ""))
    pick("Dungeon cards: select to go back to them", G.vwSide)
    rows[#rows+1] = ""
    if h then
        rows[#rows+1] = ("You hold %d card%s, %d kill%s count:"):format(#h.cards, #h.cards == 1 and "" or "s", h.kills, h.kills == 1 and "" or "s")
        for _, k in ipairs(h.cards) do
            local c, text = ns.VOW_CARD_BY[k], nil
            text = ("  %s (%s): %s"):format(c.name, c.plain, ns.vowState(h, k, now))
            rows[#rows+1] = h.broken[k] and ns.hueText("bad", "ff4030") .. text .. "|r" or text
        end
        rows[#rows+1] = h.kills < ns.VOW_MIN and ("  Pays from %d kills"):format(ns.VOW_MIN) or ("  Ended now it pays %d Souls. %d at most, %s a day"):format(ns.vowWorth(db, h, now), ns.pveNum(db, "cardsmost"), ns.plural(ns.pveNum(db, "cardsday"), "hand"))
    else
        local o = ns.vowOffer(db, now)
        if o then pick(("%s offers %s. Select to take them"):format(o.by, ns.vowNames(o.cards)), function() status:SetText(safeText(G.vwTake(o.cards))) end) end
        rows[#rows+1] = "Rules for the open world:"; rows[#rows+1] = "  Select a card to add it or take it out."
        for _, c in ipairs(ns.VOW_CARDS) do
            local text = ("%s (%s): %s. +%d%% Souls"):format(c.name, c.plain, c.rule, c.bonus)
            if ns.vowHas(b.draft, c.key) then rows[#rows+1] = "> " .. safeText(text); go[safeText(text)] = function() ns.vowToggle(db, c.key); refresh() end
            else pick(text, function() ns.vowToggle(db, c.key); refresh() end) end
        end
    end
    -- The two rules close the panel above them, so no line stands alone under it.
    rows[#rows+1] = ("  Kills %d levels or more below you never count."):format(ns.VOW_FAR)
    rows[#rows+1] = "  A broken card pays nothing and costs nothing."
    if #b.done > 0 then rows[#rows+1] = ""; rows[#rows+1] = "Your last hands:" end
    for i, r in ipairs(b.done) do if i <= 5 then rows[#rows+1] = "  " .. safeText(ns.vowRecordLine(r)) end end
    G.bdDetails(table.concat(rows, "\n"), function(line) return go[line] end)
    G.bdMain:SetText(h and "End the hand" or "Take the cards"); G.bdMain:SetShown(h ~= nil or #b.draft > 0)
    G.bdDraw:SetText("Offer"); G.bdDraw:SetShown(#G.groupGuildmates() > 0)
    G.bdWeekly:Hide(); G.bdWeek:Hide(); G.bdReport:Hide()
end
-- For the Souls tracker.
function G.vwRows()
    local h, out = G.vwHand(), {}
    if not h then return out end
    local now, kept, broken = G.serverNow(), {}, {}
    for _, k in ipairs(h.cards) do table.insert(h.broken[k] and broken or kept, ns.VOW_CARD_BY[k].name) end
    if #kept > 0 then out[1] = {("Cards: %s, %d kill%s"):format(table.concat(kept, ", "), h.kills, h.kills == 1 and "" or "s"), "gold"} end
    if #broken > 0 then out[#out+1] = {"Broken: " .. table.concat(broken, ", "), "red"} end
    if ns.vowHas(h.cards, "night") and not h.broken.night and now - h.at < ns.VOW_NIGHT then out[#out+1] = {"Long Night: " .. ns.vowState(h, "night", now)} end
    return out
end
function G.vwCmd(rest)
    local word = tostring(rest or ""):lower():match("^%s*(.-)%s*$")
    if word == "" then G.bd.pvp = true; G.openView("bonedeck"); return "PvP cards opened" end
    if word == "take" then return G.vwTake() end
    if word == "end" then return G.vwEnd() end
    if word == "offer" then return G.vwOffer() end
    if word == "yes" then return G.vwTake(assert(ns.vowOffer(db, G.serverNow()), "Nobody offers you cards").cards) end
    for _, c in ipairs(ns.VOW_CARDS) do
        if c.name:lower():find(word, 1, true) or c.plain:lower():find(word, 1, true) then
            local d = ns.vowToggle(db, c.key)
            G.vwDraw()
            return c.name .. (ns.vowHas(d, c.key) and " is picked. take starts the hand" or " is taken out")
        end
    end
    error("Try /bl pvpcards, then a card's name, take, offer, yes or end", 0)
end
function G.practiceVows()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.vwOn() then return false, "PvP cards is off in Settings, Feature switches." end
    if P.huWho ~= P.as.name then P.huWho, P.huStep = P.as.name, 0 end
    P.huStep = (P.huStep or 0) % #ns.PRACTICE_VOWS + 1
    local step, b, now, line = ns.PRACTICE_VOWS[P.huStep], ns.vowBook(db), G.serverNow(), nil
    local mine = G.intelLevel("player") or 60
    if step == "take" or not b.hand then
        b.hand = nil
        ns.vowStart(db, {"alone", "above"}, now)
        P.huStep = 1
        line = "you hold Lone Grave and Giant's Bane. The Souls tracker shows them"
    elseif step == "kills" then
        for _ = 1, 5 do ns.vowKill(b.hand, mine + 2, mine, 20) end
        line = "5 kills above your level. Both cards are kept so far"
    elseif step == "broken" then
        G.vwKill(mine, 20)
        line = "a kill at your own level broke Giant's Bane. Lone Grave still pays"
    else line = G.vwEnd() end
    G.vwDraw()
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.huStep, #ns.PRACTICE_VOWS, line) .. (P.huStep < #ns.PRACTICE_VOWS and " Next: /bl practice pvpcards" or ""))
end

-- Queue partner (0.166.0, Queue.lua). On Looking for group. ----------------------------------------------------------------
function G.qpOn() return db and db.ui and me and G.featureOn("queuepartner") or false end
function G.qpDb() return G.qpSample or db end
function G.qpDraw()
    if G.drawTracker then pcall(G.drawTracker, "lfg") end
    if G.nav and G.nav.view == "lfg" and frame:IsShown() then pcall(refresh) end
end
function G.qpSend(kind, w)
    if G.practice or G.qpSample or G.instanceKind() or not courier or not G.guildOK() then return end
    courier.broadcast(ns.buildQueue(me, kind, w, G.serverNow()))
end
function G.qpSet(bg)
    assert(G.qpOn(), "Queue partner is off in Settings, Feature switches")
    if G.qpSample then return "Sample: nothing is sent" end
    local b = ns.queueBook(db)
    assert(not bg or G.groupSize() == 0, "This is for members waiting alone. You are in a group")
    assert(not bg or G.practice or not G.instanceKind(), "Leave the instance before choosing a queue partner")
    if bg == nil and b.mine and not b.private then G.qpOffAt = true end
    b.mine = bg and {bg = bg, since = G.serverNow()} or nil
    b.last = bg or b.last
    b.told = {}
    -- A few clicks in a row send only the last answer.
    G.qpSayAt = time() + 4
    G.qpDraw()
    return bg and ("You wait alone for %s%s"):format(bg, b.private and ". Your queue is hidden, so nobody is told" or ". Guildmates waiting for it too are told") or "You no longer wait"
end
function G.qpClick()
    local b = ns.queueBook(db)
    if not b.mine then b.first = b.last end   -- one round starts from the last one you waited for, and keeps its order
    return G.qpSet(ns.queueNext(b.mine and b.mine.bg, G.practice and 60 or G.intelLevel("player"), b.first))
end
function G.qpTick()
    if not G.qpOn() then return end
    local b, now = ns.queueBook(db), G.serverNow()
    ns.queueTrim(db, now)
    -- In a group or a battleground the wait is over.
    if b.mine and not G.practice and (G.groupSize() > 0 or G.instanceKind()) then
        b.mine = nil
        if not b.private then G.qpSend("off") end
        G.qpSayAt, G.qpOffAt = nil, nil
        G.qpDraw()
    end
    -- 0.253.0: after a reload the wait is told on. One that nobody was told of for 20 minutes is over.
    if b.mine and not G.qpSayAt then
        if now - (b.mine.said or b.mine.since) > ns.QUEUE_KEEP then b.mine = nil; G.qpDraw() else G.qpSayAt = time() end
    end
    if G.qpSayAt and time() >= G.qpSayAt then
        G.qpSayAt = b.mine and time() + ns.QUEUE_AGAIN or nil
        if b.mine then b.mine.said = now end
        if b.mine and not b.private then G.qpSend("wait", b.mine) elseif G.qpOffAt then G.qpSend("off") end
        G.qpOffAt = nil
    end
    G.qpMeet()
end
-- Each match is told once.
function G.qpMeet()
    local b, now = ns.queueBook(db), G.serverNow()
    for _, w in ipairs(ns.queueMates(db, now)) do
        local k = w.name:lower()
        if not b.told[k] and G.gatherOnline(w.name) then
            b.told[k] = now
            G.alert("queuemate", ("%s also waits alone for %s, %s. Ask on Looking for group"):format(w.name, w.bg, ns.queueMinutes(w, now)), {subject = w.name})
            G.qpDraw()
        end
    end
end
function G.qpAsk(name)
    assert(G.qpOn(), "Queue partner is off in Settings, Feature switches")
    if G.qpSample then return "Sample: nothing is sent" end
    assert(G.practiceOpen() or not G.instanceKind(), "Guild messages wait in here. Go outside first")
    local b, now, found = ns.queueBook(db), G.serverNow(), nil
    for _, w in ipairs(ns.queueMates(db, now)) do if ns.sameName(w.name, name) then found = w end end
    assert(found, tostring(name) .. " no longer waits")
    local k = found.name:lower()
    assert(not (b.asked[k] and now - b.asked[k].at < ns.QUEUE_ASK_GAP), "You asked a moment ago")
    assert(courier, "Not ready yet. Try again in a moment.")
    b.asked[k] = {name = found.name, at = now}
    courier.post(ns.buildQueue(me, "ask", b.mine, now), {[found.name] = true}, "Queue partner")
    G.qpDraw()
    return found.name .. " is asked to queue as two"
end
function G.qpYes(name)
    if G.qpSample then return "Sample: nothing is sent" end
    local b, k = ns.queueBook(db), tostring(name):lower()
    local a = assert(b.asks[k], "That ask is over")
    assert(courier, "Not ready yet. Try again in a moment.")
    b.asks[k] = nil
    G.askDone("queuemate")
    courier.post(ns.buildQueue(me, "yes", nil, G.serverNow()), {[a.by] = true}, "Queue partner")
    G.qpDraw()
    return a.by .. " knows. Leave your queue and wait for the invite"
end
function G.qpNo(name)
    ns.queueBook(db).asks[tostring(name):lower()] = nil
    G.askDone("queuemate")
    G.qpDraw()
    return "Ignored. Nobody is told"
end
function G.qpInvite(name)
    if G.qpSample then return "Sample: nobody is invited" end
    ns.queueBook(db).asked[tostring(name):lower()] = nil
    local msg = G.practice and ("In the real game this invites " .. name) or G.questInvite(name)
    G.qpDraw()
    return msg .. ". Queue again as two"
end
function G.onQueue(a)
    if type(a) ~= "table" or not G.qpOn() then return end
    if a.kind == "ask" then
        local b = ns.queueBook(db)
        if b.private or not b.mine then return end
        local ask = b.asks[a.by:lower()]
        local line = ("%s asks to queue as two for %s"):format(a.by, ask and ask.bg or "a battleground")
        G.alert("queuemateask", line .. ". Answer on Looking for group", {subject = a.by})
        G.askOne({key = "queuemate", title = "Queue partner", line = line, buttons = {{"Queue as two", function() return G.qpYes(a.by) end}, {"Not now", function() return G.qpNo(a.by) end}}})
    elseif a.kind == "yes" then G.alert("queuemateyes", a.by .. " will queue as two. Invite them", {subject = a.by})
    elseif a.kind == "wait" then G.qpMeet() end
    G.qpDraw()
end
function G.qpRows(max)
    if not G.qpOn() then return {} end
    local out, d, now = {}, G.qpDb(), G.serverNow()
    local b = ns.queueBook(d)
    local function add(...) if #out < max then out[#out+1] = {...} end end
    for _, a in pairs(b.asks) do add(("%s asks to queue as two for %s"):format(a.by, a.bg), "gold", "qpyes:" .. a.by, "Yes") end
    local done = {}
    for _, a in pairs(b.asked) do if a.yes then done[a.name:lower()] = true; add(a.name .. " will queue as two", "gold", "qpinvite:" .. a.name, "Invite") end end
    for _, w in ipairs(ns.queueMates(d, now)) do
        local k = w.name:lower()
        if not done[k] and (G.qpSample or G.gatherOnline(w.name)) then
            add(("%s waits alone for %s, %s%s"):format(w.name, w.bg, ns.queueMinutes(w, now), b.asked[k] and ", asked" or ""), nil, not b.asked[k] and "qpask:" .. w.name or nil, not b.asked[k] and "Ask" or nil)
        end
    end
    return out
end
-- The last line on Looking for group: what you wait for.
function G.qpOwnRow()
    if not G.qpOn() or not (G.practice or G.qpSample or (G.intelLevel("player") or 0) >= ns.QUEUE_GROUNDS[1].level) then return nil end
    local mine = ns.queueBook(G.qpDb()).mine
    if not mine and (G.groupSize() > 0 or not (G.practice or G.qpSample) and G.instanceKind()) then return nil end
    return {mine and ("You wait alone for %s. Select to change it"):format(mine.bg) or ns.queueBook(G.qpDb()).last and ("Waiting alone again? Select for %s"):format(ns.queueBook(G.qpDb()).last) or "Waiting alone for a battleground? Select to say which", nil, "qpset:"}
end
-- Hidden takes your wait back from the guild. Shared again tells it at once.
function G.qpHide()
    local b = ns.queueBook(db)
    if not b.private and b.mine then G.qpSend("off") end
    b.private = not b.private or nil
    if b.mine then G.qpSayAt = time() end
    G.qpDraw()
end
function G.qpSettings()
    G.settingChoice("Queue partner", "Shared", G.qpHide, function() return "Members waiting alone for the same battleground hear of each other", ns.queueBook(db).private and "Hidden" or "Shared" end)
end
function G.qpCmd(rest)
    local word = tostring(rest or ""):lower():match("^%s*(.-)%s*$")
    if word == "" then
        for _, r in ipairs(G.qpRows(20)) do print("|cffbb9a6eBlack Ledger:|r " .. r[1]) end
        local own = G.qpOwnRow()
        return own and own[1]:gsub("%. Select to change it", ""):gsub("Select to say which", "/bl queue and its name") or (not G.qpOn() and "Queue partner is off in Settings, Feature switches" or "No wait to show: battlegrounds are not open to you yet, or you are in a group")
    end
    if word == "off" then return G.qpSet(nil) end
    if word == "hide" then
        G.qpHide()
        return ns.queueBook(db).private and "Your queue is hidden, and you hear of nobody" or "Guildmates waiting for the same battleground are told"
    end
    return G.qpSet(assert(ns.queueGround(word), "Say warsong, arathi, alterac, hide or off"))
end
function G.practiceQueue()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.qpOn() then return false, "Queue partner is off in Settings, Feature switches." end
    if P.qpWho ~= P.as.name then P.qpWho, P.qpStep = P.as.name, 0 end
    P.qpStep = (P.qpStep or 0) % #ns.PRACTICE_QUEUE + 1
    local step, mate, b, now, line = ns.PRACTICE_QUEUE[P.qpStep], ns.practiceMate(P.as.name), ns.queueBook(db), G.serverNow(), nil
    local function hear(kind, w) G.onQueue(select(2, ns.receiveQueue(db, ns.decode(ns.buildQueue(mate, kind, w, now)), mate, me, roster, now))) end
    if step == "wait" or not b.mine then
        P.qpStep, b.private, b.waits, b.asks, b.asked = 1, nil, {}, {}, {}
        G.qpSet("Warsong Gulch")
        line = "you say you wait alone for Warsong Gulch, on Looking for group"
    elseif step == "mate" then
        hear("wait", {bg = "Warsong Gulch", since = now - 420})
        line = mate .. " waits for it too. Select Ask"
    elseif step == "yes" then
        b.asked[mate:lower()] = b.asked[mate:lower()] or {name = mate, at = now}
        hear("yes")
        line = mate .. " will queue as two. Select Invite"
    else
        hear("ask", {bg = "Warsong Gulch", since = now - 420})
        line = "now " .. mate .. " asks you. Select Queue as two or Not now"
    end
    G.qpDraw()
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.qpStep, #ns.PRACTICE_QUEUE, line) .. (P.qpStep < #ns.PRACTICE_QUEUE and " Next: /bl practice queue" or ""))
end

-- Blind spots (0.166.0, Roads.lua). On Claimed Grounds, its tracker and the maps. ------------------------------------------
function G.rdOn() return db and db.ui and G.featureOn("grounds") and G.featureOn("blindspots") or false end
-- Where members who share their place stand, and you.
function G.rdSpots()
    local out = {}
    for name, p in pairs(G.gm and G.gm.members or {}) do
        if p.mapID and p.x and p.y and not tostring(name):find(":", 1, true) then out[#out+1] = {mapID = p.mapID, x = p.x, y = p.y} end
    end
    local map, x, y = G.myMapSpot()
    if map and G.mapSharing() and not G.pvpPaused then out[#out+1] = {mapID = map, x = x, y = y} end
    return out
end
function G.rdSee(zone, spots) return ns.roadsWatched(db, zone, spots or G.rdSpots(), G.spotYards) end
function G.rdMarks()
    if not G.rdOn() or db.ui.roadMarks == false or G.instanceKind() then return {} end
    local out, spots = {}, G.rdSpots()
    for _, zone in ipairs((ns.groundsFor(db, time()))) do
        for _, r in ipairs((G.rdSee(zone, spots))) do
            out[#out+1] = {mapID = r.mapID, x = r.x, y = r.y, color = r.watched and {.95, .8, .35} or {ns.hue("bad", .75, .12, .1)}, label = r.name .. (r.watched and ": watched" or ": nobody watches it")}
        end
    end
    return out
end
-- One line for a ground, and what a click on it does: a pin on the first road nobody watches.
function G.rdLine(zone)
    if not G.rdOn() then return nil end
    local list, blind = G.rdSee(zone)
    local line = ns.roadsLine(list, blind)
    return line and (line .. (#blind > 0 and ". Select for a pin" or "")), #blind > 0 and function() return G.rdPin(blind[1]) end or nil
end
function G.rdPin(r)
    if not G.waypointTo({name = r.name, mapID = r.mapID, x = r.x, y = r.y}) then
        return "Could not set a map pin on " .. r.name .. "."
    end
    local watched = r.watched
    if watched == nil then
        for _, item in ipairs((G.rdSee(G.zoneName()))) do
            if item.n == r.n or item.name == r.name then watched = item.watched; break end
        end
    end
    return watched and (r.name .. " is on your map") or (r.name .. " is on your map. Nobody watches it")
end
-- Tracker lines: the roads of the ground you are on that nobody watches.
function G.rdRows(max)
    local zone, out = G.zoneName(), {}
    if not G.rdOn() or G.instanceKind() then return out end
    local on = false
    for _, z in ipairs((ns.groundsFor(db, time()))) do if z == zone then on = true end end
    if not on then return out end
    local _, blind = G.rdSee(zone)
    for _, r in ipairs(blind) do if #out < max then out[#out+1] = {"Unwatched: " .. r.name, "red", "road:" .. r.n, "Pin"} end end
    return out
end
function G.rdClick(what)
    local n = tonumber(tostring(what):match("^road:(%d+)$"))
    if not n then return nil end
    return G.rdPin(assert(ns.roadsOf(db, G.zoneName())[n], "You left the ground"))
end
function G.rdTick()
    if not G.rdOn() or (G.rdAt or 0) > time() - 5 then return end
    G.rdAt = time()
    local zone = not G.instanceKind() and G.zoneName() or nil
    local rows = G.rdRows(5)
    local key = ""
    for _, r in ipairs(rows) do key = key .. r[3] end
    if key ~= G.rdKey then G.rdKey = key; if G.drawTracker then pcall(G.drawTracker, "grounds") end end
    if zone ~= G.rdZone then
        G.rdZone = zone
        if #rows > 0 then
            local list, blind = G.rdSee(zone)
            G.alert("blindspot", ("%s: %d of %d roads have nobody on them. The Grounds tracker has a pin"):format(zone, #blind, #list), {subject = zone})
        end
    end
end
function G.rdMove(name)
    assert(G.rdOn(), "Blind spots is off in Settings, Feature switches")
    assert(myRank() == "Inner Council", "Only Inner Council moves a road")
    assert(G.practice or (courier and G.guildOK()), "Not ready yet. Try again in a moment.")
    local map, x, y = G.myMapSpot()
    local zone = G.zoneName()
    local r = assert(ns.roadNamed(db, zone, name), "No such road here. Type /bl blind to see their names")
    assert(map == r.mapID and x, "Stand on the road, outside, on " .. zone)
    local json = ns.buildRoad(me, zone, r.n, x, y, G.serverNow())
    local ok, why = ns.receiveRoad(db, ns.decode(json), me, roster, G.serverNow())
    assert(ok, tostring(why))
    if not G.practice and courier and G.guildOK() then courier.broadcast(json) end
    return G.heldAfter(r.name .. " now stands where you are, for the whole guild")   -- 0.263.0
end
function G.rdCmd(rest)
    local word, name = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    if word:lower() == "here" then return G.rdMove(name) end
    assert(G.rdOn(), "Blind spots is off in Settings, Feature switches")
    if word ~= "" then return G.rdPin(assert(ns.roadNamed(db, G.zoneName(), rest:match("^%s*(.-)%s*$")), "No such road on this ground")) end
    for _, zone in ipairs((ns.groundsFor(db, time()))) do
        local list = G.rdSee(zone)
        for _, r in ipairs(list) do print(("|cffbb9a6eBlack Ledger:|r %s, %s: %s"):format(zone, r.name, r.watched and "watched" or "nobody")) end
    end
    return "/bl blind and a road's name puts a pin on it"
end
function G.rdSettings()
    G.settingChoice("Blind spots", "On", function() db.ui.roadMarks = db.ui.roadMarks == false; pcall(G.mapTick) end,
        function() return "Roads into this week's grounds on the maps. Gold when a member is near", G.switchWord(db.ui.roadMarks ~= false) end)
end
function G.practiceRoads()
    if not G.practice then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.rdOn() then return false, "Blind spots is off in Settings, Feature switches." end
    local zone = ns.groundsFor(db, time())[1]
    local road = ns.roadsOf(db, zone)[1]
    local list, blind = ns.roadsWatched(db, zone, {{mapID = road.mapID, x = road.x, y = road.y}}, function(a, b) return a.x == b.x and a.y == b.y and 0 or 9999 end)
    return true, G.practiceSay(("Say a guildmate stands at %s. %s: %s."):format(road.name, zone, ns.roadsLine(list, blind)))
end
function G.moreCheckLine()
    return "  PvP cards, Queue partner and Blind spots: " .. ((G.can.levelSeen or G.intelLevel("target")) and "enemy levels show" or "no enemy level seen yet, target one")
        .. "; the game gives no answer about your queue, so you say it by hand; roads are drawn by hand, Inner Council moves them with /bl blind here."
end

-- A small card of our own on the screen (0.173.0): a title, lines with a button each, and a close button. Drag to move it.
-- place: where db.ui keeps its spot. act(self) of a button returns a line for chat.
function G.cardMake(name, place, width, rows)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetSize(width, 60)
    if f.SetFrameStrata then f:SetFrameStrata("HIGH") end
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving(); G.beginDrag(self, "Battle") end)
    f:SetScript("OnDragStop", function(self)
        G.endDrag(self); self:StopMovingOrSizing()
        local l, t = self:GetLeft(), self:GetTop()
        if db and db.ui and type(l) == "number" and type(t) == "number" then db.ui[place] = {l, t} end
    end)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints(f)
    f.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.bg:SetVertexColor(.051, .047, .043, .96)
    f.title = f:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
    f.title:SetPoint("TOPLEFT", 10, -9)
    f.line = f:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    f.line:SetWidth(width - 20)
    f.line:SetJustifyH("LEFT")
    f.rows = {}
    for i = 1, rows do
        local r = {text = f:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")}
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        r.text:SetWidth(width - 92)
        r.text:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -32 - (i - 1) * 22)
        r.button = G.cardButton(f, 64)
        r.button:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -28 - (i - 1) * 22)
        f.rows[i] = r
    end
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
    f.close:SetScript("OnClick", function() f:Hide(); if f.closed then f.closed() end end)
    f:Hide()
    return f
end
function G.cardButton(f, width)
    local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    b:SetSize(width, 20)
    b:SetScript("OnClick", function(self)
        local ok, msg = pcall(G.undoRun, self:GetText(), self.act)
        if msg then print("|cffbb9a6eBlack Ledger:|r " .. (tostring(msg):gsub("^.-:%d+: ", "")):gsub("%.$", "") .. ".") end
    end)
    return b
end
-- Where the member dragged it, else where it belongs.
function G.cardPlace(f, place, point, rel, relPoint, x, y)
    f:ClearAllPoints()
    local at = db.ui[place]
    if type(at) == "table" and tonumber(at[1]) and tonumber(at[2]) then f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at[1], at[2])
    elseif not pcall(f.SetPoint, f, point, rel, relPoint, x, y) then f:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
    pcall(G.lookPanel, f, f.bg)
    f:Show()   -- what is hidden is not painted
    pcall(G.skinAll, f)   -- 0.175.0: its buttons and boxes look like the window's own
    if ns.stream and ns.stream.on then pcall(G.stWalk, f) end
end

-- Mailbox help (0.173.0, Pay.lua). ------------------------------------------------------------------------------------------
function G.payOn() return db and db.ui and me and G.featureOn("mailpay") or false end
-- The game's own Send Mail page. In practice a pretend one, so a real mail is never touched.
function G.payPage()
    if G.practice or G.paySample then
        G.payPretend = G.payPretend or {name = "", subject = "", gold = ""}
        return nil, G.payPretend
    end
    local p = {name = _G.SendMailNameEditBox, subject = _G.SendMailSubjectEditBox, gold = _G.SendMailMoneyGold, silver = _G.SendMailMoneySilver,
        copper = _G.SendMailMoneyCopper, money = _G.SendMailSendMoneyButton, tab = _G.MailFrameTab2, page = _G.SendMailFrame, send = _G.SendMailMailButton}
    return p
end
function G.payRead()
    local p, pretend = G.payPage()
    if pretend then return {to = pretend.name, copper = (tonumber(pretend.gold) or 0) * 10000, cod = false} end
    local function text(box)
        if not box then return nil end
        local ok, v = pcall(box.GetText, box)
        return ok and G.readable(v) and v or nil
    end
    local cod = false
    if p.money then local ok, on = pcall(p.money.GetChecked, p.money); cod = ok and G.readable(on) and not on or false end
    return {to = tostring(text(p.name) or ""):match("^%s*(.-)%s*$"), cod = cod,
        copper = (tonumber(text(p.gold)) or 0) * 10000 + (tonumber(text(p.silver)) or 0) * 100 + (tonumber(text(p.copper)) or 0)}
end
function G.payGold()
    if G.practice or G.paySample or not GetMoney then return nil end
    local ok, v = pcall(GetMoney)
    return ok and G.readable(v) and tonumber(v) or nil
end
function G.payOwed()
    local list = G.paySample or ns.payDebts(db, me)
    return db.ui.payTogether and ns.payTogether(list) or list
end

-- While recording, compare the fields here. The helper receives only result codes.
function G.mailReading(p,filled)
    local d=filled.debt
    local case,total=0,0
    local parts=d.parts or {d}
    for _,part in ipairs(parts) do
        if part.kind~="placed" or part.hunter:lower()~=d.hunter:lower() then return 0,3 end
        local b=db.bounties[part.id]
        if not b or b.paid or b.claim~=part.claim then return 0,3 end
        total=total+part.gold
    end
    if #parts==1 and total==1 then case=1
    elseif #parts==2 and db.ui.payTogether and parts[1].id~=parts[2].id then case=2 end
    local function read(box)
        local value=box:GetText()
        if G.readable(value) and type(value)=="string" then return value end
    end
    local to,subject=read(p.name),read(p.subject)
    local gold,silver,copper=read(p.gold),read(p.silver),read(p.copper)
    local money=p.money:GetChecked()
    if not (to and subject and gold and silver and copper and G.readable(money)) then return 0,3 end
    local ok=money and to:lower()==filled.to:lower() and subject==ns.paySubject(d)
        and tonumber(gold)==total and (silver=="" or tonumber(silver)==0) and (copper=="" or tonumber(copper)==0)
    return case,ok and 1 or 2
end
-- One click fills in the name, the subject and the gold. You read it, and you press Send.
function G.payFill(d)
    assert(G.payOn(), "Mailbox help is off in Settings, Feature switches")
    local to = ns.payTo(roster, d.hunter)
    local p, pretend = G.payPage()
    G.paySent, G.payFilled = nil, nil
    if pretend then pretend.name, pretend.subject, pretend.gold = to or "", ns.paySubject(d), tostring(d.gold)
    else
        assert(G.payAt and p.name and p.subject, "Open a mailbox first")
        local function put(box, text) if box then pcall(box.SetText, box, text) end end
        if p.page and p.tab and not p.page:IsShown() then pcall(p.tab.Click, p.tab) end
        if p.money and p.money.GetChecked then
            local ok, on = pcall(p.money.GetChecked, p.money)
            if ok and G.readable(on) and not on then pcall(p.money.Click, p.money) end
        end
        put(p.name, to or ""); put(p.subject, ns.paySubject(d))
        put(p.gold, tostring(d.gold)); put(p.silver, ""); put(p.copper, "")
        if p.send and G.payHooked ~= p.send and p.send.HookScript then
            G.payHooked = p.send
            pcall(p.send.HookScript, p.send, "OnClick", function() if not (G.practice or G.paySample) then pcall(G.payPress) end end)
        end
    end
    local now = G.payRead()
    local goldOK, nameOK = now.copper == d.gold * 10000 and not now.cod, to ~= nil and now.to:lower() == to:lower()
    if not pretend then G.can.mailGold = goldOK end
    if to then G.payFilled = {debt = d, to = to} end
    if G.playFacts and not pretend then
        local f=G.playFacts
        f.mailFill=(f.mailFill or 0)+1
        f.mailCase,f.mailForm,f.mailPress,f.mailSent,f.mailPaid=0,3,0,0,0
        if G.payFilled then
            local ok,case,form=pcall(G.mailReading,p,G.payFilled)
            if ok then f.mailCase,f.mailForm=case,form end
        end
    end
    local mine = G.payGold()
    G.paySay = not to and ("Two members are called " .. d.hunter .. ". Write the full name yourself")
        or not nameOK and ("Write the name yourself: " .. to)
        or not goldOK and ("The game did not take the gold. Type " .. d.gold .. " gold yourself")
        or mine and mine < d.gold * 10000 and "You do not have enough gold for this"
        or "Filled in. Check it, then press Send"
    G.payDraw()
    return G.paySay
end
-- Send was pressed: what the page said at that moment. The game may still ask you, or refuse it.
function G.payPress()
    if not G.payFilled then G.paySent = nil return end
    G.paySent = {mail = G.payRead(), filled = G.payFilled, gold = G.payGold()}
    if G.playFacts and G.playFacts.mailForm==1 and not (G.practice or G.paySample) then
        local ok,case,form=pcall(G.mailReading,G.payPage(),G.payFilled)
        G.playFacts.mailPress=ok and case==G.playFacts.mailCase and form==1 and 1 or 3
    end
end
-- The game says the mail went out. Marked paid only when the name and the gold are the ones filled in, and your gold went down.
function G.payDone()
    local s = G.paySent
    G.paySent = nil
    if not (s and G.payOn()) then return nil end
    G.can.mailSent = true
    if G.playFacts and G.playFacts.mailPress==1 and G.payFilled==s.filled then G.playFacts.mailSent=1 end
    local function left()
        local now = G.payGold()
        return s.gold == nil or now == nil or now <= s.gold - s.filled.debt.gold * 10000
    end
    -- An edited mail is known at once. Only the right one waits for your gold to go down.
    if not ns.payMatch(s.filled, s.mail, ns.payDebts(db, me)) then return G.payMark(s) end
    local tries = 0
    local function look()
        tries = tries + 1
        if left() then return G.payMark(s) end
        if tries < 4 and C_Timer and C_Timer.After then C_Timer.After(tries, function() pcall(look) end)
        else G.paySay = "Your gold did not go down, so nothing was marked. Use Mark paid on Bounties"; G.payDraw() end
    end
    return look()
end
function G.payMark(s)
    local d, why = ns.payMatch(s.filled, s.mail, ns.payDebts(db, me))
    local facts=G.playFacts and G.playFacts.mailSent==1 and G.payFilled==s.filled and G.playFacts
    if G.payFilled == s.filled then G.payFilled = nil end
    if not d then
        G.paySay = "Not marked paid: " .. why
        G.payDraw()
        return nil, why
    end
    for _, p in ipairs(d.parts or {d}) do if p.kind == "share" then G.gbPaid(p) else G.bountyPaid(db.bounties[p.id]) end end
    if facts and facts.mailCase>0 then
        facts.mailPaid=1
        for _,part in ipairs(d.parts or {d}) do
            local b=db.bounties[part.id]
            if not b or b.claim~=part.claim then facts.mailPaid=3; break end
            if not b.paid then facts.mailPaid=2 end
        end
    end
    G.paySay = nil
    G.alert("mailpaid", ("Your %d gold to %s for %s is marked paid"):format(d.gold, d.hunter, ns.payFor(d)), {subject = d.id})
    G.payDraw()
    if frame:IsShown() then refresh() end
    return d
end
-- The one record both ways of paying write: the Mark paid button, and a mail the game confirmed.
function G.bountyPaid(b)
    local json = ns.buildBountyPaid(b, b.claim, me)
    local kind, why = ns.receiveBounty(db, json, ns.decode(json), me, me, roster)
    assert(kind == "bounty-paid", why or "Not saved")
    courier.broadcast(json)
end
function G.payEvent(event)
    if event == "MAIL_SEND_SUCCESS" then return G.payDone() end
    if event == "MAIL_FAILED" then
        if G.paySent then G.paySent = nil; G.paySay = "The mail was not sent. Nothing was marked"; G.payDraw() end
        return
    end
    G.paySent, G.payFilled, G.paySay = nil, nil, nil
    G.payAt = event == "MAIL_SHOW" or nil
    if G.payAt then G.can.mailbox = true; G.can.mailOpens = (G.can.mailOpens or 0) + 1 end
    G.payDraw()
end
-- The game's mailbox speaks here. In practice only opening and closing are kept in mind.
function G.onMailbox(event, kind)
    if event:find("^PLAYER_INTERACTION") then
        local mail = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.MailInfo
        if not (mail and G.readable(kind) and kind == mail) then return end
        event = event:find("SHOW$") and "MAIL_SHOW" or "MAIL_CLOSED"
    end
    if event == "MAIL_SHOW" and G.payAt then return end
    if G.practice then
        if event == "MAIL_SHOW" then G.payAt = true elseif event == "MAIL_CLOSED" then G.payAt = nil end
        return
    end
    G.payEvent(event)
    -- The game's window may open a moment after it says so.
    if event == "MAIL_SHOW" and C_Timer and C_Timer.After then C_Timer.After(.2, function() if G.payAt and not G.practice then pcall(G.payDraw) end end) end
end
-- Another character plays now, or practice ended: nothing filled in for the last one counts.
function G.payReset()
    G.paySent, G.payFilled, G.paySay, G.payPretend, G.paySample = nil, nil, nil, nil, nil
    if G.practice then G.practice.mailbox = nil end
    G.payDraw()
end
function G.payHide()
    if G.practice then G.practice.mailbox = nil else G.payAt = nil end
    if G.payCard then G.payCard:Hide() end
end
function G.payDraw()
    local show = G.paySample or G.payOn() and (G.practice and G.practice.mailbox or not G.practice and G.payAt)
    local list = show and G.payOwed() or {}
    if #list == 0 and not (show and G.paySay) then if G.payCard then G.payCard:Hide() end return nil end
    local f = G.payCard
    if not f then
        f = G.cardMake("UDLBlackLedgerMailPay", "mailPayAt", 320, ns.PAY_ROWS)
        f.closed = G.payHide
        G.payCard = f
    end
    local sum = 0
    for _, d in ipairs(list) do sum = sum + d.gold end
    f.title:SetText(#list == 0 and "Bounties: nothing owed" or ("Bounties you owe: %d gold"):format(sum))
    local shown = math.min(#list, ns.PAY_ROWS)
    for i, r in ipairs(f.rows) do
        local d = i <= shown and list[i] or nil
        r.text:SetShown(d ~= nil); r.button:SetShown(d ~= nil)
        if d then
            r.text:SetText(safeText(ns.payLine(d)))
            r.button:SetText("Fill in")
            r.button.act = function() return G.payFill(d) end
        end
    end
    local say = G.paySay or (#list > shown and ("%d more on Bounties"):format(#list - shown)) or (db.ui.payTogether and "One mail for each hunter. You press Send yourself" or "One mail for each. You press Send yourself")
    f.line:ClearAllPoints()
    f.line:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -32 - shown * 22)
    f.line:SetText(safeText(say))
    local lineH = math.max(14, math.ceil(tonumber((f.line:GetStringHeight())) or 14))
    f:SetHeight(38 + shown * 22 + lineH)
    local mail = _G.MailFrame
    if mail and mail:IsShown() then G.cardPlace(f, "mailPayAt", "TOPLEFT", mail, "TOPRIGHT", 8, 0)
    else G.cardPlace(f, "mailPayAt", "CENTER", UIParent, "CENTER", 0, 120) end
    f:Show()
    return f
end
function G.paySettings()
    G.settingChoice("Mailbox help", "Beside the mail", function() assert(db.ui.mailPayAt, "It is in its usual place. Drag it where you like"); db.ui.mailPayAt = nil; G.payDraw() end,
        function() return "Bounties you owe, beside an open mailbox. Drag it where you like", db.ui.mailPayAt and "Put it back" or "Beside the mail" end)
    -- What was filled in before the change counts for nothing: Fill in again.
    G.settingChoice("Debts to one hunter", "One mail each", function() db.ui.payTogether = not db.ui.payTogether and true or nil; G.payFilled, G.paySay = nil, nil; G.payDraw() end,
        function() return "Two bounties owed to the same hunter: a mail for each, or one mail for all", db.ui.payTogether and "One mail" or "One mail each" end)
end
function G.payCheckLine()
    return "  Mailbox help: " .. (not G.can.mailbox and "no mailbox opened yet"
        or not (_G.SendMailNameEditBox and _G.SendMailMoneyGold) and "the game's Send Mail page was not found, so mail by hand and use Mark paid"
        or G.can.mailGold == false and "the game does not take the gold, so type it yourself"
        or G.can.mailGold and "the name and the gold go in" or "the Send Mail page is there, nothing filled in yet")
        .. (G.can.mailSent and "; a sent mail was confirmed." or "; no sent mail confirmed yet.")
end
-- Practice: your guildmate claims a bounty of yours, a mail fails, and the next one pays. The mail page is a pretend one.
function G.practiceMail()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.payOn() then return false, "Mailbox help is off in Settings, Feature switches." end
    if P.mailWho ~= P.as.name then P.mailWho, P.mailStep = P.as.name, 0 end
    P.mailStep = (P.mailStep or 0) % #ns.PRACTICE_MAIL + 1
    local step, mate, line = ns.PRACTICE_MAIL[P.mailStep], ns.practiceMate(P.as.name), nil
    if step == "owe" then
        if not ns.canPlaceBounty(db, myRank()) then P.mailStep = 0; return false, "Play as a Knight or an Officer: /bl practice knight." end
        local json = ns.buildBounty({placer = me, target = "Dawnbrand", gold = 25, reason = "Practice", days = 7, today = G.today(), clock = G.serverNow() - 60})
        local r = ns.decode(json)
        ns.receiveBounty(db, json, r, me, me, roster)
        courier.broadcast(json)
        local claim = ns.buildBountyClaim({id = r.id}, mate, {target = "Dawnbrand", zone = G.zoneName(), at = G.serverNow(), source = "honorable kill"}, G.serverNow())
        ns.receiveBounty(db, claim, ns.decode(claim), mate, me, roster)
        P.mailbox, G.paySay = true, nil
        G.payDraw()
        line = mate .. " claimed your bounty on Dawnbrand. The panel stands by a pretend mailbox"
    else
        local d = ns.payDebts(db, me)[1]
        if not d then P.mailStep = 0; return false, "Nothing is owed. Type /bl practice mail to start again." end
        P.mailbox = true
        if step == "fill" then G.payFill(d); line = "Fill in wrote the name, the subject and " .. d.gold .. " gold on a pretend page"
        else
            if not G.payFilled then G.payFill(d) end
            G.payPress()
            G.payEvent(step == "fail" and "MAIL_FAILED" or "MAIL_SEND_SUCCESS")
            line = step == "fail" and "the mail failed, so nothing is marked and you still owe it" or "the mail went out, and the bounty is marked paid"
        end
    end
    if step == "sent" then P.mailbox = nil; G.payHide() end
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.mailStep, #ns.PRACTICE_MAIL, line) .. (P.mailStep < #ns.PRACTICE_MAIL and " Next: /bl practice mail" or ""))
end

-- Zone warnings (0.174.0, Peril.lua). --------------------------------------------------------------------------------------
function G.dangerOn() return db and db.ui and me and G.featureOn("zonedanger") or false end
function G.dangers() return G.dangerSample or ns.perilZones(db, G.serverNow()) end
function G.onTaxi()
    local ok, v = pcall(function() return UnitOnTaxi and UnitOnTaxi("player") end)
    return ok and G.readable(v) and v and true or false
end
-- One line as you enter a zone with ganks. On a flight it waits until you land, so the zones below stay quiet.
function G.dangerEnter()
    if not G.dangerOn() or G.instanceKind() then return nil end
    if G.onTaxi() then
        if not G.dangerWait and C_Timer and C_Timer.After then
            G.dangerWait = true
            C_Timer.After(5, function() G.dangerWait = nil; pcall(G.dangerEnter) end)
        end
        return nil
    end
    local zone, now = G.zoneName(), G.serverNow()
    local key = tostring(zone):lower()
    local z = G.dangers()[key]
    local line = z and ns.perilLine(z, now)
    if not line then return nil end
    -- Kept with the character, so a reload does not repeat the line.
    db.ui.dangerSaid = type(db.ui.dangerSaid) == "table" and db.ui.dangerSaid or {}
    local said = db.ui.dangerSaid
    for k, at in pairs(said) do if now - at >= ns.PERIL_REPEAT or at > now then said[k] = nil end end
    if said[key] then return nil end
    if not G.alert("zonedanger", line, {subject = key}) then return nil end
    said[key] = now
    return line
end

-- The flight map. The game has two: FlightMapFrame, whose points stand on its map, and the older TaxiFrame.
-- A mark of our own lies over a point and never takes the mouse, so hovering and clicking stay the game's.
function G.flightPoints()
    local out, map = {}, _G.FlightMapFrame
    local canvas = map and map:IsShown() and map.GetCanvas and map:GetCanvas()
    if canvas then
        G.can.flightMap = "FlightMapFrame"
        for _, pin in ipairs({canvas:GetChildren()}) do
            local node = type(pin) == "table" and pin.taxiNodeData
            if type(node) == "table" and pin:IsShown() and G.readable(node.name) then out[#out+1] = {frame = pin, name = node.name} end
        end
        return out, map, canvas
    end
    map = _G.TaxiFrame
    if not (map and map:IsShown()) then return out, nil end
    G.can.flightMap = "TaxiFrame"
    -- The older map has no names on its buttons. The list of flight points gives them by number.
    local names = {}
    local id = ns.gameObject(C_Map and C_Map.GetBestMapForUnit, "player")
    for _ = 1, 8 do
        if not id then break end
        local nodes = ns.gameObject(C_TaxiMap and C_TaxiMap.GetAllTaxiNodes, id)
        if type(nodes) == "table" and #nodes > 0 then
            for _, n in ipairs(nodes) do if G.readable(n.name) and G.readable(n.slotIndex) then names[n.slotIndex] = n.name end end
            break
        end
        local info = C_Map.GetMapInfo and C_Map.GetMapInfo(id)
        id = info and info.parentMapID and info.parentMapID > 0 and info.parentMapID or nil
    end
    for i = 1, 200 do
        local b = _G["TaxiButton" .. i]
        if not b then break end
        if b:IsShown() then out[#out+1] = {frame = b, name = names[i]} end
    end
    return out, map, _G.TaxiRouteMap or map
end
function G.flightTip(frame, name)
    if not (G.flightOpen and G.dangerOn() and GameTooltip) then return end
    if not name and frame.taxiNodeData then name = frame.taxiNodeData.name end
    local first = _G.GameTooltipTextLeft1
    if not name and first then name = first:GetText() end
    if not G.readable(name) then return end
    local z = G.dangers()[ns.flightZone(name)]
    if not (z and z.count > 0) then return end
    GameTooltip:AddLine(ns.perilCount(z), ns.hue("bad", 1, .35, .3))
    GameTooltip:Show()
end
function G.flightDraw()
    for _, m in ipairs(G.flightMarks or {}) do m:Hide() end
    if G.flightCard then G.flightCard:Hide() end
    if not (G.flightOpen and G.dangerOn()) then return 0 end
    local zones = G.dangers()
    local list = ns.perilList(zones)
    local points, map, canvas = G.flightPoints()
    if not map and not G.dangerSample then return 0 end
    local way, used, named = db.ui.flightWay or "both", 0, 0
    G.flightMarks, G.flightHooked = G.flightMarks or {}, G.flightHooked or {}
    for _, p in ipairs(points) do
        if p.name then named = named + 1 end
        if not G.flightHooked[p.frame] and p.frame.HookScript then
            G.flightHooked[p.frame] = true
            pcall(p.frame.HookScript, p.frame, "OnEnter", function(self) pcall(G.flightTip, self) end)
        end
        local z = p.name and zones[ns.flightZone(p.name)]
        if z and z.count > 0 and way ~= "list" then
            used = used + 1
            local m = G.flightMarks[used]
            if not m then
                m = CreateFrame("Frame", nil, canvas)
                m:EnableMouse(false)
                m.texture = m:CreateTexture(nil, "OVERLAY")
                m.texture:SetAllPoints(m)
                m.texture:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
                G.flightMarks[used] = m
            end
            m:SetParent(canvas)
            m:SetFrameLevel((p.frame:GetFrameLevel() or 1) + 5)
            m:ClearAllPoints()
            m:SetPoint("CENTER", p.frame, "CENTER", 0, 0)
            local w = p.frame:GetWidth()
            w = type(w) == "number" and w > 0 and w or 16
            m:SetSize(w * 1.3, w * 1.3)
            local r, g, b = ns.hue("bad", .95, .1, .08)
            m.texture:SetVertexColor(r, g, b, .5)
            m:Show()
        end
    end
    if map then G.can.flightTint = named > 0 end
    -- No point could be read, or the member wants the list: the zones stand beside the map.
    if #list > 0 and (way ~= "tint" or named == 0) then G.flightList(list, map) end
    return used
end
function G.flightList(list, map)
    local f = G.flightCard
    if not f then
        f = G.cardMake("UDLBlackLedgerFlightList", "flightListAt", 250, ns.PERIL_ROWS)
        for _, r in ipairs(f.rows) do r.button:Hide(); r.text:SetWidth(230) end
        G.flightCard = f
    end
    local shown = math.min(#list, ns.PERIL_ROWS)
    f.title:SetText("Ganks in the last hour")
    for i, r in ipairs(f.rows) do
        local z = i <= shown and list[i]
        r.text:SetShown(z and true or false)
        r.text:ClearAllPoints()
        r.text:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -30 - (i - 1) * 16)
        if z then r.text:SetText(safeText(("%s: %d%s"):format(z.zone, z.count, z.enemy and ", last " .. z.enemy or ""))) end
    end
    f.line:SetText(#list > shown and ("%d more zones"):format(#list - shown) or "")
    f.line:ClearAllPoints()
    f.line:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -30 - shown * 16)
    f:SetHeight(38 + shown * 16 + (#list > shown and 16 or 0))
    if map then G.cardPlace(f, "flightListAt", "TOPLEFT", map, "TOPRIGHT", 8, 0) else G.cardPlace(f, "flightListAt", "CENTER", UIParent, "CENTER", 0, 120) end
    f:Show()
end
-- While the map is open the points are read again each second: the game moves and reuses them as you zoom.
function G.flightTick(gen)
    if not G.flightOpen or (gen and gen ~= G.flightGen) then return end
    pcall(G.flightDraw)
    local cur = gen or G.flightGen
    if C_Timer and C_Timer.After then C_Timer.After(1, function() pcall(G.flightTick, cur) end) end
end
function G.onFlightMap(event)
    if event == "TAXIMAP_OPENED" then
        if G.flightOpen then return end
        G.flightOpen = true
        G.flightGen = (G.flightGen or 0) + 1
        local gen = G.flightGen
        if C_Timer and C_Timer.After then C_Timer.After(.1, function() pcall(G.flightTick, gen) end) end
    else
        G.flightOpen = nil
        G.flightGen = (G.flightGen or 0) + 1
    end
    pcall(G.flightDraw)
end
function G.dangerSettings()
    G.settingChoice("Flight map", "Both", function()
        local now = db.ui.flightWay or "both"
        db.ui.flightWay = now == "both" and "tint" or now == "tint" and "list" or nil
        pcall(G.flightDraw)
    end, function()
        return "How the flight map shows zones with ganks in the last hour",
            ({tint = "Tint the points", list = "List beside", both = "Both"})[db.ui.flightWay or "both"] or "Both"
    end)
end
function G.dangerCheckLine()
    return "  Zone warnings: " .. (not G.can.flightMap and "no flight map opened yet. Open one and check again."
        or ("this game opens %s; %s."):format(G.can.flightMap, G.can.flightTint and "its points can be tinted" or "its points have no names, so the list stands beside it"))
end
-- Practice: a practice guildmate is ganked here, the zone line comes, then the list for a flight map.
function G.practiceDanger()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.dangerOn() then return false, "Zone warnings is off in Settings, Feature switches." end
    if P.dangerWho ~= P.as.name then P.dangerWho, P.dangerStep = P.as.name, 0 end
    P.dangerStep = (P.dangerStep or 0) % #ns.PRACTICE_DANGER + 1
    local now, mate, spot, line = G.serverNow(), ns.practiceMate(P.as.name), .5, nil
    if ns.PRACTICE_DANGER[P.dangerStep] == "zone" then
        local zone = G.zoneName() ~= "" and G.zoneName() or "Durotar"
        for i, kind in ipairs({"killed", "attacked"}) do
            local json = ns.buildGank(mate, kind, i == 1 and "Dawnbrand" or "Stillwater", 1, spot, spot, zone, now - i * 600)
            ns.noteGank(db, ns.decode(json), mate, now)
        end
        local z = ns.perilZones(db, now)[zone:lower()]
        line = ns.perilLine(z, now)
        G.alert("zonedanger", line, {force = true})
        line = "you enter " .. zone .. " and one line warns you"
    else
        local list = ns.perilList(ns.perilZones(db, now))
        if #list == 0 then P.dangerStep = 0; return false, "No ganks yet. Type /bl practice danger to start again." end
        G.flightList(list, nil)
        if C_Timer and C_Timer.After then C_Timer.After(20, function() if not G.flightOpen and G.flightCard then G.flightCard:Hide() end end) end
        line = "at a flight master those zones are tinted, or listed like this"
    end
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.dangerStep, #ns.PRACTICE_DANGER, line) .. (P.dangerStep == 1 and " Next: /bl practice danger" or ""))
end

-- Guild sightings and Track (0.175.0, Sight.lua). --------------------------------------------------------------------------
function G.sightsOn() return db and db.ui and me and G.featureOn("sightings") or false end
-- Each second, with the enemies the scan just read. Open world only. In practice the real world is not reported.
function G.canShareSights()
    return db.shareLocation ~= false and not db.ui.sightsMute and not (db.ui.pauseInPvP and G.inPvP())
        and G.sightsOn() and not G.practice and not G.instanceKind()
end
function G.sightClearOff()
    if not (db and db.ui) or G.sightsOn() then return end
    if G.trackArrow or G.trackArrows or G.trackHasPin or db.ui.trackPin or db.ui.tracked then
        if not G.practice then G.trackUnpin() end
        db.ui.tracked, db.ui.trackedAt = nil, nil
    end
end
function G.sightTick()
    G.pvpEnsureHooks()
    if not G.sightsOn() then G.sightClearOff(); return end
    if G.practice or G.sightSample or G.instanceKind() then return end
    if db.shareLocation == false then
        if G.wraithWalk or G.rise then return end
        if UnitIsDeadOrGhost then
            local okD, dead = pcall(UnitIsDeadOrGhost, "player")
            if not okD or not G.readable(dead) or dead then return end
        end
    end
    local now, t, spot = G.serverNow(), time(), nil
    for _, enemy in pairs(G.nearby) do
        if t - (enemy.lastSeen or 0) <= 1 and not enemy.sample and enemy.source ~= "practice" and not ns.practiceEnemy(enemy.name) then
            if not spot then
                local map, x, y = G.myMapSpot()
                if not map then return end
                spot = {zone = G.zoneName(), mapID = map, x = x, y = y}
            end
            local e = ns.sightMine(db, me, enemy, spot, now)
            if e then e.localOnly = not G.canShareSights() or nil end
            if e and G.isTracked(e.name) then G.trackMove(e) end
        end
    end
    if not (courier and courier.murmur and G.canShareSights() and G.guildOK()) then return end
    G.sightClock = G.sightClock or {}
    if not ns.sightReady(G.sightClock, now) or courier.murmuring() then return end
    local list = ns.sightBatch(G.sightClock, db, next(ns.sights(db)) and ns.sightWanted(db, G.today()) or {}, now, math.random)
    if not list then return end
    courier.murmur(ns.buildSights(me, list, now))
    ns.sightTold(list, now, me)
end
-- A guildmate's list came in.
function G.onSights(news)
    if not G.sightsOn() then return end
    pcall(G.seenSweep)
    for _, e in ipairs(type(news) == "table" and news or {}) do if G.isTracked(e.name) then G.trackMove(e, true) end end
end

-- Track: one enemy at a time, a map pin where a guildmate stood when they saw them. The pin is only ever ours to move.
function G.isTracked(name)
    local t = db and db.ui and db.ui.tracked
    return t and t:lower() == ns.shortName(tostring(name or "")):lower() or false
end
function G.trackPinMine()
    local p = db.ui.trackPin
    if not (p and C_Map and C_Map.GetUserWaypoint) then return false end
    local at = ns.gameObject(C_Map.GetUserWaypoint)
    local x, y = ns.mapXY(type(at) == "table" and at.position)
    return x and G.readable(at.uiMapID) and at.uiMapID == p.mapID and math.abs(x - p.x) < .002 and math.abs(y - p.y) < .002 or false
end
function G.trackUnpin()
    if TomTom and TomTom.RemoveWaypoint then
        for _, uid in ipairs(G.trackArrows or {}) do pcall(TomTom.RemoveWaypoint, TomTom, uid) end
        if G.trackArrow then pcall(TomTom.RemoveWaypoint, TomTom, G.trackArrow) end
    end
    if db.ui.trackPin and G.trackPinMine() and C_Map and C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
    G.trackArrow, G.trackArrows, G.trackHasPin, db.ui.trackPin = nil, nil, nil, nil
end
-- Sets the pin. first: you just chose this enemy, so it may take the place of a pin you set yourself. Later moves never do.
function G.trackPlace(e, first)
    if G.practice then G.trackHasPin = false; return "practice" end
    local title = e.name .. ", seen near here"
    if TomTom and TomTom.AddWaypoint and (TomTom.RemoveWaypoint or not G.trackArrow) then
        if TomTom.RemoveWaypoint then G.trackUnpin() end
        local ok, uid = ns.otherCall("tomtom", TomTom.AddWaypoint, TomTom, e.mapID, e.x, e.y, {title = title, persistent = false, minimap = true, world = true, from = "Black Ledger"})
        if ok then
            G.trackArrow = uid ~= nil and uid or true
            G.trackArrows = G.trackArrows or {}
            if uid ~= nil then G.trackArrows[#G.trackArrows + 1] = uid end
            G.can.track = "TomTom"
            G.trackHasPin = true
            return "tomtom"
        end
    end
    if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
        local okAsk, can = pcall(function() return not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(e.mapID) end)
        if okAsk and can then
            -- A pin that is gone from the map is nobody's: only one you set yourself stays.
            if not first and not G.trackPinMine() then
                local there, _, read = ns.gameObject(C_Map.GetUserWaypoint)
                if not read or there then G.trackHasPin = false; return "yours" end
            end
            if ns.setMapPin(e) then
                if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
                db.ui.trackPin = {mapID = e.mapID, x = e.x, y = e.y}
                G.can.track = "map"
                G.trackHasPin = true
                return "map"
            end
        end
    end
    G.can.track = "none"
    G.trackHasPin = false
    return nil
end
function G.trackSpot(e) return ("%s, %d, %d"):format(tostring(e and e.zone or ""), math.floor((tonumber(e and e.x) or 0) * 100 + .5), math.floor((tonumber(e and e.y) or 0) * 100 + .5)) end
function G.trackMove(e, heard)
    local t = db.ui
    if t.trackedAt and e.at <= t.trackedAt then return end
    -- An enemy before your own eyes moves the pin now and then, and says nothing.
    if not heard and t.trackedAt and e.at - t.trackedAt < 15 then return end
    t.trackedAt = e.at
    local how = G.trackPlace(e)
    if heard then
        G.alert("tracked", ("%s seen near here: %s, by %s%s"):format(e.name, G.trackSpot(e), e.by, how == "yours" and ". Your own map pin stays" or ""), {subject = e.name:lower()})
    end
    if frame:IsShown() and activeView == "intel" then refresh() end
end
function G.trackStart(name)
    G.pvpEnsureHooks()
    assert(G.sightsOn(), "Guild sightings is off in Settings, Feature switches")
    local e = ns.sightsPrune(db, G.serverNow())[ns.shortName(tostring(name or "")):lower()]
    assert(e, "Nobody has seen " .. (tostring(name or "") ~= "" and tostring(name) or "that enemy") .. " in the last 30 minutes")
    if not G.practice then G.trackUnpin() end
    db.ui.tracked, db.ui.trackedAt = e.name, e.at
    local how = G.trackPlace(e, true)
    if frame:IsShown() then refresh() end
    return ("Tracking %s. %s near here: %s, by %s"):format(e.name, (how == "tomtom" or how == "map") and "A pin marks the spot. Seen" or "Seen", G.trackSpot(e), e.by)
end
function G.trackStop()
    local name = db.ui.tracked
    if not name then return "You are not tracking anyone" end
    if not G.practice then G.trackUnpin() end
    db.ui.tracked, db.ui.trackedAt = nil, nil
    if frame:IsShown() then refresh() end
    return "Stopped tracking " .. name
end
-- The Track button: stops, or starts on the enemy in your target, or on the one the list shows first.
function G.trackPress()
    local now = G.pickNow()
    if G.trackPressed and now - G.trackPressed.at < 0.4 and (db.ui.tracked ~= nil) == (G.trackPressed.action == "start") then
        return G.trackPressed.msg
    end
    if db.ui.tracked then
        local msg = G.trackStop()
        G.trackPressed = {at = now, action = "stop", msg = msg}
        return msg
    end
    local name = G.enemyIn("target")
    if name then
        local msg = G.trackStart(name)
        G.trackPressed = {at = now, action = "start", msg = msg}
        return msg
    end
    local list = {}
    for _, z in ipairs(ns.sightZones(db, G.serverNow(), G.zoneName(), ns.sightWanted(db, G.today()))) do
        for _, r in ipairs(z.rows) do list[#list+1] = r.e.name end
    end
    if G.picks and G.picks.intel_top and G.picks.intel_top.id ~= nil then
        return G.pvpGuard("intel_top", list, 1, function(n) return n end, function(n)
            local msg = G.trackStart(n)
            G.trackPressed = {at = now, action = "start", msg = msg}
            return msg
        end)
    end
    if list[1] then
        local msg = G.trackStart(list[1])
        G.trackPressed = {at = now, action = "start", msg = msg}
        return msg
    end
    error("Nobody has been seen in the last 30 minutes")
end
function G.trackCmd(rest)
    rest = tostring(rest or ""):match("^%s*(.-)%s*$")
    if rest:lower() == "stop" then return G.trackStop() end
    if rest == "" then return G.trackPress() end
    return G.trackStart(rest)
end

-- The rows on Enemy intelligence. go: line text to a click that tracks that enemy.
function G.sightRows(rows, go)
    G.pvpEnsureHooks()
    G.pvpCheckDb()
    if G.trackButton then
        G.trackButton:SetShown(G.sightsOn())
        G.trackButton:SetText(db.ui.tracked and "Stop tracking" or "Track")
    end
    G.sightSecond = {}
    if not G.sightsOn() then G.sightClearOff(); G.pickMark("intel_top", nil, nil) return end
    local now = G.serverNow()
    local zones = ns.sightZones(db, now, G.zoneName(), ns.sightWanted(db, G.today()))
    local top = zones[1] and zones[1].rows[1] and zones[1].rows[1].e.name or nil
    G.pickMark("intel_top", top, top and 1 or nil)
    if db.ui.tracked then
        local hasPin = not G.practice and (G.trackHasPin == true or (G.trackHasPin == nil and ((G.can.track and G.can.track ~= "none") or (G.can.track == nil and db.ui.trackPin and G.trackPinMine()))))
        rows[#rows+1] = hasPin
            and ("Tracking " .. safeText(db.ui.tracked) .. ". The pin is where a guildmate stood: seen near here.")
            or ("Tracking " .. safeText(db.ui.tracked) .. ". Seen near here (no map pin here).")
        rows[#rows+1] = ""
    end
    rows[#rows+1] = "Seen by the guild in the last 30 minutes:"
    if #zones == 0 then rows[#rows+1] = "  No enemy player seen yet." end
    local shown, all = 0, 0
    for _, z in ipairs(zones) do
        all = all + #z.rows
        if shown < ns.SIGHT_ROWS then rows[#rows+1] = ("  %s%s, %d seen"):format(safeText(z.zone), z.here and " (you are here)" or "", #z.rows) end
        for _, r in ipairs(z.rows) do
            if shown < ns.SIGHT_ROWS then
                shown = shown + 1
                local line = safeText(ns.sightLine(r.e, r.want, now))
                rows[#rows+1] = "  \226\128\162 " .. line
                local name = r.e.name
                go[line] = function() G.trackSay(name) end
                if G.isTracked(name) then go[go[line]] = "Stop" end
                G.sightSecond[line] = G.glRow(r.e)
            end
        end
    end
    if all > shown then rows[#rows+1] = ("  %d more not shown."):format(all - shown) end
    rows[#rows+1] = ""
end
function G.trackSay(name)
    local ok, msg = pcall(G.isTracked(name) and G.trackStop or G.trackStart, name)
    msg = tostring(msg):gsub("^.-:%d+: ", "")
    print("|cffbb9a6eBlack Ledger:|r " .. msg .. ".")
    return ok
end
function G.sightSettings()
    G.settingChoice("Share enemies you see", "On", function()
        db.ui.sightsMute = not db.ui.sightsMute and true or nil
        if db.ui.sightsMute and courier and courier.clearSights then courier.clearSights() end
    end,
        function() return "Shares enemy names and your position only when location sharing is on", G.switchWord(not db.ui.sightsMute) end)
    G.settingChoice("Layer button", "Under 15 min", function() db.ui.layerAge = ns.cycleNext(ns.LAYER_AGES, ns.layerMinutes(db.ui)); refresh() end,
        function() return "How old a sighting may be to have Layer beside it. Layer asks who saw the enemy for an invite", "Under " .. ns.layerMinutes(db.ui) .. " min" end)
    G.settingChoice("Asks for your layer", "On", function() G.glAskable(db.ui.layerAskOff == true) end,
        function() return "Members may ask you for an invite to the layer where you saw an enemy", G.switchWord(not db.ui.layerAskOff) end)
end
function G.sightCheckLine()
    local n = 0
    for _ in pairs(db and ns.sights(db) or {}) do n = n + 1 end
    return ("  Guild sightings: %d on the list; "):format(n) .. (G.can.track == "none" and "the game takes no map pin here, so Track says the zone and the spot."
        or G.can.track and "Track sets a pin (" .. (G.can.track == "map" and "the game's map" or "TomTom") .. ")." or "no pin set yet, press Track on Enemy intelligence.")
end
-- Practice: a practice guildmate reports three enemies, you track one, it moves, you stop. No real pin and no guild message.
function G.practiceSights()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.sightsOn() then return false, "Guild sightings is off in Settings, Feature switches." end
    if P.sightWho ~= P.as.name then P.sightWho, P.sightStep = P.as.name, 0 end
    P.sightStep = (P.sightStep or 0) % #ns.PRACTICE_SIGHTS + 1
    local step, now, mate, line = ns.PRACTICE_SIGHTS[P.sightStep], G.serverNow(), ns.practiceMate(P.as.name), nil
    local zone = G.zoneName() ~= "" and G.zoneName() or "Durotar"
    local function report(list)
        for _, e in ipairs(list) do e.zone, e.mapID, e.at = zone, 1, e.at or now end
        local _, news = ns.receiveSights(db, ns.decode(ns.buildSights(mate, list, now)), mate, roster, now)
        G.onSights(news)
    end
    if step == "list" then
        G.trackStop()
        db.sights = {}
        report({{name = "Dawnbrand", level = 60, class = "PALADIN", guild = "Silver Hand", x = .42, y = .31, at = now - 90}, {name = "Stillwater", level = 58, class = "MAGE", x = .40, y = .33, at = now - 70}, {name = "Brightmane", level = 60, class = "WARRIOR", x = .44, y = .30, at = now - 60}})
        line = mate .. " saw three enemies in " .. zone .. ". They are on Enemy intelligence"
    elseif step == "track" then
        if not next(ns.sightsPrune(db, now)) then P.sightStep = 0; return false, "Nobody on the list. Type /bl practice sights to start again." end
        G.trackStart("Dawnbrand")
        line = "you track Dawnbrand. In the real game a map pin marks the spot"
    elseif step == "move" then
        report({{name = "Dawnbrand", level = 60, class = "PALADIN", guild = "Silver Hand", x = .55, y = .40}})
        line = "Dawnbrand was seen again, so the pin moves and one quiet line says so"
    else line = G.trackStop() end
    if frame:IsShown() then refresh() end
    return true, G.practiceSay(("Step %d of %d: %s."):format(P.sightStep, #ns.PRACTICE_SIGHTS, line) .. (P.sightStep < #ns.PRACTICE_SIGHTS and " Next: /bl practice sights" or ""))
end

-- The camping card (0.176.0, Recap.lua). -----------------------------------------------------------------------------------
-- The same enemy killed you twice in five minutes, in the open world. Nothing is sent until you press a button.
function G.campOn() return db and db.ui and me and G.featureOn("camping") or false end
function G.campCheck(name, tags)
    if not (name and G.campOn()) or G.instanceKind() then return nil end
    local camped = false
    for _, t in ipairs(tags or {}) do if t == "camper" then camped = true end end
    if not camped then return nil end
    db.ui.campSaid = type(db.ui.campSaid) == "table" and db.ui.campSaid or {}
    if not ns.campDue(db.ui.campSaid, name, time()) then return nil end
    G.alert("camping", ("%s killed you twice in 5 minutes. The card can call the guild"):format(name), {subject = name:lower()})
    return G.campShow(name)
end
function G.campShow(name)
    G.camp = {name = ns.shortName(name), till = time() + ns.CAMP_SHOW}
    return G.campDraw()
end
function G.campHide() G.camp = nil; if G.campCard then G.campCard:Hide() end return "Closed" end
function G.campMake()
    local f = G.cardMake("UDLBlackLedgerCamping", "campAt", 388, 0)   -- 0.253.0: 8 between all of its pieces
    f.closed = G.campHide
    f.line:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -30)
    f.call, f.bounty, f.away = G.cardButton(f, 100), G.cardButton(f, 100), G.cardButton(f, 100)
    f.call:SetText("Call to Arms"); f.away:SetText("Dismiss")
    f.call.udlMain = true
    f.call:SetPoint("BOTTOMLEFT", 10, 10)
    f.away:SetPoint("BOTTOMRIGHT", -10, 10)
    f.gold = CreateFrame("EditBox", "UDLBlackLedgerCampGold", f, "InputBoxTemplate")
    f.gold:SetSize(38, 20)
    f.gold:SetAutoFocus(false)
    f.gold:SetNumeric(true)
    f.gold:SetMaxLetters(5)
    f.gold:SetPoint("LEFT", f.call, "RIGHT", 8, 0)
    f.gold:SetScript("OnEscapePressed", f.gold.ClearFocus)
    f.gold:SetText(tostring(db.ui.campGold or 5))
    -- The Release Spirit window stands in the dialog layer near the top. This card is in a lower layer, below the middle.
    f:SetHeight(82)
    f.call.act = function()
        if G.camp and G.camp.sample then return "Sample only. Nothing was sent" end
        local msg = G.callToArms()
        if G.camp then G.camp.say = "Call sent. Guildmates see where you are" end
        G.campDraw()
        return msg
    end
    f.bounty.act = function() return G.campBounty() end
    f.away.act = G.campHide
    return f
end
function G.campBounty()
    local c = assert(G.camp, "The card is closed")
    if c.sample then return "Sample only. Nothing was sent" end
    local offer, b = ns.campOffer(db, c.name, myRank(), G.today())
    if offer == "pledge" then
        local gold = tonumber(G.campCard.gold:GetText())
        assert(gold and gold > 0, "Write how much gold you pledge")
        local msg = G.pledge(gold, b)
        db.ui.campGold = gold
        c.say = ("You pledged %d gold on %s"):format(gold, c.name)
        G.campDraw()
        return msg
    end
    assert(offer == "place", "A bounty on " .. c.name .. " is open already")
    -- Opens the form with the name written in. You send it there. 0.253.0: on one enemy, not a whole guild.
    G.placeGuild = nil
    if frame:IsShown() then showView("placebounty") else G.openView("placebounty") end
    if UDLBlackLedgerBountyTarget then UDLBlackLedgerBountyTarget:SetText(c.name) end
    G.campHide()
    return "Write the gold and place the bounty on this screen"
end
function G.campDraw()
    local c = G.camp
    if not (c and (c.sample or G.campOn())) then if G.campCard then G.campCard:Hide() end return nil end
    local f = G.campCard
    if not f then f = G.campMake(); G.campCard = f end
    local offer, b
    if c.sample then offer = "pledge" else offer, b = ns.campOffer(db, c.name, myRank(), G.today()) end
    f.title:SetText(safeText(c.name) .. " is camping you")
    f.bounty:SetShown(offer ~= nil)
    f.gold:SetShown(offer == "pledge")
    f.bounty:ClearAllPoints()
    -- The same eight-pixel gap for the two, three and four-control layouts.
    local w = offer == "pledge" and 102 or offer and 117 or 180
    f.call:SetWidth(w)
    f.away:SetWidth(w)
    f.bounty:SetWidth(offer == "pledge" and 102 or 118)
    if offer == "pledge" then f.bounty:SetText("Pledge gold"); f.bounty:SetPoint("LEFT", f.gold, "RIGHT", 8, 0)
    elseif offer == "place" then f.bounty:SetText("Place bounty"); f.bounty:SetPoint("LEFT", f.call, "RIGHT", 8, 0) end
    f.line:SetText(safeText(c.say or offer == "pledge" and "Killed you twice in 5 minutes. An automatic bounty is open"
        or b and ("Killed you twice in 5 minutes. %s put %d gold on them"):format(b.placer, b.gold) or "Killed you twice in 5 minutes. Nothing is sent until you press"))
    local lineH = math.max(16, math.ceil(tonumber((f.line:GetStringHeight())) or 16))
    f:SetHeight(math.max(82, 66 + lineH))
    G.can.camp = true
    local okDead, dead = pcall(function() return UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") end)
    if okDead and G.readable(dead) and dead then G.can.campDead = true end
    if not f:IsShown() then G.cardPlace(f, "campAt", "CENTER", UIParent, "CENTER", 0, -130)
    elseif G.lookPanel then pcall(G.lookPanel, f, f.bg) end
    f:Show()
    return f
end
-- Each second while the card shows: an automatic bounty may open a moment after the death.
function G.campTick()
    local c = G.camp
    if not c then return end
    if time() >= c.till or not c.sample and (G.instanceKind() or not G.campOn()) then G.campHide() return end
    G.campDraw()
end
function G.campSettings()
    G.settingChoice("Camping card", "Below the middle", function() assert(db.ui.campAt, "It is in its usual place. Drag it where you like"); db.ui.campAt = nil; if G.campCard then G.campCard:Hide() end; pcall(G.campDraw) end,
        function() return "Shows when one enemy kills you twice in 5 minutes. Drag it where you like", db.ui.campAt and "Put it back" or "Below the middle" end)
end
function G.campCheckLine()
    return "  Camping card: " .. ((G.can.campDead and "it showed while you were dead") or G.can.camp and "it showed" or "not shown yet. /bl test camping shows a sample, also while dead") .. "."
end
-- Practice: the same practice enemy kills you twice. The card's buttons then work, and reach only practice characters.
function G.practiceCamp()
    local P = G.practice
    if not P then return false, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return false, "Practice world is off in Settings, Practice." end
    if not G.campOn() then return false, "Camping card is off in Settings, Feature switches." end
    if G.instanceKind() then return false, "The card is for the open world only." end
    if P.campWho ~= P.as.name then P.campWho, P.campStep = P.as.name, 0 end
    P.campStep = (P.campStep or 0) % #ns.PRACTICE_CAMP + 1
    if P.campStep == 1 then db.ui.campSaid = nil; G.campHide() end
    local off = P.mateOff
    P.mateOff = true
    local ok, why = G.practiceEnemy("dawnbrand")
    if ok then ok, why = G.practiceDeath() end
    P.mateOff = off
    if ok == false then P.campStep = P.campStep - 1; return false, tostring(why) end
    return true, G.practiceSay(("Step %d of %d: %s"):format(P.campStep, #ns.PRACTICE_CAMP,
        P.campStep == 1 and "Dawnbrand killed you once. Next: /bl practice camp" or G.camp and "twice in 5 minutes, so the card is up. Its buttons reach only practice characters."
            or "twice, and no card. It comes once every 10 minutes for one enemy."))
end

-- Practice in steps (0.177.0): the checks every walk shares. Returns the practice, the step's word and its number, or nil and why.
function G.practiceStep(key, steps, on, name)
    local P = G.practice
    if not P then return nil, "Practice is off. Type /bl practice first." end
    if not G.featureOn("practiceworld") then return nil, "Practice world is off in Settings, Practice." end
    if not on then
        for _, f in ipairs(ns.FEATURES) do if f.name == name and f.head then return nil, ns.guildOff(f.key) and name .. " was turned off by Inner Council." or name .. " is off in Settings, " .. f.head .. "." end end
        return nil, name .. " is off in Settings, Feature switches."
    end
    P.steps = P.steps or {}
    local s = P.steps[key]
    if not s or s.who ~= P.as.name then s = {who = P.as.name, n = 0}; P.steps[key] = s end
    s.n = s.n % #steps + 1
    return P, steps[s.n], s.n
end
function G.practiceTold(word, n, of, line)
    return true, G.practiceSay(("Step %d of %d: %s.%s"):format(n, of, line, n < of and " Next: /bl practice " .. word or ""))
end

-- Your own time beside realm time (0.177.0, Calendar.lua). -----------------------------------------------------------------
function G.ownShift()
    if not (db and db.ui and G.featureOn("owntime")) then return nil end
    if G.ownPretend then return G.ownPretend end
    return ns.ownShift(G.realmNow(), date("%Y-%m-%d %H:%M"))
end
function G.ownText(when)
    local t = ns.ownTime(when, G.ownShift())
    return t and " (" .. t .. ")" or ""
end
function G.ownCheckLine()
    local now = G.realmNow()
    local own = ns.ownTime(now, ns.ownShift(now, date("%Y-%m-%d %H:%M")))
    return "  Your own time: realm " .. now:sub(12, 16) .. (own and ", " .. own .. "." or ", the same as yours, so one time shows.")
end
-- Practice: a practice event tomorrow, with your clock three hours behind the realm's.
function G.practiceTime()
    local P, step, n = G.practiceStep("time", {"event"}, G.featureOn("owntime"), "Your own time")
    if not P then return false, step end
    local mate = ns.practiceMate(P.as.name)
    G.ownPretend = -180
    local when = ns.shiftDay(G.realmNow(), 1):sub(1, 10) .. " 20:00"
    local json = ns.buildEvent({organizer = mate, kind = "Dungeon", place = "Stratholme: Main Gate", startsAt = when, size = 5, id = "EV-practice-time"})
    if not (db.events and db.events["EV-practice-time"]) then ns.receiveCalendar(db, json, ns.decode(json), mate, me, roster) end
    G.openView("calendar")
    return G.practiceTold("time", n, 1, "your clock is three hours behind the realm. The Calendar says 20:00" .. G.ownText(when))
end

-- Last seen for a week (0.177.0, Sight.lua). -------------------------------------------------------------------------------
function G.seenOn() return db and db.ui and G.featureOn("lastseen") and G.featureOn("sightings") or false end
function G.seenSweep() if G.seenOn() then ns.seenSweep(db, G.serverNow()) end end
-- Each minute, before a sighting leaves after its 30 minutes.
function G.seenTick()
    if (G.seenAt or 0) > time() - 60 then return end
    G.seenAt = time()
    G.seenSweep()
end
function G.seenText(name)
    local line = G.seenOn() and ns.seenLine(db, name, G.serverNow())
    return line and ". " .. safeText(line) or ""
end
function G.practiceLastSeen()
    local P, step, n = G.practiceStep("seen", ns.PRACTICE_SEEN, G.seenOn(), "Last seen or Guild sightings")
    if not P then return false, step end
    if G.instanceKind() then P.steps.seen.n = 0; return false, "Last seen is for the open world only." end
    if not G.featureOn("autokos") then P.steps.seen.n = 0; return false, "Automatic names is off in Settings, Feature switches." end
    if step == "death" then
        local ok, why = G.practiceEnemy("dawnbrand")
        if ok then ok, why = G.practiceDeath() end
        if ok == false then P.steps.seen.n = 0; return false, tostring(why) end
        return G.practiceTold("seen", n, 2, "Dawnbrand killed you, so the name is on Kill on Sight")
    end
    local mate, now = ns.practiceMate(P.as.name), G.serverNow()
    local e = {name = "Dawnbrand", level = 60, class = "PALADIN", guild = "Silver Hand", zone = "Durotar", mapID = 1, x = .42, y = .31, at = now}
    local _, news = ns.receiveSights(db, ns.decode(ns.buildSights(mate, {e}, now)), mate, roster, now)
    G.onSights(news)
    G.openView("worldpvp")
    return G.practiceTold("seen", n, 2, mate .. " saw Dawnbrand in Durotar. The line under Kill on Sight keeps it for 7 days")
end

-- Late gold (0.177.0, Pay.lua). --------------------------------------------------------------------------------------------
-- The payer: one quiet line a day, at login. Practice never uses it up.
function G.lateRemind()
    if not (db and db.ui and me and G.featureOn("lategold")) or G.practice then return nil end
    if db.ui.lateSaid == G.today() then return nil end
    local late, oldest = ns.lateDebts(ns.payDebts(db, me), G.serverNow(), ns.lateDays(db.ui))
    if #late == 0 then return nil end
    local line = ns.lateLine(late, oldest)
    if G.alert("lategold", line) then db.ui.lateSaid = G.today() end
    return line
end
-- On Bounties, for the hunter and Inner Council alone.
function G.lateText(b)
    if not (G.featureOn("lategold") and b and b.claim and type(b.claims) == "table" and type(b.claims[b.claim]) == "table") then return "" end
    if not (ns.sameName(b.claims[b.claim].hunter, me) or myRank() == "Inner Council") then return "" end
    local n = ns.bountyLate(b, G.serverNow(), ns.lateDays(db.ui))
    return n and (", " .. ns.hueText("warn", "ffd24d") .. (n == 1 and "1 day late" or n .. " days late") .. "|r") or ""
end
function G.lateSettings()
    G.settingChoice("Late gold", "3 days", function() db.ui.lateDays = ns.cycleNext(ns.LATE_DAYS, ns.lateDays(db.ui)) end, function()
        local n = ns.lateDays(db.ui)
        return "When unpaid bounty gold counts as late, after the claim", n == 1 and "1 day" or n .. " days"
    end)
end
-- Practice: you owe a hunter for four days, then a member owes you.
function G.practiceLate()
    local P, step, n = G.practiceStep("late", ns.PRACTICE_LATE, G.featureOn("lategold"), "Late gold reminder")
    if not P then return false, step end
    local mate, now, day = ns.practiceMate(P.as.name), G.serverNow(), 86400
    local placer, hunter = me, mate
    if step == "wait" then placer, hunter = mate, me end
    if not ns.canPlaceBounty(db, roster[placer] and roster[placer].rank) then P.steps.late.n = 0; return false, "Play as a Knight or an Officer: /bl practice knight." end
    local target = step == "owe" and "Dawnbrand" or "Stillwater"
    local json = ns.buildBounty({placer = placer, target = target, gold = 25, reason = "Practice", days = 30, today = ns.shiftDay(G.today(), -5), clock = now - 5 * day})
    local r = ns.decode(json)
    ns.receiveBounty(db, json, r, placer, me, roster)
    local claim = ns.buildBountyClaim({id = r.id}, hunter, {target = target, zone = "Durotar", at = now - 4 * day, source = "honorable kill"}, now - 4 * day)
    ns.receiveBounty(db, claim, ns.decode(claim), hunter, me, roster)
    if step == "owe" then
        local late, oldest = ns.lateDebts(ns.payDebts(db, me), now, ns.lateDays(db.ui))
        G.alert("lategold", ns.lateLine(late, oldest), {force = true})
        return G.practiceTold("late", n, 2, "you owe " .. mate .. " for four days, and one line a day says so at login")
    end
    G.openView("bounties")
    return G.practiceTold("late", n, 2, mate .. " owes you for four days. Only you and Inner Council see it is late")
end

-- Guild bounty (0.178.0, GuildBounty.lua). ----------------------------------------------------------------------------------
function G.gbOnNow() return db and db.ui and me and G.featureOn("guildbounty") or false end
function G.gbSend(json, want)
    assert(courier, "Not ready yet. Try again in a moment.")
    local kind, info = ns.receiveGuildBounty(db, json, ns.decode(json), me, me, roster, G.serverNow())
    assert(kind == "guild-bounty", type(info) == "string" and info ~= "" and info or "Not saved")
    courier.broadcast(json)
    if frame:IsShown() then refresh() end
    return info
end
-- The form of Place Bounty for a whole guild.
function G.gbForm(guild)
    G.placeGuild = true
    showView("placebounty")
    UDLBlackLedgerBountyTarget:SetText((tostring(guild or ""):match("<(.-)>") or tostring(guild or "")))
    refresh()
end
function G.gbPlaceDraw()
    G.boxHint(G.revengeGold, "Gold"); G.boxHint(G.revengeVictim, "Guildmate")
    local on = G.gbOnNow()
    local whole = on and G.placeGuild or false
    local v = views.placebounty
    v.whole:SetShown(on)
    v.whole:SetText(whole and "On: a whole guild" or "On: one enemy")
    v.where:SetShown(whole and myRank() == "Inner Council")
    v.where:SetText(G.placeZone and "Only in " .. G.placeZone or "Anywhere")
    G.placeWho:SetText(whole and "Enemy guild" or "Enemy player")
    for _, w in ipairs({G.revengeLabel, G.revengeFor, G.revengeGold, G.revengeVictim}) do w:SetShown(not whole) end
end
function G.gbPlace(guild, gold, reason, days)
    assert(G.gbOnNow(), "Guild bounty is off in Settings, Feature switches")
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(ns.canPlaceBounty(db, myRank()), "Only Knights and Inner Council place bounties, unless Inner Council opens them to all members.")
    local now = G.serverNow()
    assert(#ns.gbOn(db, guild, now) == 0, "A bounty on that guild is open. Add gold to it on Bounties")
    local zone = myRank() == "Inner Council" and G.placeZone or ""
    local b = G.gbSend(ns.buildGuildBounty({placer = me, guild = guild, gold = gold, shares = ns.gbShares(db.ui), reason = reason, days = days, zone = zone, at = now})).b
    G.placeZone = nil
    G.bounty = 1
    G.pvpUserPick("bounties", G.bountySubKeys())
    return ("Bounty placed on %s. %d gold for each of %d kills%s."):format(safeText(b.target), ns.gbParts(b)[1].gold, b.shares, zone ~= "" and ", only in " .. zone or "")
end
function G.gbAdd(b, gold)
    gold = tonumber(gold)
    assert(gold and gold >= 1 and gold == math.floor(gold) and gold <= ns.BOUNTY_MAX_GOLD, "Add a whole number of gold")
    assert(ns.gbOpen(b, G.serverNow()), "This bounty is closed")
    local at = G.serverNow()
    for _, a in ipairs(b.adds) do if ns.sameName(a.by, me) and a.at >= at then at = a.at + 1 end end
    local left = b.shares - #ns.gbTaken(b)
    if G.pledgeBox then G.pledgeBox:SetText("") end
    G.gbSend(ns.buildGbAdd(b.id, me, gold, at))
    return ("You added %d gold on %s, split over the %d open kill%s."):format(gold, safeText(b.target), left, left == 1 and "" or "s")
end
function G.gbClose(b)
    assert(b.status == "Open", "This bounty is closed")
    G.gbSend(ns.buildGbClose(b.id, me, math.max(G.serverNow(), b.at + 1)))
    return "The bounty on " .. safeText(b.target) .. " is " .. b.status:lower() .. ". Kills already claimed are still owed."
end
function G.gbLimit(b)
    assert(myRank() == "Inner Council", "Only Inner Council limits the zone")
    local now = G.serverNow()
    local zone = ns.gbZone(b, now) == "" and G.zoneName() or ""
    assert(zone ~= "" or ns.gbZone(b, now) ~= "", "The game does not say which zone you are in")
    local last = b.zones[#b.zones]
    G.gbSend(ns.buildGbZone(b.id, me, zone, math.max(now, last and last.at + 1 or 0)))
    return zone ~= "" and ("From now on only kills in %s count."):format(safeText(zone)) or "Kills count anywhere again."
end
-- The oldest share you still owe on this bounty.
function G.gbOwe(b)
    local mine
    for _, d in ipairs(ns.gbDebts(db, me)) do if d.id == b.id and (not mine or d.at < mine.at) then mine = d end end
    return mine
end
function G.gbPaid(d) G.gbSend(ns.buildGbPaid(d.id, me, d.claim, G.serverNow())) end
function G.gbPayNext(b)
    local d = assert(G.gbOwe(b), "You owe nothing on this bounty")
    G.gbPaid(d)
    pcall(G.payDraw)
    return ("Marked paid: %d gold for %s. Mail it to %s if you have not already."):format(d.gold, safeText(d.enemy), safeText(d.hunter))
end

-- On Bounties: what it says when selected, and its buttons.
function G.gbMore(b)
    local out, now = {}, G.serverNow()
    local parts, taken = ns.gbParts(b)
    out[#out+1] = "\n" .. safeText(b.target) .. ": " .. (b.reason ~= "" and safeText(b.reason) or "no reason given")
    out[#out+1] = ("  %s put %d gold on %d kills."):format(safeText(b.placer), b.gold, b.shares)
    for _, a in ipairs(b.adds) do out[#out+1] = ("  %s added %d gold."):format(safeText(a.by), a.gold) end
    local zone = ns.gbZone(b, now)
    if zone ~= "" then out[#out+1] = ("  Only in %s, set by %s."):format(safeText(zone), safeText(b.zones[#b.zones].by)) end
    for i, c in ipairs(taken) do
        local waits = ns.gbWaits(parts[i], c)
        out[#out+1] = ("  %d. %s, killed by %s in %s: %d gold, %s%s"):format(i, safeText(c.enemy), safeText(c.by), c.zone ~= "" and safeText(c.zone) or "the open world",
            parts[i].gold, waits == 0 and "paid" or waits == parts[i].gold and "not yet paid" or waits .. " not yet paid", waits > 0 and G.gbLateText(c) or "")
    end
    local d = G.gbOwe(b)
    if d then out[#out+1] = ("  Mail %s your %d gold for %s, then select Mark paid."):format(safeText(d.hunter), d.gold, safeText(d.enemy)) end
    return out
end
function G.gbLateText(c)
    if not G.featureOn("lategold") or not (ns.sameName(c.by, me) or myRank() == "Inner Council") then return "" end
    local n = math.floor((G.serverNow() - c.at) / 86400)
    return n >= ns.lateDays(db.ui) and ", " .. ns.hueText("warn", "ffd24d") .. (n == 1 and "1 day late" or n .. " days late") .. "|r" or ""
end
function G.gbButtons(b)
    local v = views.bounties
    local mine = b and b.guildwide and b
    v.gbZone:SetShown(false); v.gbClose:SetShown(false)
    if not mine then return end
    local now, council = G.serverNow(), myRank() == "Inner Council"
    local open = ns.gbOpen(mine, now)
    v.withdraw:Hide(); v.remove:Hide()
    if open then v.rule:Hide() end
    G.pledgeBox:SetShown(open); G.pledgeButton:SetShown(open)
    G.pledgeButton:SetText("Add gold")
    v.paid:SetShown(G.gbOwe(mine) ~= nil)
    v.gbZone:SetShown(open and council)
    v.gbZone:SetText(ns.gbZone(mine, now) ~= "" and "Any zone" or "This zone only")
    v.gbClose:SetShown(open and (council or ns.sameName(mine.placer, me)))
    v.gbClose:SetText(ns.sameName(mine.placer, me) and "Withdraw" or "Remove")
end
-- Beside the guild's strikes on World PvP, and one line on an enemy's tooltip.
function G.gbBeside(guild)
    if not G.gbOnNow() then return "" end
    local b = ns.gbOn(db, guild, G.serverNow())[1]
    return b and ". Guild bounty: " .. ns.gbShort(b) or ""
end
function G.gbNoStrike(rows)
    if not G.gbOnNow() then return end
    for _, b in ipairs(ns.gbBoard(db, G.serverNow())) do
        if b.rank == 1 and ns.strikes(db, b.guild) == 0 then
            rows[#rows+1] = ("  %s no strikes%s"):format(safeText(b.target), G.gbBeside(b.guild))
            G.kosLinks[b.target:lower()] = b.target
        end
    end
end

-- A kill. Which guild the enemy was in: what the target shows, then what was seen before.
function G.gbGuildOf(name)
    local shown, _, guild = G.enemyIn("target")
    if shown and ns.sameName(ns.shortName(shown), ns.shortName(name)) and guild then return guild end
    local near = G.nearby and (G.nearby[ns.shortName(name):lower()] or G.nearby[name])
    if near and (near.guild or "") ~= "" then return near.guild end
    local e = ns.guildWar(db).enemies[ns.shortName(name)]
    return e and (e.guild or "") ~= "" and e.guild or nil
end
function G.isGrey(unit)
    local ok, trivial = pcall(function() return UnitIsTrivial and UnitIsTrivial(unit) end)
    if ok and G.readable(trivial) and trivial == true then return true end
    local theirs, ok2, mine = G.intelLevel(unit), pcall(UnitLevel, "player")
    return theirs and theirs > 0 and ok2 and G.readable(mine) and tonumber(mine) and theirs <= ns.greyLevel(mine) or false
end
-- An enemy died to you: each open bounty on their guild waits for the one sacrifice, as any bounty kill does.
function G.gbDead(name, now)
    if not G.gbOnNow() or G.instanceKind() then return end
    local guild = G.gbGuildOf(name)
    if not guild then return end
    local list = ns.gbOn(db, guild, G.serverNow())
    if #list == 0 then return end
    if G.isGrey("target") then G.notice("bounties", ("Black Ledger: %s was grey to you, so the bounty on <%s> does not count it."):format(name, guild)) return end
    local zone = G.zoneName()
    for _, b in ipairs(list) do
        local gold, why = ns.gbWould(b, me, name, zone, G.serverNow())
        if gold then
            local k = ns.bountyKill(db, {id = b.id, placer = b.placer, gold = gold, guildwide = true}, name, {}, "honorable kill", now, zone)
            if k then
                k.enemyGuild = guild
                G.notice("bounties", ("Black Ledger: %s of <%s> slain. Sacrifice them to Myrkul within two minutes to claim %d gold."):format(name, guild, gold))
                if db.ui.runAlerts ~= false then pcall(G.bigAlert, "Sacrifice " .. name .. " to Myrkul to claim the bounty", ns.lookColor(db.ui, "runs")) end
                if G.drawTracker then pcall(G.drawTracker, "bountykill") end
            end
        else G.notice("bounties", ("Black Ledger: no share of the bounty on <%s>: %s."):format(guild, why)) end
    end
end
-- Offered to Myrkul: the share is claimed. One already gone to a groupmate for the same death sends nothing.
function G.gbClaim(b, entry)
    local at = G.serverNow() - (time() - entry.at)
    local gold, why = ns.gbWould(b, me, entry.name, entry.zone, at)
    if not gold then
        G.notice("bounties", ("Black Ledger: no share for %s. %s."):format(entry.name, why:sub(1, 1):upper() .. why:sub(2)))
        return
    end
    G.gbSend(ns.buildGbClaim(b.id, me, entry.name, entry.enemyGuild or b.guild, entry.zone, at))
    G.notice("bounties", ("Black Ledger: bounty claimed! %s offered to Myrkul. %d gold for you, %d of %d kills."):format(entry.name, gold, #ns.gbTaken(b), b.shares))
end
-- What arrived from others.
function G.gbHeard(info)
    if type(info) ~= "table" or not G.gbOnNow() then return end
    local b, c = info.b, info.c
    if info.what == "new" and not ns.sameName(b.placer, me) and ns.gbOpen(b, G.serverNow()) then
        local zone = ns.gbZone(b, G.serverNow())
        G.alert("guildbounty", ("%s put %d gold on %s: %d gold for each of %d kills%s"):format(b.placer, b.gold, b.target, ns.gbParts(b)[1].gold, b.shares, zone ~= "" and ", only in " .. zone or ""), {subject = b.id})
    elseif info.what == "claim" and not ns.sameName(c.by, me) then
        local parts, taken = ns.gbParts(b)
        for i, one in ipairs(taken) do
            if one == c then
                G.notice("bounties", ("Black Ledger: %s claimed %s of %s, %d of %d kills."):format(c.by, c.enemy, b.target, #taken, b.shares))
                for _, d in ipairs(ns.gbDebts(db, me)) do
                    if d.claim == c.id and d.id == b.id then G.alert("pledgedue", ("%s claimed %s of %s. Mail them your %d gold. Mailbox help lists it"):format(c.by, c.enemy, b.target, d.gold), {subject = b.id .. c.id}) end
                end
            end
        end
        pcall(G.payDraw)
    end
end

-- Practice: five steps on <Silver Oath>.
function G.practiceGb()
    local P, step, n = G.practiceStep("guildbounty", ns.PRACTICE_GB, G.gbOnNow(), "Guild bounty")
    if not P then return false, step end
    local function stop(why) P.steps.guildbounty.n = n - 1; return false, G.practiceSay(tostring(why):gsub("^.-:%d+: ", "")) end
    if G.instanceKind() then return stop("Bounties are for the open world only") end
    local mate, ok, err, line = ns.practiceMate(P.as.name), true, nil, nil
    local other = P.as.name == "Sorrowin" and "Lichvane" or "Sorrowin"
    local b = ns.gbOn(db, "Silver Oath", G.serverNow())[1]
    if step == "place" then
        for id, old in pairs(ns.gbBook(db)) do if old.guild == "Silver Oath" then for _, d in pairs(P.dbs) do ns.gbBook(d)[id] = nil end end end
        ok, err = G.practiceAs(mate, function() return G.gbPlace("Silver Oath", 25, "Practice", 7) end)
        line = mate .. " put 25 gold on <Silver Oath>: 2 gold a kill, and the last pays the rest. See Bounties and World PvP"
        G.openView("bounties")
    elseif not b then P.steps.guildbounty.n = 0; return false, G.practiceSay("The bounty has not reached you yet, or it is closed. Type /bl practice guildbounty to start again.")
    elseif step == "add" then
        ok, err = pcall(G.gbAdd, b, 10)
        line = "you added 10 gold, split over the open kills"
    elseif step == "kill" or step == "again" then
        ok, err = G.practiceEnemy("dawnbrand")
        if ok then ok, err = G.practiceKill() end
        if ok and step == "kill" then ok, err = pcall(G.huntSacrifice) end
        line = step == "kill" and ("you killed and sacrificed Dawnbrand: %d of %d kills"):format(#ns.gbTaken(b), b.shares) or "Dawnbrand again within the hour takes no share"
    else
        local json = ns.buildGbClaim(b.id, other, "Stillwater", "Silver Oath", G.zoneName(), G.serverNow())
        ok, err = pcall(function() local k, i = ns.receiveGuildBounty(db, json, ns.decode(json), other, me, roster, G.serverNow()); assert(k == "guild-bounty", tostring(i)); G.gbHeard(i) end)
        line = other .. " killed Stillwater, so you owe them your part. Mailbox help lists it: /bl practice mail"
        G.openView("bounties")
    end
    if frame:IsShown() then refresh() end
    if ok == false then return stop(err) end
    return G.practiceTold("guildbounty", n, #ns.PRACTICE_GB, line)
end

-- Quick bounty (0.178.0): one key press on your target. --------------------------------------------------------------------
function G.quickTarget()
    if not (UnitExists and UnitExists("target")) then return {} end
    local ok, name = pcall(UnitName, "target")
    if not (ok and G.readable(name)) then return {hidden = true} end
    if not name then return {} end
    local t = {name = ns.shortName(name), inside = G.instanceKind() ~= nil}
    local okPlayer, player = pcall(UnitIsPlayer, "target")
    t.player = okPlayer and G.readable(player) and player or false
    local okEnemy, enemy = pcall(UnitIsEnemy, "player", "target")
    t.enemy = okEnemy and G.readable(enemy) and enemy or false
    local gm, _, amb = ns.rosterEntry(roster, name)
    t.guildmate = gm ~= nil or (not t.enemy and amb == true)
    local mercy = G.mercyGet(t.name)
    t.spared = mercy and mercy.by or nil
    return t
end
function G.quickBounty()
    assert(db and db.ui and G.featureOn("quickbounty"), "Quick bounty is off in Settings, Feature switches")
    assert(courier, "Not ready yet. Try again in a moment.")
    local t, gold = G.quickTarget(), ns.quickGold(db.ui)
    local how, what = ns.quickPick(db, t, me, myRank(), G.today())
    assert(how, what)
    if how == "pledge" then
        G.pledge(gold, what)
        return ("You pledged %d gold on %s, %d gold in all"):format(gold, t.name, select(2, ns.bountyPledges(what)))
    end
    local json = ns.buildBounty({placer = me, target = t.name, gold = gold, reason = "", days = ns.BOUNTY_DAYS[G.days], today = G.today(), clock = G.serverNow()})
    local kind, why = ns.receiveBounty(db, json, ns.decode(json), me, me, roster)
    assert(kind == "bounty", tostring(why))
    courier.broadcast(json)
    if frame:IsShown() then refresh() end
    return ("Bounty on %s: %d gold"):format(t.name, gold)
end
-- The key and /bl quickbounty. It runs through Undo, so /bl undo takes it back while nothing has left yet.
function G.quickPress()
    local ok, msg = pcall(G.undoRun, "Quick bounty", G.quickBounty, "slash")
    msg = tostring(msg):gsub("^.-:%d+: ", "")
    return ok, msg
end
function G.practiceQuick()
    local P, step, n = G.practiceStep("quickbounty", ns.PRACTICE_QUICK, G.featureOn("quickbounty"), "Quick bounty")
    if not P then return false, step end
    local function stop(why) P.steps.quickbounty.n = n - 1; return false, G.practiceSay(tostring(why):gsub("^.-:%d+: ", "")) end
    if not ns.canPlaceBounty(db, myRank()) then return stop("Play as a Knight or an Officer: /bl practice knight") end
    local ok, line = true, nil
    if step == "place" then
        G.practiceEnemy("emberlock")
        P.enemy.targeted = true
        for id, b in pairs(db.bounties or {}) do if not b.auto and b.target == "Emberlock" then db.bounties[id] = nil end end
        ok, line = G.quickPress()
        if ok then line = "Emberlock is your target and you pressed the key. " .. line end
    elseif step == "undo" then
        line = "/bl undo. " .. G.undoNow()
        -- 0.190.2: after 10 seconds nothing is left to undo, so the practice bounty is cleared for the next steps.
        local left = false
        for _, d in pairs(P.dbs) do for id, b in pairs(d.bounties or {}) do if not b.auto and b.target == "Emberlock" then d.bounties[id], left = nil, true end end end
        if left then line = "/bl undo works for " .. ns.undoSeconds(db.ui) .. " seconds. That time is over, so practice cleared the bounty" end
    elseif step == "spared" then
        G.practiceEnemy("emberlock"); P.enemy.targeted = true
        ok, line = pcall(function() if not G.mercyGet("Emberlock") then G.mercyGive("Emberlock", "Let me live", "Mage") end end)
        if ok then
            local fine, why = G.quickPress()
            line = fine and "it was allowed" or "refused. " .. why
            G.mercyBack("Emberlock")
        end
    else
        ok, line = G.practiceEnemy("dawnbrand")
        if ok and not ns.kosOpenBounty(db, "Dawnbrand") then ok, line = G.practiceDeath(); G.practiceEnemy("dawnbrand") end
        P.enemy.targeted = true
        if ok then
            local auto = ns.kosOpenBounty(db, "Dawnbrand")
            if not auto then return stop("No automatic bounty opened on Dawnbrand. Turn Automatic bounties on") end
            if ns.myPledge(auto, me) then G.pledge(0, auto) end
            ok, line = G.quickPress()
            line = "an automatic bounty is open on Dawnbrand, so the key pledged. " .. line
        end
    end
    P.enemy.targeted = false
    if ok == false then return stop(line) end
    return G.practiceTold("quickbounty", n, #ns.PRACTICE_QUICK, line)
end
function G.gbCheckLine()
    return "  Guild bounty: enemy guild names " .. (G.can.enemyGuild and "can be read" or "not seen yet, target an enemy in a guild") .. ". Quick bounty: " .. ns.quickGold(db.ui) .. " gold a press."
end
function G.gbSettings()
    G.settingChoice("Guild bounty", "10 kills", function() db.ui.gbShares = ns.cycleNext(ns.GB_SHARES, ns.gbShares(db.ui)) end,
        function() return "How many kills a guild bounty you place is split over", ns.gbShares(db.ui) .. " kills" end)
    local label, row = G.settingRow("Gold of the quick bounty key. Pick one, or type it")
    local b = G.settingButton(row, 300, 150, "5 gold", function() db.ui.quickGold = ns.cycleNext(ns.QUICK_GOLD, ns.quickGold(db.ui)) end)
    local host, first = G.settingHost(row)
    local box = CreateFrame("EditBox", "UDLBlackLedgerQuickGold", host, "InputBoxTemplate")
    box:SetSize(60, 20)
    box:SetPoint("TOPLEFT", host, "TOPLEFT", 462, -8 - (row - first) * 30)
    box:SetAutoFocus(false)
    box:SetMaxLetters(6)
    local function keep(fromEnter)
        local raw = tostring(box:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        local n = tonumber(raw)
        if n and n == math.floor(n) and n >= 1 and n <= ns.BOUNTY_MAX_GOLD then
            local changed = db.ui.quickGold ~= n
            db.ui.quickGold = n
            G.saveShared()
            if changed or fromEnter then status:SetText("") end
        else
            status:SetText(("Quick bounty gold must be a whole number from 1 to %d"):format(ns.BOUNTY_MAX_GOLD))
        end
        G.refreshSettings()
    end
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus(); G.refreshSettings() end)
    box:SetScript("OnEnterPressed", function(self) keep(true); self:ClearFocus(); G.refreshSettings() end)
    box:SetScript("OnEditFocusLost", function() keep(false) end)
    G.settingRefresh[#G.settingRefresh+1] = function()
        local n = ns.quickGold(db.ui)
        b:SetText(n .. " gold"); G.switchPaint(b, n .. " gold")
        if not box:HasFocus() then box:SetText(tostring(n)) end
    end
end

-- Go to that layer (0.179.0, Sight.lua and Bringme.lua). Beside a fresh sighting: asks the member who saw the enemy for an invite. ---
function G.glOn() return G.sightsOn() and G.featureOn("golayer") end
function G.inFight() return G.inCombat or (InCombatLockdown and InCombatLockdown()) or false end
-- The guildmate to ask, or nil and why. An ask goes to one member, and only your click sends it.
function G.glWho(e)
    if not G.glOn() then return nil, "Go to that layer is off in Settings, Feature switches" end
    if G.instanceKind() then return nil, "Guild messages wait in here. Go outside first" end
    if G.inFight() then return nil, "Ask after the fight" end
    return ns.sightAsk(e, me, roster, G.serverNow(), ns.layerMinutes(db.ui) * 60)
end
function G.glAsk(name)
    local e = assert(ns.sightsPrune(db, G.serverNow())[ns.shortName(tostring(name or "")):lower()], "That sighting is gone")
    local who, why = G.glWho(e)
    assert(who, why)
    assert(G.practice or G.groupSize() <= 1, "Leave your group first, then you can be invited")
    local b, now = ns.bringBook(db), G.serverNow()
    assert(not (b.mine and now - b.mine.at < ns.BRING_GAP), "You asked a moment ago")
    assert(courier and (G.practice or G.guildOK()), G.guildWhy())
    b.mine = {event = "layer:" .. e.name, layer = e.name, who = ns.shortName(who), at = now, full = {}}
    courier.post(ns.buildBring(me, "ask", b.mine.event, now, who), {[who] = true}, "Go to that layer")
    G.bmDraw()
    return ("Asked %s for an invite. Accept it in the game's box. A group may not always move you"):format(b.mine.who)
end
function G.glSay(name)
    local ok, msg = pcall(G.glAsk, name)
    print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "") .. ".")
    return ok
end
-- An answer to an ask: to the one who asked when it is about a layer, else to everyone at the event.
function G.bmReply(kind, a)
    if not courier then return end
    local json = ns.buildBring(me, kind, a.event, G.serverNow(), a.by, a.at)
    if not a.layer then return courier.broadcast(json) end
    local _, key = ns.rosterEntry(roster, a.by)
    if key then return courier.post(json, {[key] = true}, "Go to that layer") end
end
-- A guildmate asks to come to your layer. True when it was a layer ask, whatever came of it.
function G.glHeard(r, b)
    local a = r.kind == "ask" and b.asks[r.by:lower()] or nil
    if not (a and a.layer) then return false end
    if not (r.to and G.rosterIsMe(r.to)) then b.asks[r.by:lower()] = nil; return true end
    if not G.glOn() or db.ui.layerAskOff then b.asks[r.by:lower()] = nil; return true end
    if G.instanceKind() or G.bmRoom() ~= "room" then
        b.asks[r.by:lower()] = nil
        G.bmReply("full", a)
        return true
    end
    local line = ("%s asks to come to your layer. You saw %s"):format(r.by, a.layer)
    G.alert("layerask", line .. ". The Same layer tracker has Invite", {subject = "layer" .. r.by})
    G.askOne({key = "bringme", title = "Go to that layer", line = line, buttons = {{"Invite", function() return G.bmInvite(r.by) end},
        {"Not now", function() return G.bmIgnore(r.by) end}, {"Never ask me", function() return G.glAskable(false) end}}})
    return true
end
function G.glAskable(on)
    db.ui.layerAskOff = not on and true or nil
    if not on then
        local b = ns.bringBook(db)
        for k, a in pairs(b.asks) do if a.layer then b.asks[k] = nil end end
        G.askDone("bringme")
    end
    G.bmDraw()
    return on and "Members can ask to come to your layer" or "You are not asked for your layer"
end
-- The Layer button of a row on Enemy intelligence, or nil.
function G.glRow(e)
    local who = G.glWho(e)
    if not who then return nil end
    local name = e.name
    return {text = "Layer", run = function() G.glSay(name) end, tip = ("Asks %s for a group invite to that layer. A try: a group may not always move you"):format(ns.shortName(who))}
end
-- The buttons come and go with the fight, the instance and who is online. Only while the screen is open.
function G.glTick()
    if not (activeView == "intel" and frame:IsShown() and G.glOn()) then G.glSeen = nil return end
    local n = 0
    for _, e in pairs(ns.sights(db)) do if G.glWho(e) then n = n + 1 end end
    if G.glSeen and G.glSeen ~= n then pcall(refresh) end
    G.glSeen = n
end
function G.practiceLayer()
    local on = G.glOn()
    local P, step, n = G.practiceStep("golayer", ns.PRACTICE_LAYER, on, "Go to that layer")
    if not P then return false, step end
    local mate, now, line = ns.practiceMate(P.as.name), G.serverNow(), nil
    local other = mate == "Bonewick" and "Mournel" or "Bonewick"
    if ns.sameName(other, me) then other = "Mournel" end
    local b = ns.bringBook(db)
    local function hear(who, kind, event, to, ask) G.onBring(select(2, ns.receiveBring(db, ns.decode(ns.buildBring(who, kind, event, now, to, ask)), who, me, roster, now))) end
    local function seen()
        local zone = G.zoneName() ~= "" and G.zoneName() or "Durotar"
        ns.receiveSights(db, ns.decode(ns.buildSights(mate, {{name = "Dawnbrand", level = 60, class = "PALADIN", guild = "Silver Oath", zone = zone, mapID = 1, x = .42, y = .31, at = now - 60}}, now)), mate, roster, now)
    end
    if step == "seen" then
        b.mine, b.asks = nil, {}
        seen()
        line = mate .. " saw Dawnbrand a minute ago. Enemy intelligence has Layer beside the name"
    elseif step == "ask" then
        b.mine = nil
        seen()
        local ok, msg = pcall(G.glAsk, "Dawnbrand")
        if not ok then P.steps.golayer.n = 1; return false, (tostring(msg):gsub("^.-:%d+: ", "")) .. "." end
        line = "you asked " .. mate .. " for an invite. It is a try: a group may not always move you"
    elseif step == "sent" then
        if not (b.mine and b.mine.layer) then b.mine = {event = "layer:Dawnbrand", layer = "Dawnbrand", who = mate, at = now, full = {}} end
        hear(mate, "sent", b.mine.event, me, b.mine.at)
        line = mate .. " clicked Invite. You accept it in the game's own box"
    else
        b.mine = nil
        hear(other, "ask", "layer:Stillwater", me)
        line = "now " .. other .. " asks you, because you saw Stillwater. Press Invite, Not now or Never ask me"
    end
    G.bmDraw()
    if frame:IsShown() then refresh() end
    return G.practiceTold("golayer", n, #ns.PRACTICE_LAYER, line)
end

-- Guild hunt (0.179.0, GuildHunt.lua). A Calendar event, a tracker while it runs, and a line in the War Chronicle. -----------------
function G.huntOn() return db and db.ui and me and G.featureOn("guildhunt") or false end
function G.huntDraw()
    if G.drawTracker then pcall(G.drawTracker, "guildhunt") end
    if G.nav and G.nav.view == "calendar" and frame:IsShown() then G.refreshSoon() end
end
-- From G.shareWar, before a kill in the open world is sent: one number more when it counts.
function G.huntNote(zone, extra)
    if not G.huntOn() then return end
    local at = G.serverNow()
    if ns.huntKillCounts(db, me, zone, at) then extra.hunt = at end
end
-- The hunt to show: one you signed up for first, then the one that ends first. It stays half an hour after its end.
function G.huntShown()
    if G.huntSample then return G.huntSample end
    if not G.huntOn() then return nil end
    local now, best, rank = G.serverNow(), nil, nil
    for id, h in pairs(ns.hunts(db)) do
        if now >= h.from and now < h.to + 1800 then
            local r = (now > h.to and "2" or ns.huntSigned(db, id, me) == "Coming" and "0" or "1") .. ("%012d"):format(h.to) .. id
            if not rank or r < rank then best, rank = h, r end
        end
    end
    return best
end
function G.huntLines()
    local h, now = G.huntShown(), G.serverNow()
    if not h then return {} end
    local kills, board = ns.huntScore(h)
    local out = {{("%s: %d kill%s, %s"):format(h.place, kills, kills == 1 and "" or "s", now > h.to and "over" or ns.huntLeft(h.to, now)), "gold"}}
    local listed = false
    for i = 1, math.min(3, #board) do
        out[#out+1] = {("%d. %s, %d"):format(i, board[i].name, board[i].kills)}
        if ns.sameName(board[i].name, me) then listed = true end
    end
    if not listed then for i, r in ipairs(board) do if ns.sameName(r.name, me) then out[#out+1] = {("%d. %s, %d"):format(i, r.name, r.kills)} end end end
    if G.huntJoinable(h) then out[#out+1] = {"Sign up and your kills count"} end
    return out
end
function G.huntJoinable(h)
    return h ~= nil and h ~= G.huntSample and G.serverNow() <= h.to and db.events and db.events[h.id] ~= nil and ns.huntSigned(db, h.id, me) ~= "Coming" or false
end
function G.huntJoin()
    local h = G.huntShown()
    assert(G.huntJoinable(h), "No hunt to sign up for")
    assert(courier, "Not ready yet. Try again in a moment.")
    local json = ns.saveSignup(db, db.events[h.id], me, ns.SIGNUP_ROLES[G.role or 3], "Coming", roster)
    courier.broadcast(json)
    G.huntDraw()
    return "Signed up. Your open world kills count until the end"
end
-- Every 5 seconds: what is on, your list after the end, and the result.
function G.huntTick()
    if not G.huntOn() or (G.huntTickAt or 0) > time() - 5 then return end
    G.huntTickAt = time()
    if not next(ns.hunts(db)) and not next(db.events or {}) then return end
    local now, on = G.serverNow(), false
    ns.huntSync(db, now)
    for _, h in pairs(ns.hunts(db)) do
        if now >= h.from and now <= h.to + 1860 then on = true end
        -- Each addon waits its own few seconds, so the guild channel is not flooded at the end.
        if now > h.to + (#ns.shortName(me) * 3) % 20 and not h.sent then G.huntSend(h, now) end
        if now >= h.to + ns.HUNT_SETTLE and not h.told then
            h.told = true
            if now < h.to + 3600 then G.alert("huntover", ns.huntResult(h) .. ". The War Chronicle keeps it", {subject = h.id}) end
        end
    end
    if on or G.huntWasOn then G.huntWasOn = on; if G.drawTracker then pcall(G.drawTracker, "guildhunt") end end
end
function G.huntSend(h, now)
    local l = type(h) == "table" and type(h.lists) == "table" and h.lists[ns.shortName(me):lower()]
    if not (type(l) == "table" and type(l.kills) == "table" and #l.kills > 0) then if type(h) == "table" then h.sent = true end return end
    if G.instanceKind() or not (courier and (G.practice or G.guildOK())) then return end
    h.sent, l.at, l.done = true, now, true
    courier.broadcast(ns.buildHuntList(h, me, now))
end
-- Someone came online: one hunter who was there tells the hunts of the last week.
function G.huntCatchUp()
    if not (G.huntOn() and courier and (G.practice or G.guildOK())) then return end
    local now = G.serverNow()
    local function online(name) for n, m in pairs(roster) do if ns.sameName(n, name) then return m.online end end return false end
    for _, h in pairs(ns.hunts(db)) do
        if now >= h.to + ns.HUNT_SETTLE and now < h.to + 7 * 86400 and ns.huntSpeaker(h, me, online, roster) then courier.broadcast(ns.buildHuntResult(h, me, now)) end
    end
end

-- The form: Kind, Where and the end.
function G.kindNext()
    repeat G.kind = G.kind % #ns.EVENT_KINDS + 1 until ns.EVENT_KINDS[G.kind] ~= ns.HUNT_KIND or G.huntOn()
    local box = UDLBlackLedgerEventPlace
    if G.huntForm() then box:SetText(ns.HUNT_ANY)
    elseif G.freeKind() then if box:GetText() == "" then box:SetText(ns.HUNT_ANY) end
    elseif G.huntPlaced(box:GetText()) then box:SetText("") end
    G.placePick:SetText(box:GetText() ~= "" and box:GetText() or G.PLACE_PROMPT)
    refresh()
end
-- 0.202.0: these kinds need no place, so Where starts as anywhere.
function G.freeKind() return ns.BRING_KINDS[ns.EVENT_KINDS[G.kind]] == true end
function G.huntForm() return ns.EVENT_KINDS[G.kind] == ns.HUNT_KIND end
function G.huntPlaced(place)
    if place == ns.HUNT_ANY or place == G.zoneName() then return true end
    for _, z in ipairs(ns.HUNT_ZONES) do if z == place then return true end end
    return false
end
-- Where a hunt may be: anywhere, the zone you stand in, then the zones by name.
function G.huntPlaces()
    local out, here, known = {{name = ns.HUNT_ANY}}, G.zoneName(), false
    for _, z in ipairs(ns.HUNT_ZONES) do if z == here then known = true end end
    if here ~= "" and not known and not G.instanceKind() then out[2] = {name = here} end
    for _, z in ipairs(ns.HUNT_ZONES) do out[#out+1] = {name = z} end
    return out
end
function G.huntLasts() return ns.HUNT_LONG[G.huntLong or 3] end
-- The end as realm time, from the form's day and time.
function G.huntEnds(when) return ns.validWhen(when) and ns.shiftWhen(when, G.huntLasts()) or nil end
function G.huntFormWhen() return UDLBlackLedgerEventDate:GetText():gsub("%s", "") .. " " .. UDLBlackLedgerEventTime:GetText():gsub("%s", "") end
function G.huntEndText()
    local ends = G.huntEnds(G.huntFormWhen())
    return ends and ("Ends %s, %s"):format(G.timeLabel(ends:sub(12, 16)), ns.huntLasts(G.huntLasts())) or "Lasts " .. ns.huntLasts(G.huntLasts())
end
function G.huntSizePress()
    if G.huntForm() then G.huntLong = (G.huntLong or 3) % #ns.HUNT_LONG + 1
    else G.pickList("Group size", "How many members the event is for", ns.EVENT_SIZES, ns.EVENT_SIZES[G.size], function(_, i) G.size = i end) end
    refresh()
end
function G.huntFormDraw()
    if not G.huntForm() then return end
    views.postevent.size:SetText(G.huntEndText())
    G.postHelp:SetText("Open world kills by members who sign up count, from the start to the end. One death counts once.\nDay and time are realm time. Title is optional.")
end
-- What the form adds to the event: the end, and both times as server seconds, so every clock counts the same.
function G.huntFields(when)
    if not G.huntForm() then return nil end
    assert(G.huntOn(), "Guild hunt is off in Settings, Feature switches")
    local from = G.battleStart(when)
    return {ends = G.huntEnds(when), from = from, to = from + G.huntLasts() * 60}
end
-- The event's lines on the Calendar: its end, and the score once it began.
function G.huntWhen(e) return e.kind == ns.HUNT_KIND and e.ends and " to " .. (e.ends:sub(1, 10) == e.startsAt:sub(1, 10) and e.ends:sub(12, 16) or ns.displayDate(e.ends, true)) or "" end
function G.huntMore(e, lines)
    local h = e.kind == ns.HUNT_KIND and ns.hunts(db)[e.id] or nil
    if not (h and G.huntOn()) or G.serverNow() < h.from then return end
    local kills, board, hunters = ns.huntScore(h)
    lines[#lines+1] = ("    Score: %d kill%s by %d member%s. %s"):format(kills, kills == 1 and "" or "s", hunters, hunters == 1 and "" or "s", safeText(ns.huntTop(board, 5)))
end
function G.practiceGuildHunt()
    local P, step, n = G.practiceStep("guildhunt", ns.PRACTICE_HUNT, G.huntOn(), "Guild hunt")
    if not P then return false, step end
    local mate, now, line = ns.practiceMate(P.as.name), G.serverNow(), nil
    local other = mate == "Bonewick" and "Mournel" or "Bonewick"
    if ns.sameName(other, me) then other = "Mournel" end
    local id = "EV-practice-hunt"
    local h = ns.hunts(db)[id]
    if step ~= "post" and not (h and db.events and db.events[id]) then P.steps.guildhunt.n = 0; return false, "The hunt is gone. Type /bl practice guildhunt to start again." end
    local foe, foe2 = ns.PRACTICE_ENEMIES[1], ns.PRACTICE_ENEMIES[2]
    local function sign(who) local j = ns.buildSignup(db.events[id], who, "Damage", "Coming", ""); ns.receiveCalendar(db, j, ns.decode(j), who, me, roster) end
    local own = h and h.lists[ns.shortName(me):lower()]
    local mine = own and #own.kills > 0 and own.kills[#own.kills].t or now
    local function kill(who, enemy, at) ns.huntHear(db, {hunt = at, enemy = enemy, zone = h.place, kind = "kill"}, who) end
    if step == "post" then
        db.events, db.signups = db.events or {}, db.signups or {}
        db.events[id], db.signups[id], ns.hunts(db)[id] = nil, nil, nil
        local zone = G.zoneName() ~= "" and G.zoneName() or ns.HUNT_ANY
        local json = ns.buildEvent({id = id, organizer = mate, kind = ns.HUNT_KIND, place = zone, title = "Guild hunt: " .. zone, startsAt = G.realmNow(), size = 40, notes = "Practice",
            ends = ns.shiftWhen(G.realmNow(), 60), from = now - 5, to = now + 3595})
        ns.receiveCalendar(db, json, ns.decode(json), mate, me, roster)
        ns.huntSync(db, now)
        sign(me); sign(mate); sign(other)
        line = mate .. " posted a hunt for 1 hour, here. You are signed up. The tracker shows score, time left and top hunters"
    elseif step == "kill" then
        kill(me, foe.name, now)
        line = "you killed " .. foe.name .. ". 1 kill for you"
    elseif step == "same" then
        kill(mate, foe.name, mine + 3)
        line = mate .. " helped with the same kill. One death counts once, so the score stays"
    elseif step == "other" then
        kill(other, foe2.name, mine + 60); kill(other, foe.name, mine + 90)
        line = other .. " killed " .. foe2.name .. ", and " .. foe.name .. " again later. Both count"
    else
        h.from, h.to, h.told, h.sent = now - 3600, now - ns.HUNT_SETTLE - 1, nil, true
        db.events[id].from, db.events[id].to = h.from, h.to
        local newest = 0
        for _, l in pairs(h.lists) do for _, k in ipairs(l.kills) do newest = math.max(newest, k.t) end end
        for _, l in pairs(h.lists) do for _, k in ipairs(l.kills) do k.t = k.t - math.max(0, newest - h.to) end end
        G.huntTickAt = nil
        G.huntTick()
        line = "it is over. The War Chronicle has the result"
    end
    G.huntDraw()
    if frame:IsShown() then refresh() end
    return G.practiceTold("guildhunt", n, #ns.PRACTICE_HUNT, line)
end

-- City raid (0.180.0, CityRaid.lua): progress on the Alliance leaders tracker, and the pay at the tenth kill. ----------------------
function G.cityOn() return db and db.ui and me and G.featureOn("cityraid") or false end
-- The Alliance capital you stand in, or nil. The same check as for the leaders.
function G.cityNow()
    if G.practice and G.practice.city then return G.practice.city end
    local zone = G.zoneName()
    return ns.leaderCity(zone) and zone or nil
end
-- Guildmates in your raid group, you among them. 0 in a party or alone.
function G.cityMates()
    if G.practice and G.practice.city then return ns.CITY_MATES end
    if not (IsInRaid and IsInRaid()) then return 0 end
    return #G.groupGuildmates() + 1
end
function G.cityWith(name)
    if ns.sameName(name, me) or G.practice and G.practice.city then return true end
    for _, n in ipairs(G.groupGuildmates()) do if ns.sameName(n, name) then return true end end
    return false
end
-- From G.shareWar, before a kill in the open world is sent: one number more, in a capital and a raid of ten.
function G.cityNote(zone, extra)
    if not (G.cityOn() and ns.leaderCity(zone)) then return end
    local n = G.cityMates()
    if n >= ns.CITY_MATES then extra.city = n end
end
function G.cityHeard(d, what, zone, sender, now)
    if d ~= db or not G.cityOn() or (G.practice and G.practice.acting) then return end
    -- Those in the raid at the last kill are paid, once a week.
    -- 0.254.0 (owner, Decide 267): and only those who stand in that city. A member in another zone was not at the fight.
    if what == "done" and G.cityMates() >= ns.CITY_MATES and G.cityWith(sender) and G.cityNow() == zone and not ns.cityPaid(db, now) then
        ns.cityBook(db).paidAt = now
        local got = G.addSoulsOnce(ns.CITY_SOULS)
        -- 0.254.0 (owner, Decide 210): on a full day its Souls wait for the next day.
        local waits = G.soulsWait("city|" .. tostring(ns.resetWeekStart(now)), ns.CITY_SOULS, got, "City raid")
        G.alert("cityraid", ("City raid done: %d enemies killed in %s%s%s"):format(ns.CITY_KILLS, zone, G.soulsSaid(got), waits), {subject = zone .. now})
        G.markEarned(ns.earnMark(db, "cityraider", now))
    end
    if G.drawTracker then pcall(G.drawTracker, "leaders") end
end
function G.cityLines()
    if G.citySample then return G.citySample end
    local zone = G.cityOn() and G.cityNow()
    if not zone then return {} end
    local now, mates = G.serverNow(), G.cityMates()
    if ns.cityPaid(db, now) then return {{"City raid: done this week"}, {ns.weekReset("cityraid", now)}} end   -- 0.268.0 (Decide 274)
    local n, ends = ns.cityCount(db, zone, now)
    return {{("City raid: %d of %d enemies%s"):format(n, ns.CITY_KILLS, ends and ", " .. ns.huntLeft(ends, now) or ""), "gold"},
        {("Guildmates in your raid: %d of %d"):format(math.min(mates, ns.CITY_MATES), ns.CITY_MATES), mates < ns.CITY_MATES and "red" or nil}}
end
function G.practiceCity()
    local P, step, n = G.practiceStep("cityraid", ns.PRACTICE_CITY, G.cityOn(), "City raid")
    if not P then return false, step end
    local mate, now, city, line = ns.practiceMate(P.as.name), time(), "Stormwind City", nil
    if step ~= "raid" and not P.city then P.steps.cityraid.n = 0; return false, "Type /bl practice cityraid again to start from the raid." end
    P.cityNames = P.cityNames or 0
    local function kill(who, enemy)
        if not enemy then P.cityNames = P.cityNames % #ns.PRACTICE_CITY_NAMES + 1; enemy = ns.PRACTICE_CITY_NAMES[P.cityNames] end
        ns.noteWarEvent(db, ns.decode(ns.buildWarEvent(who, "kill", enemy, "PALADIN", city, now, "Silver Oath", nil, {city = ns.CITY_MATES})), who, now)
    end
    if step == "raid" then
        P.city, P.cityNames = city, 0
        db.cityRaid = nil
        line = "you stand in Stormwind City in a raid with 9 guildmates. The Alliance leaders tracker counts"
    elseif step == "kill" then
        kill(me)
        line = "you killed Dawnbrand. 1 of 10 enemies, and 2 hours to finish"
    elseif step == "same" then
        kill(mate, "Dawnbrand")
        line = mate .. " killed Dawnbrand again. An enemy player counts once, so it stays at 1"
    elseif step == "more" then
        for i = 1, 8 do kill(i % 2 == 0 and mate or "Bonewick") end
        line = "the raid killed 8 more. 9 of 10"
    elseif step == "done" then
        local before = ns.souls(db).held
        kill(mate)
        line = ("the tenth. %d Souls and the mark City Raider for everyone of the raid in the city"):format(ns.souls(db).held - before)
    else
        local before = ns.souls(db).held
        for _ = 1, 10 do kill(mate) end
        line = ("ten more this week pay %d Souls. It pays once a week"):format(ns.souls(db).held - before)
        P.city = nil
    end
    if G.drawTracker then pcall(G.drawTracker, "leaders") end
    if frame:IsShown() then refresh() end
    return G.practiceTold("cityraid", n, #ns.PRACTICE_CITY, line)
end

-- Portrait frames (0.180.0, CityRaid.lua): the member's picture on the roster record, with the frame they picked. ------------------
function G.framesOn() return db and db.ui and G.featureOn("portraitframes") or false end
-- The frame around a member's picture: your own pick, or what theirs told the guild.
function G.frameOf(name)
    if G.frameSample then return ns.FRAME_BY[G.frameSample] end
    if ns.sameName(name, me) then return ns.myFrame(db) end
    local key = type(db.frames) == "table" and db.frames[ns.shortName(name)] or nil
    if not G.practice and key and ns.frameConfirmed and not ns.frameConfirmed(db, name, key, G.serverNow()) then return nil end
    return key and ns.FRAME_BY[key] or nil
end
-- The game draws a face only for you, your target and your group. Everyone else shows their class.
function G.frameUnit(name)
    if G.practice then return nil end
    if ns.sameName(name, me) then return "player" end
    local raid = G.safeBool(IsInRaid)
    local count = tonumber(G.safeVal(GetNumGroupMembers)) or 0
    local units = {"target"}
    for i = 1, count do units[#units+1] = (raid and "raid" or "party") .. i end
    for _, u in ipairs(units) do
        -- A name the game hides is never tested or compared: it is read only when the game lets it be read.
        local n = G.safeBool(UnitExists, u) and G.safeBool(UnitIsPlayer, u) and G.safeVal(UnitName, u) or nil
        if type(n) == "string" and n ~= "" and ns.sameName(n, name) then return u end
    end
end
function G.framePic(parent, size)
    local p = CreateFrame("Frame", nil, parent)
    p:SetSize(size, size)
    p.back = p:CreateTexture(nil, "BACKGROUND")
    p.back:SetAllPoints(p)
    p.back:SetTexture("Interface\\Buttons\\WHITE8X8")
    p.back:SetVertexColor(.05, .04, .04, 1)
    p.face = p:CreateTexture(nil, "ARTWORK")
    p.face:SetPoint("TOPLEFT", p, "TOPLEFT", 3, -3)
    p.face:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -3, 3)
    p.edge = p:CreateTexture(nil, "OVERLAY")
    p.edge:SetAllPoints(p)
    p.glow = p:CreateTexture(nil, "OVERLAY")
    p.glow:SetTexture(G.MK_GLOW)
    p.glow:SetBlendMode("ADD")
    p.glow:SetPoint("CENTER", p, "CENTER", 0, 0)
    p.glow:SetSize(size * 1.75, size * 1.75)
    return p
end
function G.framePaint(p, f, name, class)
    local unit = name and G.frameUnit(name)
    p.face:SetTexCoord(0, 1, 0, 1)
    if not (unit and SetPortraitTexture and pcall(SetPortraitTexture, p.face, unit)) then
        local path, coords = ns.markTexture({icon = "own"}, class, CLASS_ICON_TCOORDS)
        p.face:SetTexture(path)
        if coords then p.face:SetTexCoord(coords[1], coords[2], coords[3], coords[4]) end
    end
    p.key = f and f.key or nil
    p.edge:SetShown(f ~= nil)
    p.glow:SetShown(f ~= nil and f.glow == true)
    if not f then return end
    local atlas = f.atlas or "loottoast-itemborder-white"
    if C_Texture and C_Texture.GetAtlasInfo and p.edge.SetAtlas and C_Texture.GetAtlasInfo(atlas) then p.edge:SetAtlas(atlas)
    else p.edge:SetTexture("Interface\\Common\\WhiteIconFrame"); atlas = nil end
    if atlas and f.atlas then p.edge:SetVertexColor(1, 1, 1) else p.edge:SetVertexColor(f.rgb[1], f.rgb[2], f.rgb[3]) end
    p.glow:SetVertexColor(f.rgb[1], f.rgb[2], f.rgb[3])
end
-- The picture on an open roster record. Returns how far the words move to the right.
function G.frameRow(row, r)
    if not (r and G.framesOn()) then
        if row.pic then row.pic:Hide() end
        return 0
    end
    if not row.pic then row.pic = G.framePic(row, 44); row.pic:SetPoint("TOPLEFT", row, "TOPLEFT", 18, -22) end
    G.framePaint(row.pic, G.frameOf(r.name), r.name, r.classFile or r.class)
    row.pic:Show()
    return 54
end
function G.framePick()
    assert(G.framesOn(), "Portrait frames is off in Settings, Feature switches")
    local f = ns.nextFrame(db)
    db.ui.markFrame = f and f.key or nil
    G.titleSend()
    return f and "Frame: " .. f.name or #ns.framesHeld(db) == 0 and "Earn a prestige mark to unlock a frame" or "Frame: None"
end
function G.frameText()
    return ("The frame around your picture on the Roster. Unlocked %d of %d"):format(#ns.framesHeld(db), #ns.FRAMES), (ns.myFrame(db) or {name = "None"}).name
end
-- Your title and your frame, told to the guild together: when you pick one, and on the first login of a day.
function G.titleSend()
    local f = ns.myFrame(db)
    local json = ns.buildTitle(me, db.ui.markTitle or "", f and f.key or "")
    ns.receiveTitle(db, ns.decode(json), me, roster)
    if courier and (G.practice or G.guildOK()) then db.titleSent = G.today(); courier.broadcast(json) end
end
function G.titleDaily()
    if not (db and db.ui) or db.titleSent == G.today() or not (db.ui.markTitle or ns.myFrame(db)) then return end
    G.titleSend()
end
-- For War Season: the frames you hold, and the next ones to unlock.
function G.frameRows()
    if not G.framesOn() then return {} end
    local held, has, locked = {}, {}, {}
    for _, f in ipairs(ns.framesHeld(db)) do held[#held+1] = f.name; has[f.key] = true end
    for _, f in ipairs(ns.FRAMES) do if not has[f.key] then locked[#locked+1] = f.name .. ": " .. f.how end end
    local out = {"  Portrait frame: " .. (ns.myFrame(db) or {name = "none"}).name .. (#held > 0 and ". Unlocked: " .. table.concat(held, ", ") or "")}
    if #locked > 0 then out[2] = ""; out[3] = "Frames still locked:"; for _, l in ipairs(locked) do out[#out+1] = "  " .. l end end
    return out
end
-- Every frame side by side for a while, for /bl test portraitframes.
function G.frameStrip()
    local w = G.frameStripBox
    if not w then
        w = CreateFrame("Frame", nil, UIParent)
        w:SetFrameStrata("DIALOG")
        w:SetSize(7 * 74 + 20, 180)
        w:SetPoint("CENTER", UIParent, "CENTER", 0, 160)
        w.bg = w:CreateTexture(nil, "BACKGROUND")
        w.bg:SetAllPoints(w)
        w.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        w.bg:SetVertexColor(.05, .04, .04, .92)
        w.pics = {}
        for i, f in ipairs(ns.FRAMES) do
            local p = G.framePic(w, 44)
            p:SetPoint("TOPLEFT", w, "TOPLEFT", 25 + (i - 1) % 7 * 74, -14 - math.floor((i - 1) / 7) * 82)
            p.name = w:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
            p.name:SetPoint("TOP", p, "BOTTOM", 0, -6)
            p.name:SetText(f.name)
            w.pics[i] = p
        end
        G.frameStripBox = w
    end
    for i, f in ipairs(ns.FRAMES) do G.framePaint(w.pics[i], f, me, roster[me] and (roster[me].classFile or roster[me].class)) end
    pcall(G.lookPanel, w, w.bg)
    w:Show()
    C_Timer.After(20, function() w:Hide() end)
    return w
end
function G.practiceFrames()
    local P, step, n = G.practiceStep("frames", ns.PRACTICE_FRAMES, G.framesOn(), "Portrait frames")
    if not P then return false, step end
    local mate, line = ns.practiceMate(P.as.name), nil
    if step == "earn" then
        ns.marks(db).counts.cityraider, db.ui.markFrame = nil, nil
        ns.earnMark(db, "cityraider", time())
        line = "you hold City Raider, which unlocks the Siege frame. Your roster record has your picture, with no frame yet"
    elseif step == "pick" then
        for _ = 1, #ns.FRAMES do if (ns.myFrame(db) or {}).key == "siege" then break end G.framePick() end
        line = "you picked Siege in Settings, Roster. The guild sees it on your roster record"
    elseif step == "mate" then
        ns.receiveTitle(db, ns.decode(ns.buildTitle(mate, "Crownbearer", "crown")), mate, roster)
        line = mate .. " wears the Crown frame. Select a name on the Roster to see its record"
    else
        for _ = 1, #ns.FRAMES do if not ns.myFrame(db) then break end G.framePick() end
        line = "None is a choice too"
    end
    G.rosterOpen[me], G.rosterOpen[mate] = true, true
    G.openView("roster")
    return G.practiceTold("frames", n, #ns.PRACTICE_FRAMES, line)
end

-- The guild of an enemy in sight, as the game shows it now. nil when the game keeps it to itself.
function G.plateGuild(unit)
    local ok, guild = pcall(GetGuildInfo or error, unit)
    return ok and G.readable(guild) and type(guild) == "string" and guild or nil
end

-- 0.240.0, the final look, step 5: three figures in a row of small cards at the top of World PvP, Souls of the
-- Slain and Battlegrounds, as the approved pictures show. The number first, what it counts under it. Real figures only.
function G.figCells(key)
    local now = time()
    if key == "worldpvp" then
        local open = 0
        local rows, rank = ns.bountyBoard(db, G.today(), G.serverNow())
        for _, b in ipairs(rows) do if rank(b) == 1 then open = open + 1 end end
        ns.kosSettle(db)
        local kos = 0
        for _ in pairs(ns.guildWar(db).kos) do kos = kos + 1 end
        return {{ns.warTotals(db, now - 7 * 86400).kills, "your honor kills, 7 days"}, {open, "bounties open"}, {kos, "on Kill on Sight"}}
    elseif key == "souls" then
        local s = ns.souls(db)
        local cells = {{s.held, "Souls you hold"}, {ns.earnedSince(s, now - 7 * 86400), "earned in 7 days"}, {s.earned, "earned in all"}}
        -- 0.257.0: the picture's gold. The addon holds none, so it is what others still owe you.
        if me and G.featureOn("goldowed") then cells[4] = {ns.payOwedTo(db, me), "gold owed to you"} end
        return cells
    elseif key == "battlegrounds" then
        local week = ns.recapTotals(db, now - 7 * 86400)
        return {{week.matches, "matches"}, {week.wins, "won"}, {week.hk or "N/A", "honorable kills"}}
    end
end
function G.figDrop(key)
    return G.FIG_AREAS[key] and G.FIG_TALL + 8 or 0
end
function G.figDraw()
    local open = G.nav and G.nav.view
    for key, name in pairs(G.FIG_AREAS) do
        local view, area = views[key], _G[name]
        local on = key == open
        local F = view and view.figLook
        if view and area and (on or F) then
            if not F then
                F = {cells = {}}
                for i = 1, 4 do
                    F.cells[i] = {value = view:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge"), label = view:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")}
                end
                view.figLook = F
            end
            -- Where the list starts today, before the figures take their room. Another hand may have moved it since.
            local p, rel, rp, x, y
            for i = 1, tonumber((area:GetNumPoints())) or 2 do
                local a, b, c, d, e = area:GetPoint(i)
                if a == "TOPLEFT" then p, rel, rp, x, y = a, b, c, d, e end
            end
            local held = F.set and type(y) == "number" and math.abs(y - F.set) < .05
            if type(y) == "number" and not held then F.base = y end
            local base = F.base or -26
            local cells = on and G.figCells(key)
            if cells then
                local C = ns.MODERN_COLORS
                local width = tonumber(view:GetWidth()) or 0
                if width < 300 then width = 552 end
                local gap = 8
                local colW = (width + gap) / #cells
                local top = key == "worldpvp" and -26 or base
                for i = #cells + 1, #F.cells do   -- 0.257.0: a fourth figure whose switch went off
                    F.cells[i].value:Hide(); F.cells[i].label:Hide()
                    local box = view.lookCards and view.lookCards[20 + i]
                    if box then box.drop:SetShown(false); box.fill:SetShown(false); box.edge:SetShown(false) end
                end
                for i = 1, #cells do
                    local c = F.cells[i]
                    local box = G.lookCard(view, 20 + i)
                    local bx = (i - 1) * colW
                    box.at:ClearAllPoints()
                    box.at:SetPoint("TOPLEFT", view, "TOPLEFT", bx, top)
                    box.at:SetPoint("BOTTOMRIGHT", view, "TOPLEFT", bx + colW - gap, top - G.FIG_TALL)
                    c.value:SetText(tostring(cells[i][1])); c.label:SetText(cells[i][2])
                    c.value:SetTextColor(C.gold[1], C.gold[2], C.gold[3]); c.label:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
                    c.value:ClearAllPoints(); c.value:SetPoint("TOPLEFT", box.at, "TOPLEFT", 10, G.textStep() > 0 and -3 or -6)
                    c.label:ClearAllPoints(); c.label:SetPoint("BOTTOMLEFT", box.at, "BOTTOMLEFT", 10, G.textStep() > 0 and 4 or 7)
                    c.value:Show(); c.label:Show()
                end
                -- World PvP moves its own table and list (G.worldpvpModern). The others step down here.
                if key ~= "worldpvp" and p then
                    F.set = base - G.FIG_TALL - 8
                    area:SetPoint(p, rel, rp, x, F.set)
                end
            else
                for i, c in ipairs(F.cells) do
                    c.value:Hide(); c.label:Hide()
                    local box = view.lookCards and view.lookCards[20 + i]
                    if box then box.drop:SetShown(false); box.fill:SetShown(false); box.edge:SetShown(false) end
                end
                if held and p then area:SetPoint(p, rel, rp, x, base) end
                F.set = nil
            end
        end
    end
end

-- 0.240.0, the final look, step 5. Souls of the Slain: Myrkul's Hunger on one line with a bar, the recent souls
-- as rows with the day at the right, every other fact in a card of its own, and the one rule at the foot.
-- Returns true: it wrote the page (G.refreshSouls asks).
function G.soulsHex(c) return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255 + .5), math.floor(c[2] * 255 + .5), math.floor(c[3] * 255 + .5)) end
function G.soulsModern()
    G.soulsBarOn = nil
    -- Put the rule into the footer before it is measured. Taking the
    -- fitted list bottom as a fresh offset would move it up on every draw.
    local view = views.souls
    if not view.soulsNote then
        local note = view:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        note:SetJustifyH("LEFT")
        note:SetText("Souls are the addon's own tally. They never award Favor.")
        note:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 4, 40)
        view.soulsNote = note
    end
    local muted = ns.MODERN_COLORS.muted
    view.soulsNote:SetTextColor(muted[1], muted[2], muted[3])
    local s, g, now, server = ns.souls(db), ns.soulGuild(db), time(), G.serverNow()
    local C = ns.MODERN_COLORS
    local ink, dim = G.soulsHex(C.text), G.soulsHex(C.muted)
    local rows, right = {}, {}
    local function item(text, at)
        while right[text] do text = text .. "|r" end
        rows[#rows+1] = "  " .. text
        if at then right[text] = at end
    end
    local h = ns.hungerNow(server)
    if h then
        local won = g.hunger[h.id]
        local passed = math.max(0, math.min(ns.HUNGER_LENGTH, server - h.start))
        rows[1] = ("Myrkul's Hunger: %s. %s"):format(ns.hungerText(h), won and ("Fed by " .. safeText(won.by) .. ".") or "The first to slay one feeds it.")
        right[rows[1]] = ("%d of %d min"):format(math.floor(passed / 60), math.floor(ns.HUNGER_LENGTH / 60))
        G.soulsBarOn = passed / ns.HUNGER_LENGTH
    else
        rows[1] = "Myrkul's Hunger rests. It wakes four times a day for 20 minutes. " .. G.hungerNext(server):gsub("%.$", "") .. "."
    end
    if G.haulOn() then
        rows[#rows+1] = ""
        rows[#rows+1] = "Tonight's haul:"
        for _, f in ipairs((G.haulFacts())) do item(f[1] .. ": " .. safeText(f[2]) .. ".") end
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Recent souls:"
    if #s.recent == 0 then item("None yet. Your next honorable kill takes one.") end
    for i, r in ipairs(s.recent) do
        if i > 8 then break end
        local tier = ns.SOUL_TIER_BY[r.tier] or ns.SOUL_TIERS[1]
        item(("%s%s|r  %s%s%s%s, +%d|r"):format(ink, safeText(r.enemy or "unknown"), dim, tier.name,
            r.race and (", " .. r.race .. " " .. (r.class or "")) or "", (r.rank or 0) > 0 and (", " .. ns.pvpTitle(r.rank)) or "", r.gain or 0),
            ns.displayDate(r.at, true))
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Your Souls:"
    -- 0.256.0 (owner, Decide 239): a zero here says nothing, so the line shows once Souls were spent or lost.
    if (tonumber(s.spent) or 0) > 0 then item(("Spent or lost: %d."):format(s.spent)) end
    item(G.soulsTodayLine())
    item((ns.comboText(s, now) or "No kill combo now") .. ". A death or 15 minutes without a kill ends it.")
    local medals = G.mdSoulLine()
    if medals then item(medals) end
    if s.bestRush >= 2 or s.cheated + s.revenants + s.hungerWins > 0 then item(("Best Bloodrush: %s. Cheated Death: %d. Revenants slain: %d. Hungers fed: %d."):format(
        s.bestRush >= 2 and (ns.rushName(s.bestRush) .. " (" .. s.bestRush .. ")") or "none yet", s.cheated, s.revenants, s.hungerWins)) end
    local tiers = {}
    for _, t in ipairs(ns.SOUL_TIERS) do if (s.tiers[t.key] or 0) > 0 then tiers[#tiers+1] = t.name .. " " .. s.tiers[t.key] end end
    if #tiers > 0 then item("Souls taken: " .. table.concat(tiers, ", ") .. ".") end
    -- The Crown of Bones, the Phylactery, the last word and the Grave Ledger: each a card under its own name.
    local head
    for _, l in ipairs(G.relicSoulsLines and G.relicSoulsLines() or {}) do
        local name, rest = l:match("^(%S.-): (.+)$")
        if name and #name <= 60 then
            if name ~= head then rows[#rows+1] = ""; rows[#rows+1] = name .. ":"; head = name end
            item(rest:sub(1, 1):upper() .. rest:sub(2))
        else
            if not head then rows[#rows+1] = ""; rows[#rows+1] = "Relics:"; head = "Relics" end
            item((l:gsub("^%s+", "")))
        end
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Soul Codex:"
    local found, total, ranks = ns.codexCounts(s)
    item(("%d of %d pairings, %d of 14 ranks. ??? marks a soul still to take."):format(found, total, ranks))
    for _, r in ipairs(ns.HUNT_RACES) do
        local cells = {}
        for _, c in ipairs(r.classes) do
            local e = s.codex[r.race .. "|" .. c]
            cells[#cells+1] = e and (ink .. c .. " " .. e.n .. "|r") or (dim .. c .. " ???|r")
        end
        item(r.race .. ": " .. table.concat(cells, ", "))
    end
    -- The fourteen ranks, three to a row, so no row runs onto a second line.
    local rankCells = {}
    for i, title in ipairs(ns.PVP_TITLES) do
        rankCells[#rankCells+1] = s.ranks[i] and (ink .. title .. " " .. s.ranks[i] .. "|r") or (dim .. title .. " ???|r")
        if #rankCells == 3 or i == #ns.PVP_TITLES then
            item(("Ranks %d to %d: %s"):format(i - #rankCells + 1, i, table.concat(rankCells, ", ")))
            rankCells = {}
        end
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Guild fights in " .. safeText(G.zoneName() ~= "" and G.zoneName() or "this zone") .. ":"
    local fights = G.fightList()
    if #fights == 0 then item("No guildmate here reports enemies near them.") end
    for _, f in ipairs(fights) do item(("%s: %s near"):format(safeText(f.name), ns.plural(f.enemies, "enemy", "enemies")), ns.heatWord(f.enemies)) end
    item("The game hides layers from addons.")
    item("Join on the Guild fights window asks for a group invite.")
    item("Joining a guildmate's group can move you to their layer.")
    item("Accept the game's prompt out of combat.")
    rows[#rows+1] = ""
    rows[#rows+1] = "This week's soul board (Souls earned):"
    local board = ns.soulBoard(db, server)
    if #board == 0 then item("Nobody has earned Souls this week.") end
    for i, b in ipairs(board) do
        if i > 10 then break end
        item(("%d. %s"):format(i, safeText(b.name)), tostring(b.souls))
    end
    rows[#rows+1] = ""
    rows[#rows+1] = "Guild feed:"
    local shown = 0
    for _, f in ipairs(g.feed) do
        if f.kind ~= "bank" then
            shown = shown + 1
            item(safeText(ns.soulLine(f)), ns.displayDate(f.at, true))
            if shown >= 8 then break end
        end
    end
    if shown == 0 then item("Quiet so far.") end
    rows[#rows+1] = ""
    rows[#rows+1] = "How a soul is judged:"
    item("Their PvP rank, the level gap and how outnumbered you were.")
    item("A first of its kind, a Revenant, the Hunger, and a little luck.")
    item("Common 1, Uncommon 2, Rare 4, Epic 8, Legendary 16.")
    item("A kill combo counts each kill up to 5 times.")
    item("Bloodrush: kills within a minute of each other.")
    item("Cheated Death: a kill at 10% health or less.")
    item("Revenant: an enemy who killed one of us. Seen again, the guild hears it.")
    G.soulsDetails(table.concat(rows, "\n"), function(text, seg) if seg and right[text] then seg.right = right[text] end end)
    return true
end
-- The bar on the Hunger's line, after every redraw.
function G.soulsBar()
    local on = G.nav and G.nav.view == "souls"
    if not (on or views.souls.soulsNote) then return end
    local C = ns.MODERN_COLORS
    local r = G.soulsDetails(nil, "rows")[1]
    if not r then return end
    local part = on and G.soulsBarOn or nil
    local left, room = 0, 0
    if part and r:IsShown() then
        local wide = tonumber((r:GetWidth())) or 0
        if wide < 200 then wide = 520 end
        left = 4 + math.ceil(tonumber((r.text:GetStringWidth())) or (#(r.text:GetText() or "") * 6)) + 12
        room = wide - left - (8 + math.ceil(tonumber((r.count:GetStringWidth())) or 70) + 12)
    end
    if room < 40 then
        if r.soulsTrack then r.soulsTrack:Hide(); r.soulsFill:Hide() end
        return
    end
    if not r.soulsTrack then
        r.soulsTrack, r.soulsFill = r:CreateTexture(nil, "ARTWORK"), r:CreateTexture(nil, "OVERLAY")
        r.soulsTrack:SetTexture("Interface\\Buttons\\WHITE8X8"); r.soulsFill:SetTexture("Interface\\Buttons\\WHITE8X8")
    end
    r.soulsTrack:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 1)
    r.soulsFill:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    r.soulsTrack:ClearAllPoints(); r.soulsTrack:SetPoint("TOPLEFT", r, "TOPLEFT", left, -9); r.soulsTrack:SetSize(room, 4)
    r.soulsFill:ClearAllPoints(); r.soulsFill:SetPoint("TOPLEFT", r, "TOPLEFT", left, -9); r.soulsFill:SetSize(math.max(1, math.floor(room * part)), 4)
    r.soulsTrack:Show(); r.soulsFill:Show()
end

-- 0.240.0, the final look, step 5: Most Wanted is a table on one panel under the figures of World PvP. A row says
-- the rank, who, where last seen, the kills both ways, and the reward when a bounty is open on that name. The rest is
-- under the pointer.
-- What is open on a name, in words for the Reward column. nil when nothing is.
function G.worldpvpReward(name)
    local gold, souls, any = 0, 0, false
    local rows, rank = ns.bountyBoard(db, G.today(), G.serverNow())
    for _, b in ipairs(rows) do
        if rank(b) == 1 and not b.guildwide and b.target and ns.sameName(b.target, name) then
            any = true
            if b.auto then
                souls = souls + (tonumber(b.souls) or 0)
                gold = gold + (tonumber((select(2, ns.bountyPledges(b, b.claim ~= nil)))) or 0)
            else gold = gold + (tonumber(b.gold) or 0) end
        end
    end
    if not any then return nil end
    if souls > 0 then return souls .. " Souls" .. (gold > 0 and (" and %d gold"):format(gold) or "") end
    return gold .. " gold"
end
-- Track works on a name a guildmate saw in the last 30 minutes, and Stop on the name you track.
function G.worldpvpCanTrack(name)
    if not G.sightsOn() then return false end
    if G.isTracked(name) then return true end
    return ns.sightsPrune(db, G.serverNow())[ns.shortName(tostring(name or "")):lower()] ~= nil
end
function G.worldpvpHex(c) return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255 + .5), math.floor(c[2] * 255 + .5), math.floor(c[3] * 255 + .5)) end
function G.worldpvpRow(M, i)
    local r = M.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, views.worldpvp)
    r:SetHeight(22)
    r.cols = {}
    for k = 1, 6 do
        local t = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        t:SetJustifyH("LEFT")
        if t.SetWordWrap then t:SetWordWrap(false) end
        r.cols[k] = t
    end
    r.rule = r:CreateTexture(nil, "BACKGROUND")
    r.rule:SetTexture("Interface\\Buttons\\WHITE8X8")
    r.rule:SetHeight(1)
    r.rule:SetPoint("TOPLEFT", r, "TOPLEFT", 8, 0)
    r.rule:SetPoint("TOPRIGHT", r, "TOPRIGHT", -8, 0)
    -- Place Bounty opens with this name filled in.
    r.bounty = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
    r.bounty:SetSize(58, 18)
    r.bounty:SetText("Bounty")
    r.bounty:SetScript("OnClick", function(self)
        G.placeGuild = nil
        showView("placebounty")
        if UDLBlackLedgerBountyTarget and self.target then UDLBlackLedgerBountyTarget:SetText(self.target) end
    end)
    r.track = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
    r.track:SetSize(58, 18)
    r.track:SetText("Track")
    r.track:SetScript("OnClick", function(self) if self.target then G.trackSay(self.target) end end)
    for _, b in ipairs({r.bounty, r.track}) do
        b:SetScript("OnEnter", function(self)
            if not (self.tip and GameTooltip) then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
            GameTooltip:AddLine(self.tip, .95, .90, .82, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        if G.skin then pcall(G.skin, b) end
    end
    r.bounty.tip = "Opens Place Bounty with this name filled in"
    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self)
        if not (self.tipLines and GameTooltip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
        for _, l in ipairs(self.tipLines) do GameTooltip:AddLine(l, .95, .90, .82, true) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    M.rows[i] = r
    return r
end
-- wanted: the list to draw. Returns how many names it shows.
function G.worldpvpModern(wanted)
    local view = views.worldpvp
    local M = view.mWanted
    if not M then
        M = {heads = {}, rows = {}}
        M.back = CreateFrame("Frame", nil, view)
        M.fill = ns.skinBox(view, M.back, "BACKGROUND", 1, "Fill"):Section()
        M.edge = ns.skinBox(view, M.back, "BACKGROUND", 2, "Edge"):Section()
        for i, words in ipairs(G.WORLDPVP_HEADS) do
            local h = view:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
            h:SetText(words)
            M.heads[i] = h
        end
        M.measure = view:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        M.measure:Hide()
        M.more = CreateFrame("Button", nil, view, "UIPanelButtonTemplate")
        M.more:SetSize(170, 20)
        M.more:SetScript("OnClick", function()
            M.page = M.page % M.pages + 1
            G.refreshWorldPvp()
        end)
        if G.skin then pcall(G.skin, M.more) end
        view.mWanted = M
    end
    local C = ns.MODERN_COLORS
    local all = db.ui.wantedAllTime
    G.wpHeading:SetText(all and "Most Wanted, all time" or "Most Wanted this week")
    local count = G.wantedCount()
    local want = math.min(count, #wanted)
    local W = (view.GetLeft and view:GetLeft() and view:GetRight() and (view:GetRight() - view:GetLeft())) or tonumber(view:GetWidth()) or 552
    if W < 300 then W = 552 end
    local high = tonumber(view:GetHeight()) or 0
    local top = -(26 + G.figDrop("worldpvp"))
    local headHigh, rowHigh, foot, listLeast = 24, 22, 72, 62
    -- Keep every enemy in the table, including Track and Bounty on short pages.
    local fit = high >= 200 and math.floor((high + top - foot - headHigh - 6 - 8 - listLeast) / rowHigh) or want
    local per = math.max(1, fit < want and fit - 1 or fit)
    M.pages = math.max(1, math.ceil(want / per))
    if M.all ~= all or M.per ~= per then M.page = 1 end
    M.all, M.per = all, per
    M.page = math.min(M.page or 1, M.pages)
    local first = (M.page - 1) * per
    local n = math.min(per, want - first)
    M.more:SetShown(M.pages > 1)
    if M.pages > 1 then
        M.more:SetText(("Page %d of %d. Next"):format(M.page, M.pages))
        M.more:ClearAllPoints()
        M.more:SetPoint("TOPRIGHT", view, "TOPRIGHT", -2, top - headHigh - n * rowHigh - 6)
    end
    local canBounty = ns.canPlaceBounty(db, myRank())
    local anyReward, anyTrack = false, false
    local wide = {}
    for k, h in ipairs(M.heads) do
        h:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
        wide[k] = tonumber((h:GetStringWidth())) or 40
    end
    local headWho, numWide = wide[1], 0
    local muted, gold = G.worldpvpHex(C.muted), G.worldpvpHex(C.gold)
    for i = 1, math.max(n, #M.rows) do
        local e = i <= n and wanted[first + i] or nil
        local r = e and G.worldpvpRow(M, i) or M.rows[i]
        if e then
            local name, guild = safeText(e.name), e.guild and safeText(e.guild) or nil
            local atWar = ns.warOn(db, e.guild) ~= nil
            local flag = e.kos and (atWar and "Kill on Sight, at war" or "Kill on Sight") or (atWar and "At war" or nil)
            local reward = G.worldpvpReward(e.name)
            local seen = e.lastZone and e.lastZone ~= "" and safeText(e.lastZone) or "Not seen lately"
            local baseSz = tonumber(db and db.ui and db.ui.textSize) or 12
            r.cols[3]:SetWidth(0)
            r.cols[6]:SetWidth(0)
            if G.face then G.face(r.cols[3], baseSz, false); G.face(r.cols[6], baseSz, false) end
            r.cols[1]:SetText(tostring(first + i))
            r.cols[3]:SetText(seen)
            r.cols[4]:SetText(tostring(e.killedUs))
            r.cols[5]:SetText(tostring(e.weKilled))
            r.cols[6]:SetText(reward or "")
            local cc = G.classColor({class = e.class})
            r.cols[1]:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
            r.cols[2]:SetTextColor(cc[1], cc[2], cc[3])
            local dim = seen == "Not seen lately" and C.muted or C.text
            r.cols[3]:SetTextColor(dim[1], dim[2], dim[3])
            r.cols[4]:SetTextColor(C.text[1], C.text[2], C.text[3])
            r.cols[5]:SetTextColor(C.text[1], C.text[2], C.text[3])
            r.cols[6]:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
            numWide = math.max(numWide, tonumber((r.cols[1]:GetStringWidth())) or 10)
            wide[3] = math.max(wide[3], tonumber(r.cols[3].GetUnboundedStringWidth and r.cols[3]:GetUnboundedStringWidth() or r.cols[3]:GetStringWidth()) or 0)
            wide[6] = math.max(wide[6], tonumber(r.cols[6].GetUnboundedStringWidth and r.cols[6]:GetUnboundedStringWidth() or r.cols[6]:GetStringWidth()) or 0)
            if reward then anyReward = true end
            r.canTrack = G.worldpvpCanTrack(e.name)
            if r.canTrack then anyTrack = true end
            r.bounty.target, r.track.target = e.name, e.name
            r.track:SetText(G.isTracked(e.name) and "Stop" or "Track")
            r.track.tip = G.isTracked(e.name) and "Stops tracking this enemy" or "Sets a map pin where a guildmate saw this enemy in the last 30 minutes"
            local tip = {name, safeText((e.class or "Class unknown") .. (e.guild and (" <" .. e.guild .. ">") or ""))}
            if e.killedUs == 0 and e.kosNote and e.kosNote ~= "" then tip[#tip + 1] = safeText(e.kosNote)
            else
                local who = e.victims and (" (%d member%s)"):format(e.victims, e.victims == 1 and "" or "s") or ""
                tip[#tip + 1] = ("Killed %d of us%s, we killed %d, %s"):format(e.killedUs, who, e.weKilled, all and "all told" or "this week")
                if e.kosNote and e.kosNote ~= "" then tip[#tip + 1] = safeText(e.kosNote) end
            end
            local tagLine = ns.tagText(e.tags)
            if tagLine ~= "" then tip[#tip + 1] = tagLine end
            tip[#tip + 1] = seen == "Not seen lately" and seen or ("Last seen in " .. seen)
            if flag then tip[#tip + 1] = flag end
            if reward then tip[#tip + 1] = "Bounty open: " .. reward end
            r.tipLines = tip
            r.whoParts = {name = name, flag = flag, guild = guild}
            r:Show()
        elseif r then
            r:Hide()
        end
    end
    -- The columns: as wide as their words, Who takes the rest. Buttons stand at the right, each kind in its own column.
    local pad, gap = 10, 12
    local right = pad
    local xTrack, xBounty
    if anyTrack then xTrack = right; right = right + 58 + 4 end
    if canBounty then xBounty = right; right = right + 58 + 4 end
    if right > pad then right = right + gap - 4 end
    wide[3] = math.min(math.ceil(wide[3]), 150)
    wide[4] = math.ceil(wide[4])
    wide[5] = math.ceil(wide[5])
    wide[6] = math.ceil(wide[6])
    local fixed = wide[3] + gap + wide[4] + gap + wide[5] + (anyReward and (gap + wide[6]) or 0)
    local rankWide = math.ceil(headWho)
    local whoWide = W - pad - rankWide - gap - gap - fixed - right
    local folded = whoWide < 120
    if folded then
        rankWide = math.ceil(numWide) + 2
        -- 0.248.0: the columns stand closer, so the longest name fits at the largest text.
        gap = 8
        fixed = wide[3] + gap + wide[4] + gap + wide[5] + (anyReward and (gap + wide[6]) or 0)
        whoWide = W - pad - rankWide - 8 - gap - fixed - right
    end
    local minWho = 60
    if whoWide < minWho then
        local needTrim = minWho - whoWide
        local cut3 = math.min(needTrim, math.max(0, wide[3] - 52))
        wide[3] = wide[3] - cut3
        needTrim = needTrim - cut3
        if anyReward and needTrim > 0 then
            local cut6 = math.min(needTrim, math.max(0, wide[6] - 36))
            wide[6] = wide[6] - cut6
        end
        fixed = wide[3] + gap + wide[4] + gap + wide[5] + (anyReward and (gap + wide[6]) or 0)
        whoWide = math.max(40, W - pad - rankWide - (folded and 8 or gap) - gap - fixed - right)
    end
    local x = {pad}
    x[2] = pad + rankWide + (folded and 8 or gap)
    x[3] = x[2] + math.max(40, whoWide) + gap
    x[4] = x[3] + wide[3] + gap
    x[5] = x[4] + wide[4] + gap
    x[6] = x[5] + wide[5] + gap
    local shown = n > 0
    M.back:SetShown(shown); M.fill:SetShown(shown); M.edge:SetShown(shown)
    if shown then
        M.back:ClearAllPoints()
        M.back:SetPoint("TOPLEFT", view, "TOPLEFT", 0, top)
        M.back:SetPoint("BOTTOMRIGHT", view, "TOPRIGHT", 0, top - headHigh - n * rowHigh - 6)
        M.fill:Fit(G.lookNow().card); M.edge:Fit(G.lookNow().card)
        M.fill:SetColor(C.panel[1], C.panel[2], C.panel[3], 1); M.edge:SetColor(C.divider[1], C.divider[2], C.divider[3], 1)
    end
    for k, h in ipairs(M.heads) do
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", view, "TOPLEFT", x[k], top - 7)
        h:SetShown(shown and (k ~= 6 or anyReward) and not (k == 2 and folded))
    end
    for i = 1, n do
        local r = M.rows[i]
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", view, "TOPLEFT", 1, top - headHigh - (i - 1) * rowHigh)
        r:SetPoint("RIGHT", view, "RIGHT", -1, 0)
        r.rule:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 1)
        local p = r.whoParts
        local tries = {p.name}
        if p.guild then tries[#tries + 1] = p.name .. "  " .. muted .. "<" .. p.guild .. ">|r" end
        if p.flag then tries[#tries + 1] = p.name .. "  " .. gold .. p.flag .. "|r" end
        if p.flag and p.guild then tries[#tries + 1] = p.name .. "  " .. muted .. "<" .. p.guild .. ">|r  " .. gold .. p.flag .. "|r" end
        for t = #tries, 1, -1 do
            r.cols[2]:SetText(tries[t])
            if t == 1 or (tonumber((r.cols[2]:GetStringWidth())) or 0) <= whoWide then break end
        end
        for k, t in ipairs(r.cols) do
            t:ClearAllPoints()
            t:SetPoint("LEFT", r, "LEFT", x[k] - 1, 0)
            t:SetShown(k ~= 6 or anyReward)
        end
        r.cols[2]:SetWidth(math.max(40, whoWide))
        if G.face then
            local baseSz = tonumber(db and db.ui and db.ui.textSize) or 12
            for _, colIdx in ipairs(anyReward and {3, 6} or {3}) do
                local fs = r.cols[colIdx]
                fs:SetWidth(0)
                G.face(fs, baseSz, false)
                local sz = baseSz
                local function colWide() return tonumber(fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()) or 0 end
                while sz > 8 and colWide() > wide[colIdx] do sz = sz - 1; G.face(fs, sz, false) end
            end
        end
        r.cols[3]:SetWidth(wide[3])
        if anyReward then r.cols[6]:SetWidth(wide[6]) end
        r.bounty:ClearAllPoints(); r.track:ClearAllPoints()
        if xBounty then r.bounty:SetPoint("RIGHT", r, "RIGHT", -(xBounty - 1), 0) end
        if xTrack then r.track:SetPoint("RIGHT", r, "RIGHT", -(xTrack - 1), 0) end
        r.bounty:SetShown(xBounty ~= nil)
        r.track:SetShown(xTrack ~= nil and r.canTrack)
    end
    -- The rest of the screen starts below the table.
    local area = _G.UDLBlackLedgerWorldPvpScroll
    if area then
        area:ClearAllPoints()
        area:SetPoint("TOPLEFT", view, "TOPLEFT", 0, shown and (top - headHigh - n * rowHigh - 6 - 8 - (M.pages > 1 and rowHigh or 0)) or top)
        area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, foot)
    end
    for i, b in ipairs(G.wantedButtons or {}) do
        b.chosen = G.WANTED_COUNTS[i] == count
        b:SetEnabled(not b.chosen)
        G.openPill(b, b.chosen)
    end
    return n
end
-- A Kill on Sight line: the name and its note at the left, who set it at the right. A name a guildmate saw
-- in the last 30 minutes has Track beside it. A line too long for that stays as it is.
function G.worldpvpKosSeg(text, seg)
    if type(seg) ~= "table" then return nil end
    local plain = tostring(text or ""):gsub("^%s+", "")
    local head = (plain:match("^([^:,]+)") or ""):gsub("%s%s.*$", ""):gsub("%s+$", "")
    local name = G.kosLinks and (G.kosLinks[head:lower()] or G.kosLinks[(plain:match("^([^:%s]+)") or ""):lower()])
    local k = name and not name:find("^<") and ns.guildWar(db).kos[name]
    if not k then return nil end
    local seen = G.seenText(name)
    local was = safeText(name) .. (k.note ~= "" and (": " .. safeText(k.note)) or "") .. (k.auto
        and (", %s. Automatic"):format(ns.displayDate(k.at, true))
        or "  (added by " .. safeText(k.by) .. ")") .. seen
    if plain ~= was then return nil end
    local second
    if G.worldpvpCanTrack(name) then
        local tracked = G.isTracked(name)
        second = {text = tracked and "Stop" or "Track", run = function() G.trackSay(name) end,
            tip = tracked and "Stops tracking this enemy" or "Sets a map pin where a guildmate saw this enemy in the last 30 minutes"}
    end
    local words = {}
    if k.note ~= "" then words[#words + 1] = safeText(k.note) end
    if seen ~= "" then words[#words + 1] = (seen:gsub("^%. ", "")) end
    local left = safeText(name) .. (#words > 0 and ("  " .. G.worldpvpHex(ns.MODERN_COLORS.muted) .. table.concat(words, ". ") .. "|r") or "")
    local right = k.auto and ("Automatic, " .. ns.displayDate(k.at, true)) or ("Set by " .. safeText(k.by))
    local M, area = views.worldpvp.mWanted, _G.UDLBlackLedgerWorldPvpScroll
    local fs = M and M.measure
    if not (fs and area) then return second end
    local rows = G.wpDetails(nil, "rows")
    local font, size, flags = rows and rows[1] and rows[1].text:GetFont()
    if type(font) == "string" and tonumber(size) then fs:SetFont(font, size, flags) end
    fs:SetText(left)
    local leftWide = tonumber((fs:GetStringWidth())) or 0
    fs:SetText(right)
    local rightWide = (tonumber((fs:GetStringWidth())) or 0)
    local room = (tonumber((area:GetWidth())) or 400) - 4
    -- The page keeps 80 for the words at the right, and a button stands just left of them.
    if second and rightWide > 76 then return second end
    if 30 + leftWide + 14 + math.max(80, rightWide + 8) + (second and 70 or 0) > room then return second end
    seg.text, seg.right = left, right
    return second
end

-- 0.240.0, the final look, step 5. War Room: the Room and After tabs have a line of their own, so they no
-- longer lie over the last number card. One line of help stands at its left.
function G.warroomModern()
    local view, area = views.warroom, G.wrArea
    if not (view and area and G.nav and G.nav.view == "warroom") then return end
    local tabs = G.subTabButtons and G.subTabButtons.warroom
    local on = G.lookNow().cards and tabs and tabs[2] and tabs[2]:IsShown() and true or false
    if not (on or view.mRoomLine) then return end
    if not view.mRoomHint then
        view.mRoomHint = view:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        view.mRoomHint:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -4)
        view.mRoomHint:SetJustifyH("LEFT")
        view.mRoomHint:SetText("Select a panel name to open its screen")
    end
    local C = ns.MODERN_COLORS
    view.mRoomHint:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    view.mRoomHint:SetShown(on)
    if view.mRoomLine ~= on then
        view.mRoomLine = on
        area:SetPoint("TOPLEFT", view, "TOPLEFT", 0, on and -24 or 0)
    end
end

-- Wars: the card behind each Black List poster, and the places of the buttons. The list reaches down to the buttons
-- that show, and to the foot where none does.
function G.warsModern()
    local view, area = views.wars, _G.UDLBlackLedgerWarsScroll
    if not (view and area and G.nav and G.nav.view == "wars") then return end
    for i = 1, ns.BLACKLIST_MAX do
        local p = G.blPosters[i]
        if p and p:IsShown() then
            local box = G.lookCard(view, 30 + i)
            box.at:ClearAllPoints()
            box.at:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
            box.at:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 0)
        else
            local box = view.lookCards and view.lookCards[30 + i]
            if box then box.drop:SetShown(false); box.fill:SetShown(false); box.edge:SetShown(false) end
        end
    end
    local foot, council, busy, one = G.warsFoot()
    if (view.mWarsOne or false) ~= one then
        view.mWarsOne = one
        for _, at in ipairs({{G.battleModeButton, 0}, {G.warCouncilButtons[11], 228}}) do
            at[1]:ClearAllPoints()
            at[1]:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", at[2], one and 5 or 35)
            at[1].udlFit, at[1].udlFitSet = nil, nil
        end
    end
    area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, foot)
end

-- 0.240.0, the final look, step 5. Battlegrounds: the recent matches are a table with column heads in the last
-- panel of the page, newest first, and one muted line stands at the foot. The warband rows stand right above that line.
-- old: the function that writes the page (Trackers.lua).
function G.battlegroundsCells(r)
    local function n(v) return tostring(tonumber(v) or "N/A") end
    if G.featureOn("matchrecap") then   -- 0.257.0: the rest stands in the recap. A match from before kept no count of guildmates.
        return {ns.displayDate(r.at, true), safeText(tostring(r.place or "Battleground")),
            r.won == true and "Won" or r.won == false and "Lost" or "Not known", tostring(n(r.kb)), tostring(tonumber(r.mates) or "Not kept"),
            go = function() return G.matchRecap(r) end}
    end
    return {ns.displayDate(r.at, true), safeText(tostring(r.place or "Battleground")),
        r.won == true and "Won" or r.won == false and "Lost" or "Not known",
        ns.matchScore(r.kb, r.kbPlace, r.players), ns.matchScore(r.hk, r.hkPlace),
        n(r.deaths), n(r.honor)}
end
-- 0.257.0: one match, all it kept, in a small window.
function G.matchRecap(r)
    local function n(v) return tonumber(v) or "unavailable" end
    local function score(v, place)
        if not tonumber(v) then return "unavailable" end
        return tostring(v) .. (place and r.players and (", place %d of %d"):format(place, r.players) or ", place unavailable")
    end
    G.pveBox({key = "matchrecap", title = "Match recap", line = ns.displayDate(r.at, true) .. ", " .. safeText(tostring(r.place or "Battleground")), rows = function()
        local out = {{text = "Result: " .. (r.won == true and "Won" or r.won == false and "Lost" or "Not known")},
            {text = "Killing blows: " .. score(r.kb, r.kbPlace)},
            {text = "Honorable kills: " .. score(r.hk, r.hkPlace)},
            {text = "Deaths: " .. n(r.deaths)}, {text = "Honor: " .. n(r.honor)}}
        if tonumber(r.mates) then out[#out + 1] = {text = "Guildmates in your group: " .. n(r.mates)} end
        return out
    end})
    return "The recap is open"
end
function G.battlegroundsModern(old)
    local L = G.battlegroundsLook or {y = {}}
    G.battlegroundsLook = L
    local text, link = G.ldCatch("bgDetails", old)
    L.at = {}
    -- Each match keeps one short line in the page, when and where. The table draws all it says over that line.
    local any, from = false, 1
    for i, r in ipairs(ns.warRecord(db).recaps) do
        if i > 15 or type(text) ~= "string" then break end
        local ok, words = pcall(ns.recapText, r)
        local okCells, cells = pcall(G.battlegroundsCells, r)
        if ok and okCells then
            local a, b = text:find("\n  " .. cells[1] .. "  " .. safeText(words), from, true)
            if a then
                local line = "  " .. cells[1] .. "  " .. cells[2]
                text = text:sub(1, a) .. line .. text:sub(b + 1)
                from = a + #line
                if ns.stream and ns.stream.on then line, cells[2] = ns.streamMask(line), ns.streamMask(cells[2]) end
                L.at[line] = cells
                any = true
            end
        end
    end
    if any then
        local _, b = ("\n" .. text):find("\nRecent matches:\n", 1, true)
        if b then text = text:sub(1, b - 1) .. G.BG_HEAD_LINE .. "\n" .. text:sub(b) end
    end
    G.battlegroundsFoot()
    G.bgDetails(text, link)
    G.battlegroundsTable()
end
-- The rows of the page that are a match become cells under the heads. Drawn again each time the page draws itself.
function G.battlegroundsTable()
    local L = G.battlegroundsLook
    local rows = L and G.bgDetails(nil, "rows")
    if type(rows) ~= "table" then return end
    local area = _G.UDLBlackLedgerBattlegroundsScroll
    if area and not L.hooked then
        L.hooked = true
        area:HookScript("OnSizeChanged", function() pcall(G.battlegroundsTable) end)
        area:HookScript("OnShow", function() pcall(G.battlegroundsTable) end)
    end
    local C = ns.MODERN_COLORS
    local wide, found, head, title = {0, 0, 0, 0, 0, 0, 0}, {}, nil, nil
    local goW, most = 0, 1
    for _, r in ipairs(rows) do
        if r:IsShown() and r.raw == "Recent matches:" then title = r end
        if not r.bgHook then
            r.bgHook = true
            r:HookScript("OnClick", function() pcall(G.battlegroundsTable) end)
        end
        local heads = G.featureOn("matchrecap") and G.BG_RECAP_HEADS or G.BG_HEADS
        local cells = r:IsShown() and r.raw and (L.at[r.raw] or (r.raw == G.BG_HEAD_LINE and heads)) or nil
        if r.bgGo then r.bgGo:Hide() end
        if cells and not r.bgCols then
            r.bgCols = {}
            for i = 1, 7 do
                local t = r:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
                t:SetJustifyH("LEFT")
                if t.SetWordWrap then t:SetWordWrap(false) end
                r.bgCols[i] = t
            end
        end
        if cells then
            local isHead = cells == heads
            if isHead then head = r else found[#found + 1] = r end
            local font, size, flags = r.text:GetFont()
            for i, t in ipairs(r.bgCols) do
                t:SetWidth(0)
                if type(font) == "string" then t:SetFont(font, (tonumber(size) or 12) - (isHead and 2 or 0), flags) end
                t:SetText(cells[i] or "")
                local c = (isHead or i == 1) and C.muted or (i == 3 and cells[i] == "Won") and C.gold or C.text
                t:SetTextColor(c[1], c[2], c[3])
                if cells[i] then wide[i] = math.max(wide[i], tonumber(t.GetUnboundedStringWidth and t:GetUnboundedStringWidth() or t:GetStringWidth()) or (#cells[i] * 6)); most = math.max(most, i) end
            end
            r.bgOpen = not isHead and cells.go or nil
            if r.bgOpen then
                if not r.bgGo then r.bgGo = G.lsButton(r, 18); r.bgGo.helpName, r.bgGo.helpParent = "Recap", views.battlegrounds end
                goW = math.max(goW, G.lsFit(r.bgGo, "Recap", r.bgOpen) + 8)
                r.bgGo:ClearAllPoints(); r.bgGo:SetPoint("RIGHT", r, "RIGHT", -6, 0)
            end
        elseif r.bgCols then
            for _, t in ipairs(r.bgCols) do t:Hide() end
        end
    end
    -- Heads with no match under them, as when the names are masked for a stream, stay a plain line of words.
    if head and #found == 0 then
        for _, t in ipairs(head.bgCols) do t:Hide() end
        head = nil
    end
    if not head then
        for _, r in ipairs(found) do for _, t in ipairs(r.bgCols) do t:Hide() end end
        return
    end
    -- The heading counts the matches, not the line of heads.
    if title then title.count:SetText(tostring(#found)) end
    found[#found + 1] = head
    -- Each column is as wide as its widest words. What is left over is shared out between the columns.
    local W = (tonumber(area and area:GetWidth()) or 520) - 4
    local sum = 0
    for i = 1, most do wide[i] = math.ceil(wide[i]); sum = sum + wide[i] end
    local left, right = 18, 12 + goW
    local minGap = 6
    local avail = math.max(120, W - left - right - minGap * math.max(1, most - 1))
    if sum > avail and sum > 0 then
        local over = sum - avail
        if wide[2] > 60 then
            local trim = math.min(over, wide[2] - 60)
            wide[2], sum, over = wide[2] - trim, sum - trim, over - trim
        end
        if over > 0 and sum > 0 then
            local ratio = avail / sum
            sum = 0
            for i = 1, most do wide[i] = math.max(20, math.floor(wide[i] * ratio)); sum = sum + wide[i] end
        end
    end
    local gap = math.max(minGap, math.min(40, math.floor((W - left - right - sum) / math.max(1, most - 1))))
    for _, r in ipairs(found) do
        local x = left
        r.text:SetText("")
        local font, size, flags = r.text:GetFont()
        local baseSz = math.floor((tonumber(size) or 12) - (r == head and 2 or 0) + .5)
        for i, t in ipairs(r.bgCols) do
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", r, "TOPLEFT", x, r == head and -5 or -3)
            t:SetWidth(0)
            if i <= most and type(font) == "string" and baseSz > 8 then
                local sz = baseSz
                local function cellWide() return tonumber(t.GetUnboundedStringWidth and t:GetUnboundedStringWidth() or t:GetStringWidth()) or 0 end
                while sz > 8 and cellWide() > wide[i] do sz = sz - 1; t:SetFont(font, sz, flags) end
            end
            t:SetWidth(math.max(16, wide[i]))
            t:SetShown(i <= most)
            x = x + wide[i] + gap
        end
    end
end
-- The foot: the muted line, then the warband rows right above it, with no empty row between them.
function G.battlegroundsFoot()
    local view, L = views.battlegrounds, G.battlegroundsLook
    if not L then return end
    if not L.note then
        L.note = view:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        L.note:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 2, 6)
        L.note:SetPoint("RIGHT", view, "RIGHT", -4, 0)
        L.note:SetJustifyH("LEFT")
        if L.note.SetWordWrap then L.note:SetWordWrap(false) end
        local w = G.wbWidgets
        L.low = {w[8], w[9], w[10], G.wbInvite, G.wbReady, G.wbSave}
        L.high = {w[4], w[5], w[6], w[7], w[2], w[3]}
    end
    local C = ns.MODERN_COLORS
    L.note:SetText(db.ui.bgAlerts ~= false and "A recap shows by itself when a match ends. Turn that off in Settings, Screen messages."
        or "The recap on screen is off. Turn it on in Settings, Screen messages.")
    L.note:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    local function any(list)
        for _, x in ipairs(list) do if x:IsShown() then return true end end
        return false
    end
    -- Where each piece stands: closed up, one line higher than the note.
    local lowY = 5 + G.BG_NOTE_TALL
    local highY = lowY + (any(L.low) and 30 or 0)
    local listY = highY + (any(L.high) and 30 or 0) + 1
    -- Both groups use the same outer edges, sharing the space between visible controls.
    local width = tonumber(view:GetWidth()) or 0
    if width < 300 then width = 552 end
    local function place(x, at, y, wide)
        x.udlFit, x.udlFitSet, x.udlNoFit = nil, nil, true
        x:ClearAllPoints()
        x:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", at, y)
        if wide then x:SetWidth(wide) end
    end
    local function buttons(list, count, at, y)
        local n = 0
        for i = 1, count do if list[i]:IsShown() then n = n + 1 end end
        if n == 0 then return end
        local step = (width - at + 4) / n
        local k = 0
        for i = 1, count do
            if list[i]:IsShown() then
                local left = math.floor(step * k)
                k = k + 1
                place(list[i], at + left, y, math.floor(step * k) - left - 4)
            end
        end
    end
    local box, label = L.high[5], L.high[6]
    local start = 0
    if box:IsShown() then
        start = L.high[1]:IsShown() and math.min(170, math.floor(width * .30)) or L.high[4]:IsShown() and width - 144 or width
        place(label, 0, highY + 7)
        place(box, 46, highY + 3, start - 52)
    end
    buttons(L.high, 4, start, highY)
    buttons(L.low, #L.low, 0, lowY)
    if (L.y.list or 66) ~= listY then
        L.y.list = listY
        G.wbList:ClearAllPoints()
        G.wbList:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 2, listY)
        G.wbList:SetPoint("RIGHT", view, "RIGHT", -4, 0)
    end
    local area = _G.UDLBlackLedgerBattlegroundsScroll
    if not area then return end
    local bottom = 5 + G.BG_NOTE_TALL + 2
    if G.featureOn("warbands") then
        bottom = listY + math.max(12, tonumber((G.wbList:GetStringHeight())) or 12) + 6
    end
    area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, bottom)
end

-- 0.240.0, the final look, step 5. Enemy intelligence: pills choose the part of the page, and Nearby now is a
-- table on one panel. The first pill shows the whole page.
-- The lines of the page that belong to one part. withSeen: the guild's sightings and Kill on Sight fit under the table.
function G.intelSplit(text, part, withSeen)
    local out, tag = {}, "other"
    for line in (tostring(text) .. "\n"):gmatch("(.-)\n") do
        if line ~= "" and line:sub(1, 1) ~= " " then
            for _, m in ipairs(G.INTEL_MARKS) do if line:sub(1, #m[1]) == m[1] then tag = m[2] break end end
        end
        local keep
        if part == "all" then keep = tag ~= "foot"
        elseif part == "near" then keep = withSeen and tag == "seen"
        elseif part == "map" then keep = tag == "map" or tag == "seen"
        else keep = tag == part end
        if keep and not (line == "" and (#out == 0 or out[#out] == "")) then out[#out + 1] = line end
    end
    while out[#out] == "" do out[#out] = nil end
    return table.concat(out, "\n")
end
-- One enemy as the table shows it: who, class and level, guild, where seen, threat, and a line of what else is known.
function G.intelCells(e, now)
    local full = G.featureOn("enemycard")
    local cls = e.class and (e.class:sub(1, 1) .. e.class:sub(2):lower()) or "Unknown class"
    local level = tonumber(e.level)
    local race = full and e.race and ns.cardPieceOn(db.ui, "race") and (e.race .. " ") or ""
    local seen = full and ns.cardPieceOn(db.ui, "range") and e.range and now - (e.rangeAt or 0) <= 10 and (G.INTEL_FAR[e.range] or e.range)
    if not seen then
        local src = tostring(e.source or "")
        seen = G.INTEL_SOURCES[src] or (src:find("target", 1, true) and "Group target") or "In sight"
    end
    local more = {}
    if full then
        local _, second = G.ecCard(e)
        second = second and second:gsub("^%s+", ""):gsub("^<[^>]*>,? ?", "") or ""
        if second ~= "" then more[#more + 1] = second end
    end
    if (e.together or 0) > 0 then more[#more + 1] = "with " .. e.together .. " other" .. (e.together == 1 and "" or "s") end
    return {safeText(e.name), race .. cls .. " " .. (level and (level < 0 and "??" or tostring(level)) or "?"),
        e.guild and e.guild ~= "" and safeText(e.guild) or "Not known", safeText(seen),
        (e.kos and "Kill on Sight" or (e.band or "Low")) .. " " .. tostring(e.score or 0)}, safeText(table.concat(more, ", "))
end
-- 0.257.0: the chip at the end of the pill row. It shows the Enemy alerts choice of Settings, and a click changes that same choice.
function G.intelAlertsFlip()
    db.ui.intelOff = not db.ui.intelOff
    if G.syncUnitEvents then pcall(G.syncUnitEvents) end
    G.saveShared()
    refresh()
    return db.ui.intelOff and "Enemy alerts are off. Nearby enemies are not read and no enemy alert sounds." or "Enemy alerts are on."
end
function G.intelModern()
    local view = views.intel
    local L = view.intelLook
    local raw = G.intelRaw
    if not L then
        L = {pills = {}, heads = {}, rows = {}}
        L.host = CreateFrame("Frame", nil, view)
        L.host:SetAllPoints(view)
        L.back = CreateFrame("Frame", nil, view)
        L.fill = ns.skinBox(view, L.back, "BACKGROUND", 1, "Fill"):Section()
        L.edge = ns.skinBox(view, L.back, "BACKGROUND", 2, "Edge"):Section()
        for i, p in ipairs(G.INTEL_PARTS) do
            local b = CreateFrame("Button", nil, view, "UIPanelButtonTemplate")
            b.key = p[1]
            b:SetText(p[2])
            b:SetSize(90, 20)
            b:SetScript("OnClick", function(self) G.intelPart = self.key; refresh() end)
            if G.skin then pcall(G.skin, b) end
            L.pills[i] = b
        end
        L.chip = CreateFrame("Button", nil, view, "UIPanelButtonTemplate")
        L.chip:SetText("Alerts on")
        L.chip:SetSize(G.INTEL_CHIP_WIDE, 20)
        L.chip.helpName, L.chip.helpParent = "Alerts on", view
        L.chip:SetScript("OnClick", function()
            local ok, said = pcall(G.undoRun, "Alerts on", G.intelAlertsFlip)
            status:SetText(safeText(ok and said or ns.plainError(said) or ""))
        end)
        L.chip:SetScript("OnEnter", function(self) if G.buttonTip then pcall(G.buttonTip, self) end end)
        L.chip:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        if G.skin then pcall(G.skin, L.chip) end
        for i, words in ipairs(G.INTEL_HEADS) do
            local h = L.host:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
            h:SetText(words)
            L.heads[i] = h
        end
        L.rule = L.host:CreateTexture(nil, "ARTWORK")
        L.rule:SetTexture("Interface\\Buttons\\WHITE8X8")
        L.rule:SetHeight(1)
        L.none = L.host:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        L.foot = L.host:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        L.foot:SetJustifyH("LEFT")
        view.intelLook = L
    end
    local C = ns.MODERN_COLORS
    local part = G.intelPart or "all"
    local near = part == "near"
    -- The pills, in a row at the top left. The chosen one wears the soft crimson and a gold line.
    local x, need = 0, {}
    for i, b in ipairs(L.pills) do need[i] = math.ceil(G.wordsWidth(b)) + 26 end
    -- 0.257.0: the pills leave the end of their row to the chip.
    need = G.evenWidths(need, (tonumber((view:GetWidth())) or 552) - G.INTEL_CHIP_WIDE - 6, 6)   -- 0.253.0: one width
    for i, b in ipairs(L.pills) do
        local w = need[i]
        b:SetWidth(w)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", view, "TOPLEFT", x, -24)
        x = x + w + 6
        pcall(G.paintSkin, b)
        if b.udlDark and b.udlDarkEdge then
            local fill, edge = b.key == part and C.soft or C.control, b.key == part and C.gold or C.border
            b.udlDark:SetColor(fill[1], fill[2], fill[3], 1); b.udlDarkEdge:SetColor(edge[1], edge[2], edge[3], 1)
        end
    end
    -- The chip: a gold line while enemy alerts are on, a plain one while they are off.
    local alerts = db.ui.intelOff ~= true
    L.chip:SetText(alerts and "Alerts on" or "Alerts off")
    L.chip:ClearAllPoints()
    L.chip:SetPoint("TOPRIGHT", view, "TOPRIGHT", 0, -24)
    pcall(G.paintSkin, L.chip)
    if L.chip.udlDark and L.chip.udlDarkEdge then
        local edge = alerts and C.gold or C.border
        L.chip.udlDark:SetColor(C.control[1], C.control[2], C.control[3], 1); L.chip.udlDarkEdge:SetColor(edge[1], edge[2], edge[3], 1)
    end
    -- The foot: one muted line above the buttons. It hangs under the page, so it moves with it when the buttons take two lines.
    local area = _G.UDLBlackLedgerIntelScroll
    local footY = (G.featureOn("matchups") and 70 or 40) + 14
    L.foot:SetText(G.INTEL_FOOT)
    L.foot:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    L.foot:ClearAllPoints()
    if area then L.foot:SetPoint("TOPLEFT", area, "BOTTOMLEFT", -1, -2) else L.foot:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 2, footY - 14) end
    local W = tonumber((view:GetWidth())) or 552
    if W < 300 then W = 552 end
    local H = tonumber((view:GetHeight())) or 0
    local floor = H > 0 and (H - footY - 4) or 9999
    local top = 50   -- under the pills
    local areaTop, withSeen = top, false
    local list, shown, tall = {}, 0, {}
    if near then
        local now = time()
        -- 0.257.0: with enemy alerts off nothing is read, so the table lists no one and says why.
        local all = alerts and ns.intelNearby(G.nearby, db, now, G.intelLevel("player")) or {}
        for i, e in ipairs(all) do
            if i > 10 then break end
            local cells, more = G.intelCells(e, now)
            list[i] = {e = e, cells = cells, more = more}
            tall[i] = more ~= "" and 32 or 21
        end
        -- As many rows as the panel holds above the foot. The rest are counted on one line.
        local y = top + 28
        for i = 1, #list do if y + tall[i] + 6 <= floor then shown = i; y = y + tall[i] else break end end
        while shown > 0 and shown < #list and y + 18 + 6 > floor do y = y - tall[shown]; shown = shown - 1 end
    end
    local ts = G.clamp(db.ui.textSize or 12, 10, 14)
    local y = top
    L.back:SetShown(near); L.rule:SetShown(near)
    for i, h in ipairs(L.heads) do h:SetShown(near) end
    if near then
        local inner = W - 24
        for i, h in ipairs(L.heads) do
            h:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", view, "TOPLEFT", 12 + math.floor(inner * G.INTEL_COLS[i]) + (i == 5 and 8 or 0), -(y + 9))
        end
        L.rule:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 1)
        L.rule:ClearAllPoints()
        L.rule:SetPoint("TOPLEFT", view, "TOPLEFT", 10, -(y + 26))
        L.rule:SetPoint("RIGHT", view, "RIGHT", -10, 0)
        y = y + 28
        for i = 1, shown do
            local r, d = L.rows[i], list[i]
            if not r then
                r = {cols = {}}
                for k = 1, 5 do
                    r.cols[k] = L.host:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
                    r.cols[k]:SetJustifyH("LEFT")
                end
                r.more = L.host:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
                r.more:SetJustifyH("LEFT")
                r.rule = L.host:CreateTexture(nil, "ARTWORK")
                r.rule:SetTexture("Interface\\Buttons\\WHITE8X8")
                r.rule:SetHeight(1)
                L.rows[i] = r
            end
            for k, fs in ipairs(r.cols) do
                local cx = math.floor(inner * G.INTEL_COLS[k])
                local room = (k < 5 and math.floor(inner * G.INTEL_COLS[k + 1]) or inner) - cx - (k == 5 and 18 or 8)
                -- Words too wide for their column are set smaller, never cut short.
                local size = ts
                G.face(fs, size, k == 1)
                fs:SetText(d.cells[k])
                while size > 8 and (tonumber((fs:GetStringWidth())) or 0) > room do size = size - 1; G.face(fs, size, k == 1) end
                fs:ClearAllPoints()
                fs:SetPoint("TOPLEFT", view, "TOPLEFT", 12 + cx + (k == 5 and 8 or 0), -(y + 5 + (k == 5 and 1 or 0)))
                fs:SetTextColor(C.text[1], C.text[2], C.text[3])
                fs:Show()
            end
            local cc = G.classColor({class = d.e.class})
            r.cols[1]:SetTextColor(cc[1], cc[2], cc[3])
            -- The threat stands in a small pill. Kill on Sight and Deadly wear the gold line.
            local chip = r.cols[5]
            G.lookPill(L.host, chip, true)
            if chip.lookPill then
                local hot = d.e.kos or d.e.band == "Deadly"
                local edge = hot and C.gold or C.border
                chip.lookPill.fill:SetColor(C.control[1], C.control[2], C.control[3], 1)
                chip.lookPill.edge:SetColor(edge[1], edge[2], edge[3], 1)
            end
            r.more:SetWidth(0)
            if G.face then
                local msz = math.max(8, ts - 1)
                G.face(r.more, msz, false)
                r.more:SetText(d.more)
                local function moreWide() return tonumber(r.more.GetUnboundedStringWidth and r.more:GetUnboundedStringWidth() or r.more:GetStringWidth()) or 0 end
                while msz > 8 and moreWide() > inner do msz = msz - 1; G.face(r.more, msz, false) end
            else
                r.more:SetText(d.more)
            end
            r.more:SetWidth(inner)
            r.more:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
            r.more:ClearAllPoints()
            r.more:SetPoint("TOPLEFT", view, "TOPLEFT", 12, -(y + 19))
            r.more:SetShown(d.more ~= "")
            y = y + tall[i]
            r.rule:SetVertexColor(C.divider[1], C.divider[2], C.divider[3], 1)
            r.rule:ClearAllPoints()
            r.rule:SetPoint("TOPLEFT", view, "TOPLEFT", 10, -(y - 1))
            r.rule:SetPoint("RIGHT", view, "RIGHT", -10, 0)
            r.rule:SetShown(i < shown or shown < #list)
        end
        local words = not alerts and "Enemy alerts are off, so nearby enemies are not read."
            or #list == 0 and "No enemy players in sight." or shown < #list and ("%d more on Everything."):format(#list - shown) or ""
        L.none:SetText(words)
        L.none:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
        L.none:ClearAllPoints()
        L.none:SetPoint("TOPLEFT", view, "TOPLEFT", 12, -(y + 3))
        if words ~= "" then y = y + 20 end
        y = y + 6
        L.back:ClearAllPoints()
        L.back:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -top)
        L.back:SetPoint("BOTTOMRIGHT", view, "TOPRIGHT", 0, -y)
        L.fill:Fit(G.lookNow().card); L.edge:Fit(G.lookNow().card)
        L.fill:SetColor(C.panel[1], C.panel[2], C.panel[3], 1); L.edge:SetColor(C.divider[1], C.divider[2], C.divider[3], 1)
        areaTop = y + 8
        withSeen = floor - areaTop >= 40
    end
    L.none:SetShown(near)
    L.fill:SetShown(near); L.edge:SetShown(near)
    for i = (near and shown or 0) + 1, #L.rows do
        local r = L.rows[i]
        for _, fs in ipairs(r.cols) do fs:Hide() end
        G.lookPill(L.host, r.cols[5], false)
        r.more:Hide(); r.rule:Hide()
    end
    -- The rest of the page, under the pills or the table, down to the foot line.
    local text = raw and G.intelSplit(raw[1], part, withSeen) or nil
    if area then
        area:ClearAllPoints()
        area:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -areaTop)
        area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -26, footY)
        if raw and text == "" then L.hid = true; area:Hide() elseif L.hid then L.hid = nil; area:Show() end
    end
    if raw then
        G.intelRaw = nil
        G.intelDetailsOld(text, raw[2])
    end
end

function G.pvpCheckDb()
    if G.pvpPicksDb ~= db then
        if G.clearPicks then G.clearPicks() end
        G.pvpPicksDb = db
    end
end

function G.pvpUserPick(mainKey, subKeys)
    if G.userPick then G.userPick(mainKey) end
    if subKeys then
        for _, sk in ipairs(subKeys) do G.userPick(sk) end
    end
end

function G.pvpSyncPick(mainKey, subKeys, rows, index, idFn, gone)
    G.pvpCheckDb()
    local user = G.userPicked and G.userPicked[mainKey]
    index = G.keepPick(mainKey, rows, index, idFn, gone)
    local picked = rows[index] and idFn(rows[index]) or nil
    for _, sk in ipairs(subKeys) do
        if user then G.userPick(sk) end
        G.pickMark(sk, picked, index)
    end
    return index
end

function G.pvpGuard(key, rows, index, idFn, actFn, opts)
    local out
    local ok, err = G.guardAction(key, rows, index, idFn, refresh, function(row, at)
        out = actFn(row, at)
        return out
    end, opts)
    if not ok then return err or (status and status:GetText()) or "" end
    return out
end

function G.pvpWrapButton(btn, fn)
    if not btn or rawget(btn, "udlPvpGuarded") then return end
    btn.udlPvpGuarded = true
    local name = rawget(btn, "helpName") or (btn.GetText and btn:GetText()) or ""
    btn:SetScript("OnClick", function()
        local ok, message = pcall(G.undoRun, name, fn)
        if not ok then
            message = ns.plainError(message)
        end
        status:SetText(safeText(message or ""))
    end)
end

function G.sagaKeepPick()
    if G.sagaSampleDb then return end
    G.pvpCheckDb()
    local chap = tostring(G.sg.mode) .. ":" .. tostring(G.sg.night) .. ":" .. tostring(G.sg.query or "")
    if G.sgLastChapter ~= chap then
        G.sgLastChapter = chap
        G.userPick("saga")
    end
    local _, lines = G.sagaChapter()
    G.sg.sel = G.keepPick("saga", lines, G.sg.sel or 1, function(l) return l.id end)
end

function G.duelWinSide(side)
    local t = G.myTourney(true)
    local m = G.openMatch(t)
    if not (G.picks and G.picks.duels_match) then assert(m, "No open match") end
    local rows = (t and m) and {{t = t, m = m, id = t.id .. "|" .. m.id}} or {}
    return G.pvpGuard("duels_match", rows, 1, function(x) return x.id end, function(x)
        G.tourneySend(ns.buildTourneyMove(me, x.t.id, "result", {match = x.m.id, winner = side == "a" and x.m.a or x.m.b}))
    end)
end

function G.pvpEnsureHooks()
    if G.pvpButtonsHooked then return end
    if not (views and views.bounties and G.dgWinA and G.wbWidgets and G.sgPin) then return end
    G.pvpButtonsHooked = true

    local vb = views.bounties
    G.pvpWrapButton(vb.prev, function() G.pvpUserPick("bounties", G.bountySubKeys()); G.bounty = G.bounty - 1; refresh() end)
    G.pvpWrapButton(vb.next, function() G.pvpUserPick("bounties", G.bountySubKeys()); G.bounty = G.bounty + 1; refresh() end)
    G.pvpWrapButton(vb.withdraw, function() return G.closeSelected("Withdrawn") end)
    G.pvpWrapButton(vb.remove, function()
        assert((roster[me] and roster[me].rank) == "Inner Council", "Only Inner Council removes a bounty")
        return G.closeSelected("Removed")
    end)
    G.pvpWrapButton(vb.paid, function()
        assert(courier, "Not ready yet. Try again in a moment.")
        return G.pvpGuard("bounties_paid", G.boardRows(), G.bounty, G.bountyPayId, function(b)
            if b.guildwide then return G.gbPayNext(b) end
            assert(b.claim and (ns.sameName(b.placer, me) or (b.auto and ns.myPledge(b, me))), "Only a member who pledged marks it paid")
            G.bountyPaid(b)
            pcall(G.payDraw)
            refresh()
            return "Marked paid. Mail the gold to " .. safeText(b.claims[b.claim].hunter) .. " if you have not already."
        end)
    end)
    G.pvpWrapButton(G.pledgeButton, function()
        return G.pvpGuard("bounties_pledge", G.boardRows(), G.bounty, G.bountyId, function(b)
            local gold = G.pledgeBox:GetText()
            if b.guildwide then return G.gbAdd(b, gold) end
            return G.pledge(gold, b)
        end)
    end)
    if G.pledgeBox and not rawget(G.pledgeBox, "udlPvpTextHook") then
        G.pledgeBox.udlPvpTextHook = true
        G.pledgeBox:HookScript("OnTextChanged", function(self, isUser)
            if isUser and (self:GetText() or "") ~= "" and G.actedPick then
                G.actedPick.bounties_pledge = nil
            end
        end)
    end
    G.pvpWrapButton(vb.gbZone, function()
        return G.pvpGuard("bounties_zone", G.boardRows(), G.bounty, G.bountyZoneId, function(b)
            return G.gbLimit(b)
        end)
    end)
    G.pvpWrapButton(vb.gbClose, function()
        return G.pvpGuard("bounties_close", G.boardRows(), G.bounty, G.bountyId, function(b)
            return G.gbClose(b)
        end)
    end)

    G.pvpWrapButton(G.dgWinA, function() return G.duelWinSide("a") end)
    G.pvpWrapButton(G.dgWinB, function() return G.duelWinSide("b") end)
    G.pvpWrapButton(G.dgJoin, function()
        local t = G.cupOpen(false)
        if not (G.picks and G.picks.duels_cup) then assert(t, "No tournament is taking sign-ups") end
        local rows = t and {t} or {}
        return G.pvpGuard("duels_cup", rows, 1, function(x) return x.id end, function(x)
            G.tourneySend(ns.buildTourneyMove(me, x.id, "join"))
            return "You are signed up for " .. x.name .. "."
        end)
    end)
    G.pvpWrapButton(G.dgQuit, function()
        local t = G.cupOpen(true)
        if not (G.picks and G.picks.duels_quit) then assert(t, "You are signed up for no tournament") end
        local rows = t and {t} or {}
        return G.pvpGuard("duels_quit", rows, 1, function(x) return x.id end, function(x)
            G.tourneySend(ns.buildTourneyMove(me, x.id, "leave"))
            return "Signed out of " .. x.name .. "."
        end)
    end)

    G.pvpWrapButton(G.battleNextButton, function()
        local _, n = G.battleSelected()
        G.pvpUserPick("wars_battle", G.battleSubKeys())
        G.battleSel = (G.battleSel or 1) % math.max(1, math.min(6, n)) + 1
        refresh()
    end)

    if not G.pvpHookedBg and G.refreshBattlegrounds then
        G.pvpHookedBg = true
        G.pvpOrigRefreshBg = G.refreshBattlegrounds
        G.refreshBattlegrounds = function()
            if db and G.featureOn("warbands") then
                G.pvpCheckDb()
                local list = ns.openWarbands(db)
                G.wbSel = G.keepPick("warbands", list, G.wbSel or 1, function(w) return w.id end)
            end
            return G.pvpOrigRefreshBg()
        end
    end
    G.pvpWrapButton(G.wbWidgets[7], function()
        G.userPick("warbands")
        G.wbSel = (G.wbSel or 1) + 1
        if G.wbSel > #ns.openWarbands(db) then G.wbSel = 1 end
        refresh()
    end)
    G.pvpWrapButton(G.wbWidgets[9], function()
        return G.pvpGuard("warbands", ns.openWarbands(db), G.wbSel, function(w) return w.id end, function(w)
            assert(ns.warbandWaits(db, me) ~= w, "You are on the waiting list already. Leave takes you off it")
            G.wbSend(ns.buildWarbandMove(me, w.id, "join", G.wbRoleNow(), time()))
            return ns.warbandWaits(db, me) == w and w.name .. " is full. You are on its waiting list" or "You are in " .. w.name .. "."
        end)
    end)
    G.pvpWrapButton(G.wbWidgets[10], function()
        local w = ns.warbandOf(db, me) or ns.warbandWaits(db, me)
        assert(w, "You are in no warband")
        G.userPick("warbands")
        G.wbSend(ns.buildWarbandMove(me, w.id, "leave", nil, time()))
        return "You left " .. w.name .. "."
    end)

    G.pvpWrapButton(G.sgPin, function()
        local _, lines = G.sagaChapter()
        if not (G.picks and G.picks.saga) then assert(lines[G.sg.sel], "Select a line first") end
        return G.pvpGuard("saga", lines, G.sg.sel, function(l) return l.id end, function(l)
            local now = G.pickNow()
            if G.sgLastPin and G.sgLastPin.db == db and G.sgLastPin.id == l.id and now - G.sgLastPin.at < 0.4 then
                return G.sgLastPin.msg
            end
            local on = ns.sagaPin(db, l.id)
            local msg = on and "Pinned to your lines" or "Unpinned"
            G.sgLastPin = {db = db, id = l.id, at = now, msg = msg}
            refresh()
            return msg
        end, {allowRepeat = true})
    end)

    G.pvpWrapButton(G.bossPlaceButton, function()
        G.userPick("boss_mark")
        G.bossPick.manual = true
        G.bossPick.place, G.bossPick.boss = G.bossPick.place + 1, 1
        refresh()
    end)
    G.pvpWrapButton(G.bossNameButton, function()
        G.userPick("boss_mark")
        G.bossPick.boss = G.bossPick.boss + 1
        refresh()
    end)

    if not G.pvpHookedTimed and G.timed then
        G.pvpHookedTimed = true
        G.pvpOrigTimed = G.timed
        G.timed = function(kind, fn, what)
            if not G.pvpButtonsHooked then G.pvpEnsureHooks() end
            return G.pvpOrigTimed(kind, fn, what)
        end
    end

    if not G.pvpOrigOnSystemLine and G.onSystemLine then
        G.pvpOrigOnSystemLine = G.onSystemLine
        G.onSystemLine = function(text)
            local prev = G.cupMatch
            G.pvpOrigOnSystemLine(text)
            if G.cupMatch ~= prev and G.refreshSoon and frame and frame:IsShown() and G.nav and G.nav.view == "duels" then
                G.refreshSoon()
            end
        end
    end

    if not G.pvpOrigRefreshSaga and G.refreshSaga then
        G.pvpOrigRefreshSaga = G.refreshSaga
        G.refreshSaga = function()
            G.pvpEnsureHooks()
            G.sagaKeepPick()
            return G.pvpOrigRefreshSaga()
        end
    end

    if not G.pvpOrigSagaFind and G.sagaFind then
        G.pvpOrigSagaFind = G.sagaFind
        G.sagaFind = function(text)
            G.userPick("saga")
            return G.pvpOrigSagaFind(text)
        end
    end

    if not G.pvpOrigFormBands and G.formBands then
        G.pvpOrigFormBands = G.formBands
        G.formBands = function()
            G.pvpEnsureHooks()
            return G.pvpOrigFormBands()
        end
    end

    if not G.pvpOrigSetFeature and ns.setFeature then
        G.pvpOrigSetFeature = ns.setFeature
        ns.setFeature = function(ui, key, on)
            local r1, r2 = G.pvpOrigSetFeature(ui, key, on)
            if G.sightClearOff and (G.trackArrow or G.trackArrows or G.trackHasPin or (db and db.ui and (db.ui.trackPin or (db.ui.tracked and db.ui.trackedAt)))) then
                G.sightClearOff()
            end
            return r1, r2
        end
    end

    if not G.pvpOrigApplyFeatureCards and G.applyFeatureCards then
        G.pvpOrigApplyFeatureCards = G.applyFeatureCards
        G.applyFeatureCards = function()
            local r1, r2 = G.pvpOrigApplyFeatureCards()
            if G.sightClearOff then G.sightClearOff() end
            return r1, r2
        end
    end

    if not G.pvpOrigVcSay and G.vcSay then
        G.pvpOrigVcSay = G.vcSay
        G.vcSay = function(line, force)
            if not force and db and db.ui and line and ns.VOICE and ns.VOICE[line] and G.featureOn("myrkulvoice")
                and not (G.practice and G.practice.acting)
                and not (G.vc and G.vc.core and G.vc.core[line] and not ns.voiceCoreOn(db.ui, line))
                and G.vc and G.vc.at and time() - G.vc.at < 2 then
                return true
            end
            return G.pvpOrigVcSay(line, force)
        end
    end
end
