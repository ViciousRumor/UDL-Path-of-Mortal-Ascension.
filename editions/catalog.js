const UDLCatalog=(()=>{
 const squireOrderQuests={
  'The Reapers':[
   'UDL-S-0002','UDL-S-0013','UDL-SE-0001','UDL-SE-0002','UDL-SE-0007','UDL-SE-0011',
   'UDL-SE-0021','UDL-SE-0022','UDL-SE-0023','UDL-SE-0024','UDL-SE-0025','UDL-E-0001',
   'UDL-C-0005','UDL-C-0007','UDL-C-0008'
  ],
  'The Black Sentinels':['UDL-S-0005','UDL-SE-0006','UDL-E-0002','UDL-E-0010','UDL-C-0006'],
  'The Cryptwalkers':[
   'UDL-S-0004','UDL-S-0012','UDL-SE-0004','UDL-SE-0026','UDL-SE-0027','UDL-SE-0028',
   'UDL-SE-0029','UDL-SE-0030','UDL-E-0003','UDL-C-0021','UDL-C-0022','UDL-C-0023','UDL-C-0024'
  ],
  'The Eyes of Myrkul':[
   'UDL-S-0008','UDL-SE-0003','UDL-SE-0013','UDL-SE-0031','UDL-E-0004',
   'UDL-C-0029','UDL-C-0030','UDL-C-0031','UDL-C-0032'
  ],
  'The Boneforged':[
   'UDL-S-0006','UDL-SE-0005','UDL-SE-0019','UDL-SE-0020','UDL-E-0005','UDL-E-0012',
   'UDL-C-0013','UDL-C-0014','UDL-C-0015','UDL-C-0016'
  ],
  'The Heralds of the Grave':[
   'UDL-S-0007','UDL-S-0009','UDL-SE-0009','UDL-SE-0010','UDL-SE-0012','UDL-E-0006','UDL-E-0011',
   'UDL-C-0037','UDL-C-0038','UDL-C-0039','UDL-C-0040'
  ],
  'The Reliquarians':[
   'UDL-S-0011','UDL-S-0014','UDL-S-0015','UDL-SE-0015','UDL-SE-0016','UDL-SE-0017',
   'UDL-SE-0018','UDL-SE-0032','UDL-SE-0033','UDL-SE-0034','UDL-SE-0035','UDL-E-0007',
   'UDL-E-0008','UDL-E-0009','UDL-C-0045','UDL-C-0046','UDL-C-0047','UDL-C-0048','UDL-C-0049'
  ]
 };
 const orderByQuest=new Map(Object.entries(squireOrderQuests).flatMap(([order,ids])=>ids.map(id=>[id,order])));
 function sacredOrder(quest){
  return quest.rank==='Squire'?orderByQuest.get(quest.id):undefined;
 }
 function squireOrderStandings(history,quests){
  const counts=new Map(Object.keys(squireOrderQuests).map(order=>[order,0]));
  const squireQuests=new Map(quests.filter(quest=>quest.rank==='Squire').map(quest=>[quest.id,quest]));
  const completions=new Set();
  for(const entry of history?.rank==='Squire'?history.entries:[]){
   const quest=squireQuests.get(entry.quest);
   const order=quest&&sacredOrder(quest);
   const assignment=entry.id.trim().toLowerCase();
   if(!order||completions.has(assignment))continue;
   completions.add(assignment);
   counts.set(order,counts.get(order)+1);
  }
  const highest=Math.max(...counts.values());
  const leaders=highest?[...counts].filter(([,count])=>count===highest).map(([order])=>order):[];
  return {counts,leaders,title:leaders.length===1?leaders[0]:null};
 }
 function validate(d){
  if(!d||!Array.isArray(d.quests)||!d.stages)throw Error('Invalid quest catalog');
  const ids=new Set();
  for(const q of d.quests){
   if(!q||!['Initiate','Squire'].includes(q.rank)||!['Mandatory','Elective','Epic','Campaign'].includes(q.type)||!Number.isSafeInteger(q.favor)||q.favor<0||['id','name','activity','body','verification','status'].some(k=>typeof q[k]!=='string'||!q[k].trim())||ids.has(q.id))throw Error('Invalid or duplicate quest');
   ids.add(q.id);
  }
  for(const rank of ['Initiate','Squire']){
   const rules=UDLRankRules[rank],mandatory=d.quests.filter(q=>q.rank===rank&&q.type==='Mandatory'&&!q.pool&&!q.finalStep);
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
 return Object.freeze({validate,load,sacredOrder,squireOrderStandings});
})();
