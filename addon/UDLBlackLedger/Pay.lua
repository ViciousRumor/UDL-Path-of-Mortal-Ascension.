local _, ns = ...

-- Mailbox help (0.173.0). What you owe hunters for claimed bounties, and whether a mail that went out paid one of them.
-- Nothing here sends mail or moves gold: the panel fills the game's own Send Mail page and you press Send.
ns.PAY_ROWS = 6                         -- debts the panel lists

-- The roster name to mail, the way the game writes it. Two members can share a first name: then nil, and you write it yourself.
function ns.payTo(roster, hunter)
    if type(roster) ~= "table" then return hunter end
    if ns.rosterEntry then
        local m, k, ambig = ns.rosterEntry(roster, hunter)
        if ambig then return nil end
        return m and (m.full or k) or hunter
    end
    local clean = tostring(hunter or ""):gsub("%-.*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
    local low, found, count = clean:lower(), nil, 0
    if roster[hunter] then return roster[hunter].full or hunter end
    if roster[clean] then return roster[clean].full or clean end
    for name, m in pairs(roster) do
        local short = tostring(name):gsub("%-.*$", "")
        if short:lower() == low or (short:match("^(%S+)") or ""):lower() == low then found, count = m.full or name, count + 1 end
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
            elseif ns.bountyOwed(b) and not b.paid and ns.sameName(b.placer, me) then   -- 0.255.0: also withdrawn after the kill
                d.gold = ns.placedBountyGold(b, c.hunter)
                d.kind = "placed"
            end
            if d.gold and d.gold > 0 then out[#out+1] = d end
        end
    end
    -- 0.178.0: your part of each share of a guild bounty.
    if not (db.ui and not ns.featureOn(db.ui, "guildbounty")) then for _, d in ipairs(ns.gbDebts(db, me)) do out[#out+1] = d end end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at < b.at end if a.id ~= b.id then return a.id < b.id end return a.claim < b.claim end)
    return out
end
-- 0.257.0: the gold others still owe you for kills you claimed, as this Black Ledger knows it. The addon holds no gold.
function ns.payOwedTo(db, me)
    local sum = 0
    for _, b in pairs(db.bounties or {}) do
        local c = type(b) == "table" and b.claim and b.claims and b.claims[b.claim]
        if c and ns.sameName(c.hunter, me) then
            if b.auto then for _, p in ipairs((ns.bountyPledges(b, true))) do if not p.paid then sum = sum + (tonumber(p.gold) or 0) end end
            elseif ns.bountyOwed(b) and not b.paid and not ns.sameName(b.placer, me) then
                sum = sum + ns.placedBountyGold(b, c.hunter)
            end
        end
    end
    if not (db.ui and not ns.featureOn(db.ui, "guildbounty")) then
        for _, b in pairs(ns.gbBook(db)) do
            local parts, taken = ns.gbParts(b)
            for i, c in ipairs(taken) do if ns.sameName(c.by, me) then sum = sum + (ns.gbWaits(parts[i], c)) end end
        end
    end
    return sum
end
-- One mail for each hunter (0.177.0): debts to the same hunter become one, with the single ones kept in parts.
function ns.payTogether(debts)
    local out, by = {}, {}
    for _, d in ipairs(debts) do
        local key = d.hunter:lower()
        local one = by[key]
        if not one then
            one = {id = d.id, claim = d.claim, hunter = d.hunter, enemy = d.enemy, at = d.at, gold = 0, kind = d.kind, parts = {}}
            by[key], out[#out+1] = one, one
        end
        one.parts[#one.parts+1] = d
        one.gold = one.gold + d.gold
    end
    for i, one in ipairs(out) do if #one.parts == 1 then out[i] = one.parts[1] end end
    return out
end
function ns.payFor(d) return d.parts and ("%d bounties"):format(#d.parts) or d.enemy end
function ns.payLine(d) return ("%s: %d gold for %s"):format(d.hunter, d.gold, ns.payFor(d)) end
function ns.paySubject(d)
    if not d.parts then return ("Bounty: " .. d.enemy):sub(1, 60) end
    local names = {}
    for _, p in ipairs(d.parts) do names[#names+1] = p.enemy end
    return ("Bounties: " .. table.concat(names, ", ")):sub(1, 60)
end
-- Did this mail pay that debt? filled: {debt, to}. mail: {to, copper, cod}, read as Send was pressed. debts: what is owed now.
-- The gold and the name must be the ones filled in. A mail for a debt since paid, or claimed by someone else, pays nothing.
function ns.payMatch(filled, mail, debts)
    if not (filled and mail) then return nil, "nothing was filled in" end
    if mail.cod then return nil, "it asked for gold instead of sending it" end
    if not (filled.to and tostring(mail.to or ""):lower() == filled.to:lower()) then return nil, "the name was changed" end
    if mail.copper ~= filled.debt.gold * 10000 then return nil, "the gold was changed" end
    local function owed(want)
        for _, d in ipairs(debts) do
            if d.id == want.id and d.claim == want.claim and d.gold == want.gold then return d end
        end
    end
    if not filled.debt.parts then
        local d = owed(filled.debt)
        if d then return d end
        return nil, "that bounty is not owed any more"
    end
    -- One mail for several: all of them are still owed, or none is marked.
    for _, p in ipairs(filled.debt.parts) do if not owed(p) then return nil, "one of those bounties is not owed any more" end end
    return filled.debt
end
ns.PRACTICE_MAIL = {"owe", "fill", "fail", "sent"}

-- Late gold (0.177.0): a debt this many days after the claim is late. The payer hears of it once a day, at login.
ns.LATE_DAYS = {1, 2, 3, 5, 7}
function ns.lateDays(ui) local n = ui and tonumber(ui.lateDays) or 3; for _, d in ipairs(ns.LATE_DAYS) do if d == n then return n end end return 3 end
local function daysSince(killedAt, now)
    local at = ns.stampTime(killedAt)
    return at and math.floor((now - at) / 86400) or 0
end
-- What I owe that is late, and how many days the oldest has waited.
function ns.lateDebts(debts, now, days)
    local out, oldest = {}, 0
    for _, d in ipairs(debts) do
        local n = daysSince(d.at, now)
        if n >= days then out[#out+1] = d; oldest = math.max(oldest, n) end
    end
    return out, oldest
end
-- Days a claimed bounty has waited for gold, or nil when it is paid or not late yet.
function ns.bountyLate(b, now, days)
    local c = b.claim and b.claims and b.claims[b.claim]
    if not c or b.paid or not b.auto and not ns.bountyOwed(b) then return nil end
    if b.auto and #ns.bountyPledges(b, true) == 0 then return nil end
    local n = daysSince(c.killedAt, now)
    return n >= days and n or nil
end
function ns.lateLine(late, oldest)
    local sum = 0
    for _, d in ipairs(late) do sum = sum + d.gold end
    local ago = oldest == 1 and "1 day" or oldest .. " days"
    if #late == 1 then return ("You owe %s %d gold for %s, claimed %s ago. Bounties lists it"):format(late[1].hunter, sum, late[1].enemy, ago) end
    return ("You owe %d gold for %d bounties, the oldest claimed %s ago. Bounties lists them"):format(sum, #late, ago)
end
ns.PRACTICE_LATE = {"owe", "wait"}
