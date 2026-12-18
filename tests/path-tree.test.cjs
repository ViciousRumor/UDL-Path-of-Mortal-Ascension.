'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('fs');
const path=require('path');
const tree=require('../editions/path-tree.js');
const review=require('../editions/ascension-review.js');
const {quests}=JSON.parse(fs.readFileSync(path.join(__dirname,'..','editions','data.json'),'utf8'));

// Oaths the owner retired are no longer offered on the tree.
const electives=rank=>quests.filter(q=>q.rank===rank&&q.type==='Elective'&&!q.retired).sort((a,b)=>b.favor-a.favor);
const bone=require('../editions/bone-tree.js');
// Pick Oaths the way a member must: only from open rows, lowest first, until the Favor is reached.
const pick=(rank,favor)=>{const out=[];let n=0;const pool=electives(rank).sort((a,b)=>a.favor-b.favor);while(n<favor){const q=pool.find(x=>!out.includes(x.id)&&bone.canAdd(quests,x,out));if(!q)break;out.push(q.id);n+=q.favor;}return out;};

test('The spine matches the handbook Favor categories',()=>{
 for(const [rank,traditional,legacy,count] of [['Initiate',120,30,13],['Squire',220,100,15]]){
  const s=tree.summarize(rank,quests,[],null,[]);
  assert.equal(s.spine.traditional.length+s.spine.legacy.length,count);
  assert.equal(s.categories.traditional.planned,traditional);
  assert.equal(s.categories.legacy.planned,legacy);
  assert.ok(!s.gaps.some(g=>g.includes('catalog')),rank+' catalog matches the handbook');
 }
});

test('Every quest grows on one of the three branches of the Bone Tree',()=>{
 for(const rank of ['Initiate','Squire']){
  const s=tree.summarize(rank,quests,[],null,[]);
  assert.equal(s.branches.reduce((n,b)=>n+b.quests.length,0),electives(rank).length);
  for(const b of s.branches)for(let i=1;i<b.quests.length;i++)assert.ok(b.quests[i-1].favor<=b.quests[i].favor,'tiers rise by Favor');
 }
 assert.deepEqual(tree.BRANCHES.map(b=>b.name),['The Branch of Dread','The Branch of War','The Branch of Skulls']);
 for(const rank of ['Initiate','Squire']){
  const s=tree.summarize(rank,quests,[],null,[]);
  assert.equal(s.branches.reduce((n,b)=>n+b.marrow.length,0),quests.filter(q=>q.rank===rank&&q.type==='Mandatory'&&!q.pool&&!q.finalStep).length,'every Mandatory quest is in a Marrow');
  for(const b of s.branches){assert.equal(b.rows[0].open,true,'the first row is open');for(const r of b.rows.slice(1))assert.equal(r.open,false,'higher rows start locked');}
 }
});

test('An empty Path names what is missing',()=>{
 const initiate=tree.summarize('Initiate',quests,[],null,[]);
 assert.equal(initiate.ready,false);
 assert.deepEqual(initiate.gaps,['Choose 30 more Elective Favor from any branch.']);
 const squire=tree.summarize('Squire',quests,[],null,[]);
 // The Epic Quest is chosen with the Mentor: proposing one while planning is optional (owner decision, December 15, 2026).
 assert.deepEqual(squire.gaps,['Choose 80 more Elective Favor from any branch.']);
 // The handbook's nine Epic Quests and three from the Epic pool (owner decision, December 15, 2026): four per branch.
 assert.equal(squire.epics.length,12);
});

