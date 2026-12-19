const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const ctx=vm.createContext({});
for(const f of ['rank-rules.js','catalog.js'])vm.runInContext(fs.readFileSync('editions/'+f,'utf8'),ctx);
const validate=vm.runInContext('UDLCatalog.validate',ctx);
const fresh=()=>JSON.parse(fs.readFileSync('editions/data.json','utf8'));
// 148 handbook quests, plus each Sworn Oath the owner has approved from the Oath pool.
const approvedOaths=JSON.parse(fs.readFileSync('handbook/proposals/sworn-oaths-pool.json','utf8')).oaths.filter(o=>o.status==='Approved').length;
// The approved Mandatory pool quests and the last Initiate step joined the catalog with the pick-15 planner.
const mpool=JSON.parse(fs.readFileSync('handbook/proposals/mandatory-pool.json','utf8'));
const approvedMandatory=mpool.quests.filter(q=>q.status==='Approved').length+(mpool.finalStep&&mpool.finalStep.status==='Approved'?1:0);
// Pool quests removed after they went live stay as retired, so Paths already approved keep them.
const retiredPool=fresh().quests.filter(q=>q.pool&&q.retired).length;
// The approved Epic Quests from the Epic pool.
const approvedEpics=JSON.parse(fs.readFileSync('handbook/proposals/epic-pool.json','utf8')).epics.filter(e=>e.status==='Approved').length;
test('published catalog validates',()=>assert.equal(validate(fresh()).quests.length,148+approvedOaths+approvedMandatory+retiredPool+approvedEpics));
test('Squire Order titles follow completed quest counts rather than Favor',()=>{
 const standings=vm.runInContext('UDLCatalog.squireOrderStandings',ctx);
 const orderFor=vm.runInContext('UDLCatalog.sacredOrder',ctx);
 const {quests}=fresh();
 const entries=[
  {id:'A',quest:'UDL-E-0001'},
  {id:'B',quest:'UDL-S-0008'},
  {id:'C',quest:'UDL-SE-0031'},
  {id:'C',quest:'UDL-SE-0031'},
  {id:'D',quest:'UDL-S-0001'}
 ];
 const history={rank:'Squire',entries};
 assert.equal(standings(history,quests).title,'The Eyes of Myrkul');
 assert.equal(standings(history,quests).counts.get('The Eyes of Myrkul'),2);
 assert.equal(standings(history,quests).counts.get('The Reapers'),1);
 assert.equal(standings({...history,entries:entries.slice(0,2)},quests).title,null);
 assert.equal(standings({...history,rank:'Initiate'},quests).leaders.length,0);
 assert.equal(standings(null,quests).title,null);
 assert.equal(orderFor(quests.find(q=>q.id==='UDL-S-0005')),'The Black Sentinels');
 assert.equal(orderFor(quests.find(q=>q.id==='UDL-E-0004')),'The Eyes of Myrkul');
 assert.equal(orderFor(quests.find(q=>q.id==='UDL-C-0030')),'The Eyes of Myrkul');
});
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
 for(const path of ['leadership/index.html','mortals/index.html','knights/index.html']){
  const html=fs.readFileSync(path,'utf8');
  assert.match(html,/A Knight may mentor multiple Squires simultaneously/);
  assert.match(html,/Inner Council retains exclusive Mentor assignment and reassignment authority/);
  assert.doesNotMatch(html,/The Inner Council/);
  assert.match(html,/editions\/unified\.css\?v=20/);
 }
});

test('official archive name is consistent across editions',()=>{
 for(const path of ['leadership/index.html','mortals/index.html','knights/index.html']){
  const html=fs.readFileSync(path,'utf8');assert.match(html,/The Sovereign Archive/);assert.doesNotMatch(html,/\bSacred Archive\b/i);
 }
});

test('Mortal sections follow approved order and native planners remain suspended',()=>{const html=fs.readFileSync('mortals/index.html','utf8');const sections=[...html.matchAll(/<section id="section-([1-4])"[^>]*><div class="section-banner">(?:<span>[^<]+<\/span><strong>([^<]+)<\/strong>|<h2>([^<]+)<\/h2>)/g)];assert.deepEqual(sections.map(m=>m[2]??m[3]),['Welcome to The Undead Lords','Getting Started','Rank Requirements','Quest Progress Report']);assert.doesNotMatch(html,/id="native-(legacy|class-talents)"/);assert.doesNotMatch(html,/<script[^>]+(?:legacy-planner|forever-talent-engine|forever-talent-ui)\.js/);assert.doesNotMatch(html,/character-tools|legacy-challenges|Legacy Talent Calculator|How to earn all Legacy Talent Points/i);});
