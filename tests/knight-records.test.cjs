const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
const path=require('node:path');
const dir=path.join(__dirname,'..','editions');
const source=fs.readFileSync(path.join(dir,'knight-v61.js'),'utf8');
const context=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(dir,'rank-rules.js'),'utf8'),context);
for(const [start,end] of [['function councilCompletionEntry(','\nlet history='],['function recordDraft(','\nconst rec=']]){
 const a=source.indexOf(start),b=source.indexOf(end,a);
 assert.ok(a>=0&&b>a,'Expected function boundaries');
 vm.runInContext(source.slice(a,b),context);
}
const totals=vm.runInContext('historyTotals',context);
const draft=vm.runInContext('recordDraft',context);
const quests=JSON.parse(fs.readFileSync(path.join(dir,'data.json'),'utf8')).quests;
const mandatory=quests.filter(q=>q.rank==='Initiate'&&q.type==='Mandatory'&&!q.pool&&!q.finalStep);
const entry=(q,i)=>({quest:q.id,id:'TEST-'+i,ref:'SIMULATED-'+i});
const history=entries=>({character:'TestInitiate',rank:'Initiate',entries});
test('full Initiate mandatory history totals 150',()=>{const t=totals(history(mandatory.map(entry)),quests);assert.equal(t.m,150);assert.equal(t.mandatory.size,13);});
test('duplicate assignment IDs rejected case insensitively',()=>assert.throws(()=>totals(history([entry(mandatory[0],1),{...entry(mandatory[1],2),id:'test-1'}]),quests),/Duplicate/));
test('repeated mandatory quest rejected',()=>assert.throws(()=>totals(history([entry(mandatory[0],1),entry(mandatory[0],2)]),quests),/already recorded/));
test('wrong rank and unknown quest rejected',()=>{for(const q of [quests.find(q=>q.rank==='Squire'),{id:'UNKNOWN'}])assert.throws(()=>totals(history([entry(q,1)]),quests),/Unknown quest or wrong rank/);});
const record={rank:'Initiate',character:'TestInitiate',knight:'TestKnight',refs:'SIMULATED',entry:'2026-11-01',asof:'2026-12-01',mandatoryFavor:150,electiveFavor:30,epic:false,mandatory:true,legacy:true,approval:true};
test('Initiate exact 30-day boundary',()=>{assert.match(draft(record),/\[x\] Minimum duration/);assert.match(draft({...record,asof:'2026-11-30'}),/\[ \] Minimum duration/);});
test('approval remains required',()=>assert.match(draft({...record,approval:false}),/Outstanding requirements remain/));
test('excess mandatory Favor rejected',()=>assert.throws(()=>draft({...record,mandatoryFavor:151}),/exceeds baseline/));

const squire={...record,rank:'Squire',entry:'2026-01-31',asof:'2026-04-30',mandatoryFavor:320,electiveFavor:80,epic:true,mentor:true,mentorName:'TestMentor',order:true,conduct:true,ceremony:true};
test('Squire three calendar months clamp end of month',()=>{assert.match(draft(squire),/\[x\] Minimum duration/);assert.match(draft({...squire,asof:'2026-04-29'}),/\[ \] Minimum duration/);});
test('Squire 500 Favor is not automatic Knighthood',()=>{assert.match(draft(squire),/Verified Favor: 500/);assert.match(draft(squire),/confirm official decision/i);for(const flag of ['approval','mentor','epic','order','conduct','ceremony','legacy','mandatory'])assert.match(draft({...squire,[flag]:false}),/Outstanding requirements remain/);});
test('Squire mentor must be named',()=>assert.match(draft({...squire,mentorName:''}),/\[ \] Mentor/));
test('duplicate Epic completion rejected',()=>{const q=quests.find(q=>q.rank==='Squire'&&q.type==='Epic');assert.ok(q);assert.throws(()=>totals({character:'TestSquire',rank:'Squire',entries:[entry(q,1),entry(q,2)]},quests),/Epic Quest already recorded/);});

