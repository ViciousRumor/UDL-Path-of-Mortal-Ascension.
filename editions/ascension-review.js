'use strict';
(function(root){
function validatePath(d,quests){
if(!d||d.schema!=='udl.ascension-plan'||d.version!==1||!['Initiate','Squire'].includes(d.rank)||d.status!=='Draft')throw Error('Invalid draft format');
for(const k of ['draftId','character','createdAt'])if(typeof d[k]!=='string'||!d[k].trim()||d[k].length>200)throw Error('Invalid '+k);
if(!Number.isFinite(Date.parse(d.createdAt)))throw Error('Invalid creation date');
if(d.rank==='Squire'&&(typeof d.mentor!=='string'||!d.mentor.trim()||d.mentor.length>100))throw Error('Assigned Mentor required');
const rows=quests.filter(q=>q.rank===d.rank), mandatory=rows.filter(q=>q.type==='Mandatory'), elective=rows.filter(q=>q.type==='Elective');
function ids(v){if(!Array.isArray(v)||v.some(x=>typeof x!=='string')||new Set(v).size!==v.length)throw Error('Invalid or duplicate quest IDs');return v;}
const m=ids(d.mandatoryQuestIds),e=ids(d.electiveQuestIds);
if(m.length!==mandatory.length||mandatory.some(q=>!m.includes(q.id)))throw Error('Mandatory assignments cannot be omitted or substituted');
if(e.some(id=>!elective.some(q=>q.id===id)))throw Error('Invalid elective assignment');
const favor=elective.filter(q=>e.includes(q.id)).reduce((n,q)=>n+q.favor,0);
if(favor!==d.plannedElectiveFavor||favor<(d.rank==='Initiate'?30:80))throw Error('Elective Favor mismatch or insufficient selection');
const approvals=d.rank==='Squire'?['Assigned Knight Mentor','Inner Council']:['Inner Council'];
if(JSON.stringify(d.requiredApprovals)!==JSON.stringify(approvals))throw Error('Incorrect approval sequence');
return {character:d.character,rank:d.rank,mentor:d.rank==='Squire'?d.mentor:null,draftId:d.draftId,mandatoryQuestIds:[...m],electiveQuestIds:[...e],plannedElectiveFavor:favor,requiredApprovals:approvals,status:'Draft'};
}
function mentorReview(d,quests,decision){
const plan=validatePath(d,quests);
if(plan.rank!=='Squire')throw Error('Mentor review applies only to Squires');
if(!decision||typeof decision.reviewer!=='string'||decision.reviewer.trim().toLowerCase()!==plan.mentor.trim().toLowerCase())throw Error('Reviewer must match the declared assigned Mentor');
if(!['Approved','Revision required'].includes(decision.outcome))throw Error('Invalid review outcome');
for(const k of ['reference','notes'])if(typeof decision[k]!=='string'||!decision[k].trim()||decision[k].length>4000)throw Error('Review reference and notes required');
return {schema:'udl.ascension-mentor-review',version:1,draft:d,review:{reviewer:decision.reviewer.trim(),outcome:decision.outcome,reference:decision.reference.trim(),notes:decision.notes.trim(),recordedAt:new Date().toISOString()},status:decision.outcome==='Approved'?'Awaiting Inner Council':'Revision required',authority:'Unverified manual record'};
}
function councilReview(d,quests,mentor,decision){
const p=validatePath(d,quests);
if(!decision||decision.confirmed!==true)throw Error('Independent Council authorization confirmation required');
if(!['Approved','Revision required','Rejected'].includes(decision.outcome))throw Error('Invalid Council decision');
for(const k of ['reviewer','reference','notes'])if(typeof decision[k]!=='string'||!decision[k].trim()||decision[k].length>4000)throw Error('Council reviewer, reference and notes required');
if(p.rank==='Squire'&&decision.outcome==='Approved'){
if(!mentor||mentor.schema!=='udl.ascension-mentor-review'||mentor.version!==1||mentor.status!=='Awaiting Inner Council'||JSON.stringify(mentor.draft)!==JSON.stringify(d)||mentor.review?.outcome!=='Approved')throw Error('Matching Mentor approval required for this exact draft');
mentorReview(d,quests,mentor.review);
}
return {schema:'udl.ascension-council-review',version:1,draft:d,mentorReview:mentor||null,review:{reviewer:decision.reviewer.trim(),reference:decision.reference.trim(),notes:decision.notes.trim(),outcome:decision.outcome,recordedAt:new Date().toISOString()},status:decision.outcome,authority:'Unverified manual record'};
}
const api={validatePath,mentorReview,councilReview};if(typeof module==='object'&&module.exports)module.exports=api;else root.UDLPathReview=api;
})(typeof globalThis!=='undefined'?globalThis:this);
