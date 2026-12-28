# Owner answers of 2026-12-28 (Decide 268 to 293), build state. Sheet revision 2197. Decide row = number + 1.
DONE in w2670 (untested): 270 fight note names sender (Blooding.lua); 271 Recruit campaign petition refused (Campaign.lua); 272 Path plan rank vs roster (Records.lua)
TO BUILD:
268 net: a screen that cannot be drawn says so and how to mend it
273 Wraith night 06:00 on clock change days (Crown.lua ns.nightKey)
274 keep the weeks, name the reset day on each screen
275 keep 00:00 UTC, say the hour in the text instead of tomorrow
277 Simple mode keeps Handbook and Guild Map open
278 hide a tab with no screen for you
280 Seals first in Council list and as Home next step, with a count
281 move Member Record and Mentor Evaluation to Order
282 Deed evidence: Send evidence first and crimson, rest under More
283 draft 15 Words and names lines for the owner to correct (put drafts on the sheet, do not ship unapproved wording?) owner said: Draft a line for each, I correct them
284 capitals: Kill on Sight, Call to Arms, Guild Map everywhere
285 rank reads Officer on every screen (Home says UDL rank: Inner Council today)
286 one date format everywhere such as 28 Dec
287 recovered approval counts only if the Arch Lich's own addon sends it too
288 Officer facts in a catch-up only from an Officer
289 hold each amount to the choices the screen offers
290 cap a member's week on the Soul board at what daily limits allow
291 flag a first report above a sane top for Inner Council
292 show a title only if the mark was heard as earned
293 close all three: bounty claim with earlier kill time; escort credited after 30 s; Bone Deck 40 bosses with no dungeon
LEFT AS IS: 276 week number; 279 Recruit Path tab keeps its four screens
WAITING: 294 late stakes question (sheet row 295)
Helpers still out: g2 glitches, g4 alignment, g5 stories. Merged into w2670: g3 (keep_test not yet appended), g1 (keep_test not yet appended; needs one line in the 0.253.0 Bone Deck test, see g1 report).
0.266.0: commit in w2660, addon tests 12/12 + OK, courier rerun in runcopy2660 pending (courier2660.out), then post.sh 2660, pubn.sh 2660 addon-0.266.0-commands addon-0.265.0-fixes "Addon 0.266.0: A command word of a switched off feature says so", then sheet row for test in game (next number 1050, session 2 below row 678?) check rows first.
CODEX: shared folder on PC F:\UndeadLords\Black-Ledger (AGENTS.md, Paste-Into-Codex.md, Shared/Claude-Notes.md job list (6 READY jobs), Shared/Codex-Briefing.md, Shared/Codex-Findings.md (F-NNN, I verify and carry to Decide tab), Shared/Codex-Notes.md, Shared/Jobs, Handoffs/Job-NN (REPORT.md, fix.diff, keep_test.lua), Repo = clone at addon-0.265.0-fixes). Codex has Decide 283 (Job 05 drafts), 284 (Job 04), 286 (Job 06): do not build those myself. No Lua on PC. Read its files with PowerShell.
g4 (alignment) and g5 (stories) reported: fix.diff + keep_test.lua in $SP/g4, $SP/g5, not yet merged into w2670. g5 also changed tests/addon/panel.lua "1 Snares" to "1 Snare" (line 29356). g4 and g5 both add practice archlich (also g3): expect patch overlap in Practice.lua. g4 colour hunks F4 to F8 are palette changes: allowed by palette rule. g2 still running.
CODEX update: findings are per job in Shared/Findings/Job-NN.md (F-JJ-NNN), claims in Shared/Claims/Job-NN.txt, 12 jobs READY (01-12), several chats in parallel allowed for FIND/WRITE; BUILD jobs 04, 06 one at a time.
0.266.0 published PR 460 (d01b3ef). Test in game revision 2198, row 1050 in row 521; session 2 now rows 523 to 679 header 522.
01 handled: Decide 295-300 (rows 296-301), sheet rev 2199+. Cron 0ca26b7d checks every 5 min. w2670 soft pass TAG=a started 04:25 (soft_w2670a.out). TODO in w2670: tests for 270-273 answers; HANDOFF.md line (root HANDOFF.md after line 247).
02 handled: Decide 301-304 (rows 302-305), sheet rev 2200. Next Decide number 305 row 306.
w2670: keep67.lua appended to panel.lua (tests for 270-273, not yet run). Campaign recruit check now only when myRank is Inner Council. Soft pass a (old copy) running; after it ends rerun soft pass (TAG=b) on current tree, then HANDOFF.md line, msg2670.txt, pr2670.md, chain.sh 2670, post, pubn 2670 addon-0.267.0-ease addon-0.266.0-commands.
soft pass b (current tree) started 04:39
w2670 fixed after pass a: pact walk refusal removed, Reset this page back to -20 (g4 F2 dropped, its test removed), fight note prefix only when name not in text. Pass b started before these fixes: after b ends run pass c (whole) then full suite.
HELPERS (user: "I want 5 helpers on this continually until I tell you otherwise"; keep 5 running, start a new one when one ends). Round 3 builders, folders m1..m5, base m0 (= w2670 at 04:55), brief helper_common3.md:
 m1: 287, 288. m2: 289, 290, 291, 292. m3: 293, 268. m4: 277, 278, 280, 281. m5: 274, 275, 282, 285. Their work goes into 0.268.0 (not 0.267.0).
 Next helper tasks when one ends: build Codex job 01/02 small faults only AFTER the owner answers Decide 300 and 304; g5 and g3 unfixed findings (F2 sent Path still says plan; /bl ready twice; /bl help mix; commands that print nothing); g4 open items 1 to 6; verify Codex findings by running them.
Codex cron checks PAUSED by the user (cron deleted). Restart only when told.
m1 DONE (287, 288; owner question: Knight-added KoS names in catch-up; extra: G.catchAsk asks Officers first). m6 started: small unfixed findings from g3/g5.
pass c (whole, all fixes) started 05:01; then commit + chain.sh 2670
g2 final report in: 2 open items for Decide: (8) Member Record/Mentor Evaluation save names of any length; (9) unsealed import of an approved Path with an old typed date (before 2026-12-12) loads. Also m1 question: Knight-added KoS names in catch-up.
NOTE: soft9b.sh rewrites panel.lua inside run_ copies; never restore from run_ copies. Backups: panel2670_backup.lua, addon2670_backup/ (05:10). Pass c ran with an older test block (strike test will fail @ g2 block): rerun that block range after c.
m5 DONE (274, 275, 282, 285; 4 owner questions: once a day texts, Oath suggestion tomorrow, Draft Monday server time, two crimson buttons on Deed evidence). m7 started: g4 alignment leftovers.
Decide 305-310 written (rows 306-311), sheet rev 2201. Next Decide number 311 row 312.
pass c was killed (EXIT 137, memory). Pass d queued: starts when 7 GB are free (soft_w2670d.out).
m4 DONE (277, 278, 281 built; 280 already there; note 278 replaces Decide 236 empty tab line; question: Inner Council member with no seat still gets Seals count -> Decide 311). m8 started: combine m1+m5+m4 into m8.
Decide 311 written (row 312), rev 2202. Next 312 row 313.
USER SAID STOP EVERYTHING (about 06:45). All helpers and runs stopped. m7 and m8 unfinished. Do nothing until told.
