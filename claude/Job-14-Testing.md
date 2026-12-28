# Job 14: test the new checks without the game

2026-12-28 22:17 UTC. For Codex. The owner wants Codex to do the testing from now on. Claude only copies results to the sheet.

Test at 86e73466 (0.273.0) in a separate worktree. The 43 checks below still say "Needs the game" on the sheet, and Claude has not tried them.

1. For each check, look for proof in tests/addon/panel.lua or simulate.lua first. Name the assertion. If there is none, write a small simulated test that uses the real addon code with two or more members where the check needs them.
2. Run independent tests side by side. Do not run the full panel.lua again unless you change the addon.
3. Temporary changes for a test are fine in that worktree. Do not push them. Do not change 468 or any addon branch, and do not touch the game folder.
4. Write one line for each check in codex/Job-14-Results.md: number | SHOWN, PART or GAME | what proved it, or what only the game can show | FAULT and how to repeat it, if you find one.
   SHOWN: everything in the check was seen working. PART: say exactly what is left for the owner. GAME: cannot be shown outside the game.
   Mark nothing SHOWN from reading the code alone.
5. Faults: list them and stop there. A fix waits for the owner's word.
6. Push to pipeline as you go. Finish with counts and "Job 14 complete" in Run-Log.md.

Do not merge, install, release or upload anything.

