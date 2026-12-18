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
const mpool=JSON.parse(fs.readFileSync('handbook/proposals/mandatory-pool.json','utf8'));
const poolIds=new Set([...pool.oaths,...mpool.quests,mpool.finalStep].map(o=>o.id));
const handbook=data.quests.filter(q=>!poolIds.has(q.id));
// The handbook's own quests the owner rejected in the review. They leave the catalog when the pool goes live.
const rejected=new Set([...pool.handbookRejected,...mpool.handbookRejected]);
const kept=handbook.filter(q=>!rejected.has(q.id));
const BATTLEGROUNDS=/warsong|arathi|alterac|battleground/i;
const KINDS=['Legacy','Roleplay','PvP','PvE','Reconnaissance','Guild service','Logistics','Terror'];
const FAVOR={Initiate:[5,10,15],Squire:[10,15,20,25,30]};

test('The pool is well formed',()=>{
 assert.equal(pool.schema,'udl.oath-pool');
 assert.equal(poolIds.size,pool.oaths.length+mpool.quests.length+1,'pool ids are unique');
 assert.equal(mpool.finalStep.replaces,'UDL-I-0010','the last Initiate step takes the place of The Judgment of the Mortal');
 const removed=[...pool.removed,...mpool.removed].map(r=>r.id);
 assert.equal(new Set([...poolIds,...removed]).size,poolIds.size+removed.length,'a left out id is never reused');
 for(const id of rejected)assert.ok(handbook.some(q=>q.id===id),id+' is a handbook quest');
 for(const o of pool.oaths){
  assert.match(o.id,o.rank==='Initiate'?/^UDL-IE-\d{4}$/:/^UDL-SE-\d{4}$/);
  assert.ok(!handbook.some(q=>q.id===o.id),o.id+' is not a handbook quest id');
  assert.ok(['Proposed','Approved','Rejected','Retired'].includes(o.status),o.id+' status');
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

test('Every quest has its own name and its own defining step',()=>{
 // Plain shared steps (such as checking the Legacy Challenges window) read the same everywhere, which is clearer.
 // Every quest still has at least one step that no other quest has, and no two quests are the same.
 const proposed=[...pool.oaths,...mpool.quests];
 const all=[...handbook.filter(q=>q.type==='Elective'||q.type==='Mandatory'),...proposed];
 const names=all.map(q=>q.name),pooled=new Set(proposed.map(o=>o.name));
 for(const n of pooled)assert.equal(names.filter(x=>x===n).length,1,'"'+n+'" is used once');
 // Counted within each rank: a Squire runs every dungeon again with UDL, so a dungeon's Squire goal may read
 // like its Initiate goal (owner decision, December 17, 2026).
 const uses=new Map(),key=(q,o)=>q.rank+'|'+o.toLowerCase();
 for(const q of all)for(const o of new Set((q.objectives||[]).map(x=>key(q,x))))uses.set(o,(uses.get(o)||0)+1);
 for(const q of all)assert.ok((q.objectives||[]).some(o=>uses.get(key(q,o))===1),q.id+' has a step of its own');
 const sets=all.map(q=>q.rank+'|'+(q.objectives||[]).join('|').toLowerCase());
 assert.equal(new Set(sets).size,sets.length,'no two quests of one rank are the same');
});

test('Evidence asks only for what the Black Ledger can show',()=>{
 // The keywords the addon matches to attach game log entries (Observer.lua KINDS).
 const lua=fs.readFileSync('addon/UDLBlackLedger/Observer.lua','utf8');
 const kinds=[...lua.slice(lua.indexOf('local KINDS'),lua.indexOf('function ns.logKindsFor')).matchAll(/\{"([^"]+)", "([^"]+)"\}/g)].map(m=>m[1]);
 assert.ok(kinds.length>10);
 for(const o of [...pool.oaths,...mpool.quests]){
  const e=o.evidenceGuidance;
  if(e.startsWith('Game log:')){
   const text=(o.objectives.join(' ')+' '+e).toLowerCase();
   assert.ok(kinds.some(k=>text.includes(k)),o.id+' promises a game log the addon can attach');
  }
  assert.doesNotMatch(e,/chat log|event record|other guild's representative/i,o.id+' names only Black Ledger evidence');
  if(/dungeon|raid|boss|Defeat [A-Z]/.test(o.objectives.join(' '))&&o.activity==='PvE')assert.match(e,/^Game log:/,o.id+' uses the game log for its dungeon or raid');
 }
});

test('Only approved Oaths are in the catalog, and the build is current',()=>{
 // A Retired Oath stays in the catalog, marked retired, so Paths that hold it keep working (December 17, 2026).
 for(const o of pool.oaths){
  const q=data.quests.find(x=>x.id===o.id);
  assert.equal(!!q,o.status==='Approved'||o.status==='Retired',o.id+' is in the catalog only if approved or retired');
  if(q)assert.equal(!!q.retired,o.status==='Retired',o.id+' is marked retired only when retired');
 }
 execFileSync('python3',['tools/build-oath-pool.py','--check'],{stdio:'pipe'});
});

test('With every Oath approved, the catalog still holds and the tree has room in every branch',()=>{
 const all=[...handbook,...pool.oaths.map(o=>({...o,body:o.objectives.join(' '),verification:'Inner Council',status:'Approved'}))];
 const ctx=vm.createContext({});
 for(const f of ['rank-rules.js','catalog.js'])vm.runInContext(fs.readFileSync('editions/'+f,'utf8'),ctx);
 vm.runInContext('UDLCatalog.validate',ctx)({...data,quests:all});
 for(const rank of ['Initiate','Squire']){
  for(const kind of KINDS)assert.ok(all.filter(q=>q.rank===rank&&q.type==='Elective'&&q.activity===kind).length>=4,rank+' '+kind+' has at least 4 Oaths');
  for(const branch of [0,1,2]){
   const rows=bone.rows(all,rank,branch);
   const every=all.filter(q=>q.rank===rank&&q.type==='Elective'&&bone.branchOf(q.activity)===branch).map(q=>q.id);
   for(const favor of rows)assert.ok(bone.rowOpen(all,rank,branch,favor,every),rank+' '+bone.BRANCHES[branch].name+' '+favor+' Favor row can be reached');
  }
 }
});

test('At least 100 Sworn Oaths and 50 Mandatory quests, the handbook\'s own included (owner decisions, December 14 and 15, 2026)',()=>{
 // Counted: the handbook's kept quests and the pool quests the owner approved. Proposals wait for review.
 const oaths=[...kept.filter(q=>q.type==='Elective'&&(q.rank==='Initiate'||q.rank==='Squire')),...pool.oaths.filter(o=>o.status==='Approved')];
 const mandatory=[...kept.filter(q=>q.type==='Mandatory'&&(q.rank==='Initiate'||q.rank==='Squire')),...mpool.quests.filter(q=>q.status==='Approved')];
 assert.ok(oaths.length>=100,'at least 100 Sworn Oaths');
 assert.ok(mandatory.length>=50,'at least 50 Mandatory quests');
 for(const q of [...oaths,...mandatory])assert.ok(!rejected.has(q.id),q.id+' was rejected');
});

test('Reconnaissance is battleground scouting only (owner decision, December 14, 2026)',()=>{
 // Campaign and Epic scouting too (owner decision, December 15, 2026).
 const scouting=[...kept,...pool.oaths,...mpool.quests].filter(q=>q.activity==='Reconnaissance'&&['Elective','Mandatory','Campaign','Epic'].includes(q.type)&&(q.rank==='Initiate'||q.rank==='Squire'));
 assert.ok(scouting.length>=10);
 for(const q of scouting)assert.match((q.objectives||[]).join(' '),BATTLEGROUNDS,q.id+' scouts in a battleground');
});

test('The Mandatory pool has room for every pick rule',()=>{
 assert.equal(mpool.schema,'udl.mandatory-pool');
 for(const q of mpool.quests){
  assert.equal(q.type,'Mandatory');
  assert.equal(q.favor,q.rank==='Initiate'?10:20,q.id+' Favor');
  assert.match(q.id,q.rank==='Initiate'?/^UDL-I-\d{4}$/:/^UDL-S-\d{4}$/);
  assert.ok(['Proposed','Approved'].includes(q.status),q.id+' status');
  // The pick-15 planner shipped (December 15, 2026): approved Mandatory pool quests are in the catalog, proposals are not.
  assert.equal(data.quests.some(x=>x.id===q.id),q.status==='Approved',q.id+' is in the catalog only if approved');
  assert.ok(q.objectives.length>=3&&q.objectives.length<=5,q.id+' objectives');
  for(const t of [q.name,q.lore,q.evidenceGuidance,...q.objectives])assert.doesNotMatch(t,/[;\u2014\u2013\u00b7\u2192\u2026]/,q.id+' punctuation');
 }
 for(const [rank,legacyPicks] of [['Initiate',3],['Squire',5]]){
  const all=[...kept.filter(q=>q.rank===rank&&q.type==='Mandatory'),...mpool.quests.filter(q=>q.rank===rank&&q.status==='Approved')];
  assert.ok(all.length>=15,rank+' has 15 to pick');
  for(const b of [0,1,2])assert.ok(all.filter(q=>bone.branchOf(q.activity)===b).length>=4,rank+' can pick 4 from '+bone.BRANCHES[b].name);
  assert.ok(all.filter(q=>q.activity==='Legacy').length>=legacyPicks,rank+' can make its Legacy picks');
 }
});

test('No quest makes a member pay in game or face a hardship (owner rule, December 14, 2026)',()=>{
 const cost=/\b(buy|bought|purchase|pay|paid|repair|mounts?|costly|stock (potions|food)|bring food|supply the ingredients|give (materials|some of)|deliver (at least|the materials)|your own gathering)\b|gold(?! )|\bgold\b(?! as)/i;
 const hard=/\b(in a row|streak|perfect|without dying|without a (single |full )?(party )?wipe|without losses|four hours?|night-long|all night|whole weekend|two months|three months|every week of)\b/i;
 for(const q of [...pool.oaths,...mpool.quests])for(const o of q.objectives){
  assert.doesNotMatch(o.replace('without spending gold',''),cost,q.id+' asks for no gold or items: '+o);
  assert.doesNotMatch(o,hard,q.id+' asks for no hardship: '+o);
 }
 // Crafting for someone else always uses materials they provide.
 for(const q of [...pool.oaths,...mpool.quests])for(const o of q.objectives)
  if(/^(Craft|Make)\b.*\bfor (a|three|five|two) (guildmate|raider|member)s?\b/i.test(o))assert.match(o,/from materials they provide/,q.id+': '+o);
});
