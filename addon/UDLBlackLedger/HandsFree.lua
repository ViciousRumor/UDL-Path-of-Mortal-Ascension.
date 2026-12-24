local _, ns = ...

-- Hands-free (0.196.0): what can work without a click does. Missions and match goals all count, The Reaping starts by
-- itself, and questions wait in one list, a first time in a dungeon among them. The most a member can earn stays the same.
-- Still a click: chat, invites, staking Souls, sharing a place or scores, evidence, seals and raid sign-ups.
ns.addFeature({key = "handsfree", name = "Hands-free", line = "Missions, goals and The Reaping run by themselves, and questions wait in one list. On for new members", group = "Getting around", default = false})
ns.HANDS_KEEP, ns.HANDS_MOST = 1800, 8   -- seconds a question waits, and how many wait at most
-- These still open by themselves: a guildmate waits for the answer, or your own click asked.
ns.HANDS_POP = {fill = true, unfin = true, queue = true, bringme = true, mercy = true, queuemate = true, pvpcards = true, leftsample = true, reaping = true}
ns.PRACTICE_HANDS = {"mission", "goal", "reaping", "list", "open"}

-- Fewer clicks (0.199.0): every line on Waiting for you opens what it names, and the last pace goes out by itself.
ns.addFeature({key = "prooflines", name = "Proof to send", line = "Waiting for you names each Oath with saved proof, and Open shows its evidence page. Sending stays your click", group = "Getting around"})
ns.addFeature({key = "eventlines", name = "Events to answer", line = "Waiting for you names each guild event you have not answered, and Open asks Coming, Tentative or Decline", group = "Getting around"})
ns.addFeature({key = "samepace", name = "Same pace again", line = "Your last pace goes to each new group by itself. Current run changes it. Needs Group pace", group = "Getting around"})
ns.WAIT_LINES = 3                 -- proofs, and events, named at most
ns.WAIT_PROOF = 7 * 86400         -- saved proof is named for this long after the last screenshot
ns.BOX_SWITCH.eventanswer = "eventlines"
ns.PRACTICE_CLICKS = {"event", "answer", "proof", "ground", "pace"}
