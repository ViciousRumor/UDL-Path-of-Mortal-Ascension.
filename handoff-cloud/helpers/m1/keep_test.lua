-- 0.267.0 (owner, Decide 287 and 288): a recovered approval needs the Arch Lich's own addon, and a catch-up brings an
-- Officer's facts only from an Officer.
do
    local ns = rumor.ns
    local now = (rumor.env.GetServerTime and rumor.env.GetServerTime()) or rumor.env.time()
    local crew = {Vigil = {rank = "Squire"}, Ashen = {rank = "Initiate"}, Liar = {rank = "Initiate"}, Morth = {rank = "Knight"},
        Rumor = {rank = "Inner Council", seat = "Officer"}, Hollow = {rank = "Inner Council", seat = "Officer"},
        Wraith = {rank = "Inner Council", seat = "Officer"}, Grave = {rank = "Inner Council", seat = "Arch Lich"}}
    -- Decide 287. A Squire's Path and an approval that names the Arch Lich, which the Arch Lich never made.
    local function picksFor(rank)
        local rule, out, set, per, legacy = ns.PICK_RULES[rank], {}, {}, {0, 0, 0}, 0
        local function take(want)
            for _, id in ipairs(ns.pickable(rank)) do
                local q = ns.catalog[id]
                if #out < rule.picks and not set[id] and want(q) then
                    out[#out+1], set[id] = id, true
                    local b = ns.branchOf(q.activity); per[b] = per[b] + 1
                    if q.activity == "Legacy" then legacy = legacy + 1 end
                end
            end
        end
        take(function(q) return q.activity == "Legacy" and legacy < rule.legacy end)
        take(function(q) return per[ns.branchOf(q.activity)] < rule.perBranch end)
        take(function() return true end)
        return out
    end
    local electives = ns.questsFor("Squire", "Elective")
    table.sort(electives, function(a, b) local fa, fb = ns.catalog[a].favor, ns.catalog[b].favor; if fa ~= fb then return fa < fb end return a < b end)
    local chosen, favor, set = {}, 0, {}
    for _ = 1, 10 do for _, id in ipairs(electives) do local q = ns.catalog[id]
        if favor < ns.PICK_TARGETS.Squire.oath and not set[id] and ns.treeRowOpen("Squire", ns.branchOf(q.activity), q.favor, set) then chosen[#chosen+1], set[id] = id, true; favor = favor + q.favor end end end
    local plan = ns.buildPlan({rank = "Squire", picks = picksFor("Squire"), character = "Vigil", mentor = "Morth", epic = "UDL-E-0004", electives = chosen, now = now - 5000})
    local approval = ns.buildDecision(plan, nil, {outcome = "Approved", reference = "R-1", notes = "ok", reviewer = "Grave", now = now - 100})
    local function bundle(json) return '{"schema":"udl.recover-bundle","version":1,"character":"Vigil","records":[' .. ns.quote(json) .. ']}' end
    local function send(d, json, from) local kind, n = ns.receive(d, bundle(json), from, "Vigil", crew); return kind == "recover-bundle" and n or kind end
    local function status(d) local id = d.decisions and next(d.decisions); return id and d.decisions[id].status or nil end
    check(ns.needsSeals(ns.decode(approval)), "0.267.0: an Approved decision needs the seals")
    local v = {judgments = {}, recovery = {askedAt = now - 60}}
    check(send(v, approval, "Rumor") == 0 and send(v, approval, "Hollow") == 0 and send(v, approval, "Wraith") == 0 and not v.path and status(v) == nil,
        "0.267.0 (Decide 287): Officers alone do not restore an approval: " .. tostring(status(v)))
    check(v.recovery.applied[approval] == nil and v.recovery.seen[approval] and v.recovery.seen[approval].rumor and v.recovery.seen[approval].hollow,
        "0.267.0 (Decide 287): the Officers' copies are kept waiting")
    check(send(v, approval, "Grave") == 1 and v.path ~= nil and status(v) == "Approved" and v.recovery.applied[approval] == true,
        "0.267.0 (Decide 287): the Arch Lich's own copy restores it: " .. tostring(status(v)))
    local v2 = {judgments = {}, recovery = {askedAt = now - 60}}
    check(send(v2, approval, "Grave") == 0 and not v2.path, "0.267.0 (Decide 287): the Arch Lich alone does not restore it, two must send it")
    check(send(v2, approval, "Rumor") == 1 and v2.path ~= nil, "0.267.0 (Decide 287): the Arch Lich and one Officer restore it")
    -- A seat on the roster decides, not a name in the record: an Officer named Arch Lich in the bundle changes nothing.
    local noArch = {}
    for name, m in pairs(crew) do if name ~= "Grave" then noArch[name] = m end end
    local v3 = {judgments = {}, recovery = {askedAt = now - 60}}
    ns.receive(v3, bundle(approval), "Rumor", "Vigil", noArch); ns.receive(v3, bundle(approval), "Hollow", "Vigil", noArch)
    check(not v3.path and v3.recovery.applied[approval] == nil, "0.267.0 (Decide 287): with no Arch Lich on the roster an approval waits")
    -- Other recovered records behave as before: what needs no seals comes back from two Officers.
    local back = ns.buildDecision(plan, nil, {outcome = "Revision required", reference = "R-2", notes = "more", reviewer = "Rumor", now = now - 90})
    local v4 = {judgments = {}, recovery = {askedAt = now - 60}}
    check(not ns.needsSeals(ns.decode(back)), "0.267.0: a Path sent back needs no seals")
    send(v4, back, "Hollow"); send(v4, back, "Wraith")
    check(v4.recovery.applied[back] ~= nil, "0.267.0 (Decide 287): a record that needs no seals still comes back from two Officers: " .. tostring(status(v4)))

    -- Decide 288. A catch-up answer with an Officer's facts and other members' deaths.
    local hand = (ns.KOS_HANDS and ns.KOS_HANDS[1] and ns.KOS_HANDS[1].key) or "council"
    local function facts(own)
        return table.concat({
            "g~Enemies~Hollow~forged peace~" .. (now - 50),
            "r~0~" .. hand .. "~Hollow~" .. (now - 40),
            "a~Victimone~Hollow~forged~" .. (now - 30),
            "k~Killerx~Morth~Enemies~Durotar~Rogue~s~" .. (now - 20),
            "k~Killerx~Ashen~Enemies~Durotar~Rogue~s~" .. (now - 19),
            "k~Killerx~" .. own .. "~Enemies~Durotar~Rogue~s~" .. (now - 18),
            "a~Knightfoe~Morth~camps the road~" .. (now - 17),
        }, ";")
    end
    local function catch(d, from, extra)
        local json = '{"schema":"udl.catchup","version":1,"by":' .. ns.quote(from) .. ',"to":"Rumor","kos":' .. ns.quote(extra or "") .. (extra and "" or ',"facts":' .. ns.quote(facts(from)))
            .. ',"marks":"","at":' .. now .. '}'
        return ns.receiveCatchup(d, ns.decode(json), from, "Rumor", crew, now, {[from] = true})
    end
    local function victims(d) local out = {} for _, x in ipairs(ns.kosBook(d).deaths) do out[#out+1] = x.v end table.sort(out); return table.concat(out, ",") end
    local a = {judgments = {}, ui = {}}
    check(catch(a, "Liar") == "catchup", "0.267.0: the catch-up answer itself is taken")
    local book = ns.kosBook(a)
    check(book.clears.enemies == nil and book.rule == nil and ns.kosFind(a, "Victimone") == nil,
        "0.267.0 (Decide 288): an Initiate's catch-up brings no strikes cleared, no rule and no Officer's name on the list")
    check(victims(a) == "Liar", "0.267.0 (Decide 288): an Initiate's catch-up brings only their own death: " .. victims(a))
    check(ns.kosFind(a, "Knightfoe") ~= nil, "0.267.0 (Decide 288): a Knight's name on the list still comes with any catch-up")
    local b = {judgments = {}, ui = {}}
    catch(b, "Hollow")
    book = ns.kosBook(b)
    check(book.clears.enemies and book.clears.enemies.by == "Hollow" and book.rule and book.rule.by == "Hollow" and ns.kosFind(b, "Victimone") ~= nil,
        "0.267.0 (Decide 288): an Officer's catch-up brings the Officer facts as before")
    check(victims(b) == "Ashen,Hollow,Morth", "0.267.0 (Decide 288): an Officer's catch-up brings other members' deaths: " .. victims(b))
    -- An older version's list of names.
    local c, e = {judgments = {}, ui = {}}, {judgments = {}, ui = {}}
    catch(c, "Liar", "Oldfoe~Hollow~from an old list~" .. (now - 50)); catch(e, "Hollow", "Oldfoe~Hollow~from an old list~" .. (now - 50))
    check(ns.kosFind(c, "Oldfoe") == nil and ns.kosFind(e, "Oldfoe") ~= nil, "0.267.0 (Decide 288): an older version's list is taken only from an Officer")
end
