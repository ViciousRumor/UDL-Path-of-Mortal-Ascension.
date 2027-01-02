-- Regression checks for Test Helper checklist steps, place rules, and TESTING guide.
local H = {}
assert(loadfile("addon/UDLBlackLedgerTest/Checks.lua"))("UDLBlackLedgerTest", H)
assert(loadfile("addon/UDLBlackLedgerTest/Tasks.lua"))("UDLBlackLedgerTest", H)

local byKey = {}
for _, st in ipairs(H.checklist) do
    byKey[st.key] = st
end

local function hasPart(st, id)
    for _, p in ipairs(st.parts) do
        if p[1] == id then return p end
    end
end

-- Post-instance steps are marked afterInstance and allowed outside an instance
-- when chosen manually or opened directly, while active instance steps stay inside.
for _, key in ipairs({"4.4", "5.3", "5.4"}) do
    assert(byKey[key].afterInstance == true, "missing afterInstance on " .. key)
end
for _, key in ipairs({"4.1", "4.2", "4.3", "4.5", "4.6", "5.1", "5.2", "5.5"}) do
    assert(not byKey[key].afterInstance, "unexpected afterInstance on " .. key)
end

local context, fight, grouped = 1, false, false
function H.context() return context end
function InCombatLockdown() return fight end
function IsInGroup() return grouped end

assert(H.stepEligible(byKey["4.4"], 4), "4.4 should be eligible outside when Dungeon chosen")
assert(H.stepEligible(byKey["4.4"], nil), "4.4 should be eligible outside without place filter")
assert(not H.stepEligible(byKey["4.4"], 1), "4.4 should not be eligible when Alone chosen")
assert(H.stepEligible(byKey["5.3"], 5), "5.3 should be eligible outside when Raid chosen")
assert(H.stepEligible(byKey["5.3"], nil), "5.3 should be eligible outside without place filter")
assert(H.stepEligible(byKey["5.4"], 5), "5.4 should be eligible outside when Raid chosen")
assert(H.stepEligible(byKey["5.4"], nil), "5.4 should be eligible outside without place filter")
for _, key in ipairs({"4.1", "4.2", "4.3", "5.1", "5.2"}) do
    assert(not H.stepEligible(byKey[key], nil), key .. " must stay restricted outside")
    assert(not H.stepEligible(byKey[key], byKey[key].place), key .. " must stay restricted outside even if chosen")
end
context = 4
assert(not H.stepEligible(byKey["4.4"], 4) and not H.stepEligible(byKey["4.4"], nil), "4.4 must not open in BG")
assert(not H.stepEligible(byKey["5.4"], 5) and not H.stepEligible(byKey["5.4"], nil), "5.4 must not open in BG")
context = 1

-- Step 3.1 sync labels match their actual checks and instructions.
local s31 = byKey["3.1"]
assert(H.partLabel[927]:lower():find("goal", 1, true), H.partLabel[927])
assert(H.partLabel[928]:lower():find("tournament", 1, true), H.partLabel[928])
assert(H.partLabel[929]:lower():find("chronicle", 1, true), H.partLabel[929])
assert(H.partLabel[930]:lower():find("warband", 1, true), H.partLabel[930])
assert(H.partLabel[939]:lower():find("loot addon", 1, true), H.partLabel[939])
assert(not s31.seeText:lower():find("kept guild sync works", 1, true), "3.1 should describe real sync checks")
assert(s31.doText:lower():find("chronicle", 1, true) and s31.doText:lower():find("warband", 1, true))

-- Step 1.9 requires practice mode before /bl raidloot.
local s19 = byKey["1.9"]
assert(s19.doText:find("/bl practice reset", 1, true), "1.9 missing practice reset")
assert(s19.doText:find("/bl practice officer", 1, true), "1.9 missing practice officer")
assert(s19.doText:find("/bl practice raidloot", 1, true), "1.9 missing practice raidloot")
assert(s19.doText:find("/bl practice end", 1, true), "1.9 missing practice end")
assert(s19.seeText:lower():find("no unintended live roll", 1, true) or s19.seeText:lower():find("live roll", 1, true))

-- Check moves across 4.1 -> 4.4 and 6.1 -> 6.3, plus Step 1.8 optional addon tags.
assert(not hasPart(byKey["4.1"], 1174), "1174 should move off 4.1")
assert(hasPart(byKey["4.4"], 1174), "1174 should be on 4.4")
assert(hasPart(byKey["4.1"], 1006), "1006 should remain on 4.1")
assert(byKey["4.1"].doText:lower():find("cancel", 1, true), "4.1 needs Calendar cancel instructions")
assert(not hasPart(byKey["6.1"], 1399), "1399 should move off 6.1")
assert(hasPart(byKey["6.3"], 1399), "1399 should be on 6.3")

