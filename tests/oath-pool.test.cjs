'use strict';
// The Sworn Oath pool (handbook/proposals/sworn-oaths-pool.json): proposed Oaths reach the catalog only once approved.
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
const {execFileSync}=require('node:child_process');
const bone=require('../editions/bone-tree.js');

const pool=JSON.parse(fs.readFileSync('handbook/proposals/sworn-oaths-pool.json','utf8'));
const data=JSON.parse(fs.readFileSync('editions/data.json','utf8'));
const poolIds=new Set(pool.oaths.map(o=>o.id));
const handbook=data.quests.filter(q=>!poolIds.has(q.id));
const KINDS=['Legacy','Roleplay','PvP','PvE','Reconnaissance','Guild service','Logistics'];
const FAVOR={Initiate:[5,10,15],Squire:[10,15,20,25,30]};

test('The pool is well formed',()=>{
 assert.equal(pool.schema,'udl.oath-pool');
 assert.equal(poolIds.size,pool.oaths.length,'pool ids are unique');
 for(const o of pool.oaths){
  assert.match(o.id,o.rank==='Initiate'?/^UDL-IE-\d{4}$/:/^UDL-SE-\d{4}$/);
  assert.ok(!handbook.some(q=>q.id===o.id),o.id+' is not a handbook quest id');
  assert.ok(['Proposed','Approved','Rejected'].includes(o.status),o.id+' status');
  assert.equal(o.type,'Elective');
  assert.ok(KINDS.includes(o.activity),o.id+' kind of deed');
  assert.ok(FAVOR[o.rank].includes(o.favor),o.id+' Favor fits its rank');
  assert.ok(o.objectives.length>=3&&o.objectives.length<=5,o.id+' has 3 to 5 objectives');
  for(const text of [o.name,o.lore,o.evidenceGuidance,...o.objectives]){
   assert.ok(typeof text==='string'&&text.trim(),o.id+' text');
   assert.doesNotMatch(text,/[;—–·→…]/,o.id+' uses plain punctuation');
  }
 }
});

test('Every Oath name and objective is its own',()=>{
 const names=[...handbook.map(q=>q.name),...pool.oaths.map(o=>o.name)];
 const pooled=new Set(pool.oaths.map(o=>o.name));
 for(const n of pooled)assert.equal(names.filter(x=>x===n).length,1,'"'+n+'" is used once');
 const objectives=[...handbook.flatMap(q=>q.objectives||[]),...pool.oaths.flatMap(o=>o.objectives)].map(x=>x.toLowerCase());
 for(const x of pool.oaths.flatMap(o=>o.objectives))assert.equal(objectives.filter(y=>y===x.toLowerCase()).length,1,'"'+x+'" is used once');
});

test('Evidence asks only for what the Black Ledger can show',()=>{
 // The keywords the addon matches to attach game log entries (Observer.lua KINDS).
 const lua=fs.readFileSync('addon/UDLBlackLedger/Observer.lua','utf8');
 const kinds=[...lua.slice(lua.indexOf('local KINDS'),lua.indexOf('function ns.logKindsFor')).matchAll(/\{"([^"]+)", "([^"]+)"\}/g)].map(m=>m[1]);
 assert.ok(kinds.length>10);
 for(const o of pool.oaths){
  const e=o.evidenceGuidance;
  if(e.startsWith('Game log:')){
   const text=(o.objectives.join(' ')+' '+e).toLowerCase();
   assert.ok(kinds.some(k=>text.includes(k)),o.id+' promises a game log the addon can attach');
  }
  assert.doesNotMatch(e,/chat log|event record|other guild's representative/i,o.id+' names only Black Ledger evidence');
  if(/dungeon|raid|boss|Defeat /i.test(o.objectives.join(' '))&&o.activity==='PvE')assert.match(e,/^Game log:/,o.id+' uses the game log for its dungeon or raid');
 }
});

test('Only approved Oaths are in the catalog, and the build is current',()=>{
 for(const o of pool.oaths)assert.equal(data.quests.some(q=>q.id===o.id),o.status==='Approved',o.id+' is in the catalog only if approved');
 execFileSync('python3',['tools/build-oath-pool.py','--check'],{stdio:'pipe'});
});

test('With every Oath approved, the catalog still holds and the tree has room in every branch',()=>{
 const all=[...handbook,...pool.oaths.map(o=>({...o,body:o.objectives.join(' '),verification:'Inner Council',status:'Approved'}))];
 const ctx=vm.createContext({});
 for(const f of ['rank-rules.js','catalog.js'])vm.runInContext(fs.readFileSync('editions/'+f,'utf8'),ctx);
 vm.runInContext('UDLCatalog.validate',ctx)({...data,quests:all});
 for(const rank of ['Initiate','Squire']){
  for(const kind of KINDS)assert.ok(all.filter(q=>q.rank===rank&&q.type==='Elective'&&q.activity===kind).length>=10,rank+' '+kind+' has at least 10 Oaths');
  for(const branch of [0,1,2]){
   const rows=bone.rows(all,rank,branch);
   const every=all.filter(q=>q.rank===rank&&q.type==='Elective'&&bone.branchOf(q.activity)===branch).map(q=>q.id);
   for(const favor of rows)assert.ok(bone.rowOpen(all,rank,branch,favor,every),rank+' '+bone.BRANCHES[branch].name+' '+favor+' Favor row can be reached');
  }
 }
});
