'use strict';
// The Black Ledger addon's in-game Path exchange, run in a simulated guild (tests/addon/simulate.lua),
// and every record it makes checked by the websites' own rules.
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const os=require('node:os');
const path=require('node:path');
const {execFileSync}=require('node:child_process');
const root=path.join(__dirname,'..');
const R=require('../editions/ascension-review.js');
const D=require('../editions/ascension-deeds.js');
const box=require('../editions/record-box.js');
const {quests}=require('../editions/data.json');

const out=fs.mkdtempSync(path.join(os.tmpdir(),'udl-addon-'));
let log;
test('The simulated guild exchanges Paths, notes and decisions in game',()=>{
 log=execFileSync('lua5.1',['tests/addon/simulate.lua',out],{cwd:root,encoding:'utf8'});
 assert.match(log,/Simulated guild passed/);
});

const read=name=>{const text=fs.readFileSync(path.join(out,name),'utf8');return {text,record:JSON.parse(text)};};

test('A Path planned in game is a valid site draft that only Inner Council approves',()=>{
 for(const name of ['squire-plan.json','initiate-plan.json']){
  const {record}=read(name);
  const plan=R.validatePath(record,quests);
  assert.deepEqual(plan.requiredApprovals,['Inner Council']);
  assert.equal(box.identify(JSON.stringify(record)).home,'leadership');
 }
});

test('The Mentor note made in game is accepted by the Sovereign Archive and approves nothing',()=>{
 const plan=read('squire-plan.json').record,note=read('mentor-note.json').record;
 assert.equal(note.authority,'Non-binding Mentor note');
 const decision={confirmed:true,reviewer:'Rumor',reference:'X',notes:'Y',outcome:'Approved'};
 assert.equal(R.councilReview(plan,quests,note,decision).mentorReview.note.mentor,'Morth');
 assert.equal(box.identify(JSON.stringify(note)).home,'leadership');
});

test('The Inner Council decision made in game is accepted everywhere on the sites',()=>{
 const {record}=read('council-decision.json');
 const history=R.appendPathDecision([],record,quests);
 assert.equal(history.length,1);
 assert.equal(record.status,'Approved');
 // The decision never carries the Mentor's note; a Squire reads a note only once it is shared.
 assert.equal(record.mentorReview,null);
 // The approved Path supports deed petitions on the Mortal's Path.
 const quest=record.draft.mandatoryQuestIds[0];
 assert.equal(D.petition(record,quest,'Evidence BL-1',quests).questId,quest);
 assert.equal(box.identify(JSON.stringify(record)).home,'mortals');
 const revision=read('initiate-revision.json').record;
 assert.equal(R.appendPathDecision([],revision,quests)[0].status,'Revision required');
});

