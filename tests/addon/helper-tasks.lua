-- Stable 296-check catalog and 45-step in-game checklist partition.
local H = {}
assert(loadfile("addon/UDLBlackLedgerTest/Checks.lua"))("UDLBlackLedgerTest", H)
assert(loadfile("addon/UDLBlackLedgerTest/Tasks.lua"))("UDLBlackLedgerTest", H)

local expected = {
    A = "30 31 122 124 125 130 310 345 405 50 132 144 165 178 190 211 224 498 519 527 541 793 794 825 897 948 1089 1112 1115 1424 1484 1494 1495 1497 1501 36 120 241 311 485 506 517 582 992 1090 339 348 353 467 944 176 411 18 350 840 112 187 349 563 578 361 397 398 537",
    B = "17 27 94 95 110 111 127 136 141 153 182 189 215 216 237 243 503 504 508 523 557 562 579 581 583 815 890 920 921 925 945 1047 1048 1049 882 300 301 302 303 304 305 306 338 341 343 346 351 354 355 357 358 513 514 647 649 650 721 1432 359 360 419 429 515 538 666 943 433 434 435 441 448 449 450 456 460 463 667 668 669 670 671 672 674 675 676 677 678 683 685 686 954 955 1003 1151 1174 1445 1451 474 478 705 706 736 1398 482 483 1483 1490 1502",
    C = "1 2 92 98 99 113 117 121 123 137 168 169 179 199 208 236 238 496 561 567 577 580 720 900 980 1088 1136 1196 1197 1227 1228 1229 1230 1231 1301 1303 1313 1352 1387 1390 1405 1411 1413 1420 1427 1460 1485 1486 1132 1487 1488 1489 1491 1492 1493 1496",
    D = "571 777 1056 1123 1143 1139 1140 1141 1144 1434 1055 1113 1114 1147 1149 1150 1152 1162 1164 927 928 929 930 939 942 952 953 1006 1091 1092 1093 1094 1399 1400 1401 1402 1403 1404 1406 1435 1439 1448 1449 1498 1499 1500",
    E = "1461 1462 1463 1464 1465 1466 1467 1468 1469 1470 1471 1472 1473 1474 1475 1476 1477 1478 1479 1480 1481 1482",
}
local ids, seen, covered = {}, {}, {}
for group, list in pairs(expected) do
    for id in list:gmatch("%d+") do
        id = tonumber(id)
        assert(not ids[id] and H.groups[id] == group, id)
        ids[id] = group
    end
end
assert(#H.rows == 296 and #H.checklist == 45)
for _, row in ipairs(H.rows) do
    local id = row[1]
    assert(ids[id] and not seen[id], id)
    seen[id] = true
end
for id in pairs(H.groups) do assert(seen[id], id) end

local placeCounts = {0, 0, 0, 0, 0, 0}
local byKey = {}
local totalParts = 0
for idx, st in ipairs(H.checklist) do
    assert(st.key ~= "" and st.title ~= "" and st.doText ~= "" and st.seeText ~= "")
    assert(H.places[st.place], st.key)
    placeCounts[st.place] = placeCounts[st.place] + 1
    byKey[st.key] = st
    assert(#st.parts >= 1, st.key)
    for _, p in ipairs(st.parts) do
        local id, label = p[1], p[2]
        assert(ids[id] and not covered[id], id)
        assert(H.stepOf[id] == idx and H.partLabel[id] == label and #label <= 36, id)
        covered[id] = st.key
        totalParts = totalParts + 1
    end
end
for p, want in ipairs({17, 6, 8, 6, 5, 3}) do
    assert(placeCounts[p] == want, "place " .. p .. " expected " .. want .. " got " .. placeCounts[p])
end
assert(totalParts == 238, "expected 238 covered IDs, got " .. totalParts)
for id, group in pairs(ids) do
    if group == "A" or group == "B" or group == "C" then
        assert(covered[id], "missing active check " .. id)
    elseif group == "E" then
        assert(not covered[id] and not H.eligible(id), "retired check in checklist " .. id)
    end
end
assert(covered[165] == "1.4" and byKey["1.4"].seeText:lower():find("eight", 1, true))
assert(covered[1197] == "1.5" and byKey["1.5"].seeText:find("8 Dec 19:30", 1, true))
assert(byKey["2.5"].doText:lower():find("only when it happens anyway", 1, true))
assert(byKey["3.8"].doText:lower():find("only when it happens anyway", 1, true))

local context, fight, grouped = 1, false, false
function H.context() return context end
function InCombatLockdown() return fight end
function IsInGroup() return grouped end
assert(H.actualPlace() == 1 and H.eligible(1089))
assert(H.eligible(311, 2) and not H.eligible(311, 1))
assert(not H.eligible(467, 4) and not H.eligible(944, 5))
assert(not H.eligible(397) and H.eligible(397, 3))

for _, st in ipairs(H.checklist) do
    context = st.place < 4 and 1 or st.place - 2
    for place = 1, 6 do
        assert(H.stepEligible(st, place) == (place == st.place), st.key)
    end
    fight = true
    assert(not H.stepEligible(st, st.place), st.key)
    assert(H.stepEligible(st, st.place, true), st.key)
    fight = false
    if st.place ~= 6 then
        context = 4
        assert(not H.stepEligible(st, st.place) and not H.stepEligible(st), st.key)
    end
end
context = 2
assert(H.eligible(467) and not H.eligible(944))
context = 3
assert(H.eligible(944) and not H.eligible(467))
context, grouped = 1, true
assert(H.actualPlace() == 2 and not H.eligible(397) and not H.eligible(1089))
function GetNumGroupMembers() return 2 end
function UnitIsInMyGuild(unit) return unit == "party1" end
assert(H.actualPlace() == 3 and H.eligible(397))
local offered, solo = 0, 0
for _, st in ipairs(H.checklist) do
    if st.place == 1 then solo = solo + 1 end
    if H.stepEligible(st, 1) then
        assert(st.place == 1, st.key)
        offered = offered + 1
    end
end
assert(solo == 17 and offered == solo, "Alone offered " .. offered .. " of " .. solo)
assert(not H.eligible(1089) and not H.eligible(1089, 3))
for instance = 2, 4 do
    context = instance
    assert(not H.eligible(1089, 1))
end
context = 1
function H.context() error("hidden") end
for _, st in ipairs(H.checklist) do assert(not H.stepEligible(st), st.key) end
print("Helper tasks passed: 296 cards, 45 steps, 238 live checks, 6 places")
