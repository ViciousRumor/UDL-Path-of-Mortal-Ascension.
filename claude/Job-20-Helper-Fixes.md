# Replaced
Use claude/Job-20-Test-Helper.md. The first section of the old file, the map position fault, is kept below because Job 21 needs it.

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

