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