for(const [start,end] of [['function judgmentReport(','\nconst rf='],['function reviewedCompletion(','\nconst awardRef=']]){
 const a=source.indexOf(start),b=source.indexOf(end,a);
 assert.ok(a>=0&&b>a);
 vm.runInContext(source.slice(a,b),context);
}
const complete=vm.runInContext('reviewedCompletion',context);
const assignment={character:'TestInitiate',rank:'Initiate',quest:mandatory[0].id+' '+mandatory[0].name,assignment:'TEST-REVIEW',knight:'TestKnight',favor:mandatory[0].favor};
const review={reviewer:'TestReviewer',report:'Simulated report',evidence:'Simulated evidence',reason:'Simulated judgment',decision:'Recommend approval',original:true,objectives:true,duplicate:true,confirmed:true,councilMember:'TestCouncil',ref:'SIMULATED-FINAL'};
test('authorized review adds exactly one catalog completion',()=>{const h=complete(assignment,review,history([]),quests);assert.equal(h.entries.length,1);assert.equal(h.entries[0].councilMember,'TestCouncil');assert.equal(totals(h,quests).m,assignment.favor);assert.throws(()=>complete(assignment,review,h,quests),/Duplicate/);});
test('every review confirmation is required',()=>{for(const key of ['original','objectives','duplicate','confirmed'])assert.throws(()=>complete(assignment,{...review,[key]:false},history([]),quests));for(const key of ['ref','councilMember'])assert.throws(()=>complete(assignment,{...review,[key]:''},history([]),quests),/Inner Council member/);});
test('tampered Favor and wrong member rejected',()=>{assert.throws(()=>complete({...assignment,favor:999},review,history([]),quests),/manual ledger/);assert.throws(()=>complete({...assignment,character:'Other'},review,history([]),quests),/matching member/);});
test('rejected recommendation cannot award Favor',()=>assert.throws(()=>complete(assignment,{...review,decision:'Rejected'},history([]),quests),/Approval recommendation required/));

 
// Promotion reports must distinguish local reconciliation from official approval.
for(const [start,end] of [['function favorReconciliation(','function dashboardData('],['function promotionReconciliation(','\nfunction renderReadiness(']]){
 const a=source.indexOf(start),b=source.indexOf(end,a);
 assert.ok(a>=0&&b>a);
 vm.runInContext(source.slice(a,b),context);
}
context.qs=quests;
context.directory=[];
context.history=null;
context.historyVerified=false;
context.directoryKey=b=>JSON.stringify([b.character,b.rank]);
const report=vm.runInContext('promotionReport',context);
const readiness=vm.runInContext('promotionReadiness',context);
test('promotion report explicitly flags missing history',()=>{
 context.directory=[];context.history=null;
 assert.match(report(record),/history unavailable/i);
 assert.match(report(record),/reconciliation required before authorized decision/);
});
test('promotion report flags mismatched totals',()=>{
 context.directory=[];context.history=history([]);
 assert.match(report(record),/Favor discrepancy/);
 assert.match(report(record),/reconciliation required before authorized decision/);
});
test('unrelated member history cannot reconcile promotion',()=>{
 context.directory=[];context.history={...history([]),character:'Other'};
 assert.match(report(record),/history unavailable/i);
});
test('matching history still requires independent verification',()=>{
 context.directory=[];context.history=history(mandatory.map(entry));
 assert.match(report({...record,electiveFavor:0}),/independent ledger verification still required/i);
});
test('readiness cannot substitute for Knight authorization',()=>{
 assert.match(readiness(record).status,/authorized decision still required/i);
 assert.match(readiness({...record,approval:false}).status,/Outstanding/);
});

test('matching imported history remains unverified until session confirmation',()=>{
 context.directory=[];context.history=history(mandatory.map(entry));context.historyVerified=false;
 const b={...record,electiveFavor:0};
 assert.match(report(b),/not been confirmed against the ledger in this session/);
 assert.match(report(b),/reconciliation required before authorized decision/);
 context.historyVerified=true;
 assert.doesNotMatch(report(b),/reconciliation required before authorized decision/);
 assert.match(report(b),/independent ledger verification still required/i);
 context.historyVerified=false;
});