test('A complete Path is ready and extra electives never fill other categories',()=>{
 const initiate=tree.summarize('Initiate',quests,pick('Initiate',60),null,[]);
 assert.equal(initiate.ready,true);
 assert.ok(initiate.surplus>=30);
 assert.equal(initiate.total.planned,180);
 const noEpic=tree.summarize('Squire',quests,pick('Squire',200),null,[]);
 assert.equal(noEpic.ready,true,'a Path may be sent before the Epic Quest is chosen');
 assert.equal(noEpic.categories.epic.planned,0,'surplus Elective Favor never fills the Epic Quest');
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

test('Rows open by the Favor of the Oaths below them, as in the addon',()=>{
 const squireDread=electives('Squire').filter(q=>bone.branchOf(q.activity)===0);
 const row20=squireDread.find(q=>q.favor===20),row15=squireDread.filter(q=>q.favor===15);
 assert.equal(bone.canAdd(quests,row20,[]),false);
 assert.equal(bone.canAdd(quests,row20,[row15[0].id]),false,'15 Favor below is not 20');
 assert.equal(bone.canAdd(quests,row20,[row15[0].id,row15[1].id]),true);
 assert.equal(bone.canRemove(quests,row15[0],[row15[0].id,row15[1].id,row20.id]),false,'an Oath a higher row needs stays');
 const bad=bone.valid(quests,'Squire',[row20.id]);
 assert.equal(bad.ok,false);
 assert.equal(bad.message,row20.name+' sits in the 20 Favor row of The Branch of Dread, which is not open yet. Add Oaths below it first.');
 const s=tree.summarize('Squire',quests,[row20.id],null,[]);
 assert.ok(s.gaps.includes(bad.message));
});

test('Oath evidence waits for the Marrow, then for verified Favor below',()=>{
 const dread=electives('Squire').filter(q=>bone.branchOf(q.activity)===0);
 // Guild service joined Dread (December 17, 2026): its lowest row is 10 Favor, the next 15.
 const first=dread.find(q=>q.favor===10),higher=dread.find(q=>q.favor===15);
 const marrow=quests.filter(q=>q.rank==='Squire'&&q.type==='Mandatory'&&!q.pool&&!q.finalStep&&bone.branchOf(q.activity)===0).map(q=>q.id);
 assert.equal(bone.evidenceOpen(quests,first,[]).reason,'The Marrow of The Branch of Dread holds 0 of '+marrow.length+' verified. Finish its Mandatory quests first.');
 assert.equal(bone.evidenceOpen(quests,first,marrow).open,true);
 assert.equal(bone.evidenceOpen(quests,higher,marrow).reason,'This 15 Favor row of The Branch of Dread opens once 15 more Favor of its Oaths below are verified.');
 assert.equal(bone.evidenceOpen(quests,quests.find(q=>q.id==='UDL-S-0001'),[]).open,true,'Mandatory quests always may');
});

test('Path review refuses a skipped row from today, and keeps older Paths valid',()=>{
 const rank='Squire',m=quests.filter(q=>q.rank===rank&&q.type==='Mandatory'&&!q.pool&&!q.finalStep);
 const dread=electives(rank).filter(q=>bone.branchOf(q.activity)===0&&q.favor>=20).slice(0,4);
 const favor=dread.reduce((n,q)=>n+q.favor,0);
 const base={schema:'udl.ascension-plan',version:1,draftId:'tree-skip',previousDraftId:null,proposedOrder:null,proposedEpicQuestId:null,character:'Synthetic',rank,mentor:'Synthetic Mentor',mandatoryQuestIds:m.map(q=>q.id),electiveQuestIds:dread.map(q=>q.id),plannedElectiveFavor:favor,requiredApprovals:['Inner Council'],status:'Draft'};
 assert.ok(favor>=80);
 assert.throws(()=>review.validatePath({...base,createdAt:'2026-12-14T12:00:00.000Z'},quests),/which is not open yet/);
 assert.equal(review.validatePath({...base,createdAt:'2026-12-13T12:00:00.000Z'},quests).plannedElectiveFavor,favor);
});

test('The Mortal\'s Path loads the tree before the Path builder',()=>{
 const html=fs.readFileSync(path.join(__dirname,'..','mortals','index.html'),'utf8');
 const treeAt=html.indexOf('editions/path-tree.js'),builderAt=html.indexOf('editions/ascension-path.js'),rulesAt=html.indexOf('editions/bone-tree.js');
 assert.ok(rulesAt>0&&rulesAt<treeAt&&treeAt<builderAt);
 for(const page of ['leadership','knights']){const h=fs.readFileSync(path.join(__dirname,'..',page,'index.html'),'utf8');assert.ok(h.indexOf('editions/bone-tree.js')>0&&h.indexOf('editions/bone-tree.js')<h.indexOf('editions/ascension-review.js'),page+' loads the tree rules before Path review');}
 assert.match(html,/editions\/path-tree\.css/);
});

test('A chained Oath follows the step before it in planning and in evidence',()=>{
 const qs=[{id:'C1',name:'Step I',rank:'Squire',type:'Elective',favor:10,activity:'PvP'},
  {id:'C2',name:'Step II',rank:'Squire',type:'Elective',favor:15,activity:'PvP',after:'C1'},
  {id:'F1',name:'Filler',rank:'Squire',type:'Elective',favor:10,activity:'PvP'}];
 assert.equal(bone.canAdd(qs,qs[1],['F1','C1']),true);
 assert.equal(bone.canAdd(qs,qs[1],['F1']),false);
 assert.match(bone.blocked(qs,qs[1],['F1']),/Add Step I first/);
 assert.match(bone.valid(qs,'Squire',['F1','C2']).message||'',/follows Step I|not open/);
 assert.equal(bone.canRemove(qs,qs[0],['C1','C2','F1']),false);
});