local s18 = byKey["1.8"]
assert(assert(hasPart(s18, 95)).addon == "Questie")
assert(assert(hasPart(s18, 112)).addon == "Auctionator")
assert(assert(hasPart(s18, 187)).addon == "BountyHunter")
assert(assert(hasPart(s18, 563)).addon == "AtlasLoot")
assert(not assert(hasPart(s18, 578)).addon, "578 is built-in game UI, not an optional addon")
assert(s18.doText:lower():find("unloaded addons stay open", 1, true), "1.8 should note unloaded addons stay open")
assert(s18.doText:find("/bl want, then Browse", 1, true) and not s18.doText:find("/bl want Browse", 1, true))

-- Step 3.4 specifies One mail setting and verifying recipient/gold before Send.
local s34 = byKey["3.4"]
assert(s34.doText:find("One mail", 1, true) and s34.doText:find("Debts to one hunter", 1, true))
assert(s34.doText:lower():find("verify", 1, true))

-- Step 6.2 states real Phylactery and Match goal conditions.
local s62 = byKey["6.2"]
assert(s62.doText:find("3+", 1, true) and s62.doText:lower():find("stay alive", 1, true))
assert(s62.doText:lower():find("witness", 1, true) and s62.seeText:lower():find("half rounded down", 1, true))
assert(s62.doText:find("60+", 1, true) and s62.doText:find("Away", 1, true))
assert(s62.seeText:lower():find("default 3", 1, true))

-- Remaining checklist wording fixes.
assert(byKey["1.1"].doText:find("/bl settings", 1, true) and byKey["1.1"].doText:lower():find("learned profession", 1, true))
assert(byKey["1.2"].doText:find("all 6 choices", 1, true) and H.partLabel[794] == "Six font choices")
assert(byKey["1.6"].doText:lower():find("pin a screen first", 1, true) and byKey["1.6"].doText:lower():find("clear target", 1, true))
assert(byKey["1.6"].seeText:lower():find("asks for a group or says the key is for healers", 1, true))
assert(byKey["1.11"].doText:find("Undo", 1, true) and byKey["1.11"].seeText:lower():find("default 10 s", 1, true))
assert(byKey["1.13"].doText:find("Top 5/10", 1, true) and byKey["1.13"].doText:find("150%", 1, true))
assert(byKey["1.13"].doText:lower():find("bossquiz", 1, true) and byKey["1.13"].doText:lower():find("clicks behind", 1, true))
assert(byKey["1.17"].doText:lower():find("login splash due", 1, true) and byKey["1.17"].doText:lower():find("every login", 1, true))
assert(byKey["2.1"].doText:find("120 s", 1, true) and byKey["2.1"].seeText:lower():find("just over 2 min", 1, true))
assert(byKey["2.1"].doText:lower():find("buff", 1, true) and byKey["2.1"].doText:lower():find("if available", 1, true))
assert(byKey["2.3"].doText:lower():find("hillsbrad", 1, true) and byKey["2.3"].doText:lower():find("out of combat", 1, true))
assert(byKey["3.2"].seeText:lower():find("note whether and how soon layers match", 1, true))
assert(byKey["3.6"].doText:lower():find("non-gray fish", 1, true) and byKey["3.6"].doText:lower():find("coming", 1, true))
assert(byKey["3.8"].doText:find("Arch Lich and 2 Officers", 1, true) and not byKey["3.8"].doText:lower():find("gatekeeper", 1, true))
assert(byKey["4.3"].doText:find("30 s", 1, true) and byKey["4.3"].doText:lower():find("target body", 1, true))
assert(not byKey["4.4"].doText:lower():find("re-enter", 1, true) and byKey["4.4"].doText:lower():find("outside", 1, true))
assert(byKey["5.2"].doText:lower():find("separate raids", 1, true) and byKey["5.2"].doText:lower():find("officer", 1, true))
assert(not byKey["5.4"].doText:lower():find("re-enter", 1, true) and byKey["5.4"].doText:lower():find("outside", 1, true))
assert(byKey["6.1"].doText:lower():find("floating list", 1, true) and byKey["6.1"].doText:lower():find("nearby tracker off", 1, true))
assert(byKey["6.3"].seeText:lower():find("killing blows and honorable kills", 1, true))
assert(not byKey["6.3"].seeText:lower():find("kills and honor", 1, true))

-- TESTING.md documents Works / Problem / Not sure / Later rather than Yes / No.
local f = assert(io.open("addon/TESTING.md", "rb"))
local guide = f:read("*a")
f:close()
assert(not guide:find("Yes** or **No", 1, true), "TESTING.md still refers to Yes/No")
assert(guide:find("**Works**", 1, true) and guide:find("**Problem**", 1, true))
assert(guide:find("**Not sure**", 1, true) and guide:find("**Later**", 1, true))
assert(guide:find("failing named check", 1, true))

print("Audit 0.290 helper tasks checks passed")
