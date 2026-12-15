const test=require('node:test');const assert=require('node:assert/strict');const {validatePath}=require('../editions/ascension-review.js');const {quests}=require('../editions/data.json');
function draft(rank){const m=quests.filter(q=>q.rank===rank&&q.type==='Mandatory'&&!q.pool&&!q.finalStep),e=quests.filter(q=>q.rank===rank&&q.type==='Elective');return {schema:'udl.ascension-plan',version:1,draftId:'test',createdAt:'2026-12-09T00:00:00Z',character:'Example',rank,mentor:rank==='Squire'?'Mentor':null,status:'Draft',mandatoryQuestIds:m.map(q=>q.id),electiveQuestIds:e.map(q=>q.id),plannedElectiveFavor:e.reduce((n,q)=>n+q.favor,0),requiredApprovals:rank==='Squire'?['Assigned Knight Mentor','Inner Council']:['Inner Council']};}
test('valid drafts preserve Council final authority',()=>{for(const rank of ['Initiate','Squire'])assert.equal(validatePath(draft(rank),quests).requiredApprovals.at(-1),'Inner Council');});
test('reject missing mandatory, duplicate electives, forged Favor and bypassed Mentor',()=>{for(const mutate of [d=>d.mandatoryQuestIds.pop(),d=>d.electiveQuestIds.push(d.electiveQuestIds[0]),d=>d.plannedElectiveFavor++,d=>d.requiredApprovals=['Assigned Knight Mentor'],d=>d.requiredApprovals=['Inner Council','Assigned Knight Mentor'],d=>d.status='Approved']){const d=draft('Squire');mutate(d);assert.throws(()=>validatePath(d,quests));}});

test('Inner Council alone approves; earlier Mentor reviews still validate',()=>{const {mentorReview,councilReview}=require('../editions/ascension-review.js');const d=draft('Squire'),decision={confirmed:true,reviewer:'Council member',reference:'Council reference',notes:'Reviewed',outcome:'Approved'};assert.equal(councilReview(d,quests,null,decision).status,'Approved');const m=mentorReview(d,quests,{reviewer:d.mentor,reference:'Mentor reference',notes:'Reviewed',outcome:'Approved'});assert.equal(councilReview(d,quests,m,decision).status,'Approved');assert.throws(()=>councilReview({...d,draftId:'changed'},quests,m,decision));assert.equal(councilReview(draft('Initiate'),quests,null,decision).status,'Approved');assert.throws(()=>councilReview(d,quests,m,{...decision,confirmed:false}));});

test('Epic lifecycle preserves six chapters, independent Council judgment and single 100 Favor credit',()=>{const E=require('../editions/ascension-epic.js'),R=require('../editions/ascension-review.js');for(const framework of quests.filter(q=>q.type==='Epic')){const d={...draft('Squire'),proposedEpicQuestId:framework.id};const decision={role:'Inner Council',confirmed:true,reviewer:'Council',reference:'TEST',notes:'Reviewed',outcome:'Approved'};const m=R.mentorReview(d,quests,{...decision,reviewer:d.mentor});const path=R.councilReview(d,quests,m,decision);const input={mentor:d.mentor,confirmed:true,reference:'TEST mentor',benefit:'Guild benefit',evidence:'Independent evidence',chapters:E.chapters.map(name=>({name,objective:'TEST '+name}))};assert.throws(()=>E.customize(path,quests,{...input,chapters:input.chapters.slice(0,5)}));const custom=E.customize(path,quests,input);assert.throws(()=>E.review(path,custom,quests,{...decision,role:'Knight'}));const review=E.review(path,custom,quests,decision);const packet={schema:'udl.epic-petition',version:1,review,chapters:E.chapters,evidence:'TEST evidence',createdAt:new Date().toISOString(),authority:'Unverified manual record',status:'Prepared'};const rejected=E.judge(path,packet,quests,{...decision,outcome:'Rejected'});assert.throws(()=>E.credit(path,rejected,quests,decision));const judgment=E.judge(path,packet,quests,{...decision,outcome:'Verified'});assert.equal(judgment.favorAwarded,false);assert.throws(()=>E.credit(path,judgment,quests,{...decision,role:'Knight'}));const credit=E.credit(path,judgment,quests,decision);assert.equal(credit.favor,100);assert.equal(credit.questId,framework.id);assert.throws(()=>E.credit(path,judgment,quests,decision,[credit]));}});