const transitionStart=source.indexOf('function prepareSquireTransition(');
const transitionEnd=source.indexOf('function promotionReconciliation(',transitionStart);
assert.ok(transitionStart>=0&&transitionEnd>transitionStart);
vm.runInContext(source.slice(transitionStart,transitionEnd),context);
const transition=vm.runInContext('prepareSquireTransition',context);
const elective=quests.find(q=>q.rank==='Initiate'&&q.type==='Elective'&&q.favor>0);
assert.ok(elective);
const completedHistory=history([...mandatory.map(entry),...Array.from({length:Math.ceil(30/elective.favor)},(_,i)=>entry(elective,100+i))]);
const finalRecord={...record,electiveFavor:totals(completedHistory,quests).e};
const prior={record:{...record,mandatoryFavor:0},history:null,assignments:[]};
const decision={confirmed:true,knight:'TestKnight',ref:'SIMULATED-PROMOTION',mentor:'TestMentor',officer:'TestOfficer',officerRef:'SIMULATED-OFFICER'};
test('Squire transition preserves final Initiate snapshot and resets Favor',()=>{
 const rows=transition([prior],finalRecord,completedHistory,true,decision,quests);
 assert.equal(rows.length,2);assert.equal(rows[0].record.mandatoryFavor,150);
 assert.equal(rows[0].history.entries.length,completedHistory.entries.length);
 assert.equal(rows[1].record.rank,'Squire');assert.equal(rows[1].record.entry,finalRecord.asof);
 assert.equal(rows[1].record.mentorName,decision.mentor);
 for(const k of ['mandatoryFavor','electiveFavor'])assert.equal(rows[1].record[k],0);
 for(const k of ['epic','approval','mandatory','legacy','mentor','order','conduct','ceremony'])assert.equal(rows[1].record[k],false);
 assert.equal(prior.record.mandatoryFavor,0);
 assert.throws(()=>transition(rows,finalRecord,completedHistory,true,decision,quests),/already exists/);
});
test('Squire transition rejects missing authorization or eligibility',()=>{
 for(const k of ['confirmed','knight','ref','mentor','officer','officerRef'])assert.throws(()=>transition([prior],finalRecord,completedHistory,true,{...decision,[k]:false},quests));
 assert.throws(()=>transition([prior],{...finalRecord,approval:false},completedHistory,true,decision,quests),/Outstanding/);
 assert.throws(()=>transition([prior],finalRecord,completedHistory,false,decision,quests),/Reconcile/);
 assert.throws(()=>transition([],finalRecord,completedHistory,true,decision,quests),/Save Initiate/);
});

const admissionStart=source.indexOf('function prepareInitiateAdmission(');
assert.ok(admissionStart>=0&&transitionStart>admissionStart);
vm.runInContext(source.slice(admissionStart,transitionStart),context);
const admit=vm.runInContext('prepareInitiateAdmission',context);
const recruit={...record,rank:'Recruit',entry:'',asof:'',mandatoryFavor:0,electiveFavor:0,mentorName:'',epic:false};
const recruitRow={record:recruit,history:null,assignments:[]};
const admission={confirmed:true,knight:'Recorder',ref:'SIMULATED-ADMISSION',date:'2026-12-01'};
test('Recruit admission has no duration or Favor gate and preserves prior record',()=>{
 const rows=admit([recruitRow],recruit,admission);
 assert.equal(rows.length,2);assert.equal(rows[0].record.rank,'Recruit');
 assert.equal(rows[1].record.rank,'Initiate');assert.equal(rows[1].record.entry,admission.date);
 assert.equal(rows[1].record.mandatoryFavor,0);assert.equal(rows[1].record.electiveFavor,0);
 assert.equal(rows[1].record.mentorName,'');assert.equal(rows[1].record.approval,false);
 assert.equal(rows[1].promotion.ref,admission.ref);
 assert.throws(()=>admit(rows,recruit,admission),/already exists/);
});
test('Recruit admission rejects undocumented or invalid decisions',()=>{
 for(const k of ['confirmed','knight','ref','date'])assert.throws(()=>admit([recruitRow],recruit,{...admission,[k]:false}));
 assert.throws(()=>admit([recruitRow],recruit,{...admission,date:'2026-02-30'}));
 assert.throws(()=>admit([],recruit,admission),/Save Recruit/);
 assert.throws(()=>admit([recruitRow],record,admission),/Recruit record required/);
});

