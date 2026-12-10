const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const ctx=vm.createContext({});
for(const f of ['rank-rules.js','catalog.js'])vm.runInContext(fs.readFileSync('editions/'+f,'utf8'),ctx);
const validate=vm.runInContext('UDLCatalog.validate',ctx);
const fresh=()=>JSON.parse(fs.readFileSync('editions/data.json','utf8'));
test('published catalog validates',()=>assert.equal(validate(fresh()).quests.length,148));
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
 for(const path of ['index.html','mortals/index.html','knights/index.html']){
  const html=fs.readFileSync(path,'utf8');
  assert.match(html,/A Knight may mentor multiple Squires simultaneously/);
  assert.match(html,/Inner Council retains exclusive Mentor assignment and reassignment authority/);
  assert.doesNotMatch(html,/The Inner Council/);
  assert.match(html,/editions\/unified\.css\?v=18/);
 }
});

test('official archive name is consistent across editions',()=>{
 for(const path of ['index.html','mortals/index.html','knights/index.html']){
  const html=fs.readFileSync(path,'utf8');assert.match(html,/The Sovereign Archive/);assert.doesNotMatch(html,/\bSacred Archive\b/i);
 }
});

const {legacyTrees,legacyValid}=require('../editions/legacy-planner.js');
test('Legacy planner has 21 perks and enforces allocation limits',()=>{assert.equal(legacyTrees.flatMap(t=>t[1]).length,21);assert.equal(legacyValid({}),true);assert.equal(legacyValid({'Working Overtime':6}),false);assert.equal(legacyValid({'Working Overtime':5,'Bountiful Harvest':5,'Master Chef':5,'Bartering':2}),false);assert.equal(legacyValid({'Unknown':1}),false);assert.equal(legacyValid({'Working Overtime':-1}),false);});
test('Legacy planner enforces tier and named prerequisites',()=>{assert.equal(legacyValid({'Talented':1}),false);assert.equal(legacyValid({'Thrill of Adventure':5,'Talented':1}),false);assert.equal(legacyValid({'Well Rested':5,'Talented':1}),true);assert.equal(legacyValid({'Well Rested':4,'Talented':1}),false);});
test('Mortal sections follow approved order and native planners remain suspended',()=>{const html=fs.readFileSync('mortals/index.html','utf8');const sections=[...html.matchAll(/<section id="section-([1-4])"[^>]*><div class="section-banner"><span>[^<]+<\/span><strong>([^<]+)<\/strong>/g)];assert.deepEqual(sections.map(m=>m[2]),['Welcome to The Undead Lords','Getting Started','Rank Requirements','Quest Progress Report']);assert.doesNotMatch(html,/id="native-(legacy|class-talents)"/);assert.doesNotMatch(html,/<script[^>]+(?:legacy-planner|forever-talent-engine|forever-talent-ui)\.js/);assert.match(html,/id="legacy-challenges"/);assert.match(html,/https:\/\/theforeverera\.com\/en\/talents\//);assert.match(html,/https:\/\/zephras\.com\/forever\/enUS\/talents\/legacy\//);});
