# Job 14 | Black Ledger 0.273.0 | 86e73466

Isolated simulations on 2026-12-28. File and line references identify the assertions. Additional named checks ran only in temporary worktrees. No live game access.

1233 | SHOWN | panel.lua:32917-32942 and relay.lua. Two independent witnesses replayed their saved reports after the returning member sent askGuild, through syncTell and the simulated guild channel. The returning copy dropped the stake while the prophecy was open. A repeated single witness did not count twice.

1235 | SHOWN | panel.lua:32996-33023 and relay.lua. Following-week askGuild catch-up removed the late choice from the open team but left one pick and the result on the finished copy.

1237 | SHOWN | panel.lua:33047-33088 and relay.lua. Two witnesses sent their retained reports through askGuild catch-up. The returning member went from one reserved item to none. Sending the old item again did not restore it.

1306 | SHOWN | Extended panel.lua:13495-13498. The final boss in Deadmines gave First run as Tank complete and 10 Souls. With both daily runs used the Healer notice explained that 10 Souls wait until 19:00 your time.

1308 | SHOWN | Replayed the kill event in panel.lua:1360-1370 with an open bounty. The banner said Gorehowl: Sacrifice to Myrkul within 2 minutes. The tracker offered the sacrifice.

1313 | PART | Extended panel.lua:32964-32970 with accented letters. Both forms and the Mentor box requested a 40 letter limit. Saving accepted 40 and rejected 41. Only the game can show whether typing stops at letter 41.

1317 | PART | Tested in simulation. | FAULT: Replayed panel.lua:21185. Sit with Duskhelm in campfire step 2. The banner ends with 3 Souls and omits the reset hour. The tracker and practice text separately show 19:00 your time.

1318 | PART | Tested in simulation. | FAULT: Replayed panel.lua:30079-30083. In pact step 4 avenge Duskhelm. The banner says Vow kept: Stillwater is dead. 10 Souls. Neither the banner nor the paid practice step gives the reset hour.

1319 | SHOWN | Extended panel.lua:32974 using the Blood Moon daily limit before an officer started one. At five hours behind UTC the once a day line said Back at 19:00 your time.

1320 | SHOWN | Replayed panel.lua:22568. Finish Strike for 10 Souls. The mission row said Done. New missions at 19:00 your time at five hours behind UTC. A second pick was refused.

1321 | SHOWN | Extended panel.lua:32974. Opened Settings at five hours behind UTC. The Guild camp switch, Souls setting and word help all displayed Back at 19:00 your time.

1322 | PART | Tested in simulation. | FAULT: Replayed panel.lua:22821. Beat 11 with 21 in The Reaping. The new best banner ends with 10 Souls for you and omits the reset hour. The best score details and practice step separately show 19:00 your time.

1323 | SHOWN | Extended panel.lua:32974. Read Nobody fell in word help at five hours behind UTC. It said Pays once a day. Back at 19:00 your time.

1324 | PART | Tested in simulation. | FAULT: Replayed panel.lua:20843-20846. Finish the healer Learning run with Duskhelm and defeat Balnazzar. The banner ends with 10 Souls and omits the reset hour. The practice step separately shows 19:00 your time.

1326 | SHOWN | Extended panel.lua:32978 through the Oath hide command. At Monday 23:30 realm time and 16:30 local the suggestion was marked hidden and the reply named Monday 17:00 your time.

1339 | SHOWN | panel.lua:32639-32642 and settings.lua. Opened Settings with a saved bonus cap of 7777. The local reward calculation still read 7777. The outgoing settings list omitted it. A change to 25 reached a second member.

1344 | SHOWN | panel.lua:4750-4777 and title.lua. Received Champion before the tournament. The roster tooltip hid it until the tournament ended and then showed it for the winner. Safe Passage showed without tournament evidence.

1346 | SHOWN | panel.lua:32293-32318 and rite.lua. Received a leader's hand and result on another member's copy. No matching run gave no record or Souls. The matching run gave one record and six Souls.

1347 | SHOWN | panel.lua:4815-4838 and travel.lua. Two grouped clients waited three minutes. Arrived asked them to change zones and paid nothing. After both moved, the escort gained Souls and Safe Passage progress.

1349 | SHOWN | Extended panel.lua:6724. Started a Blood Moon as an officer. It remained active each second from 0 through 3599, showed 1 min left for all 60 final seconds and became Last Blood Moon at 3600.

1351 | PART | Tested in simulation. | FAULT: Ran panel.lua:33309-33316. Show 12 long facts in cards then switch to plain text. Both heights were 500 and fact 12 fit at full scroll. Open the Ledger and Close both vanished in plain text. Clicking the welcome still closed it. Actual scrolling needs the game.

1352 | PART | Ran panel.lua:33319-33335. With the tracker off, Floating list at text size 22 held ten enemies in a window 500 high. The last row fit at maximum scroll. Only the game can confirm scrolling to that enemy.

1353 | SHOWN | Ran panel.lua:33325-33353 plus timed approaches. Changed Off through Floating list to Popup. Combat stayed silent. One popup appeared on leaving combat, none for the same group at 119 seconds, another at 120. Off silenced a new enemy.

1370 | SHOWN | panel.lua:33564-33574. First login gave the opening command and preserved the waiting count. Only the returning member on a changed version got the news.

1373 | SHOWN | panel.lua:33683-33694. Clicked the leap-day Anniversary link and checked the raiders and words at the top. The older of two matching kills won. A different day and the same year gave no link.

1375 | PART | panel.lua:33581-33612 plus geometry.lua and groupLarge.lua. A raid alone made no match. A dungeon matched and opened the right listing with 150 pixels free. | FAULT: Start a fresh character with a group run daily, have Morth list a dungeon and open Home. The default 736 by 500 layout hid the link on five clients, even in compact mode. PanelGuild.lua:4144 needs 48 pixels and had at most 11. Confirm visibility on a fresh character in game.

18 SHOWN, 8 PART, 0 GAME, 6 FAULT
