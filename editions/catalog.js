const UDLCatalog=(()=>{
 function validate(d){
  if(!d||!Array.isArray(d.quests)||!d.stages)throw Error('Invalid quest catalog');
  const ids=new Set();
  for(const q of d.quests){
   if(!q||!['Initiate','Squire'].includes(q.rank)||!['Mandatory','Elective','Epic','Campaign'].includes(q.type)||!Number.isSafeInteger(q.favor)||q.favor<0||['id','name','activity','body','verification','status'].some(k=>typeof q[k]!=='string'||!q[k].trim())||ids.has(q.id))throw Error('Invalid or duplicate quest');
   ids.add(q.id);
  }
  for(const rank of ['Initiate','Squire']){
   const rules=UDLRankRules[rank],mandatory=d.quests.filter(q=>q.rank===rank&&q.type==='Mandatory');
   if(mandatory.length!==rules.mandatoryCount||mandatory.reduce((n,q)=>n+q.favor,0)!==rules.mandatoryFavor)throw Error('Mandatory catalog conflicts with rank rules');
   const stages=d.stages[rank],seen=new Set();
   if(!Array.isArray(stages))throw Error('Missing progression stages');
   for(const stage of stages){
    if(!Array.isArray(stage)||typeof stage[0]!=='string'||!Array.isArray(stage[1]))throw Error('Invalid stage');
    for(const i of stage[1]){if(!Number.isInteger(i)||i<1||i>mandatory.length||seen.has(i))throw Error('Invalid stage quest index');seen.add(i)}
   }
   if(seen.size!==mandatory.length)throw Error('Incomplete progression stages');
  }
  return d;
 }
 async function load(url){const response=await fetch(url);if(!response.ok)throw Error('Quest catalog unavailable');return validate(await response.json())}
 return Object.freeze({validate,load});
})();