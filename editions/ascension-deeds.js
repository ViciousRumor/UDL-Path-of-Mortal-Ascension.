'use strict';
(function(root){
// The Favor a quest is worth on this Path: on a Path planned with picks (the Mandatory pool, December 15, 2026)
// every Mandatory quest is worth the same, and the last step gives none.
function favorOn(q,path){const P=typeof module==='object'&&module.exports?require('./mandatory-picks.js'):root.UDLPicks;return P?P.favorOf(q,path&&path.draft):q.favor;}
function petition(path,questId,evidence,quests){
if(!path||path.schema!=='udl.ascension-council-review'||path.status!=='Approved'||path.review?.outcome!=='Approved')throw Error('Documented Path approval required');
const d=path.draft;
if(![...d.mandatoryQuestIds,...d.electiveQuestIds].includes(questId))throw Error('Quest is not on the reviewed Path');
const q=quests.find(x=>x.id===questId&&x.rank===d.rank);
if(!q)throw Error('Quest unavailable');
if(typeof evidence!=='string'||!evidence.trim()||evidence.length>12000)throw Error('Evidence reference and description required');
return {schema:'udl.deed-petition',version:1,character:d.character,rank:d.rank,draftId:d.draftId,questId,evidence:evidence.trim(),status:'Submitted',authority:'Unverified manual record'};
}
function reviewDeed(p,path,quests,decision,history=[]){
const expected=petition(path,p.questId,p.evidence,quests);
for(const k of Object.keys(expected))if(p[k]!==expected[k])throw Error('Petition does not match reviewed Path');
if(!decision||decision.confirmed!==true||decision.role!=='Inner Council')throw Error('Independent Inner Council decision required');
if(!['Verified','Revision required','Rejected'].includes(decision.outcome))throw Error('Invalid outcome');
for(const k of ['reviewer','reference','notes'])if(typeof decision[k]!=='string'||!decision[k].trim()||decision[k].length>4000)throw Error('Reviewer, reference and judgment required');
if(!Array.isArray(history))throw Error('History required');
if(history.some(x=>x.status==='Verified'&&x.petition?.character.trim().toLowerCase()===p.character.trim().toLowerCase()&&x.petition.rank===p.rank&&x.petition.questId===p.questId))throw Error('Prior verified deed exists. Reconcile with official ledger before further credit');
return {schema:'udl.deed-review',version:1,petition:p,status:decision.outcome,review:{role:'Inner Council',reviewer:decision.reviewer.trim(),reference:decision.reference.trim(),notes:decision.notes.trim(),recordedAt:new Date().toISOString()},favorProposed:decision.outcome==='Verified'?favorOn(quests.find(q=>q.id===p.questId),path):0,authority:'Unverified manual record',favorAwarded:false};
}
function creditFavor(path,deed,quests,authorization,history=[]){
if(!authorization||authorization.confirmed!==true||authorization.role!=='Inner Council')throw Error('Independent Inner Council credit authorization required');
for(const k of ['reviewer','reference'])if(typeof authorization[k]!=='string'||!authorization[k].trim()||authorization[k].length>4000)throw Error('Credit reviewer and official reference required');
if(!Array.isArray(history)||history.length>=2000)throw Error('Valid credit history required');
if(deed?.schema!=='udl.deed-review'||deed.version!==1||deed.status!=='Verified'||deed.favorAwarded!==false||!Number.isFinite(Date.parse(deed.review?.recordedAt)))throw Error('Verified deed record required');
const checked=reviewDeed(deed.petition,path,quests,{...deed.review,outcome:'Verified',confirmed:true});
checked.review.recordedAt=deed.review.recordedAt;for(const k of Object.keys(checked))if(JSON.stringify(checked[k])!==JSON.stringify(deed[k]))throw Error('Deed judgment does not match validated record');
const p=checked.petition;const q=quests.find(x=>x.id===p.questId);
if(!['Mandatory','Elective'].includes(q.type))throw Error('Unsupported credit category');
if(history.some(x=>x.character?.trim().toLowerCase()===p.character.trim().toLowerCase()&&x.rank===p.rank&&x.questId===p.questId))throw Error('Existing credit for this assignment. Reconcile before proceeding');
return {schema:'udl.favor-credit',version:1,character:p.character,rank:p.rank,draftId:p.draftId,questId:p.questId,category:q.type,favor:favorOn(q,path),deedReference:deed.review.reference,authorization:{role:'Inner Council',reviewer:authorization.reviewer.trim(),reference:authorization.reference.trim(),recordedAt:new Date().toISOString()},authority:'Unverified manual record'};
}
const api={petition,reviewDeed,creditFavor};if(typeof module==='object'&&module.exports)module.exports=api;else root.UDLDeeds=api;
})(typeof globalThis!=='undefined'?globalThis:this);
