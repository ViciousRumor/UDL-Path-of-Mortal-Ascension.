-- Approved Job 20 partition, independent of the order of the in-game cards.
local H = {}
assert(loadfile("addon/UDLBlackLedgerTest/Checks.lua"))("UDLBlackLedgerTest", H)
assert(loadfile("addon/UDLBlackLedgerTest/Tasks.lua"))("UDLBlackLedgerTest", H)
for _,task in ipairs(H.tasks) do
    assert(task.cannot:match("^The helper cannot "),task.cannot)
end
local expected = {
    A = "30 31 122 124 125 130 310 345 405 50 132 144 165 178 190 211 224 498 519 527 541 793 794 825 897 948 1089 1112 1115 1424 1484 1494 1495 1497 1501 36 120 241 311 485 506 517 582 992 1090 339 348 353 467 944 176 411 18 350 840 112 187 349 563 578 361 397 398 537",
    B = "17 27 94 95 110 111 127 136 141 153 182 189 215 216 237 243 503 504 508 523 557 562 579 581 583 815 890 920 921 925 945 1047 1048 1049 882 300 301 302 303 304 305 306 338 341 343 346 351 354 355 357 358 513 514 647 649 650 721 1432 359 360 419 429 515 538 666 943 433 434 435 441 448 449 450 456 460 463 667 668 669 670 671 672 674 675 676 677 678 683 685 686 954 955 1003 1151 1174 1445 1451 474 478 705 706 736 1398 482 483 1483 1490 1502",
    C = "1 2 92 98 99 113 117 121 123 137 168 169 179 199 208 236 238 496 561 567 577 580 720 900 980 1088 1136 1196 1197 1227 1228 1229 1230 1231 1301 1303 1313 1352 1387 1390 1405 1411 1413 1420 1427 1460 1485 1486 1132 1487 1488 1489 1491 1492 1493 1496",
    D = "571 777 1056 1123 1143 1139 1140 1141 1144 1434 1055 1113 1114 1147 1149 1150 1152 1162 1164 927 928 929 930 939 942 952 953 1006 1091 1092 1093 1094 1399 1400 1401 1402 1403 1404 1406 1435 1439 1448 1449 1498 1499 1500",
    E = "1461 1462 1463 1464 1465 1466 1467 1468 1469 1470 1471 1472 1473 1474 1475 1476 1477 1478 1479 1480 1481 1482",
}
local ids, seen, questions = {}, {}, {}
for group, list in pairs(expected) do
    for id in list:gmatch("%d+") do
        id = tonumber(id)
        assert(not ids[id] and H.groups[id] == group, id)
        ids[id] = group
    end
end
assert(#H.rows == 296 and #H.tasks == 9)
for _, row in ipairs(H.rows) do
    local id = row[1]
    assert(ids[id] and not seen[id], id)
    seen[id] = true
end
for id in pairs(H.groups) do assert(seen[id], id) end
for i, size in ipairs({9,26,10,3,2,2,3,5,4}) do
    local task = H.tasks[i]
    assert(#task.ids == size and task.title ~= "")
    for _, id in ipairs(task.ids) do
        local q = H.questions[id]
        assert(not questions[id] and q.id == id and q.task == i and ids[id] == "A", id)
        assert(H.places[q.place] and #q.steps == H.required[id] and #q.steps >= 1, id)
        assert(#q.steps == 1 or q.saw, id)
        assert(q.question:match("%?$") and not q.question:find(tostring(id), 1, true), id)
        assert(#q.reasons >= 2 and #q.reasons <= 6, id)
        questions[id] = true
    end
end
for id, group in pairs(ids) do
    assert(seen[id] and (group == "A") == (questions[id] == true), id)
    if group ~= "A" then assert(not H.questions[id] and not H.eligible(id), id) end
end
for id in pairs(H.questions) do assert(questions[id], id) end

local context, fight, grouped = 1, false, false
function H.context() return context end
function InCombatLockdown() return fight end
function IsInGroup() return grouped end
assert(H.actualPlace() == 1 and H.eligible(1089))
assert(H.eligible(311, 2) and not H.eligible(311, 1))
assert(not H.eligible(467, 4) and not H.eligible(944, 5))
assert(not H.eligible(397) and H.eligible(397, 3))
assert(not H.eligible(112) and not H.eligible(187) and not H.eligible(349))
assert(not H.eligible(563) and not H.eligible(992))
Auctionator, BountyHunter, AtlasLoot, Overlord = {}, {}, {}, {}
for id, q in pairs(H.questions) do
    context = q.place < 4 and 1 or q.place - 2
    for place=1,6 do assert(H.eligible(id, place) == (place == q.place), id) end
    fight = true
    assert(not H.eligible(id, q.place), id)
    assert(H.eligible(id, q.place, true), id) -- combat marker count only
    fight = false
    context = 4
    assert(not H.eligible(id, q.place) and not H.eligible(id), id)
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
-- Choosing Alone means tasks one person can do, even while grouped outdoors.
local offered, solo = 0, 0
for id,q in pairs(H.questions) do
    if q.place == 1 then solo=solo+1 end
    if H.eligible(id,1) then
        assert(q.place == 1, id)
        offered=offered+1
    end
end
assert(solo > 0 and offered == solo, "Alone offered "..offered.." of "..solo)
assert(not H.eligible(1089) and not H.eligible(1089,3))
for instance=2,4 do
    context=instance
    assert(not H.eligible(1089,1))
end
context=1
function H.context() error("hidden") end
for id in pairs(H.questions) do assert(not H.eligible(id), id) end
print("Helper tasks passed: 296 cards, 64 questions, 9 tasks, 6 places")
