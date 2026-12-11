'use strict';
/* Receive a record: one paste point on every working site.
   It identifies a Black Ledger record, says who it is for, and places it in the matching tool.
   It never approves, verifies or saves anything; each tool keeps its own checks and buttons. */
(function(root){
const SITES=Object.freeze({mortals:'The Mortal’s Path',knights:'The Knight’s Codex',leadership:'The Sovereign Archive'});
const id=x=>({id:x}),aria=x=>({aria:x});
// home: where the record normally goes next. fields: boxes that accept it, per site, best first.
const ROUTES=Object.freeze({
 'UDL1':{label:'Quest assignment',who:'the assigned member',home:'mortals',fields:{mortals:[id('assignment-code')],knights:[id('review-code')]}},
 'UDLR1':{label:'Member record',who:'a Knight',home:'knights',fields:{knights:[id('record-transfer')]}},
 'UDLH1':{label:'Quest history',who:'a Knight',home:'knights',fields:{knights:[id('history-code')]}},
 'UDLD1':{label:'Directory backup',who:'a Knight',home:'knights',fields:{knights:[id('directory-backup')]}},
 'udl.ascension-plan':{label:'Path draft',who:r=>r.rank==='Squire'?'Inner Council (the assigned Knight Mentor may view it)':'Inner Council',home:'leadership',fields:{knights:[id('path-review-input')],leadership:[id('council-path-input')]}},
 'udl.ascension-mentor-note':{label:'Mentor note on a Path',who:'Inner Council',home:'leadership',fields:{leadership:[id('council-path-input')]}},
 'udl.ascension-mentor-review':{label:'Earlier Mentor review of a Path',who:r=>r.status==='Revision required'?'the Squire':'Inner Council',home:r=>r.status==='Revision required'?'mortals':'leadership',fields:{mortals:[aria('Path review JSON')],leadership:[id('council-path-input')]}},
 'udl.ascension-council-review':{label:'Inner Council Path decision',who:'the member',home:'mortals',fields:{mortals:[aria('Path review JSON'),id('em-path')],knights:[id('monitor-path'),id('epic-path'),id('promotion-credit-path')],leadership:[id('deed-path'),id('credit-path'),id('ej-path'),id('ec-path'),id('pr-path')]}},
 'udl.deed-petition':{label:'Deed evidence petition',who:'Inner Council',home:'leadership',fields:{leadership:[id('deed-petition')]}},
 'udl.deed-review':{label:'Deed judgment',who:'the member',home:'mortals',fields:{mortals:[aria('Deed judgment JSON or array')],knights:[id('monitor-deeds'),id('promotion-credit-judgments')],leadership:[id('credit-deed')]}},
 'udl.epic-customization':{label:'Epic Quest customization',who:'Inner Council',home:'leadership',fields:{leadership:[id('ec-custom')]}},
 'udl.epic-review':{label:'Inner Council Epic Quest decision',who:'the Squire',home:'mortals',fields:{mortals:[id('em-review')]}},
 'udl.epic-petition':{label:'Epic Quest evidence packet',who:'Inner Council',home:'leadership',fields:{leadership:[id('ej-packet')]}},
 'udl.epic-judgment':{label:'Epic Quest judgment',who:'the Squire',home:'mortals',fields:{mortals:[aria('Deed judgment JSON or array')],knights:[id('monitor-deeds'),id('promotion-credit-judgments')],leadership:[id('credit-deed')]}},
 'udl.favor-credit':{label:'Favor credit',who:'the member',home:'mortals',fields:{mortals:[aria('Favor credit register JSON'),id('cr-credits')],knights:[id('promotion-credit-register'),id('monitor-credits'),id('cr-credits')],leadership:[id('cr-credits')]}},
 'udl.path-credit-transfer':{label:'Codex reconciliation packet',who:'a Knight',home:'knights',fields:{knights:[id('promotion-credit-packet')]}},
 'udl.campaign-operation':{label:'Grand Campaign operation',who:'the appointed Knight',home:'knights',fields:{knights:[id('cl-operation'),id('cw-operation')],mortals:[id('cm-operation')],leadership:[id('cj-operation')]}},
 'udl.campaign-assignment-transfer':{label:'Campaign assignment packet',who:'the member',home:'mortals',fields:{mortals:[id('cm-transfer')]}},
 'udl.campaign-assignment':{label:'Campaign assignment',who:'the member',home:'mortals',fields:{mortals:[id('cm-assignment')]}},
 'udl.campaign-petition':{label:'Campaign evidence petition',who:'the appointed Knight',home:'knights',fields:{knights:[id('cw-petition')],leadership:[id('cj-petition')]}},
 'udl.campaign-witness':{label:'Knight testimony',who:'Inner Council',home:'leadership',fields:{leadership:[id('cj-testimony')]}},
 'udl.campaign-judgment':{label:'Campaign judgment',who:'Inner Council, for Favor authorization',home:'leadership',fields:{leadership:[id('credit-deed')],mortals:[id('cr-judgments')],knights:[id('cr-judgments')]}},
 'udl.campaign-archive':{label:'Concluded campaign record',who:'Inner Council',home:'leadership',fields:{}},
 'udl.records-backup':{label:'Records backup',who:'you',home:r=>r.site||'mortals',fields:{},hint:'Restore it from a file under Preserve my records on the site it came from.'},
 'udl.admission':{label:'Inner Council admission',who:'the new Initiate and their Knight',home:'mortals',fields:{mortals:[id('admission-input')],knights:[id('admission-codex-input')]}}
});
const CODES=['UDLD1','UDLH1','UDLR1','UDL1'];
const pick=(v,r)=>typeof v==='function'?v(r):v;
function firstOf(o,paths){for(const p of paths){let v=o;for(const k of p.split('.'))v=v==null?undefined:v[k];if(typeof v==='string'&&v.trim())return v.trim();}return null;}

function identify(text){
 const raw=String(text??'').trim();
 if(!raw)return {ok:false,error:'Paste a record first.'};
 if(raw.length>2000000)return {ok:false,error:'This record is too large to read here.'};
 let schema=null,record=null,count=1;
 const code=CODES.find(c=>raw.startsWith(c+':'));
 if(code){
  schema=code;
  try{record=JSON.parse(decodeURIComponent(raw.slice(code.length+1)));}catch{return {ok:false,error:'This '+ROUTES[code].label.toLowerCase()+' code is damaged. Ask the sender to copy it again.'};}
 }else{
  let data;
  try{data=JSON.parse(raw);}catch{return {ok:false,error:'This is not a UDL record. Records start with UDL1:, UDLR1:, UDLH1:, UDLD1: or are JSON with a udl. schema.'};}
  const rows=Array.isArray(data)?data:[data];
  if(!rows.length)return {ok:false,error:'This list is empty.'};
  const schemas=new Set(rows.map(r=>r&&typeof r==='object'?r.schema:undefined));
  if(schemas.size!==1)return {ok:false,error:'This list mixes different record types. Paste each type separately.'};
  schema=[...schemas][0];
  if(typeof schema!=='string'||!ROUTES[schema])return {ok:false,error:'This record type is not recognised'+(typeof schema==='string'?': '+schema:'')+'.'};
  record=rows[0];count=rows.length;
 }
 if(!record||typeof record!=='object')return {ok:false,error:'This record is empty.'};
 const route=ROUTES[schema];
 const facts={
  character:firstOf(record,['character','draft.character','petition.character','path.draft.character','record.character','member.character']),
  rank:firstOf(record,['rank','draft.rank','petition.rank','record.rank']),
  quest:firstOf(record,['quest','questId','petition.questId','petition.quest','credit.questId']),
  status:firstOf(record,['status','review.outcome']),
  site:firstOf(record,['site'])
 };
 const home=pick(route.home,facts);
 return {ok:true,schema,label:route.label+(count>1?' ('+count+' records)':''),count,who:pick(route.who,facts),home,homeName:SITES[home],facts,fields:route.fields,hint:route.hint||null};
}

function siteOf(path){const m=/\/(mortals|knights|leadership)\/?[^/]*$/.exec(path||'');return m?m[1]:null;}

// Every UDL record in the Black Ledger addon's saved file (WTF/Account/<account>/<realm>/<character>/
// SavedVariables/UDLBlackLedger.lua). The game writes text as quoted Lua strings; each one that holds
// a recognised record is returned once.
function addonRecords(source){
 const found=[],seen=new Set();
 if(typeof source!=='string')return found;
 const simple={n:'\n',t:'\t',r:'\r','\\':'\\','"':'"',"'":"'",a:'\x07',b:'\b',f:'\f',v:'\v','\n':'\n'};
 const decoder=new TextDecoder();
 for(let i=0;i<source.length;i++){
  const quote=source[i];
  if(quote!=='"'&&quote!=="'")continue;
  let text='',j=i+1,ok=false;
  const bytes=[];
  const flush=()=>{if(bytes.length)text+=decoder.decode(new Uint8Array(bytes.splice(0)));};
  for(;j<source.length;j++){
   const ch=source[j];
   if(ch===quote){ok=true;break;}
   if(ch==='\\'){
    const digits=/^\d{1,3}/.exec(source.slice(j+1,j+4));
    if(digits){bytes.push(Number(digits[0])&255);j+=digits[0].length;continue;}
    flush();const next=source[j+1];text+=simple[next]??next;j++;continue;
   }
   flush();text+=ch;
  }
  flush();
  if(!ok)break;
  i=j;
  const trimmed=text.trim();
  if(trimmed[0]!=='{'||!trimmed.includes('"schema"')||seen.has(trimmed))continue;
  const info=identify(trimmed);
  if(info.ok){seen.add(trimmed);found.push({text:trimmed,info});}
 }
 return found;
}

// Save a record as a file for the Black Ledger addon's inbox folder.
function saveForAddon(text,name){
 const blob=new Blob([text],{type:'application/json'});
 const link=document.createElement('a');
 link.href=URL.createObjectURL(blob);
 link.download=String(name||'Black Ledger record').replace(/[^\p{L}\p{N} ._-]/gu,'')+'.json';
 document.body.append(link);link.click();link.remove();
 setTimeout(()=>URL.revokeObjectURL(link.href),1000);
}

function mount(host){
 const el=(tag,text,cls)=>{const n=document.createElement(tag);if(text!=null)n.textContent=text;if(cls)n.className=cls;return n;};
 const site=siteOf(location.pathname);
 if(!host||!site)return null;
 const box=el('details',null,'record-box');box.id='record-box';
 const summary=el('summary','Receive a record');
 const intro=el('p','Paste any assignment, Path, petition, testimony, judgment or Favor record you were sent. It is placed in the right tool for you to review. Nothing is approved or saved until you act in that tool.');
 const label=el('label','Record');const input=el('textarea');input.id='record-box-input';input.rows=4;input.spellcheck=false;label.append(input);
 const read=el('button','Read record');read.type='button';
 const result=el('div',null,'record-box-result');result.setAttribute('aria-live','polite');
 const addon=el('div',null,'record-box-addon');
 const addonLabel=el('label','Load from the Black Ledger addon');
 const file=el('input');file.type='file';file.id='record-box-addon-file';file.accept='.lua,text/plain';addonLabel.append(file);
 const addonHelp=el('p','Choose UDLBlackLedger.lua from World of Warcraft’s WTF\\Account\\(account)\\(realm)\\(character)\\SavedVariables folder. The game saves it when you log out or type /reload.');
 const addonList=el('div',null,'record-box-addon-list');addonList.setAttribute('aria-live','polite');
 addon.append(addonLabel,addonHelp,addonList);
 box.append(summary,intro,label,read,result,addon);host.replaceChildren(box);

 function control(spec){
  if(spec.id)return document.getElementById(spec.id);
  return [...document.querySelectorAll('textarea[aria-label],input[aria-label]')].find(c=>c.getAttribute('aria-label')===spec.aria)||null;
 }
 // A hidden panel counts as reachable only when the page has a control that opens it.
 const opener=panel=>panel.id?document.querySelector('[aria-controls="'+CSS.escape(panel.id)+'"]'):null;
 function hiddenPanels(node){const out=[];for(let p=node;p;p=p.parentElement)if(p.hidden)out.push(p);return out;}
 function blocked(node){return hiddenPanels(node).some(p=>!opener(p)||blocked(opener(p)));}
 function reveal(node){
  for(let p=node.parentElement;p;p=p.parentElement)if(p instanceof HTMLDetailsElement)p.open=true;
  for(const panel of hiddenPanels(node).reverse())if(panel.hidden)opener(panel)?.click();
 }
 function toolName(node){const d=node.closest('details');const s=d&&d.querySelector(':scope > summary');const h=!s&&node.closest('section')?.querySelector('h2,h3');return ((s||h)?.textContent||'the matching tool').replace(/\s+/g,' ').trim();}
 function describe(info){
  const bits=[info.facts.character,info.facts.rank,info.facts.quest,info.facts.status].filter(Boolean);
  const p=el('p');const strong=el('strong',info.label);p.append(strong,document.createTextNode(' · for '+info.who+(bits.length?' · '+bits.join(' · '):'')));
  return p;
 }
 function place(info,text){
  const specs=(info.fields&&info.fields[site])||[];
  const found=specs.map(control).filter(c=>c&&!blocked(c)&&!c.disabled&&!c.readOnly);
  const target=found.find(c=>c.value.trim()===text)||found.find(c=>!c.value.trim());
  if(target){
   reveal(target);
   if(target.value.trim()!==text){target.value=text;target.dispatchEvent(new Event('input',{bubbles:true}));target.dispatchEvent(new Event('change',{bubbles:true}));}
   target.scrollIntoView({block:'center'});target.focus();
   return {placed:true,name:toolName(target)};
  }
  return {placed:false,full:found.length>0};
 }
 function handoff(info,text){
  try{sessionStorage.setItem('udl-record-handoff',JSON.stringify({text,at:Date.now()}));}catch{result.append(el('p','This browser blocked the handoff. Copy the record and paste it into '+info.homeName+'.'));return;}
  location.href='../'+info.home+'/#record-box';
 }
 function run(text,{fromHandoff=false}={}){
  result.replaceChildren();
  const info=identify(text);
  if(!info.ok){result.append(el('p',info.error,'record-box-error'));return info;}
  result.append(describe(info));
  const outcome=place(info,text.trim());
  if(outcome.placed){
   result.append(el('p','Placed in '+outcome.name+'. Review it there and continue with that tool.'));
   return info;
  }
  if(outcome.full)result.append(el('p','The matching box on this page already holds another record. Clear it first, then read this record again.'));
  const elsewhere=Object.keys(info.fields||{}).filter(s=>s!==site);
  if(info.hint){result.append(el('p',info.hint));return info;}
  if(info.home!==site&&elsewhere.includes(info.home)&&!fromHandoff){
   result.append(el('p','This record belongs in '+info.homeName+'.'));
   const go=el('button','Take it to '+info.homeName);go.type='button';go.onclick=()=>handoff(info,text.trim());result.append(go);
  }else if(!outcome.full){
   const others=elsewhere.map(s=>SITES[s]);
   result.append(el('p',others.length?'This page has no tool for it. Open '+others.join(' or ')+'.':'No paste is needed for this record. Keep it with your private records.'));
  }
  return info;
 }
 read.onclick=()=>run(input.value);
 file.onchange=async()=>{
  addonList.replaceChildren();
  const chosen=file.files&&file.files[0];
  if(!chosen)return;
  let records=[];
  try{records=addonRecords(await chosen.text());}catch{records=[];}
  if(!records.length){addonList.append(el('p','No UDL records were found in that file.','record-box-error'));return;}
  addonList.append(el('p',records.length+(records.length===1?' record':' records')+' found. Use one to place it in the right tool.'));
  const list=el('ul');
  for(const {text,info} of records){
   const item=el('li');item.append(describe(info));
   const use=el('button','Use this record');use.type='button';
   use.onclick=()=>{input.value=text;run(text);};
   item.append(use);list.append(item);
  }
  addonList.append(list);
 };
 // A record carried here from another site in this tab.
 let pending=null;
 try{const raw=sessionStorage.getItem('udl-record-handoff');sessionStorage.removeItem('udl-record-handoff');const v=raw&&JSON.parse(raw);if(v&&typeof v.text==='string'&&Date.now()-v.at<10*60*1000)pending=v.text;}catch{}
 if(pending){
  box.open=true;input.value=pending;
  const started=Date.now();
  const attempt=()=>{const info=identify(pending);const specs=(info.ok&&info.fields[site])||[];const ready=specs.some(s=>{const c=control(s);return c&&!blocked(c);});if(ready||Date.now()-started>8000)run(pending,{fromHandoff:true});else setTimeout(attempt,250);};
  attempt();
 }
 return {identify,run};
}

const api={ROUTES,SITES,identify,siteOf,mount,addonRecords,saveForAddon};
if(typeof module==='object'&&module.exports)module.exports=api;
else{root.UDLRecordBox=api;const start=()=>mount(document.getElementById('record-box-host'));if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',start);else start();}
})(typeof globalThis!=='undefined'?globalThis:this);
