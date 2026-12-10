'use strict';
(()=>{
const root=document.getElementById('legacy-challenges');if(!root)return;
const groups=[
['Classes',['Warrior','Paladin','Hunter','Rogue','Priest','Shaman','Mage','Warlock','Druid'].flatMap(c=>[25,45,60].map(l=>c+': reach level '+l))],
['Professions',['Alchemy','Blacksmithing','Enchanting','Engineering','Leatherworking','Tailoring'].flatMap(p=>[150,225,300].map(n=>p+': reach skill '+n))],
['Adventure',['Complete dungeon-set upgrade quest chain','Explore Azeroth']],
['Dungeons',['Ruins of Loradaeron and Excavation: Wetlands','City of Dalaran, Drowned City and Krol’Dok Stronghold','Alcaz Island, Timbermaw Hold and Shaper’s Terrace']],
['Raids',['Hyjal Summit','Barrow Deeps','Onyxia’s Lair']],
['PvP',[...[3,7,10,13,14].map(n=>'Reach Honor rank '+n),...['Alterac Valley','Arathi Basin','Warsong Gulch','Southseas Archipelago'].map(n=>'Exalted: '+n),...[4,7,10].map(n=>'Field of Honor Journey: week '+n)]]];
const key='udl-legacy-challenges-v1';const all=groups.flatMap(g=>g[1]);let checked=new Set();try{const v=JSON.parse(localStorage.getItem(key)||'[]');if(Array.isArray(v))checked=new Set(v.filter(x=>typeof x==='string').map(x=>x.replace(' — ',': ')).filter(x=>all.includes(x)));}catch{}
const el=(tag,text)=>{const n=document.createElement(tag);if(text!==undefined)n.textContent=text;return n;};
const status=el('p');status.setAttribute('aria-live','polite');root.append(status);
const counts=[];function refresh(){status.textContent=checked.size+' / '+all.length+' documented challenges marked complete: '+Math.min(checked.size,16)+' potentially spendable under the published cap. Verify in game.';for(const [summary,name,items] of counts)summary.textContent=name+': '+items.filter(x=>checked.has(x)).length+'/'+items.length;}
for(const [name,items] of groups){const details=el('details'),summary=el('summary');details.append(summary);counts.push([summary,name,items]);for(const item of items){const label=el('label'),box=el('input');box.type='checkbox';box.checked=checked.has(item);label.append(box,document.createTextNode(' '+item));box.onchange=()=>{if(box.checked)checked.add(item);else checked.delete(item);refresh();try{localStorage.setItem(key,JSON.stringify([...checked]));}catch{status.textContent+=': local save unavailable';}};details.append(label);}root.append(details);}
refresh();
})();