test('Mandatory and elective deed lifecycle requires independent judgment and credit for both ranks',()=>{const R=require('../editions/ascension-review.js'),D=require('../editions/ascension-deeds.js');for(const rank of ['Initiate','Squire']){const d=draft(rank),decision={role:'Inner Council',confirmed:true,reviewer:'Council',reference:'TEST',notes:'Reviewed',outcome:'Approved'};const m=rank==='Squire'?R.mentorReview(d,quests,{...decision,reviewer:d.mentor}):null;const path=R.councilReview(d,quests,m,decision);for(const category of ['Mandatory','Elective']){const q=quests.find(q=>q.rank===rank&&q.type===category);assert.throws(()=>D.petition(path,q.id,'',quests));const p=D.petition(path,q.id,'TEST evidence',quests);assert.throws(()=>D.reviewDeed(p,path,quests,{...decision,role:'Knight',outcome:'Verified'}));const rejected=D.reviewDeed(p,path,quests,{...decision,outcome:'Rejected'});assert.throws(()=>D.creditFavor(path,rejected,quests,decision));const verified=D.reviewDeed(p,path,quests,{...decision,outcome:'Verified'});assert.equal(verified.favorAwarded,false);assert.throws(()=>D.creditFavor(path,{...verified,favorProposed:q.favor+1},quests,decision));assert.throws(()=>D.creditFavor(path,verified,quests,{...decision,role:'Knight'}));const c=D.creditFavor(path,verified,quests,decision);assert.equal(c.favor,q.favor);assert.equal(c.category,category);assert.throws(()=>D.creditFavor(path,verified,quests,decision,[c]));assert.throws(()=>D.reviewDeed(p,path,quests,{...decision,outcome:'Verified'},[verified]));}assert.throws(()=>D.petition(path,quests.find(q=>q.rank===rank&&q.type==='Campaign').id,'TEST',quests));}});

test('promotion credit reconciliation validates matching authorization, chronology and record identity', () => {
  const R = require('../editions/ascension-review.js');
  const D = require('../editions/ascension-deeds.js');
  const P = require('../editions/promotion-credit.js');
  const d = {...draft('Initiate'), createdAt: '2025-01-01T00:00:00.000Z'};
  const record = {character: d.character, rank: d.rank, entry: '2025-01-01'};
  const decision = {role: 'Inner Council', confirmed: true, reviewer: 'Council', reference: 'PATH', notes: 'Reviewed'};
  const path = R.councilReview(d, quests, null, {...decision, outcome: 'Approved'});
  const quest = quests.find(q => q.id === d.mandatoryQuestIds[0]);
  const judgment = D.reviewDeed(D.petition(path, quest.id, 'Evidence', quests), path, quests,
    {...decision, reference: 'DEED', outcome: 'Verified'});
  const credit = D.creditFavor(path, judgment, quests, {...decision, reference: 'LEDGER'});
  const reconcile = (rows, target = record, judgments = [judgment]) => P.reconcile(target, path, judgments, rows, quests);
  const [entry] = reconcile([{category: 'Campaign'}, {...credit, draftId: 'other'}, credit]);
  assert.equal(entry.ref, 'LEDGER');
  assert.equal(entry.pathCredit.deedReference, 'DEED');
  assert.equal(entry.pathCredit.pathReference, 'PATH');
  assert.doesNotThrow(() => P.validateEntry(entry, quest));
  assert.throws(() => P.validateEntry({...entry, pathCredit: {...entry.pathCredit, favor: 100}}, quest), /Invalid Path credit/);
  assert.throws(() => reconcile([credit, credit]), /Existing credit/);
  assert.throws(() => reconcile([{...credit, favor: 100}]), /does not match/);
  assert.throws(() => reconcile([{...credit, authorization: {...credit.authorization, recordedAt: d.createdAt}}]), /out of order/);
  assert.throws(() => reconcile([credit], {...record, character: 'Other'}), /match the loaded member/);
  assert.throws(() => reconcile([credit], record, [{...judgment, favorProposed: 100}]), /validated record/);
});

