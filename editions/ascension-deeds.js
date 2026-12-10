'use strict';
(function(root){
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
if(history.some(x=>x.status==='Verified'&&x.petition?.character.trim().toLowerCase()===p.character.trim().toLowerCase()&&x.petition.rank===p.rank&&x.petition.questId===p.questId))throw Error('Prior verified deed exists; reconcile with official ledger before further credit');
return {schema:'udl.deed-review',version:1,petition:p,status:decision.outcome,review:{role:'Inner Council',reviewer:decision.reviewer.trim(),reference:decision.reference.trim(),notes:decision.notes.trim(),recordedAt:new Date().toISOString()},favorProposed:decision.outcome==='Verified'?quests.find(q=>q.id===p.questId).favor:0,authority:'Unverified manual record',favorAwarded:false};
}
const api={petition,reviewDeed};if(typeof module==='object'&&module.exports)module.exports=api;else root.UDLDeeds=api;
})(typeof globalThis!=='undefined'?globalThis:this);
