# Black Ledger: handoff from the cloud session to the PC session

Written 28 December 2026 (UTC) by the cloud session that built versions 0.81.0 to 0.267.0.
You are taking over. Only one session builds at a time. The cloud session has stopped.
Where I am unsure or something was never tested, I say so plainly.

## 1. Repo and newest work

- Repo: ViciousRumor/UDL-Path-of-Mortal-Ascension. (the name ends with a dot). It is PUBLIC. Default branch: main.
- Clone: `git clone https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension..git` (two dots before git: one is the name's own).
- Nothing since addon 0.80.0 is merged to main. The addon lives on a long chain of stacked branches, one per version. Each branch is based on the one before.
- Newest PUBLISHED version: 0.266.0, branch `addon-0.266.0-commands`, commit d01b3efef5363e074f0f041ef308682be25a0f07, "Addon 0.266.0: a command word of a switched off feature says so". Pull request 460. Full test set passed.
- Newest WORK: 0.267.0, branch `addon-0.267.0-ease`, commit 6a6a91d562c8da140ea12c22404fbbfcd7925e94, "Addon 0.267.0 (work in progress): a second full round of testing and the first owner answers". NOT merged, NO pull request, full test set NOT passed on this commit (see section 5).
- Parked material: branch `addon-0.268.0-parked`, one commit on top of 6a6a91d. It adds only the folder `handoff-cloud/` (this file, six helpers' unmerged work, my scripts and notes). That folder must never reach a pull request: delete it from any branch you publish.

## 2. Open pull requests

217 are open. The full list (number, head branch, base branch, title) is in `handoff-cloud/notes/open-pull-requests.txt`.
- Addon chain: 243 (0.81.0, base main) up to 460 (0.266.0). Each one's base is the previous version's branch. The owner merges them in number order. None is merged. Versions 0.191.0 (PR 382) to 0.266.0 (PR 460) were all built by me; every one passed the full test set before it was published.
- 400: website, "an Initiate earns 350 Favor", branch `claude/tender-tesla-871p1l`, base main. Waits for the owner.
- 265: Voice of Myrkul, 51 alert lines, base main. 114: Companion 0.4.0, base main (Companion is on hold). 259 to 262: older website drafts stacked on each other.
- All are open and not draft as far as I know. I did not check review states.
- Rule: do not merge to main. Do not open a pull request unless the owner asks; "one branch and one PR per version" is the owner's standing instruction for each finished version.

## 3. Versions

- Repo newest published: 0.266.0. Work in progress: 0.267.0. main: 0.80.0.
- Game folder `E:\World of Warcraft\_forever_\Interface\AddOns\UDLBlackLedger`: 0.265.0 (commit 458b2312eac1eacf08454490e42c8fe38b8e8aa0, branch addon-0.265.0-fixes, PR 459). It was installed by my script and its checksum was verified then. Not a git repo.
- In the repo and NOT in the game folder:
  - 0.266.0: 28 short command words of a switched off feature now say the feature is off and where to turn it on.
  - 0.267.0 (unfinished): fixes from five testers and owner answers 270 to 273. See the top of addon/UDLBlackLedger/CHANGELOG.md.
- In the game folder and not in the repo: the folders `Rollback-<version>` that my install made (old copies of changed files), and nothing else that I know of. I never read the game folder's full listing at the end, so check it. The owner's saved data is NOT in the addon folder; it is under WTF and holds member records. Never copy it into the repo.

## 4. What the addon is

- The Black Ledger (folder addon/UDLBlackLedger) is the guild addon of the Undead Lords for "WoW: Forever". Lua 5.1. The owner is Vicious Rumor, an Officer (Inner Council), and so far the only user.
- It is a quest and evidence journal for the guild's rank path (Recruit, Initiate, Squire, Knight, Inner Council with Officers and the Arch Lich), plus guild life: Path planning, deeds and evidence, seals (approvals by the Arch Lich and two Officers), calendar, roster, notices, PvP (Kill on Sight, bounties, War Room, wars), PvE (dungeons, raid planning, loot rules, Bone Deck), Souls (guild currency, never Favor), trackers on screen, practice mode, settings.
- Window tabs: Home, Path, Guild, PvP, PvE, Order, Council, Settings. One window, 736 wide, never taller than 500.
- Saved variables: UDLBlackLedgerAccountDB (account), UDLBlackLedgerCharDB and UDLBlackLedgerPracticeDB (per character).
- Load order is the .toc file: Libs (LibStub, CallbackHandler, HereBeDragons), Fonts.xml, Json.lua, Ledger.lua, then about 110 plain logic files (Records.lua receives every guild message through ns.receive; Courier.lua sends; Features.lua holds feature switches; Ease.lua holds "what should I do now" and the version line list; Words.lua the glossary; Practice.lua practice characters; Seal.lua seals; Pve.lua amounts Inner Council can set; Souls.lua; Skin.lua and Modern.lua the look), then the screen files PanelStart, PanelShared, PanelPath, PanelGuild, PanelPvP, PanelPvE, PanelRaid, PanelItem, PanelHands, PanelOwnTime, PanelMissions, PanelMedals, PanelPhyl, PanelNights, PanelLands, PanelUnlocks, PanelCrew, PanelPeople, PanelComfort, PanelReasons, PanelPulls, PanelBoss, PanelOrder, PanelCouncil, PanelFrame, PanelModern, PanelFloat, then Panel.lua, then Trackers.lua.
- Panel files share one environment, ns.panelEnv; `ns.panel` is called G in code. RULE: screen files (Panel*.lua other than Panel.lua) hold only function definitions.
- Only the Modern skin exists. Fonts: Metamorphous and Alegreya Sans.
- The root HANDOFF.md (1400 lines) has one line per version with the names of the functions it added. Read its last 40 lines. addon/INSTALL.md is the install text for members. handbook/ holds guild texts; handbook/original must stay word for word. handbook/Policy_Register.md holds owner decisions.
- addon/UDLCompanion is a second addon. It is ON HOLD. Do not work on it.

## 5. What I was doing when stopped, and the exact next step

The owner had answered Decide 268 to 293 on the spreadsheet (section 12). I was (a) finishing 0.267.0 and (b) running helpers that built the answers for 0.268.0.

(a) 0.267.0, branch addon-0.267.0-ease, commit 6a6a91d:
- Holds five testers' fixes and answers 270 (a fight note names its sender), 271 (Inner Council's addon refuses a campaign petition from a Recruit not yet admitted), 272 (a Path plan must be for the sender's roster rank), 273 (ns.nightKey turns the night at 06:00 by the clock's own hour).
- Version files are already raised to 0.267.0. Commit message draft and PR text draft: handoff-cloud/notes/msg2670.txt and pr2670.md.
- Test state: syntax check clean, tests/test_foundation.py OK, no forbidden characters in added lines. Earlier whole runs of tests/addon/panel.lua on earlier states listed failures; I fixed each one (see handoff-cloud/notes/TODO_answers.md) but a whole run on the final files had NOT finished when I was stopped. SEE THE LAST SECTION OF THIS FILE ("Final test state") for the result of the last run, if it finished.
- Next step: run the whole test set (section 7) on 6a6a91d. Fix what fails. Amend nothing: make one new commit if fixes are needed, or keep 6a6a91d if clean (its message says work in progress; if you want a clean message, make the fix commit carry the final message). Then open the pull request: head addon-0.267.0-ease, base addon-0.266.0-commands, title "Addon 0.267.0: A second full round of testing and the first owner answers", body from pr2670.md. Then add rows to the spreadsheet's "Test in game" tab (section 12) and report to the owner in short lines.

(b) Helpers' work for 0.268.0, all UNMERGED and each tested only on its own blocks, never on the whole test set. In handoff-cloud/helpers/<name>/ are REPORT.md, fix.diff (addon changes), tests.diff (changes to tests/addon/panel.lua, with the new test block at its end), keep_test.lua (the new test block alone). Every diff is against commit 6a6a91d for the addon folder. For tests/addon/panel.lua the diffs are against a slightly older test file (same content except test blocks I corrected afterwards near the end), so apply tests.diff by hand where it rejects.
- m1: Decide 287 (a recovered approval counts only if the Arch Lich's own addon sends it too) and 288 (Officer facts in a catch-up only from an Officer). Extra beyond the answer: G.catchAsk asks online Officers first.
- m2: 289 (amounts held to the screen's choices), 290 (a member's week on the Soul board capped at 7 times the daily limit), 291 (a first report above a sane top shows "Check" to Inner Council). 292 NOT built: the addon cannot hear a mark being earned; needs the owner (choices in its report).
- m3: 293 (three gaps: first heard bounty claim holds; escort needs different places, 3 minutes and grouping; Bone Deck record needs a listed dungeon, bosses up to its list, 1 minute per boss) and 268 (a net: a screen that cannot be drawn shows one line and how to mend it; G.netStep, G.netShow, G.drawFaults). Its docs.diff changes one sentence in docs/data-exchange-standard.md.
- m4: 277 (Simple mode keeps Handbook and Guild Map), 278 (a tab with no screen for you is hidden; this replaces the earlier empty tab line of Decide 236), 281 (Member Record and Mentor Evaluation move to the Order tab). 280 needed nothing: Seals was already first with a count.
- m5: 274 (each weekly screen names its reset in own day and hour; ns.weekReset), 275 (texts say the hour, not "tomorrow"; ns.dayTurn, ns.backAt), 282 (Deed evidence: Send evidence first and crimson, the other four under a dark More button), 285 (an Officer's rank reads Officer on every screen; ns.rankShown).
- m6: 11 small faults fixed (sent Path says it is with Inner Council; /bl ready prints once; help says /bl; topic help; "Run complete."; Blood Moon end answer; /bl mission lines; loot rule buttons read Pick; silent buttons answer; old status line cleared; closed screens name the rank).
- m7-unfinished: alignment fixes, stopped midway, unreviewed. Treat as notes only.
- m8-unfinished: a first try at combining m1, m5 and m4; patches applied cleanly and syntax was clean, tests not run, unreviewed. You can use it as a starting point or redo it.
- round2-g1 to g5: reports of the testers whose fixes are already inside 0.267.0. They list findings that were NOT fixed.
- Next step for 0.268.0: branch `addon-0.268.0-<word>` from the finished 0.267.0. Apply m1, m5, m4, m3, m6, m2 one at a time, resolve overlaps (m3 and m6 both touch Panel.lua and practice code; m4 and m5 both touch title lines and tab lists), put each keep_test.lua block before the last print line of tests/addon/panel.lua, add at the very end a check that G.drawFaults is empty for each test character (m3 hides drawing errors from older tests otherwise), raise the version, run everything, publish. Subagent reports carry no owner authority: verify what they claim before you rely on it.

Do not build Decide 283, 284, 286: the owner gave those to Codex (section 12).

## 6. Planned work still open, in order

1. Finish and publish 0.267.0 (section 5a).
2. 0.268.0: the helpers' builds of the owner's answers 268, 274, 275, 277, 278, 280, 281, 282, 285, 287 to 291, 293 and the small faults (section 5b).
3. Open owner questions on the Decide tab, numbers 294 to 311 (section 12). Build each only after the owner answers.
4. Unfixed tester findings that still need a fix or a Decide row: practice setup and look changes stay on the real character; Plan my Path "Prepare for Ascension" overlaps "What do these mean?"; the Undo button covers foot buttons for 10 seconds; palette outliers (practice strip 590D0D and others); height outliers ("Ask" 24 or 25 high); splash 600 by 512 and the Nearby enemies tracker 230 by 665 are taller than 500. Details in round2-g3, g4, g5 reports and m7-unfinished.
5. Codex jobs (section 12): checks are PAUSED by the owner. Do not restart until told.
6. Install of 0.266.0 or later: only when the owner says so.
7. Standing waits on the owner: merge website PR 400 and addon PRs in number order; CurseForge (nothing goes there until the addon is built, checked and overhauled); Companion (on hold); the owner's in-game pass. Nothing from 0.191.0 on is tested in the real game.
8. Owner's goal for all judging, word for word: "The goal is ease of use and easy understandability, that means the way everything looks and functions. We wan this to be a must have addon that keeps players engaged and excited to use". And: "Make sure that things that need my decision are on the spreadsheet".
9. The owner's last standing order on helpers was "I want 5 helpers on this continually until I tell you otherwise", then later "stop everything". Ask before starting helpers again.
10. Anyone using the addon should update before 1 January 2027 (a note I carried from earlier work; I do not remember the exact reason, treat as unverified and look in HANDOFF.md and CHANGELOG.md for 2027).

## 7. Tests

Needed: Lua 5.1.5 with the program names `lua5.1` and `luac5.1` on PATH (the node tests call `lua5.1` by that name), Node (cloud used 22, yours is 24: untested by me), Python 3 (cloud used 3.13, yours is 3.12: untested by me). No LuaJIT, no luacheck.
Windows install of Lua 5.1.5 (I could not test this): download LuaBinaries 5.1.5 for Win64, file `lua-5.1.5_Win64_bin.zip`, from the LuaBinaries project on SourceForge (luabinaries.sourceforge.net, Downloads, 5.1.5, Tools Executables). Unzip to a folder such as C:\Lua51. It holds lua5.1.exe, luac5.1.exe and lua5.1.dll. Add the folder to PATH. Check with `lua5.1 -v` (must print Lua 5.1.5) and `luac5.1 -v`.
Run everything from the repo root. Use Git Bash, not PowerShell, for the Lua tests: tests/addon/panel.lua calls `ls addon/UDLBlackLedger/*.lua` through io.popen (near line 23500), which fails under cmd or PowerShell unless an `ls` is on PATH. In PowerShell the node and python commands below are typed the same way; where a line uses bash syntax I say so.

Order, with cloud timings on 4 cores:
1. Syntax (bash loop; Linux and Git Bash): `for f in addon/UDLBlackLedger/*.lua tests/addon/*.lua; do luac5.1 -p $f || echo BAD $f; done; rm -f luac.out`. PowerShell: `Get-ChildItem addon\UDLBlackLedger\*.lua, tests\addon\*.lua | ForEach-Object { luac5.1 -p $_.FullName }`. Pass: no output. Seconds.
2. `python tests/test_foundation.py` (on Linux `python3`). Pass: last line OK. Seconds. Also `python -m unittest discover -s tests` : last line OK.
3. `node --test tests/addon.test.cjs`. Pass: "# pass 12" and "# fail 0". About 2 minutes alone.
4. `node --test tests/addon-courier.test.cjs`. This runs tests/addon/simulate.lua and the whole tests/addon/panel.lua. Pass: "# pass 12", "# fail 0". 20 to 25 minutes alone, and about 5 GB of memory. With other heavy work on the machine it can take over 40 minutes.
5. The other node tests, each alone: every tests/*.test.cjs whose name has neither "browser" nor "addon". Pass: "# fail 0" for each. About 2 minutes together. The "browser" tests need Playwright and are for the website; I did not run them for addon work.
6. `lua5.1 tests/addon/budget.lua` : last line says "Within budget".
7. `lua5.1 tests/addon/eight.lua Vigil`, then Morth, then Rumor: last lines report 200, 199 and 263 checks.
8. `lua5.1 tests/addon/simulate.lua <an empty output folder>`: last line "Simulated guild passed" (it is also inside step 4).
9. Forbidden characters in added lines (bash): `git diff <base commit> | grep '^+' | grep -c '[middle dot, em dash, en dash, ellipsis, right arrow]'` must print 0. Type the five characters themselves inside the brackets; I do not write them here because this file must not contain them.
10. The plugin's static check (section 9): `node <plugin>/skills/wow-addon-development/scripts/validate-addon.mjs addon/UDLBlackLedger --target forever`. Known and accepted: 7 notes about Emblem64. The plugin is NOT in the repo and must not be added; get it from JBurlison/WoWAddonAPIAgents (forever branch) into a folder outside the repo.

A whole panel.lua run stops at the first failed check. To list every failure in one run I used handoff-cloud/scripts/soft9b.sh (bash, python3, lua5.1; it copies the tree, rewrites `check` to print "SOFTFAIL: text @line" and wraps blocks). Usage: `TAG=x bash soft9b.sh <tree folder name> [FROM TO]`, output file soft_<tree>x.out ending "EXIT 0". It has my cloud scratch path hard coded in the variable SP at its top: change it. Three lines are known and harmless in a soft run: one "@863" and two "@1017". The soft runner REWRITES tests/addon/panel.lua inside its run copy: never copy a file back from a run copy.
Other scripts there: full2.sh and chain.sh (the full run on a copy of the tree), post.sh (steps 6, 7, 10 at once), pubn.sh (push and open the PR only when the full run passed on that exact commit), inst.sh (section 8). All are bash and carry the cloud path; read them as a description of the method.
Measuring layout: `RANK=officer LONG=1 ROWS=1 lua5.1 tests/addon/fitsweep.lua [screen]`, `DUMP=1` for one screen's numbers, `BASE=0 POPS=1 POPSIZE=large` for pop-ups, `FONTS=Website`. The base gives 24 known problems for an Officer.
Test file layout: tests/addon/panel.lua is about 31,500 lines of top level `do ... end` blocks; the last line is `print("Black Ledger screens passed for Squire, Mentor and Inner Council.")`. New blocks go just before it. Harness names: rumor.ns.panel is G, rumor.ns, rumor.ns.panelEnv, rumor.env; `ns.receive(db, json, sender, me, roster, sealed)`.

## 8. From a commit to the game folder

Raising a version, five places, all in the same commit:
1. addon/UDLBlackLedger/UDLBlackLedger.toc, line `## Version:`.
2. addon/INSTALL.md, the title line.
3. addon/UDLBlackLedger/Ease.lua, one new line in the version list, shape `["0.267.0"] = "one short line",`.
4. addon/UDLBlackLedger/CHANGELOG.md, a new `## 0.x.0` section at the top, bullets with a bold first word, short plain facts.
5. Root HANDOFF.md, one new line after the last version line, naming branch, base branch and the functions added.
The .toc Interface line stays `16001, 16002, 16100`.
One commit per version. Commit message: title "Addon 0.x.0: ...", a short body, then the attribution lines your own session's rules give you.
Branch name `addon-0.x.0-<word>`, based on the previous version's branch. Push it, open one PR against the previous version's branch. In the PR list: your choices, what one person can test in practice mode, what needs the real game.

Install (only when the owner authorizes it, and only after the full test set passed on that commit):
1. Check the game folder's .toc says the version you expect to replace. Stop if not.
2. Make `E:\World of Warcraft\_forever_\Interface\AddOns\UDLBlackLedger\Rollback-<old version>`. Stop if it already exists.
3. Work out the files that differ between the installed commit and the new commit under addon/UDLBlackLedger (added or changed; deletions are left in place).
4. Fetch those files of the new commit into `Rollback-<old version>\incoming`, verify a SHA256 over their hashes against the repo's files.
5. Copy each current file that will be replaced into the Rollback folder, then copy the new files over the addon folder.
6. Write `ROLLBACK.txt` in the Rollback folder: "Files of <old>. Copy them over the addon folder to go back. New files may stay."
7. Print the checksum and the new .toc version line.
My script handoff-cloud/scripts/inst.sh prints a PowerShell script that does exactly this by downloading from raw.githubusercontent.com at the commit hash. On the PC you can copy from your clone instead; keep the same checks and the Rollback folder. To go from 0.265.0 to 0.266.0 the old commit is 458b2312eac1eacf08454490e42c8fe38b8e8aa0 and the new one d01b3efef5363e074f0f041ef308682be25a0f07.
Never run the plugin's install, packaging, CurseForge, webhook or release scripts.

## 9. Standing rules from the owner

How we work:
- One version at a time, one branch and one PR each. Do not merge to main. "Don't stop to ask me questions unless a choice can't be undone. Note each choice in the PR."
- "Continue", "keep working", "Build 0.x", "Yes" mean carry on. After a version, a short summary in one line facts.
- When each version is done: "Run the full test set. Check every changed screen for empty space. Install it to the game folder. In the PR, list your choices, what one person can test in practice mode and what needs the real game." (Install needs the owner's go each time in practice; I asked each time.)
- "We'll test it later, I want to get all of this built". "let's hold off on the companion app for now". Leave alone: Companion ideas, and everything marked Later, Skip, Potential addition or not answered.
- Things that need the owner's decision go on the spreadsheet's Decide tab. "If a fix would change a guild rule or a reward amount, I'll hold that fix and ask you first."
- A promise for all features: if it can work without a click, it has to; a question goes through G.askOne or G.handsAdd so it can wait.

Rules that never bend (owner's words):
- "WoW Forever runs Retail's Midnight addon restrictions. No combat log, and never register COMBAT_LOG_EVENT_UNFILTERED. Health, power and auras are secret in combat. Enemies are seen only through nameplates, target, focus and mouseover. Kills come from PLAYER_PVP_KILLS_CHANGED with the enemy targeted, and killers from the death recap. The .toc Interface line is 16001, 16002, 16100; keep it as is."
- "Guild messages are held inside instances. Layers are hidden. Forever reports no realm."
- "Humans authorize verification, Favor and promotion. The addon never awards Favor and never moves gold."
- "Approvals use three seals: the Arch Lich and two Officers. Write "Inner Council", not "The Inner Council", at the start of a sentence."
- "No quest may make anyone pay in game or face a hardship. tests/oath-pool.test.cjs enforces this."
- "Never set my spreadsheet's Decision cells to Approve myself. Never commit member records, evidence or secrets."
- "Do not change guild policy, emblem, typography, edition names, Favor thresholds or production deployment without my authorization. Do not restore the removed character calculators or the [voice chat service] integration. Preserve handbook/original word for word."
- "Third-party addons (True Spy, HeadHunter, Overlord, GRM, GuildMap and others) are ideas only. Write code from scratch, never copy."
- "Screens must be compact with no wasted space. Check every screen, not just new ones. Match the existing look: themes, the standard tracker panel, the Knight's Codex style."
- "Text in the addon is short one-line facts. No middle dots, long dashes, arrows or ellipsis characters anywhere in the project."
- Rewards: "Souls and prestige marks only. Never Favor. The addon never moves gold or items." "Each amount and limit is a setting Inner Council can change." "Nothing pays twice for the same deed." "No penalty for a missed day, a break or a bad night. No random prizes." "No new screens. Use the place named in each line. Compact, no wasted space."
- "Never invent game data." "Every feature gets practice mode so one person can test it alone, and automated tests. Add rows to "Test in game"."
- PvE: "The addon never awards Favor, never moves gold or items, and never hands out loot. A person always clicks." "Favor, DKP, Soft Reserve and Legacy Points stay separate systems." "No feature may make anyone pay in game." "Every feature can be turned off." "Give members every sensible choice: icons, colors, sizes, sounds and alerts." "Reuse what we have before writing something new." "Handbook text stays word for word. Owner decisions go in handbook/Policy_Register.md."
- "I want every feature that depends on another addon to be clearly marked in the settings".
- Favor: rank totals stay (Initiate 350; Squire 500, or 600 with the Epic Quest); Squire Mandatory picks stay 15. "The addon never awards Favor. Inner Council does, with 3 seals."
- Bloodmark: "The ideas come from the Bloodmark addon. Write everything from scratch. Do not open, copy or match its code, text, art, names or look."
- Outside bounties: "Rules: read only. Never claim, pay, post or send a message for that addon. Never copy its code, its license forbids it. No Souls, prestige or Favor for outside bounties. Its own switch in Feature switches. If the addon is missing or changes, hide the outside bounties with no error."
- Recruiting: "Never mention work, family or real life in any ad, ready reply, sermon or in-game text." and "No message, invite or post is ever sent without a click."
- Practice mode: nothing in practice reaches the guild or gives real Souls, Favor or records. Keep the red PRACTICE strip. Practice only for Officers and the Arch Lich. "Make sure you're not changing anything based on you being in practice mode".
- "Nothing goes to CurseForge until the addon is built, checked and overhauled. No text may make the guild sound weak."
- The name of the voice chat service (starts with "Disc") is forbidden by tests/test_foundation.py in .html, .js, .json, .md, .cjs, .css, .yml and .yaml files, except the invite link on mortals/index.html and knights/index.html and "Copy for (that name)" in addon/INSTALL.md. Lua files are not checked. That is why this file never writes the word.
- Use they/them for people whose pronouns are not stated. No model names in commits, PR text or code.

Look (the final look rules):
- Window 736 wide, never taller than 500. No red title bar; a soft crimson wash behind the emblem; a faint glow.
- Palette only: background 0D0C0B, panel 1C1916, control 25211C, faint divider 413326, border 82603C, text E8D9C1, muted C4B398, gold D8C5A7, crimson 6B0301, crimson muted 341210. Class colors on player names are allowed.
- One plain line under each title, at most 84 letters. The same three marks: check, plus, lock. A locked thing says how to open it.
- One crimson main button per screen, the others dark. Buttons uniform and lined up: page buttons 22 high, gaps of 4 in a row, same height and top edge in a row.
- "I only want the Modern SKin, I don't want any other skin". Fonts: "use Metamorphous and Alegreya Sans."
- CLEAN rules: nothing cut off, no text under or over a button, no label wraps unless the mockup shows it, no text shortened with dots, rows, cards and buttons line up, no unnecessary empty space, checked at the smallest (9) and largest (22) text size and scale 0.6 and 2.
- "If a mockup shows a control the addon has no function for, do not invent one. List it in your report and ask." "Simple mode, feature switches, the practice mode switch, and every customization option stay." Screen names stay. "How the addon works" must not change in look-only jobs.

The wow-addon-dev plugin (owner's words): "Use the wow-addon-dev plugin from JBurlison/WoWAddonAPIAgents for all addon work from now on. ... 1. Target WoW Forever only (the forever branch). Never use its Retail or Classic references. 2. Before you use any WoW API, event or widget call, look it up in the plugin's Forever API index. If it is not listed for Forever, or is marked restricted or secret, do not use it. 3. Tell me which Forever build its reference is from. If it is older than my client, treat anything new since then as unproven until I test it in game. 4. Run its static addon checks (validate-addon) on addon/UDLBlackLedger and fix anything real it finds. List what you fixed and what you chose to ignore, with a reason for each. 5. Use its UI composition, skinning and wow-ui-overhaul guidance when we get to the graphics pass. Match our existing look and themes. What not to do: 1. Do not run its install, packaging, CurseForge, webhook or release scripts. Keep using your own install with Rollback folders. 2. Do not add the plugin, its files or its settings to the guild repo. 3. Do not use Witchcraft or UIForever. If its testing workflow asks which one, the answer is neither. I test in game myself. 4. Do not copy code from it or from ElvUI. Write our own. 5. Our project rules win wherever the plugin says something different."

## 10. Game facts not to guess

- Client: WoW: Forever, build 1.60.1.71542 on the owner's PC. The plugin's Forever reference is pinned to build 1.60.1.71427, interface 16001. Anything newer than the pin is unproven until the owner tests it.
- NOT listed for Forever, do not use: GetInventoryItemLink, HandleModifiedItemClick, DressUpItemLink.
- Restricted, do not use: C_Map.OpenWorldMap, SECURE_TRANSFER_*, SetPropagateMouseMotion.
- Never call RetrieveCorpse, C_PartyInfo.SetLootMethod, TakeTaxiNode, and never send mail.
- Never overwrite fields of game tables such as C_Timer (taint).
- No combat log at all. Health, power and auras are secret in combat: code guards secret values on purpose (0.125.1).
- Guild addon messages are held while inside an instance: the addon queues and sends after leaving, and texts say so. Layers are hidden; the game reports no realm name: names are compared by short name (ns.shortName).
- Day and week turns: daily limits turn at 00:00 UTC; the Wraith night key turns at 06:00 local clock; several weeks reset on different days (owner chose to leave them and name the day on each screen, answer 274).
- Records dated before 12 December 2026 may be imported without seals (ns.unsealedImportAllowed); this is an open question to the owner (Decide 307).
- Nothing from 0.191.0 to 0.267.0 has been run in the real game. All testing is a simulated game in tests/addon.

## 11. Known faults, failing tests, and what only the owner can check

- 0.267.0 has not passed the whole test set (section 5a and the last section).
- Known harmless lines in a soft run: "@863" and two "@1017". Known validate-addon notes: 7 about Emblem64.
- When a test block is run alone some lines fail that pass in a whole run (for example "@18275", "@14975", a stop at panel.lua:9523 from WarRecord.lua:302): they depend on earlier blocks. Judge only whole runs, or compare with the base.
- No test is skipped or disabled by me. Rule: never skip, disable or delete a test to get a pass. If a change makes an old test wrong, change the test and say so in the PR.
- Unfixed findings: section 6 item 4 and the "not fixed" parts of the helper reports.
- Only the owner can check: everything in the spreadsheet tab "Test in game" (over 1000 checks, grouped in sessions: 1 Alone, 2 Practice mode, 4 With Inner Council and others). Above all: that the addon loads on the real client without errors or taint, real guild messages between two players, kills and death recap, behaviour inside instances, real fonts and widths, the real clock for reset texts.

## 12. Owner decisions and state that are not in the repo

The spreadsheet. The owner keeps a workbook in Claude Docs (not Google). In the cloud I reached it with the Claude Docs tools: node id bfb7be62-165e in project Shaijopw3ZZHJc76ja5hLT, engine "workbook", last revision I wrote 2202. Your session may not have that tool; if not, ask the owner how they want rows added. A separate chat session reviews PRs and keeps the sheet for the owner.
- Tab "Decide": columns A number, B Topic, C What I need from you, D Your answer (OWNER ONLY, a dropdown), E My pick, F Why it matters, G Status. Row = number + 1. Never fill D.
- Tab "Test in game": grouped into sessions (column B) with a purple header row each. Owner's rule: "Add new checks inside the right session's rows with a Result dropdown, start Forever checks with "Forever check:", leave column H (old #) blank, and don't add rows at the bottom." Never fill Result (E) or Notes (F). Result options: Works, Problem, Could not test. Session 1 "1. Alone" is rows 3 to 521, session 2 "2. Practice mode" rows 523 to 679, session 4 header at row 680. Next check number: 1051. Rows for 0.267.0 are not added yet.

Owner's answers of 28 December 2026 (Decide 268 to 293), word for word from column D:
268 Build a net (screen says it could not be drawn and how to mend it). 269 Show me the question again (done: it is row 294). 270 Show the sender's name before the text. 271 Refuse it from a Recruit, as a deed petition is. 272 Refuse a plan whose rank is not the sender's roster rank. 273 Fix it to 06:00 on those days too. 274 Leave the weeks, name the reset day on each screen. 275 Keep the hour, say it in the text. 276 Leave it. 277 Simple mode keeps the Handbook and the Guild Map open. 278 Hide a tab that has no screen for you. 279 Keep them. 280 Seals first in the list and as the Home next step, with a count. 281 Move both to Order. 282 Send evidence first and crimson, the rest under More. 283 Draft a line for each, I correct them (Codex job 05). 284 Capital letters everywhere: Kill on Sight, Call to Arms, Guild Map (Codex job 04). 285 The rank reads Officer on every screen. 286 One format everywhere, such as 28 Dec (Codex job 06). 287 A recovered approval counts only if the Arch Lich's own addon sends it too. 288 Take Officer facts in a catch-up only from an Officer. 289 Hold each amount to the choices the screen offers. 290 Cap a member's week at what the daily limits allow. 291 Flag a first report above a sane top for Inner Council. 292 Show a title only if the mark was heard as earned. 293 Close all three.
Built and in 0.267.0: 270 to 273. Built by helpers, unmerged: 268, 274, 275, 277, 278, 281, 282, 285, 287 to 291, 293. Needs the owner again: 292.

Waiting for the owner on Decide: 294 (a late stakes question shown again), 295 to 300 (from Codex job 01, new member), 301 to 304 (from Codex job 02, play screens), 305 (a Kill on Sight name said to be added by a Knight in a catch-up), 306 (name length on Member Record and Mentor Evaluation), 307 (a typed approved Path with an old date loads without seals), 308 (about 12 "once a day" texts name no hour), 309 (days named on the Oath suggestion and the Draft), 310 (two crimson buttons on Deed evidence), 311 (Seals count shown to Inner Council with no seat).
NOT yet on the sheet, put them there (next number 312, row 313): from m2: old stored amounts outside the choices; no week top when the daily limit is 0; ties at the cap for the Oracle; the Souls top number and who sees "Check"; what to do about 292. From m3: Bone Deck in a place with no boss list; two friends who wait outside; escort friends who group and wait; the minimum numbers (3 minutes, 1 minute per boss). From m6: may anyone end a Blood Moon early. Each has choices in the helper's REPORT.md.

Codex. The owner brought in Codex as a second worker. I made a shared folder on the PC: F:\UndeadLords\Black-Ledger, with AGENTS.md (rules), Paste-Into-Codex.md, Shared\Codex-Briefing.md, Shared\Claude-Notes.md (12 jobs: FIND jobs 01, 02, 03, 07 to 12; WRITE job 05; BUILD jobs 04 and 06), Shared\Codex-Notes.md, Shared\Jobs, Shared\Claims (Job-NN.txt with a DONE line), Shared\Findings (Job-NN.md, findings numbered F-JJ-NNN), Handoffs\Job-NN (REPORT.md, fix.diff, keep_test.lua), Scratch\Codex, and Repo (a clone at addon-0.265.0-fixes). Codex never pushes, opens PRs or installs; the Claude session runs the tests and merges. Jobs 01 and 02 are handled (their findings are on Decide as 295 to 304). The owner said: "pause the check ins with codex until I tell you to start it again". When told to start: read new Findings and Handoffs, verify, add Decide rows, apply BUILD diffs and test.

Other decisions not written in the repo:
- "I want every rank tested", "look for exploits and glitches", "misaligned ui elements", "things that may be confusing to players": the standing brief for test rounds.
- Dropped on purpose from tester fixes in 0.267.0: a refusal "The Blood Pact walk is for the open world only" (it broke existing walks) and a move of Settings "Reset this page" (an old test requires it at the same place on every page).
- Install question left open: I asked "Install 0.266.0 to the game folder now, or wait for 0.267.0?" and got no answer.

## Final test state of commit 6a6a91d

The last soft run of the whole tests/addon/panel.lua on the files of commit 6a6a91d ended "EXIT 0" with no failure line other than the three known ones ("@863", two "@1017"). So every check in panel.lua passes on this commit.
NOT run on this commit: the node suites (addon.test.cjs, addon-courier.test.cjs and the others), budget.lua, eight.lua, simulate.lua, validate-addon. tests/test_foundation.py and the Python unittest discover both ended OK. Run section 7 in full before you publish.
On the branch addon-0.268.0-parked the word that test_foundation forbids was replaced by "the-voice-chat-service" in one helper report so that the Python tests pass there too.
