# The full run on a copy of the working tree, so the tree can be read and edited meanwhile.
SP=/tmp/claude-0/s/216467248312/scratchpad; ROOT=${ROOT:-/home/user/UDL-Path-of-Mortal-Ascension.}; T=${T:-}; R=$SP/runcopy$T; cd $ROOT
rm -rf $R; mkdir -p $R; git ls-files -z | xargs -0 cp --parents -t $R; rm -f $SP/panel.out $SP/courier$T.out; cd $R
for f in addon/UDLBlackLedger/*.lua tests/addon/*.lua; do luac5.1 -p $f || echo BAD $f; done; rm -f luac.out
# The panel run is one of the courier suite's tests, so it runs once. With SOFT=1 it lists every failure instead.
if [ -n "$SOFT" ]; then
python3 - <<'P'
import re
s=open('tests/addon/panel.lua',encoding='utf8').read()
i=s.index('local function check('); j=s.index('\nend',i)+4
s=s[:i]+'local function check(c, m) if not c then io.write("SOFTFAIL: ", tostring(m), " @", debug.getinfo(2,"l").currentline, "\\n"); io.flush() end end'+'\n'*(s[i:j].count('\n'))+s[j:]
import subprocess
L=s.split('\n'); B=[]; st=None
for n,l in enumerate(L):
    if re.match(r'do( *--.*)?$',l): st=n
    elif l=='end' and st is not None: B.append((st,n)); st=None
def out(skip):
    M=L[:]
    for a,b in B:
        if a in skip: continue
        M[a]='do local ok__, e__ = pcall(function()'; M[b]='end) if not ok__ then io.write("SOFTFAIL: stopped: ", tostring(e__), "\\n"); io.flush() end end'
    open('tests/addon/panelsoft.lua','w',encoding='utf8').write('\n'.join(M))
skip=set(); out(skip)
while True:
    r=subprocess.run(['luac5.1','-p','tests/addon/panelsoft.lua'],capture_output=True,text=True).stderr
    m=re.search(r'panelsoft.lua:(\d+):',r)
    if not r or not m: break
    m=re.search(r'function at line (\d+)',r) or m
    n=int(m[1])-1; c=[a for a,b in B if a<=n<=b and a not in skip]
    if not c: break
    skip.add(c[0]); out(skip)
print('blocks',len(B),'not wrapped',len(skip),r[:200])
P
(date +%s > $SP/t0$T; timeout 1500 lua5.1 tests/addon/panelsoft.lua > $SP/soft$T.out 2>&1; echo EXIT $? $(( $(date +%s) - $(cat $SP/t0$T) ))s >> $SP/soft$T.out) > /dev/null 2>&1 &
exit 0
fi
[ -n "$NOCOURIER" ] || (timeout 1500 node --test tests/addon-courier.test.cjs > $SP/courier$T.out 2>&1; echo EXIT $? >> $SP/courier$T.out) > /dev/null 2>&1 &
mkdir -p /tmp/simout$T
lua5.1 tests/addon/simulate.lua /tmp/simout$T 2>&1 | tail -1 > $SP/o1$T & a=$!
timeout 110 node --test tests/addon.test.cjs | grep -E "^# (pass|fail)" > $SP/o2$T & b=$!
cd $ROOT
python3 -m unittest discover -s tests 2>&1 | tail -1 > $SP/o3$T & c=$!
ls tests/*.test.cjs | grep -v -e browser -e addon | xargs -P 3 -I{} sh -c 'r=$(timeout 100 node --test {} 2>&1 | grep -E "^# fail"); [ "$r" = "# fail 0" ] || echo "{}: $r"' > $SP/o4$T
wait $a $b $c; cat $SP/o1$T $SP/o2$T $SP/o3$T $SP/o4$T; echo others done
