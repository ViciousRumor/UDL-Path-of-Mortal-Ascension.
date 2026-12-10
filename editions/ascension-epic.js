'use strict';
(function(root){
const chapters=['Revelation','Preparation','Ordeal','Offering','Judgment','Ascension'];
function customize(path,quests,input){
if(path?.schema!=='udl.ascension-council-review'||path.status!=='Approved'||path.review?.outcome!=='Approved'||path.draft?.rank!=='Squire')throw Error('Approved Squire Path required');
const d=path.draft,q=quests.find(q=>q.id===d.proposedEpicQuestId&&q.rank==='Squire'&&q.type==='Epic');
if(!q)throw Error('Approved Path must identify an Epic Quest framework');
if(input?.confirmed!==true||typeof input.mentor!=='string'||input.mentor.trim().toLowerCase()!==d.mentor.trim().toLowerCase())throw Error('Confirm current assigned Mentor independently');
for(const k of ['reference','benefit','evidence'])if(typeof input[k]!=='string'||!input[k].trim()||input[k].length>4000)throw Error('Required: '+k);
if(!Array.isArray(input.chapters)||input.chapters.length!==6)throw Error('All six chapters required');
const steps=chapters.map((name,i)=>{const c=input.chapters[i];if(c?.name!==name||typeof c.objective!=='string'||!c.objective.trim()||c.objective.length>4000)throw Error('Objective required for '+name);return {name,objective:c.objective.trim()};});
return {schema:'udl.epic-customization',version:1,draftId:d.draftId,character:d.character,mentor:d.mentor,questId:q.id,frameworkObjectives:q.objectives||[q.body],chapters:steps,benefit:input.benefit.trim(),evidence:input.evidence.trim(),reference:input.reference.trim(),plannedFavor:100,status:'Awaiting Inner Council',authority:'Unverified manual record',createdAt:new Date().toISOString()};
}
const api={chapters,customize};if(typeof module==='object'&&module.exports)module.exports=api;else root.UDLEpic=api;
})(typeof globalThis!=='undefined'?globalThis:this);