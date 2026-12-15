'use strict';
// The Mandatory pool (owner decisions, December 14 and 15, 2026): 15 picks by the rules, and the Initiate's last step.
const test=require('node:test');
const assert=require('node:assert/strict');
const P=require('../editions/mandatory-picks.js');
const R=require('../editions/ascension-review.js');
const {picksFor}=require('./pick-helper.cjs');
const {quests}=require('../editions/data.json');

const draft=(rank,mandatoryQuestIds,extra={})=>{
 const e=quests.filter(q=>q.rank===rank&&q.type==='Elective'&&!q.retired).sort((a,b)=>a.favor-b.favor);
 const T=require('../editions/bone-tree.js');const out=[];let n=0;
 for(const q of e){if(n>=(rank==='Initiate'?30:80))break;if(T.canAdd(quests,q,out)){out.push(q.id);n+=q.favor;}}
 return {schema:'udl.ascension-plan',version:1,draftId:'pick-'+rank,createdAt:new Date().toISOString(),character:'Picker',rank,
  mentor:rank==='Squire'?'Morth':null,status:'Draft',mandatoryQuestIds,electiveQuestIds:out,plannedElectiveFavor:n,requiredApprovals:['Inner Council'],...extra};
};

test('Every rank can make its 15 picks by the rules',()=>{
 for(const rank of ['Initiate','Squire']){
  const picks=picksFor(quests,rank);
  assert.equal(P.valid(quests,rank,picks).ok,true,rank);
  assert.ok(P.pickable(quests,rank).every(q=>!q.retired&&!q.finalStep),rank+' offers no retired quest and not the last step');
 }
 assert.equal(P.finalStep(quests,'Initiate').name,'The Last Rite');
 assert.equal(P.finalStep(quests,'Squire'),null);
});

test('A picked Path holds its picks and the last step, and each pick is worth the same',()=>{
 const picks=picksFor(quests,'Initiate');
 const d=draft('Initiate',P.pathIds(quests,'Initiate',picks),{mandatoryPicks:true});
 assert.equal(R.validatePath(d,quests).mandatoryPicks,true);
 assert.deepEqual(P.favor(quests,d),{total:150,legacy:quests.filter(q=>picks.includes(q.id)&&q.activity==='Legacy').length*10});
 assert.throws(()=>R.validatePath({...d,mandatoryQuestIds:picks},quests),/The Last Rite must be on every Initiate Path/);
 assert.throws(()=>R.validatePath({...d,mandatoryQuestIds:P.pathIds(quests,'Initiate',picks.slice(1))},quests),/Pick 15 Mandatory quests/);
 const sq=picksFor(quests,'Squire');
 assert.equal(P.favor(quests,draft('Squire',sq,{mandatoryPicks:true})).total,300);
});

test('Picks keep 4 per branch and the Legacy minimum',()=>{
 for(const rank of ['Initiate','Squire']){
  const pool=P.pickable(quests,rank),T=require('../editions/bone-tree.js');
  const noSkulls=pool.filter(q=>T.branchOf(q.activity)!==2).slice(0,15).map(q=>q.id);
  if(noSkulls.length===15)assert.match(P.valid(quests,rank,noSkulls).message,/The Branch of Skulls/);
  const fewLegacy=[...pool.filter(q=>q.activity!=='Legacy')].slice(0,15).map(q=>q.id);
  assert.equal(P.valid(quests,rank,fewLegacy).ok,false,rank+' needs its Legacy picks');
 }
});

test('A Path drafted before the pool keeps the handbook\'s fixed Mandatory quests',()=>{
 for(const rank of ['Initiate','Squire']){
  const fixed=P.fixed(quests,rank).map(q=>q.id);
  assert.equal(R.validatePath(draft(rank,fixed),quests).mandatoryPicks,undefined);
  assert.throws(()=>R.validatePath(draft(rank,picksFor(quests,rank)),quests),/cannot be omitted or substituted/);
 }
});
