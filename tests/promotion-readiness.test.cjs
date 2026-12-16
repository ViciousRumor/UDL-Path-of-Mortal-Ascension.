'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('fs');
const path=require('path');
const readiness=require('../editions/promotion-readiness.js');
const review=require('../editions/ascension-review.js');
const {quests}=JSON.parse(fs.readFileSync(path.join(__dirname,'..','editions','data.json'),'utf8'));

function plan(rank){
 const mandatory=quests.filter(q=>q.rank===rank&&q.type==='Mandatory'&&!q.pool&&!q.finalStep);
 const pool=quests.filter(q=>q.rank===rank&&q.type==='Elective').sort((a,b)=>b.favor-a.favor);
 const need=require('../editions/mandatory-picks.js').RULES[rank].oath,electives=[];let n=0;for(const q of pool){if(n>=need)break;electives.push(q);n+=q.favor;}
 const draft={schema:'udl.ascension-plan',version:1,draftId:'synthetic-'+rank,createdAt:'2026-10-01T00:00:00.000Z',previousDraftId:null,proposedOrder:null,
  proposedEpicQuestId:rank==='Squire'?'UDL-E-0004':null,character:'Synthetic '+rank,rank,mentor:rank==='Squire'?'Synthetic Mentor':null,
  mandatoryQuestIds:mandatory.map(q=>q.id),electiveQuestIds:electives.map(q=>q.id),plannedElectiveFavor:n,status:'Draft',
  requiredApprovals:rank==='Squire'?['Assigned Knight Mentor','Inner Council']:['Inner Council']};
 const mentor=rank==='Squire'?review.mentorReview(draft,quests,{reviewer:'Synthetic Mentor',outcome:'Approved',reference:'M-1',notes:'Approved'}):null;
 const decision=review.councilReview(draft,quests,mentor,{confirmed:true,outcome:'Approved',reviewer:'Synthetic Councillor',reference:'P-1',notes:'Approved'});
 return {decision,mandatory,electives};
}
const judged=(d,q)=>({schema:'udl.deed-review',version:1,petition:{draftId:d.draftId,character:d.character,questId:q.id},status:'Verified',review:{role:'Inner Council',reference:'J-'+q.id}});
const credit=(d,q,category)=>({schema:'udl.favor-credit',version:1,draftId:d.draftId,character:d.character,questId:q.id,category,favor:q.favor,authorization:{role:'Inner Council',reference:'C-'+q.id}});
function complete(rank){
 const {decision,mandatory,electives}=plan(rank),d=decision.draft;
 const judgments=[...mandatory,...electives].map(q=>judged(d,q));
 const credits=[...mandatory.map(q=>credit(d,q,'Mandatory')),...electives.map(q=>credit(d,q,'Elective'))];
 if(rank==='Squire'){
  judgments.push({schema:'udl.epic-judgment',version:1,status:'Verified',packet:{review:{customization:{draftId:d.draftId,character:d.character,questId:'UDL-E-0004'}}},review:{role:'Inner Council',reference:'E-1'}});
  credits.push({schema:'udl.favor-credit',version:1,draftId:d.draftId,character:d.character,questId:'UDL-E-0004',category:'Epic',favor:100,authorization:{role:'Inner Council'}});
 }
 return {path:decision,judgments,credits};
}

test('A complete Initiate is ready for Inner Council judgment',()=>{
 const r=readiness.assess({...complete('Initiate'),entryDate:'2026-11-01',asOf:'2026-12-11'},quests);
 assert.equal(r.ready,true,JSON.stringify(r.gates.filter(g=>!g.ok)));
 assert.equal(r.next,'Squire');
 assert.equal(r.total.authorized,180);
 assert.deepEqual([r.favor.traditional.authorized,r.favor.legacy.authorized],[120,30]);
 assert.match(r.status,/Inner Council confirms/);
});

