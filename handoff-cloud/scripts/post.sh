# post.sh V : budget, eight tests, addon checks, all at once
cd $SP/runcopy$1; (lua5.1 tests/addon/budget.lua | tail -1) & for n in Vigil Morth Rumor; do (lua5.1 tests/addon/eight.lua $n | tail -1) & done
(node $SP/wowcheck/skills/wow-addon-development/scripts/validate-addon.mjs $SP/w$1/addon/UDLBlackLedger --target forever 2>&1 | grep -ci error; node $SP/wowcheck/skills/wow-addon-development/scripts/validate-addon.mjs $SP/w$1/addon/UDLBlackLedger --target forever 2>&1 | tail -4) & wait
