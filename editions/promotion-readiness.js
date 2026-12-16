'use strict';
/* Promotion readiness for Inner Council: checks an approved Path against verified judgments and
   authorized Favor. It never promotes anyone; Inner Council renders the final judgment. */
(function(root){
const tree=typeof module==='object'?require('./path-tree.js'):root.UDLPathTree;
const review=typeof module==='object'?require('./ascension-review.js'):root.UDLPathReview;
const DATE=/^\d{4}-\d{2}-\d{2}$/;
const list=v=>v==null||v===''?[]:Array.isArray(v)?v:[v];
const same=(a,b)=>typeof a==='string'&&typeof b==='string'&&a.trim().toLowerCase()===b.trim().toLowerCase();

function serviceDate(rank,entry){
 if(!DATE.test(entry||''))return null;
 const d=new Date(entry+'T00:00:00Z');if(!Number.isFinite(+d)||d.toISOString().slice(0,10)!==entry)return null;
 // Same rule as the Knight's Codex: 30 days, or three months clamped to the end of a shorter month.
 if(rank==='Initiate')d.setUTCDate(d.getUTCDate()+30);else{const day=d.getUTCDate();d.setUTCDate(1);d.setUTCMonth(d.getUTCMonth()+3);const last=new Date(Date.UTC(d.getUTCFullYear(),d.getUTCMonth()+1,0)).getUTCDate();d.setUTCDate(Math.min(day,last));}
 return d.toISOString().slice(0,10);
}

function assess({path,judgments,credits,entryDate,asOf},quests){
 if(!path||path.schema!=='udl.ascension-council-review'||path.version!==1)throw Error('Load the approved Path decision first');
 const draft=review.validatePath(path.draft,quests);
 const rank=draft.rank,req=tree.REQUIREMENTS[rank],id=path.draft.draftId,who=draft.character;
 const byId=new Map(quests.map(q=>[q.id,q]));
 const verified=new Map(),authorized=new Map();
 for(const j of list(judgments)){
  if(j?.schema==='udl.deed-review'&&j.status==='Verified'&&j.review?.role==='Inner Council'&&j.petition?.draftId===id&&same(j.petition.character,who))verified.set(j.petition.questId,j.review.reference);
  const c=j?.packet?.review?.customization;
  if(j?.schema==='udl.epic-judgment'&&j.status==='Verified'&&j.review?.role==='Inner Council'&&c?.draftId===id&&same(c.character,who))verified.set(c.questId,j.review.reference);
 }
 for(const c of list(credits)){
  if(c?.schema==='udl.favor-credit'&&c.draftId===id&&same(c.character,who)&&c.authorization?.role==='Inner Council'&&Number.isSafeInteger(c.favor)&&c.favor>0&&!authorized.has(c.questId))authorized.set(c.questId,c);
 }
 const mandatory=draft.mandatoryQuestIds.map(q=>byId.get(q)),electives=draft.electiveQuestIds.map(q=>byId.get(q));
 const epicIds=quests.filter(q=>q.rank==='Squire'&&q.type==='Epic').map(q=>q.id);
 const picks=typeof module==='object'&&module.exports?require('./mandatory-picks.js'):root.UDLPicks;
 const worth=q=>picks?picks.favorOf(q,draft):q.favor;
 const sum=(rows,set)=>rows.filter(q=>set.has(q.id)).reduce((n,q)=>n+worth(q),0);
 // A Path planned with picks: its Legacy picks fill the Legacy Favor and the rest the Traditional. The Last Rite gives none.
 const picked=picks&&picks.picked(draft);
 const isLegacy=q=>picked?q.activity==='Legacy':tree.spineCategory(q)==='legacy';
 const trad=mandatory.filter(q=>!isLegacy(q)&&!q.finalStep),legacy=mandatory.filter(q=>isLegacy(q)&&!q.finalStep);
 const need=picked?{traditional:trad.reduce((n,q)=>n+worth(q),0),legacy:legacy.reduce((n,q)=>n+worth(q),0)}:{traditional:req.traditional,legacy:req.legacy};
 const credited=(rows,category)=>rows.reduce((n,q)=>{const c=authorized.get(q.id);return n+(c&&c.category===category?c.favor:0);},0);
 const epicVerified=epicIds.find(q=>verified.has(q));
 const epicCredit=epicIds.map(q=>authorized.get(q)).find(c=>c&&c.category==='Epic');
 const favor={
  traditional:{verified:sum(trad,verified),authorized:credited(trad,'Mandatory'),required:need.traditional},
  legacy:{verified:sum(legacy,verified),authorized:credited(legacy,'Mandatory'),required:need.legacy},
  elective:{verified:sum(electives,verified),authorized:credited(electives,'Elective'),required:picked&&picks.RULES[rank]&&picks.RULES[rank].oath!==undefined?picks.RULES[rank].oath:req.elective},
  epic:{verified:epicVerified?100:0,authorized:epicCredit?epicCredit.favor:0,required:req.epic}
 };
 const gates=[];
 const add=(name,ok,detail)=>gates.push({name,ok:Boolean(ok),detail});
 add('Path approved by Inner Council',path.status==='Approved'&&path.review?.outcome==='Approved',path.status==='Approved'?'Approved - '+(path.review?.reference||'no reference'):'Path status: '+(path.status||'unknown'));
 
 const met=serviceDate(rank,entryDate),today=DATE.test(asOf||'')?asOf:new Date().toISOString().slice(0,10);
 add('Minimum service: '+req.service,met&&met<=today,met?(met<=today?'Met on '+met:'Met on '+met+' (not yet)'):'Enter the rank entry date');
 const mv=mandatory.filter(q=>verified.has(q.id)).length;
 add('Mandatory quests verified: '+mv+' / '+mandatory.length,mv===mandatory.length,mandatory.filter(q=>!verified.has(q.id)).map(q=>q.name).slice(0,4).join(', ')||'All verified');
 // Sworn Oaths are binding once they are on the approved Path (owner decision, December 11, 2026).
 const cv=electives.filter(q=>verified.has(q.id)).length;
 add('Sworn Oaths verified: '+cv+' / '+electives.length,cv===electives.length,electives.filter(q=>!verified.has(q.id)).map(q=>q.name).slice(0,4).join(', ')||'All verified');
 const favorGate=(label,f)=>add(label+' Favor authorized: '+Math.min(f.authorized,f.required)+' / '+f.required,f.authorized>=f.required,f.verified+' verified by judgment'+(f.authorized<f.verified?'; '+(f.verified-f.authorized)+' still to authorize in the Favor Credit Register':''));
 favorGate('Traditional',favor.traditional);
 favorGate('Legacy',favor.legacy);
 favorGate('Oath',favor.elective);
 if(rank==='Squire'){
  add('Epic Quest verified by Inner Council',Boolean(epicVerified),epicVerified?byId.get(epicVerified).name:'No verified Epic Quest judgment for this Path');
  favorGate('Epic Quest',favor.epic);
 }
 const total=Object.values(favor).reduce((n,f)=>n+Math.min(f.authorized,f.required),0);
 const confirm=rank==='Initiate'
  ?['5 Legacy Points across 3 categories','Conduct in good standing']
  :['Legacy spending cap across 4 categories','Sacred Order duties','Mentor evaluation completed','Conduct in good standing','Knighting ceremony arranged'];
 const ready=gates.every(g=>g.ok);
 return {rank,character:who,draftId:id,next:rank==='Initiate'?'Squire':'Knight',gates,favor,total:{authorized:total,required:picked?need.traditional+need.legacy+favor.elective.required+req.epic:req.total},confirm,ready,
  status:ready?'Every recorded requirement is met. Inner Council confirms the items below and renders the final judgment.':gates.filter(g=>!g.ok).length+' requirement'+(gates.filter(g=>!g.ok).length===1?'':'s')+' outstanding.'};
}

function mount(host){
 const $=id=>document.getElementById('pr-'+id);
 const el=(tag,text,cls)=>{const n=document.createElement(tag);if(text!=null)n.textContent=text;if(cls)n.className=cls;return n;};
 $('asof').value=new Date().toLocaleDateString('en-CA');
 let quests=null;
 const catalog=()=>quests?Promise.resolve(quests):fetch('../editions/data.json').then(r=>{if(!r.ok)throw Error('Quest catalog unavailable');return r.json();}).then(d=>(quests=d.quests));
 const parse=(field,label)=>{const t=$(field).value.trim();if(!t)return [];try{return JSON.parse(t);}catch{throw Error(label+' is not valid JSON');}};
 $('saved').onclick=()=>{
  const read=k=>{try{const v=JSON.parse(localStorage.getItem(k)||'[]');return Array.isArray(v)?v:[];}catch{return [];}};
  let path;try{path=JSON.parse($('path').value);}catch{$('status').textContent='Load the approved Path decision first.';return;}
  const id=path?.draft?.draftId;
  const mine=r=>JSON.stringify(r).includes(JSON.stringify(id));
  const judgments=[...read('udl-deed-reviews-v1'),...read('udl-epic-judgments-v1')].filter(mine);
  const credits=read('udl-favor-credits-v1').filter(mine);
  $('judgments').value=judgments.length?JSON.stringify(judgments,null,2):'';
  $('credits').value=credits.length?JSON.stringify(credits,null,2):'';
  $('status').textContent=judgments.length+' judgment'+(judgments.length===1?'':'s')+' and '+credits.length+' Favor credit'+(credits.length===1?'':'s')+' found in this browser for this Path.';
 };
 $('check').onclick=()=>{
  const out=$('result');out.replaceChildren();
  catalog().then(qs=>{
   const r=assess({path:parse('path','The Path decision'),judgments:parse('judgments','The judgments'),credits:parse('credits','The Favor register'),entryDate:$('entry').value,asOf:$('asof').value},qs);
   out.append(el('h4',r.character+' - '+r.rank+' to '+r.next));
   const p=el('p',r.status,r.ready?'pr-ready':'pr-outstanding');out.append(p);
   const ul=el('ul',null,'pr-gates');
   for(const g of r.gates){const li=el('li',null,g.ok?'met':'open');li.append(el('span',g.ok?'✓':'○','pr-mark'),el('strong',g.name),el('small',g.detail));li.querySelector('.pr-mark').setAttribute('aria-label',g.ok?'Met':'Outstanding');ul.append(li);}
   out.append(ul,el('p','Path Favor authorized: '+r.total.authorized+' / '+r.total.required+'. Extra Oath Favor never replaces another category.'));
   out.append(el('h4','Inner Council confirms in the Black Ledger'));
   const cl=el('ul');for(const c of r.confirm)cl.append(el('li',c));out.append(cl);
   $('status').textContent='';
  }).catch(e=>{$('status').textContent=e.message;});
 };
}

const api={assess,serviceDate};
if(typeof module==='object'&&module.exports)module.exports=api;
else{root.UDLPromotionReadiness=api;const start=()=>{const h=document.getElementById('promotion-readiness');if(h)mount(h);};if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',start);else start();}
})(typeof globalThis!=='undefined'?globalThis:this);
