# Job 20: fix the test helper's scan, then automate testing during play

You build all of this. The owner's request is claude/Job-20-Brief.md. This file adds order, what I checked and my limits. Start after the 0.278.0 pull request (474) is merged and only when the owner says so in your chat. N-77 stays in force: no install, nothing in the game folder. The real report never goes on a branch.

## Fix this first: the panel files cannot ask the game for a map position
Found with the owner in the real game on December 29. `/blackledger check` printed nothing. Run inside pcall it said:
`PanelShared.lua:6725: unable to find mixin or metatable (Vector2DMixin)`

Cause, proved in the owner's game with one function run three ways. Normal environment: a position. An environment that only reaches _G through __index: the same error. That environment with Vector2DMixin set in it: a position. So the game looks for the mixin in the environment of the function that calls it, and does not follow the metatable. The panel files run in ns.panelEnv, which has no Vector2DMixin of its own. Map.lua runs in the normal environment, so shared positions should still work.

I made the stand-in game refuse in the same way. Results on main:
- G.check throws, so D3 and every D20000 line are missing. Claimed Grounds is the only screen that breaks. Both match the owner's report.
- These once a second jobs stop at the same place: groundsTick (PanelPvP.lua:2286), and through G.myMapSpot (PanelPvP.lua:776) tpTick, battleTick and gtTick. groundsTick also counts minutes on a ground, closes the week and the season and runs fightTick. All of that stops with it.
- With Vector2DMixin set directly in ns.panelEnv, everything above works again.

What to do:
1. Ask for positions through one helper in a file that runs in the normal environment. Send every panel call through it: GetPlayerMapPosition, GetWorldPosFromMapPos, GetMapPosFromWorldPos, GetCorpseMapPosition, GetUserWaypoint, and CreateFromCoordinates.
2. Look for other game functions the panel files call that hand back an object with methods, such as colors, item locations and player locations. They can fail in the same way.
3. G.myMapSpot has about 30 callers, among them deaths, gank marks, tags, taunts and battles. Say which of them lost records or answers because of this, and put that in the change log in plain words.
4. A failed position must give nil and never stop the rest of a job, a screen or the check.
5. Make the stand-in game refuse in the same way for good, so the panel test fails on main.
6. A scan job that throws is hidden by pcall in G.scanTick. Keep a count for each job, with its safe line code, and show it in the check and in the helper's report.
Do not make up for past weeks, minutes or seasons. That is for the owner to decide.

## What I checked on 0.276.0 and main
I read the report with tools/read-test-results.py. Its numbers match the brief: 168 attempts not skipped, 137 flagged, 51 unavailable, 2 media failed.

1. **No D3 and no D20000 lines.** Both reads run G.check inside one pcall in G.helperRead (PanelShared.lua). When it throws, "screen" returns a reason but "diagnostics" and "lines" return nothing. The screens were read in the same run, so the hook, the book copy and the combat check worked. The likely fault is an error inside G.check, or inside the parsing after it for each. Solved, see the first section. Before that I took away 63 of its game functions one at a time, and only GetBuildInfo, C_Map.GetPlayerMapPosition and IsInInstance break it. Do not trust that as the cause. Give each part of G.check its own guard, so one bad line costs one line, and return a stage and reason code.
2. **Claimed Grounds, -2 at all sizes.** Three different things share -2: a draw error (G.netBad), a changed screen, and no geometry. Give each its own code. It is a draw error, see the first section. The stand-in game has no geometry here and gives -2 for every screen, so it cannot tell. A draw error during a scan is kept in G.drawFaults, which the helper never reports. Report a safe code for the function and line, never the text.
3. **Drawing that waits.** G.helperRead replaces C_Timer with functions that do nothing while it measures. If Job 19 finishes a screen over later frames, the helper would measure a half drawn screen. Finish that drawing at once while G.measuring is set, and add a test for it.
4. **Text warnings.** The walk covers a whole scrolling page and counts a label when any of three tests is true. The width test compares GetStringWidth with the label's room, which is not proof that a wrapped label is cut. Prefer IsTruncated where the game has it, keep each reason apart and count a label once. Words and names is the test case. Do not change a layout until the detector is proved on good and broken examples.
5. **Fonts.** Cinzel-SemiBold.ttf and CrimsonPro-Regular.ttf are in the repository with sensible sizes and read as valid TrueType. The cause is not known. Try SetFont again a moment later, and read back GetFont, before calling it a failure. If they really fail, the Website font option must fall back to a font that works, and say so.

## Order
- **Stage A, version 0.279.0:** the section "First fix the reliability of the helper" in the brief, all five points, with the actual text size measured once too. One pull request.
- **Stage B:** the coverage table for all 253 checks, as codex/Job-20-Coverage.md on this branch, with the columns the brief names. Start from codex/Job-17-Map.md. No code. I review it before Stage C.
- **Stage C, one version for each group:** automation in the order of the brief's table, highest value first. One pull request each.
- **Stage D:** the short play session for the owner.

## Limits
- Everything in the brief's "Protect gameplay and reports" section. The helper stays at 2000 KB at most and out of the guild release.
- A pass needs its own proof. If a part needs eyes or ears, keep the check open and ask only about that part.
- While recording, no work each frame, and no full scans. Add the helper's recording to budget.lua with a crowd of 40 enemies.
- Old reports must still read. Use made-up data for every test file.
- Add rows for the sheet to codex/Test-in-game-rows.md as before. Do not add a row for anything the helper itself decides.
