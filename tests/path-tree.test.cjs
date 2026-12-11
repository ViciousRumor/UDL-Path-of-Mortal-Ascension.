'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('fs');
const path=require('path');
const tree=require('../editions/path-tree.js');
const review=require('../editions/ascension-review.js');
const {quests}=JSON.parse(fs.readFileSync(path.join(__dirname,'..','editions','data.json'),'utf8'));

const electives=rank=>quests.filter(q=>q.rank===rank&&q.type==='Elective').sort((a,b)=>b.favor-a.favor);
const pick=(rank,favor)=>{const out=[];let n=0;for(const q of electives(rank)){if(n>=favor)break;out.push(q.id);n+=q.favor;}return out;};

test('The spine matches the handbook Favor categories',()=>{
 for(const [rank,traditional,legacy,count] of [['Initiate',120,30,13],['Squire',220,100,15]]){
  const s=tree.summarize(rank,quests,[],null,[]);
  assert.equal(s.spine.traditional.length+s.spine.legacy.length,count);
  assert.equal(s.categories.traditional.planned,traditional);
  assert.equal(s.categories.legacy.planned,legacy);
  assert.ok(!s.gaps.some(g=>g.includes('catalog')),rank+' catalog matches the handbook');
 }
});

test('Every elective quest grows on one of the seven branches',()=>{
 for(const rank of ['Initiate','Squire']){
  const s=tree.summarize(rank,quests,[],null,[]);
  assert.equal(s.branches.reduce((n,b)=>n+b.quests.length,0),electives(rank).length);
  for(const b of s.branches)for(let i=1;i<b.quests.length;i++)assert.ok(b.quests[i-1].favor<=b.quests[i].favor,'tiers rise by Favor');
 }
 assert.equal(tree.BRANCHES.length,7);
});

test('An empty Path names what is missing',()=>{
 const initiate=tree.summarize('Initiate',quests,[],null,[]);
 assert.equal(initiate.ready,false);
 assert.deepEqual(initiate.gaps,['Choose 30 more Elective Favor from any branch.']);
 const squire=tree.summarize('Squire',quests,[],null,[]);
 assert.deepEqual(squire.gaps,['Choose 80 more Elective Favor from any branch.','Choose your Epic Quest, the capstone of the Squire Path.']);
 assert.equal(squire.epics.length,9);
});

test('A complete Path is ready and extra electives never fill other categories',()=>{
 const initiate=tree.summarize('Initiate',quests,pick('Initiate',60),null,[]);
 assert.equal(initiate.ready,true);
 assert.ok(initiate.surplus>=30);
 assert.equal(initiate.total.planned,180);
 const noEpic=tree.summarize('Squire',quests,pick('Squire',200),null,[]);
 assert.equal(noEpic.ready,false,'surplus Elective Favor cannot replace the Epic Quest');
 assert.equal(noEpic.total.planned,400);
 const squire=tree.summarize('Squire',quests,pick('Squire',80),'UDL-E-0004',[]);
 assert.equal(squire.ready,true);
 assert.equal(squire.categories.epic.planned,100);
 assert.equal(squire.total.planned,500);
});

test('Choices from another rank or unknown quests are ignored',()=>{
 const s=tree.summarize('Initiate',quests,[...pick('Squire',80),'UDL-IE-9999'],'UDL-E-0001',[]);
 assert.equal(s.categories.elective.planned,0);
 assert.equal(s.epic,null);
 assert.throws(()=>tree.summarize('Knight',quests,[],null,[]),/Only Initiates and Squires/);
});

test('Only verified deeds are counted as sealed',()=>{
 const chosen=pick('Initiate',30);
 const s=tree.summarize('Initiate',quests,chosen,null,['UDL-I-0001',chosen[0],'UDL-IE-9999']);
 const first=quests.find(q=>q.id===chosen[0]);
 assert.equal(s.sealedFavor,10+first.favor);
});

test('A Path planned in the tree passes the existing Path review',()=>{
 for(const [rank,epic] of [['Initiate',null],['Squire','UDL-E-0006']]){
  const s=tree.summarize(rank,quests,pick(rank,rank==='Initiate'?30:80),epic,[]);
  assert.equal(s.ready,true);
  const chosen=[...s.chosen].filter(id=>s.branches.some(b=>b.quests.some(q=>q.id===id)));
  const draft={schema:'udl.ascension-plan',version:1,draftId:'tree-'+rank,createdAt:'2026-12-11T06:00:00.000Z',previousDraftId:null,proposedOrder:null,proposedEpicQuestId:epic,character:'Synthetic',rank,mentor:rank==='Squire'?'Synthetic Mentor':null,mandatoryQuestIds:[...s.spine.traditional,...s.spine.legacy].map(q=>q.id),electiveQuestIds:chosen,plannedElectiveFavor:s.categories.elective.planned,status:'Draft',requiredApprovals:rank==='Squire'?['Assigned Knight Mentor','Inner Council']:['Inner Council']};
  assert.equal(review.validatePath(draft,quests).plannedElectiveFavor,s.categories.elective.planned);
 }
});

test('The Mortal\'s Path loads the tree before the Path builder',()=>{
 const html=fs.readFileSync(path.join(__dirname,'..','mortals','index.html'),'utf8');
 const treeAt=html.indexOf('editions/path-tree.js'),builderAt=html.indexOf('editions/ascension-path.js');
 assert.ok(treeAt>0&&treeAt<builderAt);
 assert.match(html,/editions\/path-tree\.css/);
});
