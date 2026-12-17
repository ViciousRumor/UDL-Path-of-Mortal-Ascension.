'use strict';
/* The Mandatory pool (owner decisions, December 14 and 15, 2026). The same rules as the Black Ledger addon's Picks.lua.
   A Path drafted with picks holds 15 Mandatory quests the member chose, and the Initiate's last step, The Last Rite.
   - At least 4 picks from each branch of The Bone Tree, so every branch has a Marrow.
   - At least 3 Legacy picks for Initiates and 5 for Squires. Legacy picks fill the Legacy Favor.
   - Each pick is worth 10 Favor for Initiates and 15 for Squires. The Last Rite gives none.
   - Sworn Oaths add 200 Favor for Initiates and 275 for Squires (owner decision, December 17, 2026):
     350 in all for an Initiate, 500 for a Squire and 600 with the Epic Quest.
   Paths drafted before the pool, without "mandatoryPicks", keep the handbook's fixed Mandatory quests. */
(function(root){
const T=typeof module==='object'&&module.exports?require('./bone-tree.js'):root.UDLBoneTree;
const RULES=Object.freeze({
 // Owner decision, December 16, 2026: oath is the Sworn Oath Favor a Path planned with picks needs.
 Initiate:Object.freeze({picks:15,favor:10,perBranch:4,legacy:3,oath:200}),
 Squire:Object.freeze({picks:15,favor:15,perBranch:4,legacy:5,oath:275})
});

// The handbook's fixed Mandatory quests: what a Path drafted before the pool holds.
function fixed(quests,rank){return (quests||[]).filter(q=>q.rank===rank&&q.type==='Mandatory'&&!q.pool&&!q.finalStep);}
// The quests a member may pick from. Quests the owner rejected are retired: not offered on new Paths.
function pickable(quests,rank){return (quests||[]).filter(q=>q.rank===rank&&q.type==='Mandatory'&&!q.retired&&!q.finalStep);}
// The last step every member of the rank takes, if the rank has one.
function finalStep(quests,rank){return (quests||[]).find(q=>q.rank===rank&&q.type==='Mandatory'&&q.finalStep)||null;}
// Is this draft planned with picks?
function picked(draft){return Boolean(draft&&draft.mandatoryPicks===true);}
// The Favor a Mandatory quest is worth on a Path.
function favorOf(q,draft){if(!q)return 0;if(q.finalStep)return 0;return picked(draft)&&RULES[q.rank]?RULES[q.rank].favor:q.favor;}

// Do these picks keep every rule? Returns {ok, message, counts}.
function valid(quests,rank,ids){
 const r=RULES[rank];
 if(!r)return {ok:false,message:'Only Initiates and Squires pick Mandatory quests.'};
 const byId=new Map(pickable(quests,rank).map(q=>[q.id,q]));
 const list=[...new Set(ids||[])];
 const chosen=list.map(id=>byId.get(id));
 const counts={total:list.length,branches:[0,0,0],legacy:0};
 for(const q of chosen){if(!q)return {ok:false,message:'Pick Mandatory quests from your own rank.',counts};counts.branches[T.branchOf(q.activity)]++;if(q.activity==='Legacy')counts.legacy++;}
 if(list.length!==r.picks)return {ok:false,message:'Pick '+r.picks+' Mandatory quests (now '+list.length+').',counts};
 const short=counts.branches.findIndex(n=>n<r.perBranch);
 if(short>=0)return {ok:false,message:'Pick at least '+r.perBranch+' Mandatory quests from '+T.BRANCHES[short].name+' (now '+counts.branches[short]+').',counts};
 if(counts.legacy<r.legacy)return {ok:false,message:'Pick at least '+r.legacy+' Legacy quests (now '+counts.legacy+').',counts};
 return {ok:true,counts};
}
// The Mandatory quests a draft must hold: the picks, then the last step if the rank has one.
function pathIds(quests,rank,ids){const f=finalStep(quests,rank);return [...ids,...(f?[f.id]:[])];}
// Checks a draft's Mandatory quests. Throws with a plain message when they do not fit.
function checkDraft(quests,draft){
 const rank=draft.rank,ids=Array.isArray(draft.mandatoryQuestIds)?draft.mandatoryQuestIds:[];
 if(!picked(draft)){
  const m=fixed(quests,rank);
  if(ids.length!==m.length||m.some(q=>!ids.includes(q.id)))throw Error('Mandatory assignments cannot be omitted or substituted');
  return;
 }
 const f=finalStep(quests,rank);
 const picks=ids.filter(id=>!f||id!==f.id);
 if(f&&!ids.includes(f.id))throw Error(f.name+' must be on every '+rank+' Path');
 const fit=valid(quests,rank,picks);
 if(!fit.ok)throw Error(fit.message);
}
// The Path's Mandatory Favor, and its Legacy share.
function favor(quests,draft){
 const byId=new Map((quests||[]).map(q=>[q.id,q]));
 const rows=(draft.mandatoryQuestIds||[]).map(id=>byId.get(id)).filter(Boolean);
 return {total:rows.reduce((n,q)=>n+favorOf(q,draft),0),legacy:rows.filter(q=>q.activity==='Legacy').reduce((n,q)=>n+favorOf(q,draft),0)};
}

const api={RULES,fixed,pickable,finalStep,picked,favorOf,valid,pathIds,checkDraft,favor};
if(typeof module==='object'&&module.exports)module.exports=api;else root.UDLPicks=api;
})(typeof globalThis!=='undefined'?globalThis:this);
