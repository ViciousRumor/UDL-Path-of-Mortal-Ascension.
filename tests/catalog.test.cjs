const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const ctx=vm.createContext({});
for(const f of ['rank-rules.js','catalog.js'])vm.runInContext(fs.readFileSync('editions/'+f,'utf8'),ctx);
const validate=vm.runInContext('UDLCatalog.validate',ctx);
const fresh=()=>JSON.parse(fs.readFileSync('editions/data.json','utf8'));
test('published catalog validates',()=>assert.equal(validate(fresh()).quests.length,148));
for(const [name,mutate] of [
 ['duplicate ID',d=>d.quests.push({...d.quests[0]})],
 ['negative Favor',d=>d.quests[0].favor=-1],
 ['fractional Favor',d=>d.quests[0].favor=1.5],
 ['changed mandatory total',d=>d.quests[0].favor++],
 ['invalid rank',d=>d.quests[0].rank='Knight'],
 ['invalid type',d=>d.quests[0].type='Unknown'],
 ['missing stage quest',d=>d.stages.Initiate[0][1].pop()],
 ['duplicate stage quest',d=>d.stages.Initiate[0][1].push(1)],
 ['out of range stage',d=>d.stages.Squire[0][1].push(99)]
])test('reject '+name,()=>{const d=fresh();mutate(d);assert.throws(()=>validate(d))});

test('approved rank thresholds remain fixed independently of catalog validation',()=>{
 const rules=JSON.parse(vm.runInContext('JSON.stringify(UDLRankRules)',ctx));
 for(const [rank,expected] of Object.entries({Recruit:[0,0,0,0,0,0,0],Initiate:[30,0,13,150,30,0,180],Squire:[0,3,15,320,80,100,500]})){
  const x=rules[rank];assert.deepEqual([x.days,x.months,x.mandatoryCount,x.mandatoryFavor,x.electiveFavor,x.epicFavor,x.totalFavor],expected);
  assert.equal(x.mandatoryFavor+x.electiveFavor+x.epicFavor,x.totalFavor);
 }
});
test('all editions retain approved Mentor authority and multiple Squire policy',()=>{
 for(const path of ['index.html','mortals/index.html','knights/index.html']){
  const html=fs.readFileSync(path,'utf8');
  assert.match(html,/A Knight may mentor multiple Squires simultaneously/);
  assert.match(html,/Inner Council retains exclusive Mentor assignment and reassignment authority/);
  assert.doesNotMatch(html,/The Inner Council/);
  assert.match(html,/editions\/unified\.css\?v=13/);
 }
});

test('official archive name is consistent across editions',()=>{
 for(const path of ['index.html','mortals/index.html','knights/index.html']){
  const html=fs.readFileSync(path,'utf8');assert.match(html,/The Sovereign Archive/);assert.doesNotMatch(html,/\bSacred Archive\b/i);
 }
});
