# pub.sh V BRANCH BASE "title": push my branch and open its PR, only when the long suite passed on this very commit
SP=/tmp/claude-0/s/216467248312/scratchpad; cd $SP/w$1 || exit 1
grep -q "^EXIT 0" $SP/courier$1.out && grep -q "^# pass 1[0-9]" $SP/f$1.txt && grep -q "^OK" $SP/f$1.txt || { echo "NOT PASSED"; exit 1; }
grep -hqE "^# fail [1-9]" $SP/f$1.txt $SP/courier$1.out && { echo "A CHECK FAILED"; exit 1; }
diff -rq --exclude=.git --exclude=node_modules $SP/runcopy$1 . | grep -v "Only in" | head -3 | grep . && { echo "COPY DIFFERS"; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "NOT CLEAN"; git status --short | head; exit 1; }
for i in 1 2 3 4; do git push -q -u origin $2 2>&1 | grep -i "error\|reject"; [ "$(git ls-remote origin $2 | cut -c1-40)" = "$(git rev-parse HEAD)" ] && break; sleep $((i*3)); done
echo "$1 $(git rev-parse HEAD)"
gh api repos/ViciousRumor/UDL-Path-of-Mortal-Ascension./pulls -f title="$4" -f head=$2 -f base=$3 -F body=@$SP/pr$1.md --jq '.html_url'
