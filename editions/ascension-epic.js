'use strict';
(function(root){
const chapters=['Revelation','Preparation','Ordeal','Offering','Judgment','Ascension'];
function customize(path,quests,input){
if(path?.schema!=='udl.ascension-council-review'||path.status!=='Approved'||path.review?.outcome!=='Approved'||path.draft?.rank!=='Squire')throw Error('Approved Squire Path required');
const d=path.draft,qid=input?.questId||d.proposedEpicQuestId,q=quests.find(q=>q.id===qid&&q.rank==='Squire'&&q.type==='Epic');
if(!q)throw Error('Choose the Epic Quest framework');
if(input?.confirmed!==true||typeof input.mentor!=='string'||input.mentor.trim().toLowerCase()!==d.mentor.trim().toLowerCase())throw Error('Confirm current assigned Mentor independently');
for(const k of ['reference','benefit','evidence'])if(typeof input[k]!=='string'||!input[k].trim()||input[k].length>4000)throw Error('Required: '+k);
if(!Array.isArray(input.chapters)||input.chapters.length!==6)throw Error('All six chapters required');
const steps=chapters.map((name,i)=>{const c=input.chapters[i];if(c?.name!==name||typeof c.objective!=='string'||!c.objective.trim()||c.objective.length>4000)throw Error('Objective required for '+name);return {name,objective:c.objective.trim()};});
return {schema:'udl.epic-customization',version:1,draftId:d.draftId,character:d.character,mentor:d.mentor,questId:q.id,frameworkObjectives:q.objectives||[q.body],chapters:steps,benefit:input.benefit.trim(),evidence:input.evidence.trim(),reference:input.reference.trim(),plannedFavor:100,status:'Awaiting Inner Council',authority:'Unverified manual record',createdAt:new Date().toISOString()};
}
function review(path,record,quests,decision){
if(record?.schema!=='udl.epic-customization'||record.version!==1||!Number.isFinite(Date.parse(record.createdAt)))throw Error('Invalid customization record');
const expected=customize(path,quests,{...record,confirmed:true});expected.createdAt=record.createdAt;
for(const k of Object.keys(expected))if(JSON.stringify(expected[k])!==JSON.stringify(record[k]))throw Error('Customization mismatch: '+k);
if(decision?.confirmed!==true||decision.role!=='Inner Council'||!['Approved','Revision required','Rejected'].includes(decision.outcome))throw Error('Independent Council decision required');
for(const k of ['reviewer','reference','notes'])if(typeof decision[k]!=='string'||!decision[k].trim()||decision[k].length>4000)throw Error('Required: '+k);
return {schema:'udl.epic-review',version:1,customization:record,status:decision.outcome,review:{role:'Inner Council',reviewer:decision.reviewer.trim(),reference:decision.reference.trim(),notes:decision.notes.trim(),recordedAt:new Date().toISOString()},authority:'Unverified manual record',favorAwarded:false};
}
function inspectPetition(path,packet,quests){
if(packet?.schema!=='udl.epic-petition'||packet.version!==1||packet.status!=='Prepared'||packet.authority!=='Unverified manual record'||!Number.isFinite(Date.parse(packet.createdAt)))throw Error('Invalid evidence packet');
const r=packet.review;
if(r?.status!=='Approved'||!Number.isFinite(Date.parse(r.review?.recordedAt)))throw Error('Approved trial required');
const expected=review(path,r.customization,quests,{...r.review,outcome:r.status,confirmed:true});expected.review.recordedAt=r.review.recordedAt;
for(const k of Object.keys(expected))if(JSON.stringify(expected[k])!==JSON.stringify(r[k]))throw Error('Trial decision mismatch: '+k);
if(JSON.stringify(packet.chapters)!==JSON.stringify(chapters)||typeof packet.evidence!=='string'||!packet.evidence.trim()||packet.evidence.length>12000)throw Error('Six chapter declarations and evidence required');
return r.customization;
}
function judge(path,packet,quests,decision){
inspectPetition(path,packet,quests);
if(decision?.confirmed!==true||decision.role!=='Inner Council'||!['Verified','Revision required','Rejected'].includes(decision.outcome))throw Error('Independent Council judgment required');
for(const k of ['reviewer','reference','notes'])if(typeof decision[k]!=='string'||!decision[k].trim()||decision[k].length>4000)throw Error('Required: '+k);
return {schema:'udl.epic-judgment',version:1,packet,status:decision.outcome,review:{role:'Inner Council',reviewer:decision.reviewer.trim(),reference:decision.reference.trim(),notes:decision.notes.trim(),recordedAt:new Date().toISOString()},favorProposed:decision.outcome==='Verified'?100:0,favorAwarded:false,authority:'Unverified manual record'};
}
function credit(path,judgment,quests,authorization,history=[]){
if(judgment?.status!=='Verified'||!Number.isFinite(Date.parse(judgment.review?.recordedAt)))throw Error('Verified Epic Quest judgment required');
const expected=judge(path,judgment.packet,quests,{...judgment.review,outcome:'Verified',confirmed:true});expected.review.recordedAt=judgment.review.recordedAt;
for(const k of Object.keys(expected))if(JSON.stringify(expected[k])!==JSON.stringify(judgment[k]))throw Error('Judgment mismatch: '+k);
if(authorization?.confirmed!==true||authorization.role!=='Inner Council')throw Error('Independent Council credit authorization required');
for(const k of ['reviewer','reference'])if(typeof authorization[k]!=='string'||!authorization[k].trim()||authorization[k].length>4000)throw Error('Required: '+k);
if(!Array.isArray(history)||history.length>=2000)throw Error('Valid credit history required');
const d=path.draft;if(history.some(c=>c.character?.trim().toLowerCase()===d.character.trim().toLowerCase()&&c.rank==='Squire'&&c.category==='Epic'))throw Error('Existing Epic Quest credit. Reconcile official ledger before proceeding');
return {schema:'udl.favor-credit',version:1,character:d.character,rank:'Squire',draftId:d.draftId,questId:judgment.packet.review.customization.questId,category:'Epic',favor:100,deedReference:judgment.review.reference,authorization:{role:'Inner Council',reviewer:authorization.reviewer.trim(),reference:authorization.reference.trim(),recordedAt:new Date().toISOString()},authority:'Unverified manual record'};
}
const api={chapters,customize,review,inspectPetition,judge,credit};if(typeof module==='object'&&module.exports)module.exports=api;else root.UDLEpic=api;
})(typeof globalThis!=='undefined'?globalThis:this);