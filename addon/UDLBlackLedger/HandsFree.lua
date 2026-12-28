local _, ns = ...

-- Hands-free (0.196.0): what can work without a click does. Missions and match goals all count, The Reaping starts by
-- itself, and questions wait in one list, a first time in a dungeon among them. The most a member can earn stays the same.
-- Still a click: chat, invites, staking Souls, sharing a place or scores, evidence, seals and raid sign-ups.
ns.addFeature({key = "handsfree", name = "Hands-free", line = "Missions, goals and The Reaping run by themselves. Questions wait in one list", group = "Getting around", default = false})
ns.HANDS_KEEP, ns.HANDS_MOST = 1800, 8   -- seconds a question waits, and how many wait at most
-- These still open by themselves: a guildmate waits for the answer, or your own click asked.
ns.HANDS_POP = {fill = true, unfin = true, queue = true, bringme = true, mercy = true, queuemate = true, pvpcards = true, leftsample = true, reaping = true, ritehand = true}
ns.PRACTICE_HANDS = {"mission", "goal", "reaping", "list", "open"}

-- Fewer clicks (0.199.0): every line on Waiting for you opens what it names, and the last pace goes out by itself.
ns.addFeature({key = "prooflines", name = "Proof to send", line = "Waiting for you names each Oath with saved proof. You still send it", group = "Getting around"})
ns.addFeature({key = "eventlines", name = "Events to answer", line = "Waiting for you names each guild event you have not answered", group = "Getting around"})
ns.addFeature({key = "samepace", name = "Same pace again", line = "Your last pace goes to each new group by itself. Needs Group pace", group = "Getting around"})
ns.WAIT_LINES = 3                 -- proofs, and events, named at most
ns.WAIT_PROOF = 7 * 86400         -- saved proof is named for this long after the last screenshot
ns.BOX_SWITCH.eventanswer = "eventlines"
ns.PRACTICE_CLICKS = {"event", "answer", "proof", "ground", "pace"}

-- More that works by itself (0.200.0).
ns.addFeature({key = "readystays", name = "I'm ready stays on", line = "Your place on Looking for group stays until you join a group or log out", group = "Getting around"})
ns.addFeature({key = "reportline", name = "Report still to send", line = "From Friday, reminds a Squire to publish this week's Progress Report", group = "Getting around"})
ns.addFeature({key = "polllines", name = "Polls to answer", line = "Waiting for you names each poll you have not answered", group = "Getting around"})
ns.addFeature({key = "sameloot", name = "Same loot rule again", line = "Your last loot rule goes to each new group you lead. Needs Loot agreement", group = "Getting around"})
ns.addFeature({key = "quietacts", name = "Quiet tells what counts", line = "In Quiet, Waiting for you still holds Sacrifice and I'm coming", group = "Getting around"})
ns.READY_RENEW = 300              -- seconds left when a place on Looking for group renews
ns.BOX_SWITCH.pollanswer = "polllines"
for _, s in ipairs({"poll", "report", "loot"}) do ns.PRACTICE_CLICKS[#ns.PRACTICE_CLICKS+1] = s end
-- Monday is 0. The report is due from Friday.
function ns.reportDue(now) return (tonumber(date("%w", now)) + 6) % 7 >= 4 end
