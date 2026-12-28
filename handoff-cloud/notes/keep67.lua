-- 0.267.0: the owner's answers 270 to 273. A fight note names its sender, Inner Council keeps no campaign deed of a Recruit
-- it has not admitted, a Path is for the rank its sender holds, and Wraith night turns at 6 by the clock.
do
    local rns, re, rdb = rumor.ns, rumor.env, rumor.env.UDLBlackLedgerCharDB
    local crew = {Rumor = {rank = "Inner Council", seat = "Officer"}, Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}, Bone = {rank = "Recruit"}}
    local kind, text = rns.receive({}, '{"schema":"udl.fight-note","version":1,"by":"Bone","text":"Stand in the fire"}', "Bone", "Rumor", crew)
    check(kind == "fight-note" and text == "Bone: Stand in the fire", "0.267.0: a fight note names who said it: " .. tostring(text))
    -- A Path that an addon holds, sent again by a sender whose roster rank is another one.
    local held
    for _, c in ipairs({rumor, morth}) do
        for _, e in pairs(c.env.UDLBlackLedgerCharDB.received or {}) do if not held and type(e) == "table" and e.plan and (e.rank == "Initiate" or e.rank == "Squire") then held = e end end
    end
    check(held, "0.267.0: the test world holds a Path")
    if held then
        local who, other = rns.shortName(held.character), held.rank == "Squire" and "Initiate" or "Squire"
        local as = function(rank) local r = {Rumor = crew.Rumor}; r[who] = {rank = rank}; return r end
        local k, why = rns.receive({}, held.plan, who, "Rumor", as(other))
        check(k == nil and why == "the Path is not for the sender's rank", "0.267.0: a Path for another rank than the sender's is refused: " .. tostring(why))
        k, why = rns.receive({}, held.plan, who, "Rumor", as("Recruit"))
        check(k == nil and why == "the Path is not for the sender's rank", "0.267.0: nor from a Recruit who was not admitted: " .. tostring(why))
        k, why = rns.receive({}, held.plan, who, "Rumor", as(held.rank))
        check(k ~= nil, "0.267.0: a Path for the sender's own rank is kept: " .. tostring(why))
    end
    -- A campaign petition Inner Council holds, sent again to an addon that never admitted its Recruit.
    local pet
    for _, deed in pairs(rdb.campaignDeeds or {}) do if type(deed) == "table" and deed.petition then pet = deed break end end
    check(pet, "0.267.0: the test world holds a campaign petition")
    if pet then
        local rec = rns.decode(pet.petition)
        local who, lead = rns.shortName(rec.assignment.character), rns.shortName(rec.assignment.leader)
        local r = {Rumor = crew.Rumor}; r[who] = {rank = "Recruit"}; r[lead] = {rank = "Knight"}
        local k, why = rns.receive({}, pet.petition, who, "Rumor", r)
        check(k == nil and why == "sender is a Recruit, not yet admitted", "0.267.0: Inner Council keeps no campaign deed of an unadmitted Recruit: " .. tostring(why))
        k, why = rns.receive({}, pet.petition, who, lead, r)
        check(why ~= "sender is a Recruit, not yet admitted", "0.267.0: the Knight who leads is not the one who refuses: " .. tostring(why))
    end
    -- Wraith night: the hour on the clock decides, on every day of two years.
    local clock, bad = re.date or os.date, 0
    for t = 1796000000, 1796000000 + 86400 * 730, 1800 do
        local hour = tonumber(clock("%H", t))
        if rns.nightKey(t) ~= clock("%Y-%m-%d", hour < 6 and t - 12 * 3600 or t) then bad = bad + 1 end
    end
    check(bad == 0, "0.267.0: a night runs from 6 to 6 by the clock on every day: " .. bad)
end

