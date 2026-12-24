local _, ns = ...

-- Hands-free (0.196.0): what can work without a click does. Missions and match goals all count, The Reaping starts by
-- itself, and questions wait in one list, a first time in a dungeon among them. The most a member can earn stays the same.
-- Still a click: chat, invites, staking Souls, sharing a place or scores, evidence, seals and raid sign-ups.
ns.addFeature({key = "handsfree", name = "Hands-free", line = "Missions, goals and The Reaping run by themselves, and questions wait in one list. On for new members", group = "Getting around", default = false})
ns.HANDS_KEEP, ns.HANDS_MOST = 1800, 8   -- seconds a question waits, and how many wait at most
-- These still open by themselves: a guildmate waits for the answer, or your own click asked.
ns.HANDS_POP = {fill = true, unfin = true, queue = true, bringme = true, mercy = true, queuemate = true, pvpcards = true, leftsample = true, reaping = true}
ns.PRACTICE_HANDS = {"mission", "goal", "reaping", "list", "open"}
