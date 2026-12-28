# soft9.sh TREE [FROM TO]: panel.lua on Modern, every failure listed. The tree is copied so it can be edited meanwhile.
SP=/tmp/claude-0/s/216467248312/scratchpad; T=$1; export FROM=$2 TO=$3; W=$SP/$T; R=$SP/run_${T}${TAG}; rm -rf $R; mkdir -p $R; cp -r $W/{addon,tests,handbook,docs,tools,companion*} $R 2>/dev/null; cd $R
python3 - <<'P'
import re
s=open('tests/addon/panel.lua',encoding='utf8').read()
import os
a,b=os.environ.get('FROM'),os.environ.get('TO')
if a:
    a,b=int(a),int(b); L=s.split('\n')
    # whole blocks only: both ends move out to the edge of the block they stand in
    k=0
    while k<len(L):
        if re.match(r'(do|if|for|while|local function|function)\b',L[k]) and not re.search(r'\bend\)?(\s*--.*)?$',L[k]):
            e=next((q for q in range(k+1,len(L)) if re.match(r'end\b',L[q])),k)
            if k<a-1<=e: a=k+1
            if k<=b-1<e: b=e+1
            k=e
        k+=1
    # the 'do' blocks outside the range are left out; every other line stays, as later blocks use what it made
    k=0
    while k<len(L):
        if L[k]=='do':
            e=next(q for q in range(k+1,len(L)) if L[q]=='end')
            if e<a-1 or k>b-1:
                for q in range(k,e+1): L[q]=''
            k=e
        k+=1
    s='\n'.join(L)
i=s.index('local function check('); j=s.index('\nend',i)+4
s=s[:i]+'local function check(c, m) if not c then io.write("SOFTFAIL: ", tostring(m), " @", debug.getinfo(2,"l").currentline, "\\n"); io.flush() end end'+'\n'*(s[i:j].count('\n'))+s[j:]
import re,subprocess,os
if os.environ.get('WRAP','1')=='1':
    L=s.split('\n'); start=next((i for i,x in enumerate(L) if 'reference:SetText("BL-VIGIL-PATH")' in x),452)
    out=0; i=start
    while i<len(L):
        if L[i]=='do':
            j=next(k for k in range(i+1,len(L)) if L[k]=='end')
            body='\n'.join(L[i+1:j])
            a,b=L[i],L[j]
            L[i]='SOFTLY(%d, function()'%(i+1); L[j]='end)'
            i=j
        i+=1
    st=next(i for i,x in enumerate(L) if x.startswith('SlashCmdList = nil'))
    for k in range(st+1,len(L)):
        x=L[k]
        if x and re.match(r'[A-Za-z_][\w.]*(\.[\w]+)*(\[[^]]*\]|[.\w])*(\(| = )',x) and not re.match(r'(local|if|for|while|function|return|end|SOFTLY|repeat|until)\b',x) and x.count('(')==x.count(')') and x.count('{')==x.count('}') and not x.rstrip().endswith((',','and','or','(')) and not re.search(r'\bfunction\b',x) and not L[k+1].lstrip().startswith(('and ','or ','..','"')):
            L[k]='SOFTLY(%d, function() %s end)'%(k+1,x.split(' --')[0] if ' --' in x and '"' not in x.split(' --')[1] else x) if ' --' not in x else x
    L=[re.sub(r'^        error\("FAILED: (.*), 2\)$',r'        io.write("SOFTERR: missing \1 .. " @" .. debug.getinfo(3,"l").currentline .. "\\n") io.flush() return STUB()',x) for x in L]
    s='function STUB() local t={text="",shown=false,scripts=setmetatable({},{__index=function() return function() end end})} return setmetatable(t,{__index=function() return function() return nil end end}) end function SOFTLY(n, f) local ok, e = pcall(f) if not ok then io.write("SOFTERR: block ", n, " ", tostring(e), "\\n") io.flush() end end '+'\n'.join(L)
open('tests/addon/panel.lua','w',encoding='utf8').write(s)
P
SKIN=${SKIN-Modern} lua5.1 tests/addon/panel.lua > $SP/soft_${T}${TAG}.out 2>&1; echo "EXIT $?" >> $SP/soft_${T}${TAG}.out
