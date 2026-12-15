'use strict';
/* The Bone Tree of Myrkul on the Mortal's Path: the Path planner, with the same rows and Marrow as the Black Ledger addon.
   Its rules live in bone-tree.js. Planning awards no Favor. Deeds are sealed only by verified Black Ledger records. */
(function(root){
const T=typeof module==='object'&&module.exports?require('./bone-tree.js'):root.UDLBoneTree;
// Handbook Section III: the Favor categories each rank must fill.
const REQUIREMENTS=Object.freeze({
 Initiate:Object.freeze({traditional:120,legacy:30,elective:30,epic:0,total:180,mandatory:13,service:'30 days'}),
 Squire:Object.freeze({traditional:220,legacy:100,elective:80,epic:100,total:500,mandatory:15,service:'three months'})
});
// Mandatory quests 11 onward use the Legacy System and fill the Legacy category (handbook Sections V and VII).
const LEGACY_FROM=11;
// The three branches of the tree, from bone-tree.js.
const BRANCHES=T.BRANCHES;

function questNumber(q){const m=/-(\d+)$/.exec(q.id||'');return m?Number(m[1]):NaN;}
function spineCategory(q){return questNumber(q)>=LEGACY_FROM?'legacy':'traditional';}
function branchFor(q){return BRANCHES[T.branchOf(q.activity)];}
function byFavorThenName(a,b){return a.favor-b.favor||a.name.localeCompare(b.name);}
function sum(rows){return rows.reduce((n,q)=>n+q.favor,0);}

function summarize(rank,quests,selectedIds,epicId,verifiedIds){
 const req=REQUIREMENTS[rank];
 if(!req)throw Error('Only Initiates and Squires plan a Path');
 const rows=(quests||[]).filter(q=>q.rank===rank),rows0=quests||[];
 const chosen=new Set(selectedIds||[]),sealed=new Set(verifiedIds||[]);
 const mandatory=rows.filter(q=>q.type==='Mandatory').sort((a,b)=>questNumber(a)-questNumber(b));
 const electives=rows.filter(q=>q.type==='Elective');
 const epics=rank==='Squire'?rows.filter(q=>q.type==='Epic').sort((a,b)=>questNumber(a)-questNumber(b)):[];
 const traditional=mandatory.filter(q=>spineCategory(q)==='traditional'),legacy=mandatory.filter(q=>spineCategory(q)==='legacy');
 const planned=electives.filter(q=>chosen.has(q.id));
 const electiveFavor=sum(planned);
 const epic=epics.find(q=>q.id===epicId)||null;
 const branches=BRANCHES.map((b,index)=>{
  const qs=electives.filter(q=>T.branchOf(q.activity)===index).sort(byFavorThenName);
  const marrow=mandatory.filter(q=>T.branchOf(q.activity)===index);
  const rows=T.rows(rows0,rank,index).map(favor=>({favor,quests:qs.filter(q=>q.favor===favor),open:T.rowOpen(rows0,rank,index,favor,chosen),need:Math.max(0,favor-T.below(rows0,rank,index,favor,chosen)),capstone:T.capstone(rows0,rank,index,favor)}));
  return {...b,index,quests:qs,marrow,marrowStatus:T.marrow(rows0,rank,index,sealed),rows,planned:sum(qs.filter(q=>chosen.has(q.id)))};
 });
 const unbranched=[];
 const tree=T.valid(rows0,rank,planned.map(q=>q.id));
 const categories={
  traditional:{planned:sum(traditional),required:req.traditional},
  legacy:{planned:sum(legacy),required:req.legacy},
  elective:{planned:electiveFavor,required:req.elective},
  epic:{planned:epic?epic.favor:0,required:req.epic}
 };
 const gaps=[];
 if(mandatory.length!==req.mandatory||categories.traditional.planned!==req.traditional||categories.legacy.planned!==req.legacy||unbranched.length)gaps.push('The quest catalog does not match the handbook. Ask a Knight before submitting this Path.');
 if(!tree.ok)gaps.push(tree.message);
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
  sealed,chosen,tree,
  gaps,ready:gaps.length===0
 };
}

function mount(host,ctx){
 const el=(tag,text,cls)=>{const n=document.createElement(tag);if(text!==undefined&&text!==null)n.textContent=text;if(cls)n.className=cls;return n;};
 let inspected=null,notice='';
 const section=el('section',null,'path-tree');
 section.setAttribute('aria-labelledby','path-tree-title');
 host.replaceChildren(section);
 const chosenIds=s=>[...s.chosen].filter(id=>s.branches.some(b=>b.quests.some(q=>q.id===id)));
 function state(q,s){
  if(s.sealed.has(q.id))return 'sealed';
  if(q.type==='Mandatory')return 'required';
  if(q.type==='Epic')return s.epic&&s.epic.id===q.id?'planned':'open';
  if(s.chosen.has(q.id))return 'planned';
  return T.canAdd(ctx.quests,q,chosenIds(s))?'open':'locked';
 }
 const stateWords={sealed:'Sealed in the Black Ledger',required:'Marrow quest, required of every '+ctx.rank,planned:'In my Path',open:'Not chosen',locked:'Locked'};
 function node(q,s,onActivate){
  const st=state(q,s);
  const b=el('button',null,'path-node path-node-'+st);
  b.type='button';b.dataset.quest=q.id;
  if(q.type!=='Mandatory')b.setAttribute('aria-pressed',String(st==='planned'||(st==='sealed'&&(s.chosen.has(q.id)||(s.epic&&s.epic.id===q.id)))));
  b.setAttribute('aria-label',q.name+', '+q.favor+' Favor, '+stateWords[st]);
  b.append(el('strong',q.name),el('small',q.favor+' Favor'));
  if(st==='sealed')b.append(el('span','Sealed','path-node-seal'));
  b.onclick=()=>{inspected=q.id;notice='';onActivate(q);};
  return b;
 }
 // Planning an Oath: a row opens once the Oaths below it in its branch add up to its Favor, and an Oath that a higher row needs stays.
 function toggleOath(q,s){
  if(s.sealed.has(q.id)){render();return;}
  const ids=chosenIds(s),b=BRANCHES[T.branchOf(q.activity)];
  if(s.chosen.has(q.id)){
   if(!T.canRemove(ctx.quests,q,ids))notice='Remove the Oaths above it first. They need its Favor.';
   else ctx.setSelected(q.id,false);
  }else if(!T.canAdd(ctx.quests,q,ids)){
   notice='This row opens once the Oaths below it in '+b.name+' add up to '+q.favor+' Favor.';
  }else ctx.setSelected(q.id,true);
  render();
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
  const title=el('h3',T.NAME);title.id='path-tree-title';
  const facts=el('ul',null,'path-tree-facts');
  for(const f of ['Marrow: Mandatory, verified first','Favor below opens a row','Locked: row not open yet',squire?'Epic Quest: chosen with your Mentor':'Planning awards no Favor'])facts.append(el('li',f));
  section.append(title,el('p',T.LORE,'path-tree-lore'),facts);
  const counters=el('div',null,'path-counters');
  counters.append(counter('Traditional',s.categories.traditional,'Held by the Marrow'),counter('Legacy',s.categories.legacy,'Held by the Marrow'),counter('Elective',s.categories.elective,s.surplus?'+'+s.surplus+' beyond the requirement':null));
  if(squire)counters.append(counter('Epic Quest',s.categories.epic,s.epic?s.epic.name:'Not chosen yet'));
  const total=counter('Path total',s.total,'Minimum service: '+s.requirements.service);total.classList.add('path-counter-total');counters.append(total);
  section.append(counters);
  const status=el('p',notice||(s.ready?'Your Path holds every Favor requirement. Prepare it for Ascension below.':s.gaps.join(' ')),'path-tree-status'+(s.ready&&!notice?' ready':''));
  status.setAttribute('aria-live','polite');section.append(status);
  if(s.sealedFavor)section.append(el('p',s.sealedFavor+' planned Favor already sealed by verified judgments.','path-tree-note'));
  if(s.surplus)section.append(el('p','Extra Oath Favor never replaces a mandatory quest'+(squire?' or the Epic Quest':'')+'.','path-tree-note'));

  const branches=el('div',null,'path-branches');
  for(const b of s.branches){
   const col=el('section',null,'path-branch'+(b.planned?' active':''));
   col.setAttribute('aria-label',b.name+', '+b.planned+' Oath Favor planned');
   const head=el('header');
   head.append(el('strong',b.name),el('span',b.planned+' Favor','path-branch-favor'),el('small',b.kinds));
   col.append(head);
   const marrow=el('div',null,'path-spine path-marrow');
   const m=b.marrowStatus;
   marrow.append(el('p','The Marrow - Mandatory quests','path-row-caption'),el('p',m.complete?'Marrow verified. Its Oaths\' evidence may begin.':'Marrow: '+m.done+' of '+m.total+' verified','path-marrow-status'+(m.complete?' complete':'')));
   const mrow=el('div',null,'path-spine-row');
   for(const q of b.marrow)mrow.append(node(q,s,()=>render()));
   marrow.append(mrow);col.append(marrow);
   for(const r of b.rows){
    const row=el('div',null,'path-row'+(r.open?'':' locked'));
    const caption=el('p',null,'path-row-caption');
    caption.append(document.createTextNode((r.capstone?'Capstone, ':'')+r.favor+' Favor '),el('span',r.open?'open':'earn '+r.need+' more below',r.open?'path-row-open':'path-row-need'));
    row.append(caption);
    const list=el('div',null,'path-branch-nodes');
    for(const q of r.quests)list.append(node(q,s,q=>toggleOath(q,s)));
    row.append(list);col.append(row);
   }
   branches.append(col);
  }
  section.append(branches);

  if(squire){
   const cap=el('div',null,'path-capstone');
   cap.append(el('h4','Epic Quest - The Final Offering'),el('p','Claim one. Your Mentor customizes it and Inner Council approves it.','path-tree-note'));
   const row=el('div',null,'path-capstone-row');
   for(const q of s.epics)row.append(node(q,s,q=>{if(!s.sealed.has(q.id))ctx.setEpic(s.epic&&s.epic.id===q.id?null:q.id);render();}));
   cap.append(row);section.append(cap);
  }

  const inspector=el('div',null,'path-inspector');inspector.setAttribute('aria-live','polite');
  const q=ctx.quests.find(x=>x.id===inspected);
  if(q){
   const st=state(q,s),b=q.type==='Epic'?null:branchFor(q);
   const where=q.type==='Mandatory'?'Marrow quest (Mandatory)':q.type==='Epic'?'Epic Quest':b.name+', '+q.favor+' Favor row'+(T.capstone(ctx.quests,q.rank,T.branchOf(q.activity),q.favor)?' (capstone)':'');
   inspector.append(el('h4',q.name),el('p',[where,q.favor+' Favor',stateWords[st]].join(' - '),'path-inspector-meta'));
   if(q.type==='Mandatory')inspector.append(el('p','Verified first. Then the Oaths of '+b.name+' can begin.','path-inspector-meta'));
   if(st==='locked'){const need=q.favor-T.below(ctx.quests,q.rank,T.branchOf(q.activity),q.favor,chosenIds(s));inspector.append(el('p','Locked: add '+need+' more Favor of Oaths below it in this branch to open this row.','path-inspector-lock'));}
   if(q.type==='Elective'&&st!=='sealed'&&(s.chosen.has(q.id))){const e=T.evidenceOpen(ctx.quests,q,s.sealed);if(!e.open)inspector.append(el('p',e.reason,'path-inspector-lock'));}
   const text=String(q.body||'').replace(/\s+/g,' ').trim();
   if(text)inspector.append(el('p',text.length>260?text.slice(0,257).trimEnd()+'...':text));
   const read=el('button','Read the full quest');read.type='button';read.dataset.action='read';read.onclick=()=>ctx.openQuest(q.id);inspector.append(read);
  }else inspector.append(el('p','Select any quest in the tree to read it here.','path-tree-note'));
  section.append(inspector);

  const actions=el('div',null,'path-tree-actions');
  const clear=el('button','Clear my Oaths');clear.type='button';clear.dataset.action='clear';
  clear.disabled=!s.branches.some(b=>b.quests.some(q=>s.chosen.has(q.id)&&!s.sealed.has(q.id)));
  clear.onclick=()=>{
   // Sealed Oaths stay. Unsealed ones go from the top rows down, so the tree holds at every step.
   for(const b of s.branches)for(const q of [...b.quests].reverse())if(s.chosen.has(q.id)&&!s.sealed.has(q.id))ctx.setSelected(q.id,false);
   notice='';render();
  };
  actions.append(clear);section.append(actions);

  if(focused){const target=section.querySelector('[data-quest="'+focused+'"],[data-action="'+focused+'"]');if(target&&!target.disabled)target.focus();}
 }
 render();
 return {update:render};
}

const api={REQUIREMENTS,BRANCHES,LEGACY_FROM,spineCategory,branchFor,summarize,mount,rules:T};
if(typeof module==='object'&&module.exports)module.exports=api;else root.UDLPathTree=api;
})(typeof globalThis!=='undefined'?globalThis:this);