test('A complete Squire is ready, including the Epic Quest; no Mentor approval gate',()=>{
 const r=readiness.assess({...complete('Squire'),entryDate:'2026-09-01',asOf:'2026-12-11'},quests);
 assert.equal(r.ready,true,JSON.stringify(r.gates.filter(g=>!g.ok)));
 assert.equal(r.total.authorized,500);
 assert.ok(!r.gates.some(g=>/Path approved by the assigned Knight Mentor/.test(g.name)));
 assert.ok(r.confirm.includes('Knighting ceremony arranged'));
});

test('Service time, missing deeds and unauthorized Favor hold promotion',()=>{
 const full=complete('Initiate');
 const early=readiness.assess({...full,entryDate:'2026-11-20',asOf:'2026-12-11'},quests);
 assert.equal(early.ready,false);assert.match(early.gates.find(g=>/service/.test(g.name)).detail,/2026-12-20 \(not yet\)/);
 const missing=readiness.assess({...full,judgments:full.judgments.slice(1),entryDate:'2026-11-01',asOf:'2026-12-11'},quests);
 assert.ok(missing.gates.some(g=>/Mandatory quests verified: 12 \/ 13/.test(g.name)&&!g.ok));
 const noCredits=readiness.assess({...full,credits:[],entryDate:'2026-11-01',asOf:'2026-12-11'},quests);
 assert.equal(noCredits.ready,false);
 assert.match(noCredits.gates.find(g=>/Traditional/.test(g.name)).detail,/still to authorize/);
});

test('Records for another Path, character or authority are ignored',()=>{
 const full=complete('Initiate');
 const other=full.judgments.map(j=>({...j,petition:{...j.petition,draftId:'other'}}));
 const knight=full.judgments.map(j=>({...j,review:{...j.review,role:'Knight'}}));
 const stranger=full.credits.map(c=>({...c,character:'Someone Else'}));
 for(const variant of [{judgments:other},{judgments:knight},{credits:stranger}]){
  const r=readiness.assess({...full,...variant,entryDate:'2026-11-01',asOf:'2026-12-11'},quests);
  assert.equal(r.ready,false);
 }
});

test('Extra Oath Favor never fills another category',()=>{
 const full=complete('Squire');
 const noEpic=readiness.assess({...full,judgments:full.judgments.filter(j=>j.schema!=='udl.epic-judgment'),credits:full.credits.filter(c=>c.category!=='Epic'),entryDate:'2026-09-01',asOf:'2026-12-11'},quests);
 assert.equal(noEpic.ready,false);
 assert.equal(noEpic.total.authorized,400);
});

test('Every Sworn Oath on the approved Path must be verified, even with enough Favor',()=>{
 const full=complete('Initiate');
 const d=full.path.draft;
 assert.ok(d.electiveQuestIds.length>1,'the test Path has several Sworn Oaths');
 const left=d.electiveQuestIds.at(-1);
 const r=readiness.assess({...full,judgments:full.judgments.filter(j=>j.petition?.questId!==left),entryDate:'2026-11-01',asOf:'2026-12-11'},quests);
 const gate=r.gates.find(g=>/^Sworn Oaths verified/.test(g.name));
 assert.ok(gate&&!gate.ok,'the Sworn Oath gate holds promotion');
 assert.match(gate.name,new RegExp('Sworn Oaths verified: '+(d.electiveQuestIds.length-1)+' / '+d.electiveQuestIds.length));
 assert.equal(r.ready,false);
 assert.ok(r.gates.some(g=>/^Oath Favor authorized/.test(g.name)));
});

test('Only an approved Path can be assessed',()=>{
 assert.throws(()=>readiness.assess({path:{schema:'udl.deed-review'}},quests),/approved Path/);
 assert.equal(readiness.serviceDate('Squire','2026-11-30'),'2027-02-28','Three months clamp to the end of February, as in the Codex');
 assert.equal(readiness.serviceDate('Squire','2026-09-01'),'2026-12-01');
 assert.equal(readiness.serviceDate('Initiate','bad'),null);
});
