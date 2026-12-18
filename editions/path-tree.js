'use strict';
/* The Bone Tree of Myrkul on the Mortal's Path: the Path planner, with the same rows and Marrow as the Black Ledger addon.
   Its rules live in bone-tree.js. Planning awards no Favor. Deeds are sealed only by verified Black Ledger records. */
(function(root){
const T=typeof module==='object'&&module.exports?require('./bone-tree.js'):root.UDLBoneTree;
const P=typeof module==='object'&&module.exports?require('./mandatory-picks.js'):root.UDLPicks;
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

// picks: the Mandatory quests the member picked (the Mandatory pool). Without picks, the handbook's fixed Mandatory quests.
// onlyPicked: an approved Path, whose Marrow holds its picks alone.
function summarize(rank,quests,selectedIds,epicId,verifiedIds,picks,onlyPicked){
 const req=REQUIREMENTS[rank];
 if(!req)throw Error('Only Initiates and Squires plan a Path');
 const rows=(quests||[]).filter(q=>q.rank===rank),rows0=quests||[];
 const chosen=new Set(selectedIds||[]),sealed=new Set(verifiedIds||[]);
 const pickMode=Array.isArray(picks),picked=new Set(pickMode?picks:[]);
 const choices=pickMode?P.pickable(rows0,rank).sort((a,b)=>a.name.localeCompare(b.name)):[];
 const mandatory=pickMode?choices.filter(q=>picked.has(q.id)):P.fixed(rows0,rank).sort((a,b)=>questNumber(a)-questNumber(b));
 const lastStep=pickMode?P.finalStep(rows0,rank):null;
 const electives=rows.filter(q=>q.type==='Elective'&&(!q.retired||chosen.has(q.id)));
 const epics=rank==='Squire'?rows.filter(q=>q.type==='Epic').sort((a,b)=>questNumber(a)-questNumber(b)):[];
 const isLegacy=q=>pickMode?q.activity==='Legacy':spineCategory(q)==='legacy';
 const traditional=mandatory.filter(q=>!isLegacy(q)),legacy=mandatory.filter(isLegacy);
 const mfavor=q=>pickMode?P.favorOf(q,{mandatoryPicks:true}):q.favor;
 const planned=electives.filter(q=>chosen.has(q.id));
 const electiveFavor=sum(planned);
 // A Path planned with picks needs its own Oath Favor (editions/mandatory-picks.js). Older Paths keep the handbook's.
 const oathNeed=pickMode&&P.RULES[rank]&&P.RULES[rank].oath!==undefined?P.RULES[rank].oath:req.elective;
 const epic=epics.find(q=>q.id===epicId)||null;
 const branches=BRANCHES.map((b,index)=>{
  const qs=electives.filter(q=>T.branchOf(q.activity)===index).sort(byFavorThenName);
  const marrow=(pickMode&&!onlyPicked?choices:mandatory).filter(q=>T.branchOf(q.activity)===index);
  const rows=T.rows(rows0,rank,index).map(favor=>({favor,quests:qs.filter(q=>q.favor===favor),open:T.rowOpen(rows0,rank,index,favor,chosen),need:Math.max(0,favor-T.below(rows0,rank,index,favor,chosen)),capstone:T.capstone(rows0,rank,index,favor)}));
  return {...b,index,quests:qs,marrow,marrowStatus:T.marrow(rows0,rank,index,sealed,pickMode?[...picked]:undefined),picks:marrow.filter(q=>picked.has(q.id)).length,rows,planned:sum(qs.filter(q=>chosen.has(q.id)))};
 });
 const unbranched=[];
 const tree=T.valid(rows0,rank,planned.map(q=>q.id));
 const rule=P.RULES[rank],msum=list=>list.reduce((n,q)=>n+mfavor(q),0);
 const categories=pickMode?{
  mandatory:{planned:msum(mandatory),required:rule.picks*rule.favor},
  legacy:{planned:msum(legacy),required:rule.legacy*rule.favor},
  elective:{planned:electiveFavor,required:oathNeed},
  epic:{planned:epic?epic.favor:0,required:req.epic}
 }:{
  traditional:{planned:sum(traditional),required:req.traditional},
  legacy:{planned:sum(legacy),required:req.legacy},
  elective:{planned:electiveFavor,required:req.elective},
  epic:{planned:epic?epic.favor:0,required:req.epic}
 };
 const gaps=[];
 if(pickMode){const fit=P.valid(rows0,rank,[...picked]);if(!fit.ok)gaps.push(fit.message);}
 else if(mandatory.length!==req.mandatory||categories.traditional.planned!==req.traditional||categories.legacy.planned!==req.legacy||unbranched.length)gaps.push('The quest catalog does not match the handbook. Ask a Knight before submitting this Path.');
 if(!tree.ok)gaps.push(tree.message);
 if(electiveFavor<oathNeed)gaps.push('Choose '+(oathNeed-electiveFavor)+' more Elective Favor from any branch.');
 // The Epic Quest is chosen with the Mentor (owner decision, December 15, 2026): proposing one now is optional.
 const sealedFavor=msum(mandatory.filter(q=>sealed.has(q.id)))+sum(planned.filter(q=>sealed.has(q.id)))+(epic&&sealed.has(epic.id)?epic.favor:0);
 return {
  rank,requirements:req,
  spine:{traditional,legacy},
  branches,epics,epic,
  categories,
  total:pickMode?{planned:Math.min(categories.mandatory.planned,categories.mandatory.required)+Math.min(electiveFavor,oathNeed)+categories.epic.planned,required:categories.mandatory.required+oathNeed+req.epic}
   :{planned:categories.traditional.planned+categories.legacy.planned+Math.min(electiveFavor,req.elective)+categories.epic.planned,required:req.total},
  pickMode,lastStep,
  surplus:Math.max(0,electiveFavor-oathNeed),
  sealedFavor,
  sealed,chosen,tree,
  mandatory,onlyPicked:Boolean(onlyPicked),gaps,ready:gaps.length===0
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
  if(q.type==='Mandatory')return s.pickMode&&!s.onlyPicked?(ctx.isPicked(q.id)?'planned':'open'):'required';
  if(q.type==='Epic')return s.epic&&s.epic.id===q.id?'planned':'open';
  if(s.chosen.has(q.id))return 'planned';
  return T.canAdd(ctx.quests,q,chosenIds(s))?'open':'locked';
 }
 const stateWords={sealed:'Sealed in the Black Ledger',required:'Marrow quest on my Path',planned:'In my Path',open:'Not chosen',locked:'Locked'};
 function node(q,s,onActivate){
  const st=state(q,s);
  const b=el('button',null,'path-node path-node-'+st);
  b.type='button';b.dataset.quest=q.id;
  if(q.type!=='Mandatory'||(s.pickMode&&!s.onlyPicked))b.setAttribute('aria-pressed',String(st==='planned'||(st==='sealed'&&(s.chosen.has(q.id)||(s.epic&&s.epic.id===q.id)))));
  // On a Path planned with picks every Mandatory quest is worth the same.
  const worth=q.type==='Mandatory'&&s.pickMode?P.favorOf(q,{mandatoryPicks:true}):q.favor;
  b.setAttribute('aria-label',q.name+', '+worth+' Favor, '+stateWords[st]);
  b.append(el('strong',q.name),el('small',worth+' Favor'));
  if(st==='sealed')b.append(el('span','Sealed','path-node-seal'));
  b.onclick=()=>{inspected=q.id;notice='';onActivate(q);};
  return b;
 }
 // Picking a Mandatory quest for the Marrow (the Mandatory pool). A sealed pick stays.
 function togglePick(q,s){
  if(s.sealed.has(q.id)){render();return;}
  const rule=P.RULES[ctx.rank];
  if(!ctx.isPicked(q.id)&&s.mandatory.length>=rule.picks)notice='You have picked '+rule.picks+'. Remove one before you add another.';
  else ctx.setPicked(q.id,!ctx.isPicked(q.id));
  render();
 }
 // Planning an Oath: a row opens once the Oaths below it in its branch add up to its Favor, and an Oath that a higher row needs stays.
 function toggleOath(q,s){
  if(s.sealed.has(q.id)){render();return;}
  const ids=chosenIds(s),b=BRANCHES[T.branchOf(q.activity)];
  if(s.chosen.has(q.id)){
   if(!T.canRemove(ctx.quests,q,ids))notice='Remove the Oaths above it first. They need its Favor.';
   else ctx.setSelected(q.id,false);
  }else if(!T.canAdd(ctx.quests,q,ids)){
   notice=T.blocked?T.blocked(ctx.quests,q,ids):'This row opens once the Oaths below it in '+b.name+' add up to '+q.favor+' Favor.';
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
  const s=summarize(ctx.rank,ctx.quests,ctx.quests.filter(q=>ctx.isSelected(q.id)).map(q=>q.id),ctx.epic(),ctx.verified(),ctx.picks?ctx.picks():undefined,ctx.reviewing?ctx.reviewing():false);
  const squire=ctx.rank==='Squire';
  section.replaceChildren();
  const title=el('h3',T.NAME);title.id='path-tree-title';
  const facts=el('ul',null,'path-tree-facts');
  for(const f of [s.pickMode?'Marrow: pick 15 Mandatory, 4 per branch':'Marrow: Mandatory, verified first','Favor below opens a row','Locked: row not open yet',squire?'Epic Quest: chosen with your Mentor':'Planning awards no Favor'])facts.append(el('li',f));
  section.append(title,el('p',T.LORE,'path-tree-lore'),facts);
  const counters=el('div',null,'path-counters');
  const rule=P.RULES[ctx.rank];
  if(s.pickMode)counters.append(counter('Mandatory',s.categories.mandatory,s.mandatory.length+' of '+rule.picks+' picked'),counter('Legacy',s.categories.legacy,'At least '+rule.legacy+' Legacy picks'),counter('Elective',s.categories.elective,s.surplus?'+'+s.surplus+' beyond the requirement':null));
  else counters.append(counter('Traditional',s.categories.traditional,'Held by the Marrow'),counter('Legacy',s.categories.legacy,'Held by the Marrow'),counter('Elective',s.categories.elective,s.surplus?'+'+s.surplus+' beyond the requirement':null));
  if(squire)counters.append(counter('Epic Quest',s.categories.epic,s.epic?s.epic.name+' (a proposal)':'Chosen with your Mentor'));
  const total=counter('Path total',s.total,'Minimum service: '+s.requirements.service);total.classList.add('path-counter-total');counters.append(total);
  section.append(counters);
  const status=el('p',notice||(s.ready?'Your Path holds every Favor requirement. Prepare it for Ascension below.':s.gaps.join(' ')),'path-tree-status'+(s.ready&&!notice?' ready':''));
  status.setAttribute('aria-live','polite');section.append(status);
  if(s.sealedFavor)section.append(el('p',s.sealedFavor+' planned Favor already sealed by verified judgments.','path-tree-note'));
  if(s.lastStep)section.append(el('p','Last step: '+s.lastStep.name+'. Every '+ctx.rank+' takes it once the rest is done. No Favor.','path-tree-note'));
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
   const pickNote=s.pickMode&&!s.onlyPicked?'Picked '+b.picks+' (at least '+P.RULES[ctx.rank].perBranch+')':null;
   marrow.append(el('p',s.pickMode&&!s.onlyPicked?'The Marrow - pick Mandatory quests':'The Marrow - Mandatory quests','path-row-caption'),el('p',pickNote&&!m.done?pickNote:m.complete&&m.total?'Marrow verified. Its Oaths\' evidence may begin.':'Marrow: '+m.done+' of '+m.total+' verified','path-marrow-status'+(m.complete&&m.total?' complete':'')));
   const mrow=el('div',null,'path-spine-row');
   for(const q of b.marrow)mrow.append(node(q,s,s.pickMode&&!s.onlyPicked?q=>togglePick(q,s):()=>render()));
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
   cap.append(el('h4','Epic Quest - The Final Offering'),el('p','Optional: propose one. You and your Mentor choose it, your Mentor customizes it, and Inner Council approves it.','path-tree-note'));
   const row=el('div',null,'path-capstone-row');
   for(const q of s.epics)row.append(node(q,s,q=>{if(!s.sealed.has(q.id))ctx.setEpic(s.epic&&s.epic.id===q.id?null:q.id);render();}));
   cap.append(row);section.append(cap);
  }

  const inspector=el('div',null,'path-inspector');inspector.setAttribute('aria-live','polite');
  const q=ctx.quests.find(x=>x.id===inspected);
  if(q){
   const st=state(q,s),b=q.type==='Epic'?null:branchFor(q);
   const where=q.type==='Mandatory'?(s.pickMode?'Marrow quest (Mandatory pick)':'Marrow quest (Mandatory)'):q.type==='Epic'?'Epic Quest':b.name+', '+q.favor+' Favor row'+(T.capstone(ctx.quests,q.rank,T.branchOf(q.activity),q.favor)?' (capstone)':'');
   inspector.append(el('h4',q.name),el('p',[where,(q.type==='Mandatory'&&s.pickMode?P.favorOf(q,{mandatoryPicks:true}):q.favor)+' Favor',stateWords[st]].join(' - '),'path-inspector-meta'));
   if(q.type==='Mandatory')inspector.append(el('p','Verified first. Then the Oaths of '+b.name+' can begin.','path-inspector-meta'));
   if(st==='locked'){const need=q.favor-T.below(ctx.quests,q.rank,T.branchOf(q.activity),q.favor,chosenIds(s));inspector.append(el('p','Locked: add '+need+' more Favor of Oaths below it in this branch to open this row.','path-inspector-lock'));}
   if(q.type==='Elective'&&st!=='sealed'&&(s.chosen.has(q.id))){const e=T.evidenceOpen(ctx.quests,q,s.sealed,s.pickMode?s.mandatory.map(x=>x.id):undefined);if(!e.open)inspector.append(el('p',e.reason,'path-inspector-lock'));}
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
  actions.append(clear);
  if(s.pickMode&&!s.onlyPicked){
   const clearPicks=el('button','Clear my picks');clearPicks.type='button';clearPicks.dataset.action='clear-picks';
   clearPicks.disabled=!s.mandatory.some(q=>!s.sealed.has(q.id));
   clearPicks.onclick=()=>{for(const q of s.mandatory)if(!s.sealed.has(q.id))ctx.setPicked(q.id,false);notice='';render();};
   actions.append(clearPicks);
  }
  section.append(actions);

  if(focused){const target=section.querySelector('[data-quest="'+focused+'"],[data-action="'+focused+'"]');if(target&&!target.disabled)target.focus();}
 }
 render();
 return {update:render};
}

const api={REQUIREMENTS,BRANCHES,LEGACY_FROM,spineCategory,branchFor,summarize,mount,rules:T};
if(typeof module==='object'&&module.exports)module.exports=api;else root.UDLPathTree=api;
})(typeof globalThis!=='undefined'?globalThis:this);
