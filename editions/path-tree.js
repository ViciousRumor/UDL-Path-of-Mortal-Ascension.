'use strict';
/* The Tree of Ascension: a visual planner for the Path to Knighthood.
   Planning awards no Favor. Deeds are sealed only by verified Black Ledger records. */
(function(root){
// Handbook Section III: the Favor categories each rank must fill.
const REQUIREMENTS=Object.freeze({
 Initiate:Object.freeze({traditional:120,legacy:30,elective:30,epic:0,total:180,mandatory:13,service:'30 days'}),
 Squire:Object.freeze({traditional:220,legacy:100,elective:80,epic:100,total:500,mandatory:15,service:'three months'})
});
// Mandatory quests 11 onward use the Legacy System and fill the Legacy category (handbook Sections V and VII).
const LEGACY_FROM=11;
// Black Ledger evidence families (Section III), in the order members meet them.
const BRANCHES=Object.freeze([
 {id:'harvest',name:'The Harvest',activity:'PvP',symbol:'⚔'},
 {id:'conquest',name:'The Conquest',activity:'PvE',symbol:'⛨'},
 {id:'covenant',name:'The Covenant',activity:'Guild service',symbol:'☠'},
 {id:'war-effort',name:'The War Effort',activity:'Logistics',symbol:'⚒'},
 {id:'dominion',name:'The Dominion',activity:'Reconnaissance',symbol:'◉'},
 {id:'legacy',name:'The Legacy',activity:'Roleplay',symbol:'▤'},
 {id:'inheritance',name:'The Inheritance',activity:'Legacy',symbol:'◆'}
].map(Object.freeze));

function questNumber(q){const m=/-(\d+)$/.exec(q.id||'');return m?Number(m[1]):NaN;}
function spineCategory(q){return questNumber(q)>=LEGACY_FROM?'legacy':'traditional';}
function branchFor(q){return BRANCHES.find(b=>b.activity===q.activity)||null;}
function byFavorThenName(a,b){return a.favor-b.favor||a.name.localeCompare(b.name);}
function sum(rows){return rows.reduce((n,q)=>n+q.favor,0);}

function summarize(rank,quests,selectedIds,epicId,verifiedIds){
 const req=REQUIREMENTS[rank];
 if(!req)throw Error('Only Initiates and Squires plan a Path');
 const rows=(quests||[]).filter(q=>q.rank===rank);
 const chosen=new Set(selectedIds||[]),sealed=new Set(verifiedIds||[]);
 const mandatory=rows.filter(q=>q.type==='Mandatory').sort((a,b)=>questNumber(a)-questNumber(b));
 const electives=rows.filter(q=>q.type==='Elective');
 const epics=rank==='Squire'?rows.filter(q=>q.type==='Epic').sort((a,b)=>questNumber(a)-questNumber(b)):[];
 const traditional=mandatory.filter(q=>spineCategory(q)==='traditional'),legacy=mandatory.filter(q=>spineCategory(q)==='legacy');
 const planned=electives.filter(q=>chosen.has(q.id));
 const electiveFavor=sum(planned);
 const epic=epics.find(q=>q.id===epicId)||null;
 const branches=BRANCHES.map(b=>{const qs=electives.filter(q=>q.activity===b.activity).sort(byFavorThenName);return {...b,quests:qs,planned:sum(qs.filter(q=>chosen.has(q.id)))};}).filter(b=>b.quests.length);
 const unbranched=electives.filter(q=>!branchFor(q));
 const categories={
  traditional:{planned:sum(traditional),required:req.traditional},
  legacy:{planned:sum(legacy),required:req.legacy},
  elective:{planned:electiveFavor,required:req.elective},
  epic:{planned:epic?epic.favor:0,required:req.epic}
 };
 const gaps=[];
 if(mandatory.length!==req.mandatory||categories.traditional.planned!==req.traditional||categories.legacy.planned!==req.legacy||unbranched.length)gaps.push('The quest catalog does not match the handbook. Ask a Knight before submitting this Path.');
 if(electiveFavor<req.elective)gaps.push('Choose '+(req.elective-electiveFavor)+' more Elective Favor from any branch.');
 if(rank==='Squire'&&!epic)gaps.push('Choose your Epic Quest, the capstone of the Squire Path.');
 const sealedFavor=sum(mandatory.filter(q=>sealed.has(q.id)))+sum(planned.filter(q=>sealed.has(q.id)))+(epic&&sealed.has(epic.id)?epic.favor:0);
 return {
  rank,requirements:req,
  spine:{traditional,legacy},
  branches,epics,epic,
  categories,
  total:{planned:categories.traditional.planned+categories.legacy.planned+Math.min(electiveFavor,req.elective)+categories.epic.planned,required:req.total},
  surplus:Math.max(0,electiveFavor-req.elective),
  sealedFavor,
  sealed,chosen,
  gaps,ready:gaps.length===0
 };
}

function mount(host,ctx){
 const el=(tag,text,cls)=>{const n=document.createElement(tag);if(text!==undefined&&text!==null)n.textContent=text;if(cls)n.className=cls;return n;};
 let inspected=null;
 const section=el('section',null,'path-tree');
 section.setAttribute('aria-labelledby','path-tree-title');
 host.replaceChildren(section);
 function state(q,s){
  if(s.sealed.has(q.id))return 'sealed';
  if(q.type==='Mandatory')return 'required';
  if(q.type==='Epic')return s.epic&&s.epic.id===q.id?'planned':'open';
  return s.chosen.has(q.id)?'planned':'open';
 }
 const stateWords={sealed:'Sealed in the Black Ledger',required:'Required of every '+ctx.rank,planned:'In my Path',open:'Not chosen'};
 function node(q,s,onActivate){
  const st=state(q,s);
  const b=el('button',null,'path-node path-node-'+st);
  b.type='button';b.dataset.quest=q.id;
  if(q.type!=='Mandatory')b.setAttribute('aria-pressed',String(st==='planned'||(st==='sealed'&&(s.chosen.has(q.id)||(s.epic&&s.epic.id===q.id)))));
  b.setAttribute('aria-label',q.name+', '+q.favor+' Favor, '+stateWords[st]);
  b.append(el('strong',q.name),el('small',q.favor+' Favor'));
  if(st==='sealed')b.append(el('span','Sealed','path-node-seal'));
  b.onclick=()=>{inspected=q.id;onActivate(q);};
  return b;
 }
 function counter(label,c,note){
  const tile=el('div',null,'path-counter');
  const met=c.planned>=c.required;
  tile.classList.toggle('met',met);
  tile.append(el('span',label,'path-counter-label'),el('strong',Math.min(c.planned,c.required)+' / '+c.required),el('small',note||(met?'Requirement planned':(c.required-c.planned)+' Favor to plan')));
  const bar=el('span',null,'path-counter-bar');const fill=el('span');fill.style.inlineSize=Math.min(100,c.required?Math.round(c.planned/c.required*100):0)+'%';bar.append(fill);tile.append(bar);
  return tile;
 }
 function render(){
  const focused=document.activeElement&&section.contains(document.activeElement)?document.activeElement.dataset.quest||document.activeElement.dataset.action:null;
  const s=summarize(ctx.rank,ctx.quests,ctx.quests.filter(q=>ctx.isSelected(q.id)).map(q=>q.id),ctx.epic(),ctx.verified());
  const squire=ctx.rank==='Squire';
  section.replaceChildren();
  const title=el('h3','The Tree of Ascension');title.id='path-tree-title';
  section.append(title,el('p',squire
   ?'Plan your Path to Knighthood. The spine holds the 15 quests every Squire completes. Spend your Elective Favor across the seven branches, then claim one Epic Quest as your capstone.'
   :'Plan your Path to Squire. The spine holds the 13 quests every Initiate completes. Spend your Elective Favor across the seven branches to shape your own Path.'),
   el('p','Planning awards no Favor. A deed is sealed only when its judgment is verified in the Black Ledger.','path-tree-note'));
  const counters=el('div',null,'path-counters');
  counters.append(counter('Traditional',s.categories.traditional,'Held by the spine'),counter('Legacy',s.categories.legacy,'Held by the spine'),counter('Elective',s.categories.elective,s.surplus?'+'+s.surplus+' beyond the requirement':null));
  if(squire)counters.append(counter('Epic Quest',s.categories.epic,s.epic?s.epic.name:'Capstone not chosen'));
  const total=counter('Path total',s.total,'Minimum service: '+s.requirements.service);total.classList.add('path-counter-total');counters.append(total);
  section.append(counters);
  const status=el('p',s.ready?'Your Path holds every Favor requirement. Prepare it for Ascension below.':s.gaps.join(' '),'path-tree-status'+(s.ready?' ready':''));
  status.setAttribute('aria-live','polite');section.append(status);
  if(s.sealedFavor)section.append(el('p',s.sealedFavor+' planned Favor already sealed by verified judgments.','path-tree-note'));
  if(s.surplus)section.append(el('p','Extra Elective Favor never replaces a mandatory quest'+(squire?' or the Epic Quest':'')+'.','path-tree-note'));

  const spine=el('div',null,'path-spine');
  spine.append(el('h4','The Spine'));
  for(const [key,label] of [['traditional','Traditional'],['legacy','Legacy']]){
   const group=el('div',null,'path-spine-group');
   group.append(el('p',label+' · '+s.categories[key].planned+' Favor','path-spine-label'));
   const row=el('div',null,'path-spine-row');
   for(const q of s.spine[key])row.append(node(q,s,()=>render()));
   group.append(row);spine.append(group);
  }
  section.append(spine);

  const branchesWrap=el('div',null,'path-branches-wrap');
  branchesWrap.append(el('h4','The Seven Branches'));
  const branches=el('div',null,'path-branches');
  for(const b of s.branches){
   const col=el('section',null,'path-branch'+(b.planned?' active':''));
   col.setAttribute('aria-label',b.name+', '+b.planned+' Elective Favor planned');
   const head=el('header');const sym=el('span',b.symbol,'path-branch-symbol');sym.setAttribute('aria-hidden','true');
   head.append(sym,el('strong',b.name),el('small',b.activity+' · '+b.planned+' Favor'));
   col.append(head);
   const list=el('div',null,'path-branch-nodes');
   for(const q of b.quests)list.append(node(q,s,q=>{if(!s.sealed.has(q.id))ctx.setSelected(q.id,!s.chosen.has(q.id));render();}));
   col.append(list);branches.append(col);
  }
  branchesWrap.append(branches);section.append(branchesWrap);

  if(squire){
   const cap=el('div',null,'path-capstone');
   cap.append(el('h4','The Capstone: Epic Quest'),el('p','Claim one. Your Mentor customizes it and Inner Council approves it.','path-tree-note'));
   const row=el('div',null,'path-capstone-row');
   for(const q of s.epics)row.append(node(q,s,q=>{if(!s.sealed.has(q.id))ctx.setEpic(s.epic&&s.epic.id===q.id?null:q.id);render();}));
   cap.append(row);section.append(cap);
  }

  const inspector=el('div',null,'path-inspector');inspector.setAttribute('aria-live','polite');
  const q=ctx.quests.find(x=>x.id===inspected);
  if(q){
   const st=state(q,s),b=q.type==='Elective'?branchFor(q):null;
   inspector.append(el('h4',q.name),el('p',[q.type==='Mandatory'?(spineCategory(q)==='legacy'?'Legacy':'Traditional')+' · mandatory':q.type==='Epic'?'Epic Quest':b?b.name+' · elective':'Elective',q.favor+' Favor',stateWords[st]].join(' · '),'path-inspector-meta'));
   const text=String(q.body||'').replace(/\s+/g,' ').trim();
   if(text)inspector.append(el('p',text.length>260?text.slice(0,257).trimEnd()+'…':text));
   const read=el('button','Read the full quest');read.type='button';read.dataset.action='read';read.onclick=()=>ctx.openQuest(q.id);inspector.append(read);
  }else inspector.append(el('p','Select any quest in the tree to read it here.','path-tree-note'));
  section.append(inspector);

  const actions=el('div',null,'path-tree-actions');
  const clear=el('button','Clear my elective choices');clear.type='button';clear.dataset.action='clear';
  clear.disabled=!s.branches.some(b=>b.quests.some(q=>s.chosen.has(q.id)&&!s.sealed.has(q.id)));
  clear.onclick=()=>{for(const b of s.branches)for(const q of b.quests)if(s.chosen.has(q.id)&&!s.sealed.has(q.id))ctx.setSelected(q.id,false);render();};
  actions.append(clear);section.append(actions);

  if(focused){const target=section.querySelector('[data-quest="'+focused+'"],[data-action="'+focused+'"]');if(target&&!target.disabled)target.focus();}
 }
 render();
 return {update:render};
}

const api={REQUIREMENTS,BRANCHES,LEGACY_FROM,spineCategory,branchFor,summarize,mount};
if(typeof module==='object'&&module.exports)module.exports=api;else root.UDLPathTree=api;
})(typeof globalThis!=='undefined'?globalThis:this);
