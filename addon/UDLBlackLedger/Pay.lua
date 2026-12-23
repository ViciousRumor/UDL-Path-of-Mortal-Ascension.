local _, ns = ...

-- Mailbox help (0.173.0). What you owe hunters for claimed bounties, and whether a mail that went out paid one of them.
-- Nothing here sends mail or moves gold: the panel fills the game's own Send Mail page and you press Send.
ns.PAY_ROWS = 6                         -- debts the panel lists

-- The roster name to mail, the way the game writes it. Two members can share a first name: then nil, and you write it yourself.
function ns.payTo(roster, hunter)
    local low, found, count = tostring(hunter or ""):lower(), nil, 0
    if roster[hunter] then return roster[hunter].full or hunter end
    for name, m in pairs(roster) do
        if ns.shortName(name):lower() == low or (ns.shortName(name):match("^(%S+)") or ""):lower() == low then found, count = m.full or name, count + 1 end
    end
    if count > 1 then return nil end
    return found or hunter
end
-- What you owe now, oldest claim first: {id, claim, hunter, enemy, gold, kind}. kind: "placed" or "pledge".
-- A placed bounty pays its gold, and its revenge bonus only when the chosen guildmate made the kill.
function ns.payDebts(db, me)
    local out = {}
    for id, b in pairs(db.bounties or {}) do
        local c = b.claim and b.claims and b.claims[b.claim]
        if c and not ns.sameName(c.hunter, me) then
            local d = {id = id, claim = b.claim, hunter = c.hunter, enemy = b.target, at = tostring(c.killedAt or "")}
            if b.auto then
                local p = ns.myPledge(b, me)
                if p and not p.paid then d.gold, d.kind = p.gold, "pledge" end
            elseif b.status == "Open" and not b.paid and ns.sameName(b.placer, me) then
                d.gold = b.gold + ((b.revenge and ns.sameName(c.hunter, b.victim or "")) and b.revenge or 0)
                d.kind = "placed"
            end
            if d.gold and d.gold > 0 then out[#out+1] = d end
        end
    end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.id < b.id end)
    return out
end
function ns.payLine(d) return ("%s: %d gold for %s"):format(d.hunter, d.gold, d.enemy) end
function ns.paySubject(d) return ("Bounty: " .. d.enemy):sub(1, 60) end
-- Did this mail pay that debt? filled: {debt, to}. mail: {to, copper, cod}, read as Send was pressed. debts: what is owed now.
-- The gold and the name must be the ones filled in. A mail for a debt since paid, or claimed by someone else, pays nothing.
function ns.payMatch(filled, mail, debts)
    if not (filled and mail) then return nil, "nothing was filled in" end
    if mail.cod then return nil, "it asked for gold instead of sending it" end
    if not (filled.to and tostring(mail.to or ""):lower() == filled.to:lower()) then return nil, "the name was changed" end
    if mail.copper ~= filled.debt.gold * 10000 then return nil, "the gold was changed" end
    for _, d in ipairs(debts) do
        if d.id == filled.debt.id and d.claim == filled.debt.claim and d.gold == filled.debt.gold then return d end
    end
    return nil, "that bounty is not owed any more"
end
ns.PRACTICE_MAIL = {"owe", "fill", "fail", "sent"}
