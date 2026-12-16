'use strict';
(function(root){
function validatePath(d,quests){
if(!d||d.schema!=='udl.ascension-plan'||d.version!==1||!['Initiate','Squire'].includes(d.rank)||d.status!=='Draft')throw Error('Invalid draft format');
for(const k of ['draftId','character','createdAt'])if(typeof d[k]!=='string'||!d[k].trim()||d[k].length>200)throw Error('Invalid '+k);
if(!Number.isFinite(Date.parse(d.createdAt)))throw Error('Invalid creation date');
if(d.rank==='Squire'&&(typeof d.mentor!=='string'||!d.mentor.trim()||d.mentor.length>100))throw Error('Assigned Mentor required');
if(d.previousDraftId!==undefined&&d.previousDraftId!==null&&(typeof d.previousDraftId!=='string'||!d.previousDraftId.trim()||d.previousDraftId.length>200||d.previousDraftId===d.draftId))throw Error('Invalid predecessor draft');
const orders=['The Reapers','The Black Sentinels','The Cryptwalkers','The Eyes of Myrkul','The Boneforged','The Heralds of the Grave','The Reliquarians'];
if(d.proposedOrder!=null&&(d.rank!=='Squire'||!orders.includes(d.proposedOrder)))throw Error('Invalid proposed Sacred Order');
if(d.proposedEpicQuestId!=null&&(d.rank!=='Squire'||!quests.some(q=>q.id===d.proposedEpicQuestId&&q.rank==='Squire'&&q.type==='Epic')))throw Error('Invalid proposed Epic Quest');
const rows=quests.filter(q=>q.rank===d.rank), elective=rows.filter(q=>q.type==='Elective');
function ids(v){if(!Array.isArray(v)||v.some(x=>typeof x!=='string')||new Set(v).size!==v.length)throw Error('Invalid or duplicate quest IDs');return v;}
const m=ids(d.mandatoryQuestIds),e=ids(d.electiveQuestIds);
// The Mandatory pool (owner decisions, December 14 and 15, 2026): a Path drafted with picks holds 15 picked
// Mandatory quests and the last step. Older Paths keep the handbook's fixed Mandatory quests.
const picks=typeof module==='object'&&module.exports?require('./mandatory-picks.js'):root.UDLPicks;
if(!picks)throw Error('The Mandatory pool rules did not load. Reload the page.');
if(d.mandatoryPicks!==undefined&&d.mandatoryPicks!==true)throw Error('Invalid Mandatory picks');
picks.checkDraft(quests,d);
if(e.some(id=>!elective.some(q=>q.id===id)))throw Error('Invalid Sworn Oath');
if(picks.picked(d)&&e.some(id=>elective.find(q=>q.id===id).retired))throw Error('A Sworn Oath on this Path is no longer offered');
const favor=elective.filter(q=>e.includes(q.id)).reduce((n,q)=>n+q.favor,0);
if(favor!==d.plannedElectiveFavor||favor<(picks.picked(d)&&picks.RULES[d.rank]&&picks.RULES[d.rank].oath!==undefined?picks.RULES[d.rank].oath:(d.rank==='Initiate'?30:80)))throw Error('Oath Favor does not match or is too low');
// The Bone Tree of Myrkul (owner decision, December 14, 2026): a Path drafted from then on may not skip a row.
const boneTree=typeof module==='object'&&module.exports?require('./bone-tree.js'):root.UDLBoneTree;
if(!boneTree)throw Error('The Bone Tree rules did not load. Reload the page.');
if(boneTree.governs(d)){const t=boneTree.valid(quests,d.rank,e);if(!t.ok)throw Error(t.message);}
// Inner Council alone approves every Path (owner decision, December 11, 2026). Squire drafts made before then
// list the Mentor too; they remain valid, but the Mentor's approval is no longer required.
const given=JSON.stringify(d.requiredApprovals);
const allowed=d.rank==='Squire'?[JSON.stringify(['Inner Council']),JSON.stringify(['Assigned Knight Mentor','Inner Council'])]:[JSON.stringify(['Inner Council'])];
if(!allowed.includes(given))throw Error('Incorrect approval sequence');
const approvals=JSON.parse(given);
return {character:d.character,rank:d.rank,mentor:d.rank==='Squire'?d.mentor:null,draftId:d.draftId,...(picks.picked(d)?{mandatoryPicks:true}:{}),mandatoryQuestIds:[...m],electiveQuestIds:[...e],plannedElectiveFavor:favor,requiredApprovals:approvals,status:'Draft'};
}
function mentorReview(d,quests,decision){
const plan=validatePath(d,quests);
if(plan.rank!=='Squire')throw Error('Mentor review applies only to Squires');
if(!decision||typeof decision.reviewer!=='string'||decision.reviewer.trim().toLowerCase()!==plan.mentor.trim().toLowerCase())throw Error('Reviewer must match the declared assigned Mentor');
if(!['Approved','Revision required'].includes(decision.outcome))throw Error('Invalid review outcome');
for(const k of ['reference','notes'])if(typeof decision[k]!=='string'||!decision[k].trim()||decision[k].length>4000)throw Error('Review reference and notes required');
return {schema:'udl.ascension-mentor-review',version:1,draft:d,review:{reviewer:decision.reviewer.trim(),outcome:decision.outcome,reference:decision.reference.trim(),notes:decision.notes.trim(),recordedAt:new Date().toISOString()},status:decision.outcome==='Approved'?'Awaiting Inner Council':'Revision required',authority:'Unverified manual record'};
}
// The assigned Mentor may attach a note to a Squire's Path for Inner Council. It approves nothing.
function mentorNote(d,quests,input){
const plan=validatePath(d,quests);
if(plan.rank!=='Squire')throw Error('Mentor notes apply only to Squire Paths');
if(!input||typeof input.mentor!=='string'||input.mentor.trim().toLowerCase()!==plan.mentor.trim().toLowerCase())throw Error('Only the declared assigned Mentor can add a note');
if(typeof input.note!=='string'||!input.note.trim()||input.note.length>4000)throw Error('Write a note for Inner Council (up to 4,000 characters)');
return {schema:'udl.ascension-mentor-note',version:1,draft:d,note:{mentor:input.mentor.trim(),text:input.note.trim(),recordedAt:input.recordedAt||new Date().toISOString()},authority:'Non-binding Mentor note'};
}
function checkMentorRecord(d,quests,m){
if(m==null)return;
if(JSON.stringify(m.draft)!==JSON.stringify(d))throw Error('The Mentor record belongs to a different draft');
if(m.schema==='udl.ascension-mentor-note'){
 if(m.version!==1||m.authority!=='Non-binding Mentor note'||!Number.isFinite(Date.parse(m.note?.recordedAt)))throw Error('Invalid Mentor note');
 mentorNote(d,quests,{mentor:m.note.mentor,note:m.note.text,recordedAt:m.note.recordedAt});
 return;
}
if(m.schema==='udl.ascension-mentor-review'&&m.version===1){mentorReview(d,quests,m.review);return;}
throw Error('Unrecognized Mentor record');
}
function councilReview(d,quests,mentor,decision){
const p=validatePath(d,quests);
if(!decision||decision.confirmed!==true)throw Error('Independent Council authorization confirmation required');
if(!['Approved','Revision required','Rejected'].includes(decision.outcome))throw Error('Invalid Council decision');
for(const k of ['reviewer','reference','notes'])if(typeof decision[k]!=='string'||!decision[k].trim()||decision[k].length>4000)throw Error('Council reviewer, reference and notes required');
if(mentor!=null&&p.rank!=='Squire')throw Error('Only Squire Paths carry a Mentor record');
checkMentorRecord(d,quests,mentor);
return {schema:'udl.ascension-council-review',version:1,draft:d,mentorReview:mentor||null,review:{reviewer:decision.reviewer.trim(),reference:decision.reference.trim(),notes:decision.notes.trim(),outcome:decision.outcome,recordedAt:new Date().toISOString()},status:decision.outcome,authority:'Unverified manual record'};
}
function appendPathDecision(history,record,quests){
if(!Array.isArray(history)||history.length>=2000)throw Error('Invalid or full decision history');
if(!record||record.schema!=='udl.ascension-council-review'||record.version!==1||record.authority!=='Unverified manual record')throw Error('Invalid manual Council record');
const checked=councilReview(record.draft,quests,record.mentorReview,{...record.review,confirmed:true});
if(checked.status!==record.status||!Number.isFinite(Date.parse(record.review.recordedAt)))throw Error('Invalid decision metadata');
if(history.some(x=>x.draft.draftId===record.draft.draftId))throw Error('A decision for this draft already exists. Preserve it and prepare a new draft for revision');
const previous=record.draft.previousDraftId;
if(previous){const parent=history.find(x=>x.draft.draftId===previous);if(!parent)throw Error('Predecessor decision not found. Preserve prior record first');if(parent.draft.character.trim().toLowerCase()!==record.draft.character.trim().toLowerCase()||parent.draft.rank!==record.draft.rank)throw Error('Predecessor belongs to another character or rank');}
return [...history,JSON.parse(JSON.stringify(record))];
}
const api={validatePath,mentorReview,mentorNote,councilReview,appendPathDecision};if(typeof module==='object'&&module.exports)module.exports=api;else root.UDLPathReview=api;
})(typeof globalThis!=='undefined'?globalThis:this);