test('A Mentor note travels with the Squire Path but approves nothing',()=>{const {mentorNote,councilReview}=require('../editions/ascension-review.js');const d={...draft('Squire'),requiredApprovals:['Inner Council']};const decision={confirmed:true,reviewer:'Council member',reference:'Council reference',notes:'Reviewed',outcome:'Approved'};
 const note=mentorNote(d,quests,{mentor:'mentor',note:'Sound choices'});
 assert.equal(note.authority,'Non-binding Mentor note');
 assert.throws(()=>mentorNote(d,quests,{mentor:'Someone else',note:'x'}),/assigned Mentor/);
 assert.throws(()=>mentorNote(d,quests,{mentor:'Mentor',note:' '}));
 assert.throws(()=>mentorNote(draft('Initiate'),quests,{mentor:'Mentor',note:'x'}));
 const path=councilReview(d,quests,note,decision);assert.equal(path.status,'Approved');assert.equal(path.mentorReview.note.text,'Sound choices');
 assert.throws(()=>councilReview({...d,draftId:'other'},quests,note,decision),/different draft/);
 assert.throws(()=>councilReview(d,quests,{...note,note:{...note.note,mentor:'Impostor'}},decision));
 assert.throws(()=>councilReview(draft('Initiate'),quests,note,decision));
 assert.equal(councilReview(d,quests,note,{...decision,outcome:'Revision required'}).status,'Revision required');
});

// The Mentor chooses the Epic Quest with the Squire (owner decision, December 15, 2026). A Path may be sent without one.
test('The Mentor chooses the Epic Quest when the Path proposed none, and the whole lifecycle keeps that choice',()=>{
 const E=require('../editions/ascension-epic.js'),R=require('../editions/ascension-review.js');
 const d={...draft('Squire'),proposedEpicQuestId:null};
 const decision={role:'Inner Council',confirmed:true,reviewer:'Council',reference:'TEST',notes:'Reviewed',outcome:'Approved'};
 const path=R.councilReview(d,quests,R.mentorReview(d,quests,{...decision,reviewer:d.mentor}),decision);
 const input={mentor:d.mentor,confirmed:true,reference:'TEST mentor',benefit:'Guild benefit',evidence:'Independent evidence',chapters:E.chapters.map(name=>({name,objective:'TEST '+name}))};
 assert.throws(()=>E.customize(path,quests,input),/Choose the Epic Quest framework/);
 const chosen=quests.find(q=>q.type==='Epic'&&q.rank==='Squire');
 const custom=E.customize(path,quests,{...input,questId:chosen.id});
 assert.equal(custom.questId,chosen.id);
 const review=E.review(path,custom,quests,decision);
 const packet={schema:'udl.epic-petition',version:1,review,chapters:E.chapters,evidence:'TEST evidence',createdAt:new Date().toISOString(),authority:'Unverified manual record',status:'Prepared'};
 const credit=E.credit(path,E.judge(path,packet,quests,{...decision,outcome:'Verified'}),quests,decision);
 assert.equal(credit.questId,chosen.id);
 assert.throws(()=>E.customize(path,quests,{...input,questId:quests.find(q=>q.type==='Elective').id}),/Choose the Epic Quest framework/);
});