const knightStart=source.indexOf('function prepareKnightCompletion(');
assert.ok(knightStart>=0&&admissionStart>knightStart);
vm.runInContext(source.slice(knightStart,admissionStart),context);
const finishKnight=vm.runInContext('prepareKnightCompletion',context);
const sqMandatory=quests.filter(q=>q.rank==='Squire'&&q.type==='Mandatory'&&!q.pool&&!q.finalStep);
const sqElective=quests.find(q=>q.rank==='Squire'&&q.type==='Elective'&&q.favor>0);
const sqEpic=quests.find(q=>q.rank==='Squire'&&q.type==='Epic');
const sqHistory={character:squire.character,rank:'Squire',entries:[...sqMandatory.map(entry),...Array.from({length:Math.ceil(80/sqElective.favor)},(_,i)=>entry(sqElective,100+i)),entry(sqEpic,999)]};
const sqFinal={...squire,electiveFavor:totals(sqHistory,quests).e};
const sqRow={record:sqFinal,history:sqHistory,assignments:[]};
const knightDecision={confirmed:true,knight:'Recorder',ref:'SIMULATED-KNIGHT',ceremonyRef:'SIMULATED-CEREMONY',date:sqFinal.asof};
test('Knighthood records completed ceremony and preserves final Squire history',()=>{
 const rows=finishKnight([sqRow],sqFinal,sqHistory,true,knightDecision,quests);
 assert.equal(rows[0].knighthood.to,'Knight');assert.equal(rows[0].knighthood.ceremonyRef,knightDecision.ceremonyRef);
 assert.equal(rows[0].history.entries.length,sqHistory.entries.length);assert.equal(sqRow.knighthood,undefined);
 assert.throws(()=>finishKnight(rows,sqFinal,sqHistory,true,knightDecision,quests),/already recorded/);
});
test('Knighthood rejects incomplete requirements or undocumented ceremony',()=>{
 for(const k of ['confirmed','knight','ref','ceremonyRef','date'])assert.throws(()=>finishKnight([sqRow],sqFinal,sqHistory,true,{...knightDecision,[k]:false},quests));
 assert.throws(()=>finishKnight([sqRow],sqFinal,sqHistory,false,knightDecision,quests),/Reconcile/);
 assert.throws(()=>finishKnight([sqRow],{...sqFinal,ceremony:false},sqHistory,true,knightDecision,quests),/Outstanding/);
});

const mentorStart=source.indexOf('function validateMentorHistory('),mentorEnd=source.indexOf('function validateDirectory(',mentorStart);
assert.ok(mentorStart>=0&&mentorEnd>mentorStart);
vm.runInContext(source.slice(mentorStart,mentorEnd),context);
const changeMentor=vm.runInContext('prepareMentorChange',context);
const validateMentor=vm.runInContext('validateMentorHistory',context);
test('Inner Council reassignment preserves original assignment and resets evaluation',()=>{
 const rows=transition([prior],finalRecord,completedHistory,true,decision,quests);
 const key=context.directoryKey(rows[1].record);
 const d={confirmed:true,mentor:'NewMentor',officer:'CouncilMember',ref:'SIMULATED-REASSIGN',date:rows[1].record.entry};
 const next=changeMentor(rows,key,d);
 assert.equal(next[1].record.mentorName,d.mentor);
 assert.equal(next[1].mentorHistory[0].previous,decision.mentor);
 assert.equal(next[1].promotion.mentor,decision.mentor);
 assert.equal(next[1].record.mentor,false);
 assert.throws(()=>validateMentor({...next[1],record:{...next[1].record,mentorName:'Unauthorized'}}),/documented/);
 for(const k of ['confirmed','mentor','officer','ref','date'])assert.throws(()=>changeMentor(rows,key,{...d,[k]:false}));
 assert.throws(()=>changeMentor(rows,key,{...d,date:'1900-01-01'}));
});