| Check | Session | Do this | Should happen |
|---|---|---|---|
| 1233 | 6. With a guildmate | Forever check: 0.271.0. Have a guildmate sign back in after another member refused a late Oracle stake. | The returning member gets the refusal. The stake stays off the open prophecy. |
| 1235 | 6. With a guildmate | Forever check: 0.271.0. Compare Draft teams after a guildmate signs in during the week following a late pick. | The missed refusal reaches a member who has yet to close the week. A finished week stays closed. |
| 1237 | 6. With a guildmate | Forever check: 0.271.0. Have a guildmate return after a late Soft Reserve was refused. | The missed refusal reaches the returning member. The item stays out of the reserve list. |
| 1268 | 7. Dungeon | Forever check: 0.271.0. With location sharing off, try to raise the Banner in a dungeon. | The raise fails and sharing stays off. |
| 1269 | 6. With a guildmate | Forever check: 0.271.0. With sharing off, raise your Banner outside and let it expire. | A guildmate sees your dot while it is up. Your saved choice stays off and the dot disappears. |
| 1271 | 7. Dungeon | Forever check: 0.271.0. With the last boss down and the wrong target selected, choose Ask a warlock on the combined tracker. | The summon request goes out. No boss instruction replaces it. |
| 1276 | 7. Dungeon | Forever check: 0.271.0. Open Bone Deck at the dungeon door before entering. | The leader is told to lock the hand before entry. |
| 1277 | 9. Battleground | Forever check: 0.271.0. Finish a battleground and wait for your own score to appear. | If your row arrives late, the recap can still show it. |
| 1278 | 9. Battleground | Forever check: 0.271.0. Compare a hidden score with a visible zero. | A hidden score stays unavailable. Zero stays zero. No uncertain placing appears. |
| 1280 | 6. With a guildmate | Forever check: 0.271.0. Use the personal ready check during a raid. | You get boss advice without asking the raid for resistance reports. |
| 1281 | 6. With a guildmate | Forever check: 0.271.0. Send Wraith word while guild notices are held. | The local message says the notice is held. |
| 1282 | 6. With a guildmate | Forever check: 0.271.0. Choose I'm coming on a held call. | The answer names the caller and explains when it can go out. |
| 1283 | 6. With a guildmate | Forever check: 0.271.0. Post a warband while guild notices are held. | The ready message explains the hold. |
| 1284 | 7. Dungeon | Forever check: 0.271.0. Try to start a queue partner wait inside a dungeon. | A new wait cannot start. An existing wait can still be cleared. |
| 1287 | 6. With a guildmate | Forever check: 0.271.0. Compare two identical deed descriptions recorded at different times in the guild feed. | Each entry keeps its own time. |
| 1289 | 7. Dungeon | Forever check: 0.271.0. Combine Current run and Dungeon bosses and show four boss lines. | The last instruction fits alongside the other lines. |
| 1301 | 2. Practice mode | Forever check: 0.271.0. Compare Track and Bounty in Most Wanted at large text size. | Both buttons have the same width and height. Both labels fit. |
| 1302 | 2. Practice mode | Forever check: 0.271.0. Compare the leader and member button rows in Battlegrounds. | The buttons share the space evenly and line up at both ends. |
| 1303 | 2. Practice mode | Forever check: 0.271.0. Increase text size on a tracker with a count and no badge. | The number has room beside the title. |
| 1304 | 2. Practice mode | Forever check: 0.271.0. Compare the camping buttons with two, three and four actions visible. | Call to Arms stands out. Gaps between actions are even. |
| 1306 | 7. Dungeon | Forever check: 0.271.0. Complete your first dungeon in a role. | The notice names the role and explains any reward or delay. |
| 1308 | 5. Open world, alone | Forever check: 0.271.0. Defeat a bounty target and read the sacrifice alert. | It names the target and says Sacrifice to Myrkul within 2 minutes. |
| 1313 | 1. Alone | Forever check: 0.271.0. Try a name with accented letters in both forms. | The box counts each letter once and stops at 40. |
| 1317 | 6. With a guildmate | Forever check: 0.271.0. Check a daily reward for sitting with a guildmate. | The notice gives the next reset hour in your time. |
| 1318 | 5. Open world, alone | Forever check: 0.271.0. Check a daily vow reward after defeating an enemy. | The notice gives the reset hour on your clock. |
| 1319 | 1. Alone | Forever check: 0.271.0. Read the daily limit for a Blood Moon. | The line gives the reset hour in your time. |
| 1320 | 1. Alone | Forever check: 0.271.0. Check the daily limit after earning the day's Souls on a mission. | The hour follows your clock. |
| 1321 | 1. Alone | Forever check: 0.271.0. Read the daily Guild camp limit in Settings and its word help. | Daily reward text includes the local reset hour. |
| 1322 | 1. Alone | Forever check: 0.271.0. Check the reward notice after a daily best score. | The notice gives the next reset hour in your time. |
| 1323 | 1. Alone | Forever check: 0.271.0. Read the reward explanation for Nobody fell. | It gives the reset hour in your time. |
| 1324 | 7. Dungeon | Forever check: 0.271.0. Finish a Learning run and read the reward for the last boss. | It gives the reset hour in your time. |
| 1326 | 1. Alone | Forever check: 0.271.0. Hide today's Oath suggestion. | The next suggestion names the local day and time of the next realm midnight. |
| 1339 | 6. With a guildmate | Forever check: 0.272.0. Open Settings with an older saved amount outside today's choices. | The old amount still works locally until changed. It is not sent to others. |
| 1344 | 6. With a guildmate | Forever check: 0.272.0. Hover a member wearing Champion before and after their tournament victory reaches you. | Champion appears only with the win. A personal title such as Safe Passage still shows. |
| 1346 | 7. Dungeon | Forever check: 0.272.0. Accept a Bone Deck hand but stay outside when the party runs the dungeon. | The record gives you no Souls. Entering a matching run lets your own copy count it. |
| 1347 | 6. With a guildmate | Forever check: 0.272.0. Group with your escort and press Arrived after three minutes in the same zone. Then travel together and retry. | Waiting asks you to change zones. Arriving in another zone counts. |
| 1349 | 11. Over time | Forever check: 0.272.0. Watch a Blood Moon through its last minute. | It runs the full hour and ends automatically. |
| 1351 | 1. Alone | Forever check: 0.272.0. Scroll a long welcome in cards and plain text. | The window stays within 500 high. The last fact is reachable and controls stay visible. |
| 1352 | 5. Open world, alone | Forever check: 0.272.0. Choose Floating list with the tracker off and ten nearby enemies at large text. | The list stays within 500 high. Scroll to the last enemy. |
| 1353 | 5. Open world, alone | Forever check: 0.272.0. Change Nearby enemies from Off to Popup. Leave combat and approach the same group twice. | No popup in combat or repeat for that group within two minutes. Off stops the notices. |
| 1370 | 1. Alone | Forever check: 0.273.0. Compare a first login with returning after an update. | A first login shows how to open Home. Returning members see the version news once. Waiting counts remain. |
| 1373 | 11. Over time | Forever check: 0.273.0. On a first kill anniversary, open First kills and select the Anniversary link. | The matching kill opens at the top with the raiders and their words. Multiple matches feature the oldest. |
| 1375 | 6. With a guildmate | Forever check: 0.273.0. With a dungeon or battleground daily task unfinished, ask a guildmate to list a raid and then a dungeon. | Home offers the dungeon as a match. The raid alone gives no link for that task. |
