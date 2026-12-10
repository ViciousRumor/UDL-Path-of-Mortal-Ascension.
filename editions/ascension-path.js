'use strict';
(()=>{
const root=document.getElementById('ascension-path');if(!root)return;
const el=(tag,value)=>{const n=document.createElement(tag);if(value!==undefined)n.textContent=value;return n;};
const key='udl-ascension-plan-v1';let plan={};try{const v=JSON.parse(localStorage.getItem(key)||'{}');if(v&&typeof v==='object'&&!Array.isArray(v))plan=v;}catch{}
const rank=el('select');for(const name of ['Recruit','Initiate','Squire','Knight'])rank.append(el('option',name));rank.value='Initiate';const label=el('label','Explore a rank (does not change your official rank)');label.append(rank);root.append(label);
const output=el('div');root.append(output);
fetch('../editions/data.json').then(r=>{if(!r.ok)throw Error('Catalog unavailable');return r.json();}).then(data=>{
function render(){output.replaceChildren();const name=rank.value;const required=name==='Initiate'?30:name==='Squire'?80:0;const quests=data.quests.filter(q=>q.rank===name);const mandatory=quests.filter(q=>q.type==='Mandatory');const elective=quests.filter(q=>q.type==='Elective');const chosen=elective.filter(q=>plan[q.id]===true);
output.append(el('p','Planning only. The official Black Ledger and authorized Knight decisions govern verified progress.'));
if(!required){output.append(el('p',name==='Recruit'?'Play alongside UDL; formal admission starts Initiate service. No mandatory Favor or minimum time.':'Continue service as a Knight; Mentor assignments are made by Inner Council.'));return;}
output.append(el('h3','Promotion requirements'),el('p',name==='Initiate'?'30 days; 13 mandatory quests (150 Favor); 30 elective Favor; five Legacy Points across three categories; authorized judgment.':'Three calendar months; 15 mandatory quests (320 Favor); 80 elective Favor; 100 Epic Quest Favor; Legacy requirement; Sacred Order service; Mentor evaluation; conduct review; authorized approval and ceremony.'));
const status=el('p');status.setAttribute('aria-live','polite');output.append(status);function refresh(){const selected=elective.filter(q=>plan[q.id]===true);status.textContent='Planned elective Favor: '+selected.reduce((n,q)=>n+q.favor,0)+' / '+required+'. Verified Favor: not connected to an official ledger record.';}
function group(title,rows,optional){const section=el('section');section.append(el('h3',title));for(const q of rows){const details=el('details');details.append(el('summary',q.name+' — '+q.favor+' Favor'),el('p','Quest ID: '+q.id+' · '+q.activity),el('h4','Objectives and completion instructions'));const body=el('div',q.body);body.style.whiteSpace='pre-wrap';details.append(body,el('h4','Evidence and verification'),el('p',q.verification),el('p','Official status: not verified in this planner.'));if(optional){const l=el('label'),b=el('input');b.type='checkbox';b.checked=plan[q.id]===true;l.append(b,document.createTextNode(' Include in my planned path'));b.onchange=()=>{plan[q.id]=b.checked;refresh();try{localStorage.setItem(key,JSON.stringify(plan));}catch{status.textContent+=' Local save unavailable.';}};details.append(l);}section.append(details);}output.append(section);}
group('Mandatory quests — '+mandatory.length,mandatory,false);group('Choose your elective quests',elective,true);const other=quests.filter(q=>!['Mandatory','Elective'].includes(q.type));if(other.length)group('Additional quest frameworks',other,false);refresh();}
rank.onchange=render;render();
}).catch(()=>{output.textContent='Quest catalog unavailable. Use the rank requirements and contact a Knight.';});
})();