test('Deeds judged and credited in game are accepted by the sites, Favor counted once',()=>{
 const path=read('council-decision.json').record;
 const petition=read('deed-petition.json').record,judgment=read('deed-judgment.json').record,credit=read('favor-credit.json').record;
 // The petition matches what the Mortal's Path would make for the same quest and evidence.
 assert.deepEqual(D.petition(path,petition.questId,petition.evidence,quests),petition);
 // The judgment is exactly what the Sovereign Archive would accept for crediting.
 const decision={role:'Inner Council',confirmed:true,reviewer:credit.authorization.reviewer,reference:credit.authorization.reference};
 const siteCredit=D.creditFavor(path,judgment,quests,decision,[]);
 for(const k of ['schema','version','character','rank','draftId','questId','category','favor','deedReference'])assert.deepEqual(credit[k],siteCredit[k],k);
 assert.deepEqual({...credit.authorization,recordedAt:''},{...siteCredit.authorization,recordedAt:''});
 assert.throws(()=>D.creditFavor(path,judgment,quests,decision,[credit]),/Existing credit/,'the sites refuse a second credit too');
 // Promotion Readiness counts the deed and its Favor.
 const readiness=require('../editions/promotion-readiness.js');
 const r=readiness.assess({path,judgments:[judgment],credits:[credit],entryDate:'2026-09-01',asOf:'2026-12-11'},quests);
 assert.ok(r.gates.some(g=>/^Mandatory quests verified: 1 \//.test(g.name)));
 assert.equal(r.favor.traditional.authorized+r.favor.legacy.authorized,credit.favor);
 for(const record of [petition,judgment,credit])assert.ok(box.identify(JSON.stringify(record)).ok,record.schema);
});

test('The Epic Quest made in game passes the sites’ own checks, through to its 100 Favor',()=>{
 const E=require('../editions/ascension-epic.js');
 const path=read('council-decision.json').record;
 const customization=read('epic-customization.json').record,review=read('epic-review.json').record;
 const petition=read('epic-petition.json').record,judgment=read('epic-judgment.json').record,credit=read('epic-credit.json').record;
 const decision={confirmed:true,role:'Inner Council',reviewer:review.review.reviewer,reference:review.review.reference,notes:review.review.notes,outcome:'Approved'};
 const siteReview=E.review(path,customization,quests,decision);
 for(const k of ['schema','version','customization','status','authority','favorAwarded'])assert.deepEqual(review[k],siteReview[k],k);
 assert.deepEqual({...review.review,recordedAt:''},{...siteReview.review,recordedAt:''});
 assert.equal(E.inspectPetition(path,petition,quests).questId,'UDL-E-0004','the final offering passes the Archive check');
 const auth={confirmed:true,role:'Inner Council',reviewer:credit.authorization.reviewer,reference:credit.authorization.reference};
 const siteCredit=E.credit(path,judgment,quests,auth,[]);
 for(const k of ['schema','character','rank','draftId','questId','category','favor','deedReference'])assert.deepEqual(credit[k],siteCredit[k],k);
 assert.throws(()=>E.credit(path,judgment,quests,auth,[credit]),/Existing Epic Quest credit/);
 const readiness=require('../editions/promotion-readiness.js');
 const r=readiness.assess({path,judgments:[judgment],credits:[credit],entryDate:'2026-01-01',asOf:'2026-12-11'},quests);
 assert.ok(r.gates.find(g=>/Epic Quest verified/.test(g.name)).ok);
 assert.equal(r.favor.epic.authorized,100);
 for(const record of [customization,review,petition,judgment,credit])assert.ok(box.identify(JSON.stringify(record)).ok,record.schema);
});

test('A Grand Campaign run in game passes the sites’ own campaign checks, through to reconciliation',()=>{
 const C=require('../editions/campaign-command.js');
 const active=read('campaign-operation-active.json').record,concluded=read('campaign-operation-concluded.json').record;
 assert.equal(C.validate(active).status,'Active');
 assert.equal(C.validate(concluded).status,'Concluded');
 const assignment=read('campaign-assignment.json').record,petition=read('campaign-petition.json').record;
 const testimony=read('campaign-witness.json').record,judgment=read('campaign-judgment.json').record,credit=read('campaign-credit.json').record;
 assert.equal(C.inspectAssignment(active,quests,assignment).questId,assignment.questId);
 assert.equal(C.inspectPetition(active,quests,petition).assignment.character,'Bone');
 // The appointed Knight's testimony is compared whole with what the site would make.
 assert.equal(C.inspectJudgmentEvidence(active,quests,petition,testimony).assignment.questId,assignment.questId);
 // Reconciliation re-derives the judgment and the credit and compares them whole.
 const accepted=C.reconcile(concluded,quests,[judgment],[credit]);
 assert.equal(accepted.length,1);
 assert.equal(accepted[0].favor,assignment.potentialFavor);
 assert.throws(()=>C.reconcile(concluded,quests,[judgment],[credit,credit]),/Duplicate campaign credit/);
 for(const record of [active,assignment,petition,testimony,judgment,credit])assert.ok(box.identify(JSON.stringify(record)).ok,record.schema);
});

test('Admissions made in game are accepted by the sites; promotions name the next rank',()=>{
 const A=require('../editions/admission.js');
 const admission=read('admission.json').record;
 assert.equal(A.validate(admission).rank,'Initiate');
 assert.equal(A.memberRecord(admission,'Morth').entry,admission.admittedOn,'the Codex can still import it');
 assert.equal(box.identify(JSON.stringify(admission)).home,'mortals');
 const promotion=read('promotion.json').record;
 assert.deepEqual([promotion.previousRank,promotion.rank,promotion.mentor],['Initiate','Squire','Morth']);
 assert.equal(promotion.review.role,'Inner Council');
});

test('The addon screens work for a Squire, a Mentor and Inner Council in a simulated client',()=>{
 const log=execFileSync('lua5.1',['tests/addon/panel.lua'],{cwd:root,encoding:'utf8'});
 assert.match(log,/Black Ledger screens passed/);
});

test('The addon catalog is generated from the site catalog',()=>{
 const before=fs.readFileSync(path.join(root,'addon/UDLBlackLedger/Catalog.lua'),'utf8');
 execFileSync('python3',['tools/build-addon-catalog.py'],{cwd:root});
 assert.equal(fs.readFileSync(path.join(root,'addon/UDLBlackLedger/Catalog.lua'),'utf8'),before,'Run python3 tools/build-addon-catalog.py');
});

test('The addon loads the Path and courier files in order',()=>{
 const toc=fs.readFileSync(path.join(root,'addon/UDLBlackLedger/UDLBlackLedger.toc'),'utf8');
 const files=toc.split(/\r?\n/).filter(l=>l.trim()&&!l.startsWith('#'));
 for(const f of ['Records.lua','Courier.lua'])assert.ok(files.indexOf(f)>files.indexOf('Catalog.lua'),f+' loads after the catalog');
 assert.ok(files.indexOf('Panel.lua')===files.length-2&&files[files.length-1]==='Trackers.lua','the panel loads last, then the trackers built on it');
});

test('A Knight examination made in game carries the member’s evidence unchanged and awards nothing',()=>{
 const petition=read('deed-petition.json'),{text,record}=read('knight-examination.json');
 assert.equal(record.schema,'udl.knight-examination');
 assert.ok(text.includes('"petition":'+petition.text.trim()),'the evidence is embedded byte for byte');
 assert.deepEqual(record.examiner.role,'Knight');
 assert.equal(record.recommendation,'Recommend approval');
 assert.deepEqual(record.checks,{pathConfirmed:true,objectivesVerified:true,duplicateCheckClear:true});
 assert.equal(record.authority,'Recommendation only');
 assert.equal(record.favorAwarded,false);
 const quest=JSON.parse(fs.readFileSync('editions/data.json','utf8')).quests.find(q=>q.id===petition.record.questId);
 assert.equal(record.favorRecommended,quest.favor,'the recommended Favor is the quest’s own');
});
