'use strict';
// The Mandatory pool in tests: 15 picks that keep every rule (owner decisions, December 14 and 15, 2026).
// Quests named in prefer come first, then the Legacy minimum, then 4 in every branch, then any.
const P=require('../editions/mandatory-picks.js');
const T=require('../editions/bone-tree.js');
function picksFor(quests,rank,prefer=[]){
 const r=P.RULES[rank],out=[],per=[0,0,0];let legacy=0;
 const pool=P.pickable(quests,rank).sort((a,b)=>a.name.localeCompare(b.name));
 const take=want=>{for(const q of pool){if(out.length>=r.picks||out.includes(q.id)||!want(q))continue;out.push(q.id);per[T.branchOf(q.activity)]++;if(q.activity==='Legacy')legacy++;}};
 take(q=>prefer.includes(q.id)||prefer.includes(q.name));
 take(q=>q.activity==='Legacy'&&legacy<r.legacy);
 take(q=>q.activity!=='Legacy'&&per[T.branchOf(q.activity)]<r.perBranch);
 take(q=>per[T.branchOf(q.activity)]<r.perBranch);
 take(q=>q.activity!=='Legacy');
 take(()=>true);
 return out;
}
// Picks them in the Mortal's Path tree, by clicking each Marrow quest.
async function pickInTree(tree,quests,rank,prefer=[]){
 for(const id of picksFor(quests,rank,prefer)){const node=tree.locator('.path-spine-row [data-quest="'+id+'"]');if(await node.getAttribute('aria-pressed')!=='true')await node.click();}
}
module.exports={picksFor,pickInTree};
