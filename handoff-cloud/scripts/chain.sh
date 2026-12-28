# chain.sh V...: the long suite for each version in turn (the 1860 run in flight is waited for first)
SP=/tmp/claude-0/s/216467248312/scratchpad
waitc() { for i in $(seq 1 400); do grep -q "^EXIT" $SP/courier$1.out 2>/dev/null && return; sleep 5; done; }
addon() { grep -q "^# pass" $SP/f$1.txt || (cd $SP/runcopy$1 && timeout 900 node --test tests/addon.test.cjs | grep -E '^# (pass|fail)' >> $SP/f$1.txt); }
[ -z "$FIRST" ] || { waitc 1860; echo "1860 $(grep ^EXIT $SP/courier1860.out)" >> $SP/chain.log; }
for V in "$@"; do T=$V ROOT=$SP/w$V bash $SP/full2.sh > $SP/f$V.txt 2>&1; waitc $V; addon $V; echo "$V $(grep ^EXIT $SP/courier$V.out) $(grep -c '^# pass 1[0-9]\|^OK' $SP/f$V.txt)" >> $SP/chain.log; done; echo "lane done" >> $SP/chain.log