const dashStart=source.indexOf('function mentorshipDashboard('),dashEnd=source.indexOf('function renderMentorshipDashboard(',dashStart);
assert.ok(dashStart>=0&&dashEnd>dashStart);
vm.runInContext(source.slice(dashStart,dashEnd),context);
const mentorDash=vm.runInContext('mentorshipDashboard',context);
test('one Knight may mentor multiple Squires without an assignment limit',()=>{
 const rows=transition([prior],finalRecord,completedHistory,true,decision,quests);
 const a=rows[1],b={...a,record:{...a.record,character:'SecondSquire'}},c={...a,record:{...a.record,character:'ThirdSquire'}};
 const groups=mentorDash([a,b,c]);
 assert.equal(groups.length,1);assert.equal(groups[0].mentor,decision.mentor);assert.equal(groups[0].squires.length,3);
 assert.equal(mentorDash([a,{...b,knighthood:{to:'Knight'}}])[0].squires.length,1);
});
test('mentorship dashboard distinguishes undocumented assignments',()=>{
 const rows=transition([prior],finalRecord,completedHistory,true,decision,quests);
 const a=rows[1];assert.equal(mentorDash([{...a,promotion:undefined}])[0].mentor,'Unverified assignment');
});

for(const [a,b] of [['function validateExistingKnights(','function existingKnightRegistry('],['function validateMembershipReviews(','function recordedMentorNames('],['function validateAdministrativeBackup(','const unifiedBackupButton']]){const start=source.indexOf(a),end=source.indexOf(b,start);assert.ok(start>=0&&end>start);vm.runInContext(source.slice(start,end),context);}
const validateRegistry=vm.runInContext('validateExistingKnights',context),membershipReviewTest=vm.runInContext('prepareMembershipReview',context),latestReview=vm.runInContext('latestMembership',context),backup=vm.runInContext('validateAdministrativeBackup',context);
const registered={character:'Veteran',recorder:'Recorder',ref:'SIMULATED',date:'2026-12-01'};
test('registry rejects duplicate names and impossible dates',()=>{assert.equal(validateRegistry([registered]).length,1);assert.throws(()=>validateRegistry([registered,{...registered,character:' veteran '}]),/Duplicate/);assert.throws(()=>validateRegistry([{...registered,date:'2026-02-30'}]));});
test('membership checks preserve history and select latest dated review',()=>{const d={...registered,status:'Confirmed current',confirmed:true};const rows=membershipReviewTest([],['Veteran'],d);const next=membershipReviewTest(rows,['Veteran'],{...d,date:'2026-12-02',status:'Not confirmed'});assert.equal(rows.length,1);assert.equal(latestReview(next,'veteran').status,'Not confirmed');assert.throws(()=>membershipReviewTest([],[],d));assert.throws(()=>membershipReviewTest([],['Veteran'],{...d,confirmed:false}));});
test('unified backup rejects unsupported versions, overlapping Knights and orphan reviews',()=>{context.validateDirectory=()=>{};context.knightDirectory=items=>items;const b={version:1,directory:[],existingKnights:[registered],membership:[]};assert.equal(backup(b,quests).version,1);assert.throws(()=>backup({...b,version:2},quests));assert.throws(()=>backup({...b,directory:[registered]},quests),/Overlapping/);assert.throws(()=>backup({...b,membership:[{...registered,character:'Unknown',status:'Confirmed current'}]},quests),/lacks/);});

test('campaign Favor cannot satisfy elective promotion requirement',()=>{const campaign=quests.filter(q=>q.rank==='Initiate'&&q.type==='Campaign');const t=totals(history([...mandatory,...campaign].map(entry)),quests);assert.equal(t.m,150);assert.equal(t.e,0);assert.equal(t.campaign,240);assert.match(draft({...record,electiveFavor:t.e}),/Outstanding requirements remain/);});
