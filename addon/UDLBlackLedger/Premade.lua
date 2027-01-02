local _, ns = ...

-- Premade check (0.146.0, owner request of December 21, 2026). Enemy names seen together in a battleground are remembered
-- by this addon alone. When enough of one earlier match stand together again, it is likely a premade. It is a guess: it
-- never touches Kill on Sight, strikes or bounties, and the names are never sent.

ns.LIKELY_MIN = 5                      -- the setting's default
ns.LIKELY_CHOICES = {3, 4, 5, 6, 8, 10}
ns.LIKELY_MATCHES = 60                 -- matches kept
ns.LIKELY_KEEP = 30 * 86400            -- and for how long
ns.LIKELY_BACK = 900                   -- back in the same battleground within this many seconds is the same match

function ns.likelyBook(db)
    db.likely = type(db.likely) == "table" and db.likely or {}
    local p = db.likely
    p.matches = type(p.matches) == "table" and p.matches or {}
    return p
end
function ns.likelyMin(ui)
    local n = tonumber(ui and ui.likelyMin)
    for _, v in ipairs(ns.LIKELY_CHOICES) do if v == n then return v end end
    return ns.LIKELY_MIN
end
-- The match is over, or you left it: keep who stood together.
function ns.likelyClose(db, now)
    local p = ns.likelyBook(db)
    local cur, n = p.now, 0
    p.now = nil
    if cur then
        for _ in pairs(cur.names) do n = n + 1 end
        if n >= 2 then table.insert(p.matches, 1, {at = cur.last, zone = cur.zone, names = cur.names}) end
    end
    local cutoff = (now or 0) - ns.LIKELY_KEEP
    for i = #p.matches, 1, -1 do if i > ns.LIKELY_MATCHES or (tonumber(p.matches[i].at) or 0) < cutoff then table.remove(p.matches, i) end end
end
-- You are in a battleground. After a reload or a dropped connection the same match goes on.
function ns.likelyStart(db, zone, now)
    local p = ns.likelyBook(db)
    local cur = p.now
    if cur and cur.zone == zone and not cur.over and now - cur.last <= ns.LIKELY_BACK then cur.last = now; return cur end
    ns.likelyClose(db, now)
    p.now = {zone = zone, last = now, names = {}}
    return p.now
end
function ns.likelySaw(db, name, now)
    local cur = ns.likelyBook(db).now
    if not cur or type(name) ~= "string" then return end
    local clean = name:gsub("^%s+", ""):gsub("%s+$", "")
    if clean == "" then return end
    cur.names[clean:lower()] = clean
    cur.last = now
end
-- How many of the enemies here stood together in one earlier match, at most, and their names.
function ns.likelyCount(db, now)
    local p = ns.likelyBook(db)
    if not p.now then return 0, {} end
    local cutoff = (now or p.now.last or 0) - ns.LIKELY_KEEP
    local best = {}
    for _, m in ipairs(p.matches) do
        if (tonumber(m.at) or 0) >= cutoff then
            local same, usedPrev, usedCur = {}, {}, {}
            for k in pairs(p.now.names) do
                if m.names[k] then
                    same[#same+1] = m.names[k]
                    usedPrev[k], usedCur[k] = true, true
                end
            end
            for k in pairs(p.now.names) do
                if not usedCur[k] then
                    local stem = k:match("^([^%-]+)%-")
                    if stem and m.names[stem] and not usedPrev[stem] then
                        same[#same+1] = m.names[stem]
                        usedPrev[stem], usedCur[k] = true, true
                    elseif not stem then
                        local prefix = k .. "-"
                        for mk, mv in pairs(m.names) do
                            if not usedPrev[mk] and mk:sub(1, #prefix) == prefix then
                                same[#same+1] = mv
                                usedPrev[mk], usedCur[k] = true, true
                                break
                            end
                        end
                    end
                end
            end
            if #same > #best then best = same end
        end
    end
    table.sort(best)
    return #best, best
end
function ns.likelyLine(n) return ("Likely premade: %d seen together before"):format(n) end
-- The number alone goes to the group, never a name.
function ns.likelyText(n) return "M:" .. math.floor(n) end
function ns.likelyRead(text)
    local n = tonumber(tostring(text):match("^M:(%d%d?)$"))
    return n and n >= ns.LIKELY_CHOICES[1] and n <= 40 and n or nil
end
ns.PRACTICE_LIKELY = {"Dawnbrand", "Stillwater", "Emberlock", "Hearthguard", "Silverlance", "Brightwick"}
