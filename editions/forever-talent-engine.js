'use strict';
const ForeverTalentEngine=(()=>{
 const source='https://zephras.com/data/forever/enUS/talents/1.60.1.71346.json';
 function validateData(d){
 if(d?.format!=='zephras-talents/1'||d.build!=='1.60.1.71346'||!Array.isArray(d.classes)||d.classes.length!==9)throw Error('Unexpected Forever talent dataset');
 for(const c of d.classes){if(c.trees.length!==3||!Array.isArray(c.talents)||!Array.isArray(c.arrows))throw Error('Invalid class tree');const ids=new Set(c.talents.map(t=>t.id));if(ids.size!==c.talents.length||c.talents.some(t=>!Number.isInteger(t.row)||t.row<1||t.row>7||!Number.isInteger(t.column)||t.column<1||t.column>4||!Number.isInteger(t.maxRank)||t.maxRank<1||t.tree<0||t.tree>2)||c.arrows.some(a=>!ids.has(a.from)||!ids.has(a.to)))throw Error('Invalid talent positions or arrows');}return d;
 }
 async function load(fetcher=fetch){const response=await fetcher(source,{credentials:'omit'});if(!response.ok)throw Error('Talent data unavailable');return validateData(await response.json());}
 function valid(c,build,cap){if(!build||!Number.isInteger(cap)||cap<0)return false;const nodes=new Map(c.talents.map(t=>[String(t.id),t]));let total=0;for(const [id,n] of Object.entries(build)){const t=nodes.get(id);if(!t||!Number.isInteger(n)||n<0||n>t.maxRank)return false;total+=n;if(!n)continue;const earlier=c.talents.filter(p=>p.tree===t.tree&&p.row<t.row).reduce((s,p)=>s+(build[p.id]||0),0);if(earlier<t.pointsInTreeRequired)return false;for(const a of c.arrows.filter(a=>a.required&&a.to===t.id)){if((build[a.from]||0)!==nodes.get(String(a.from)).maxRank)return false;}}return total<=cap;}
 function points(d,level){return d.pointsByLevel.filter(p=>p.level<=level).reduce((s,p)=>s+p.points,0);}
 return {source,validateData,load,valid,points};
})();
if(typeof module!=='undefined')module.exports=ForeverTalentEngine;
