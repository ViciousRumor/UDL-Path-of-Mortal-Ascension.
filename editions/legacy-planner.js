'use strict';
const legacyTrees=[
['Professions',[['Working Overtime',5,0,'','Crafting skill-up chance: +4% per rank'],['Bountiful Harvest',5,0,'','Scarce gathering materials: +20% chance per rank'],['Master Chef',5,5,'','Extra cooking output chance: +10% per rank'],['Bartering',2,5,'','Vendor discount: 5% per rank'],['Performance Bonus',3,5,'Bountiful Harvest','Chance of double Merchant’s Favor: 5% per rank'],['Luremaster',2,5,'','Extra fish with lure: 25% chance per rank'],['Dedicated Study',1,10,'Bartering','Lowest trade skill gain or elemental materials']]],
['Adventure',[['Well Rested',5,0,'','Rested XP rate and capacity: +4% per rank'],['Thrill of Adventure',5,0,'','Restore 1% health and mana per rank over time after qualifying kills; outdoor only'],['High Alert',2,5,'','Stealth detection: +1 effective level per rank; not in battlegrounds'],['Talented',5,5,'Well Rested','Class talent starting level lowered by one per rank; maximum 51 points'],['Field Guide',3,5,'','Camp feature cooldown reduction: 8/17/25%'],['Field Medicine',2,5,'','Recently Bandaged duration: −5 seconds per rank; outdoor only'],['Frequent Flier',1,10,'Field Guide','Half-price flights and 20% faster flight paths']]],
['Resourcefulness',[['Gourmand',3,0,'','Food buff duration: +33/67/100%'],['The Quick and the Dead',2,0,'','Ghost speed +5% per rank and temporary free helpful abilities after resurrection'],['Reinforce',5,0,'','Death durability loss reduced by 8% per rank'],['For Great Honor',5,5,'','Honor gain: +2% per rank'],['Permanence',2,5,'Gourmand','Group stat buff and camp benefit duration: +50% per rank'],['Diplomat',5,5,'','Reputation gain: +2% per rank'],['Reagent Economy',1,10,'The Quick and the Dead','Removes vendor-purchased class reagent requirements']]]
];
function legacyValid(build,cap=16){
 let total=0;const names=new Set(legacyTrees.flatMap(t=>t[1].map(p=>p[0])));
 if(!build||Object.keys(build).some(k=>!names.has(k)))return false;
 for(const [,perks] of legacyTrees)for(const [name,max,gate,pre] of perks){
 const n=build[name]??0;if(!Number.isInteger(n)||n<0||n>max)return false;total+=n;
 if(n&& (perks.filter(p=>p[2]<gate).reduce((a,p)=>a+(build[p[0]]||0),0)<gate || (pre&&(build[pre]||0)!==perks.find(p=>p[0]===pre)[1])))return false;
 }return total<=cap;
}
if(typeof module!=='undefined')module.exports={legacyTrees,legacyValid};
if(typeof document!=='undefined'){
const root=document.getElementById('native-legacy');if(root){
 let build={};const key='udl-legacy-planner-v1';try{const b=JSON.parse(localStorage.getItem(key)||'{}');if(legacyValid(b))build=b;}catch{}
 const el=(tag,txt)=>{const e=document.createElement(tag);if(txt)e.textContent=txt;return e;};
 const status=el('p');status.setAttribute('aria-live','polite');root.append(status);
 const grid=el('div');grid.className='legacy-grid';root.append(grid);
 const reset=el('button','Reset Legacy build');reset.type='button';root.append(reset);
 const save=()=>{try{localStorage.setItem(key,JSON.stringify(build));return true;}catch{return false;}};
 function render(){status.textContent=Object.values(build).reduce((a,b)=>a+b,0)+' / 16 points allocated';grid.replaceChildren();
 for(const [tree,perks] of legacyTrees){const panel=el('section');panel.append(el('h3',tree+' — '+perks.reduce((a,p)=>a+(build[p[0]]||0),0)));grid.append(panel);
 for(const [name,max,gate,pre,desc] of perks){const row=el('div');row.className='legacy-perk';const n=build[name]||0;row.append(el('strong',name+' '+n+'/'+max),el('p',desc),el('small',gate?'Requires '+gate+' earlier-tier points'+(pre?' and full '+pre:''):'No prerequisite'));
 const controls=el('div');for(const delta of [-1,1]){const button=el('button',delta===1?'+':'−');button.type='button';button.setAttribute('aria-label',(delta===1?'Add ':'Remove ')+name);const next={...build,[name]:n+delta};button.disabled=!legacyValid(next);button.onclick=()=>{build=next;const saved=save();render();if(!saved)status.textContent+=' — local save unavailable';const target=[...grid.querySelectorAll('button')].find(b=>b.getAttribute('aria-label')===button.getAttribute('aria-label'));if(target&&!target.disabled)target.focus();};controls.append(button);}row.append(controls);panel.append(row);}
 }}
 reset.onclick=()=>{if(confirm('Reset this Legacy build?')){build={};save();render();}};render();
}}
