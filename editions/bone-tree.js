'use strict';
/* The Bone Tree of Myrkul (owner decision, December 14, 2026). The same rules as the Black Ledger addon's Tree.lua.
   A Path's quests grow on one tree with three branches, by kind of deed.
   Each branch's Mandatory quests are its Marrow.
   Its Sworn Oaths sit in rows by Favor. A row opens once the Oaths below it in that branch add up to that row's own Favor.
   The first row of Oaths is open from the start.
   Planning, the Oaths chosen count: a Path may not skip a row.
   Doing the work, only verified quests count: evidence for an Oath opens once its branch's Marrow is verified
   and the verified Oaths below its row add up to its Favor.
   No Favor value, count or total changes. */
(function(root){
const NAME='The Bone Tree of Myrkul';
const LORE='Its roots drink from the grave. Each proven deed feeds it souls, and its branches reach for the Lord of Bones.';
const BRANCHES=Object.freeze([
// Owner decision, December 17, 2026: each branch means one thing. Dread is the guild's presence, War its blade, Skulls its hunt.
 {name:'The Branch of Dread',kinds:'Roleplay, Legacy, Guild service & Terror',activities:['Legacy','Roleplay','Guild service','Terror']},
 {name:'The Branch of War',kinds:'PvP & Reconnaissance',activities:['PvP','Reconnaissance']},
 {name:'The Branch of Skulls',kinds:'Dungeons, raids & Logistics',activities:['PvE','Logistics']}
].map(b=>Object.freeze({...b,activities:Object.freeze(b.activities)})));
// Plans drafted from this moment on must hold together on the tree. Older drafts stay valid as they were approved.
const SINCE='2026-12-14T00:00:00.000Z';

function branchOf(activity){const i=BRANCHES.findIndex(b=>b.activities.includes(activity));return i<0?2:i;}
function asSet(ids){return ids instanceof Set?ids:new Set(ids||[]);}
// Oaths the owner retired are no longer offered, so they hold no row. A Path that already has one keeps it.
function oaths(quests,rank,branch){return (quests||[]).filter(q=>q.rank===rank&&q.type==='Elective'&&!q.retired&&branchOf(q.activity)===branch);}
// The Favor values of a branch's Oath rows, lowest first.
function rows(quests,rank,branch){return [...new Set(oaths(quests,rank,branch).map(q=>q.favor))].sort((a,b)=>a-b);}
// The Favor of the counted Oaths below a row.
function below(quests,rank,branch,favor,counted){const c=asSet(counted);return oaths(quests,rank,branch).filter(q=>q.favor<favor&&c.has(q.id)).reduce((n,q)=>n+q.favor,0);}
function rowOpen(quests,rank,branch,favor,counted){const r=rows(quests,rank,branch);return favor===r[0]||below(quests,rank,branch,favor,counted)>=favor;}
// The top row of a branch is its capstone when it holds a single Oath and the branch has at least three rows.
function capstone(quests,rank,branch,favor){const r=rows(quests,rank,branch);if(r.length<3||favor!==r[r.length-1])return false;return oaths(quests,rank,branch).filter(q=>q.favor===favor).length===1;}
// A chained Oath (owner decision, December 17, 2026) follows the Oath in its after field: planned only with it,
// and its evidence opens once that Oath is verified.
function chainPrev(quests,q,set){if(!q||!q.after||set.has(q.after))return null;return (quests||[]).find(x=>x.id===q.after)||{name:q.after};}
// A set of chosen Oaths holds together when every chosen Oath's row is open.
function valid(quests,rank,chosen){
 const c=asSet(chosen);
 for(const q of quests||[]){
  if(q.rank!==rank||q.type!=='Elective'||q.retired||!c.has(q.id))continue;
  const b=branchOf(q.activity);
  if(!rowOpen(quests,rank,b,q.favor,c))return {ok:false,id:q.id,message:q.name+' sits in the '+q.favor+' Favor row of '+BRANCHES[b].name+', which is not open yet. Add Oaths below it first.'};
  const prev=chainPrev(quests,q,c);if(prev)return {ok:false,id:q.id,message:q.name+' follows '+prev.name+'. Add '+prev.name+' first.'};
 }
 return {ok:true};
}
// Planning: may this Oath be added, or removed, without breaking the tree?
function canAdd(quests,q,chosen){return !q.retired&&!chainPrev(quests,q,asSet(chosen))&&rowOpen(quests,q.rank,branchOf(q.activity),q.favor,chosen);}
// Why an Oath cannot be added now, in plain words.
function blocked(quests,q,chosen){const prev=chainPrev(quests,q,asSet(chosen));if(prev)return 'Add '+prev.name+' first. This Oath follows it.';return 'This row opens once the Oaths below it in '+BRANCHES[branchOf(q.activity)].name+' add up to '+q.favor+' Favor.';}
function canRemove(quests,q,chosen){const c=new Set(asSet(chosen));c.delete(q.id);return valid(quests,q.rank,c).ok;}
// The work: how much of a branch's Marrow has Inner Council verified?
// mandatoryIds: the Path's own Mandatory quests. Without them, the handbook's fixed Mandatory quests.
// The Last Rite is no part of any Marrow: it is the Initiate's last step.
function marrow(quests,rank,branch,verified,mandatoryIds){
 const v=asSet(verified),own=mandatoryIds?asSet(mandatoryIds):null;
 const m=(quests||[]).filter(q=>q.rank===rank&&q.type==='Mandatory'&&!q.finalStep&&branchOf(q.activity)===branch&&(own?own.has(q.id):!q.pool));
 const done=m.filter(q=>v.has(q.id)).length;
 return {done,total:m.length,complete:done>=m.length};
}
// May evidence for this quest be sent now? Mandatory quests and the Epic Quest always may.
function evidenceOpen(quests,q,verified,mandatoryIds){
 if(!q||q.type!=='Elective')return {open:true};
 const b=branchOf(q.activity),name=BRANCHES[b].name,m=marrow(quests,q.rank,b,verified,mandatoryIds);
 if(!m.complete)return {open:false,reason:'The Marrow of '+name+' holds '+m.done+' of '+m.total+' verified. Finish its Mandatory quests first.'};
 const prev=chainPrev(quests,q,asSet(verified));if(prev)return {open:false,reason:prev.name+' must be verified first. This Oath follows it.'};
 if(!rowOpen(quests,q.rank,b,q.favor,verified)){
  const need=q.favor-below(quests,q.rank,b,q.favor,verified);
  return {open:false,reason:'This '+q.favor+' Favor row of '+name+' opens once '+need+' more Favor of its Oaths below are verified.'};
 }
 return {open:true};
}
// Does the tree govern this draft? Drafts made before the tree keep the rules they were approved under.
function governs(draft){const t=Date.parse(draft&&draft.createdAt);return Number.isFinite(t)&&t>=Date.parse(SINCE);}

const api={NAME,LORE,BRANCHES,SINCE,branchOf,rows,below,rowOpen,capstone,valid,canAdd,canRemove,blocked,marrow,evidenceOpen,governs};
if(typeof module==='object'&&module.exports)module.exports=api;else root.UDLBoneTree=api;
})(typeof globalThis!=='undefined'?globalThis:this);
