'use strict';
/* Preserve my records: one backup file and one restore per working site.
   Each site saves only the records it writes, so a Mortal's Path backup never carries Knight or Council records.
   Values are copied exactly as stored, and a restore replaces whole records, so nothing is duplicated. */
(function(root){
const SCHEMA='udl.records-backup';
const SITES=Object.freeze({
 mortals:{name:'The Mortal’s Path',keys:['udl-ascension-plan-v1','udl-ascension-objectives-v1','udl-admission-v1','udl-reviewed-path-v1'],prefixes:[]},
 knights:{name:'The Knight’s Codex',keys:['udl-member-directory-v1','udl-member-directory-v1-recovery','udl-existing-knights-v1','udl-knight-membership-v1','udl-issuing-knight'],prefixes:[]},
 leadership:{name:'The Sovereign Archive',keys:['udl-path-decisions-v1','udl-deed-reviews-v1','udl-epic-judgments-v1','udl-favor-credits-v1','udl-campaign-registry-v1','udl-campaign-assignments-v1','udl-campaign-archives-v1','udl-council-review-queue-v1'],prefixes:['udl-v1-campaign-']}
});
const LABELS={'udl-ascension-plan-v1':'Path plan','udl-ascension-objectives-v1':'Objectives you marked complete','udl-admission-v1':'Admission record','udl-reviewed-path-v1':'Approved Path decision',
 'udl-member-directory-v1':'Member directory','udl-member-directory-v1-recovery':'Member directory recovery copy','udl-existing-knights-v1':'Knight registry','udl-knight-membership-v1':'Membership checks','udl-issuing-knight':'Your Knight name',
 'udl-path-decisions-v1':'Path decisions','udl-deed-reviews-v1':'Deed judgments','udl-epic-judgments-v1':'Epic Quest judgments','udl-favor-credits-v1':'Favor Credit Register','udl-campaign-registry-v1':'Grand Campaign operations','udl-campaign-assignments-v1':'Campaign assignments','udl-campaign-archives-v1':'Campaign Archive','udl-council-review-queue-v1':'Council review queue'};
const LIMIT=20*1024*1024;
function allowed(site,key){const s=SITES[site];return Boolean(s)&&(s.keys.includes(key)||s.prefixes.some(p=>key.startsWith(p)));}
function storageKeys(storage){const out=[];for(let i=0;i<storage.length;i++){const k=storage.key(i);if(k!=null)out.push(k);}return out;}
function collect(site,storage,now=new Date()){
 if(!SITES[site])throw Error('Unknown site');
 const records={};
 for(const key of storageKeys(storage).filter(k=>allowed(site,k)).sort()){const v=storage.getItem(key);if(typeof v==='string')records[key]=v;}
 return {schema:SCHEMA,version:1,site,createdAt:now.toISOString(),records};
}
function parse(text,site){
 if(typeof text!=='string'||!text.trim())throw Error('Choose a backup file');
 if(text.length>LIMIT)throw Error('This backup is larger than 20 MB');
 let b;try{b=JSON.parse(text);}catch{throw Error('This file is not a records backup');}
 if(!b||b.schema!==SCHEMA||b.version!==1||!SITES[b.site])throw Error('This file is not a records backup');
 if(b.site!==site)throw Error('This backup belongs to '+SITES[b.site].name+'. Restore it there.');
 if(!Number.isFinite(Date.parse(b.createdAt)))throw Error('This backup has no creation time');
 if(!b.records||typeof b.records!=='object'||Array.isArray(b.records))throw Error('This backup holds no records');
 for(const [k,v] of Object.entries(b.records)){if(!allowed(site,k))throw Error('This backup holds a record that does not belong to '+SITES[site].name+': '+k);if(typeof v!=='string')throw Error('Damaged record in backup: '+k);}
 return b;
}
function describe(key,raw){
 let size='saved value';
 try{const v=JSON.parse(raw);if(Array.isArray(v))size=v.length+(v.length===1?' entry':' entries');else if(v&&typeof v==='object')size=Object.keys(v).length+' items';}catch{}
 const label=LABELS[key]||(key.startsWith('udl-v1-campaign-')?'Campaign tracker '+key.slice(16):key);
 return {key,label,size};
}
function restore(backup,storage){
 const changed=[],unchanged=[];
 for(const [k,v] of Object.entries(backup.records)){if(storage.getItem(k)===v)unchanged.push(k);else{storage.setItem(k,v);changed.push(k);}}
 return {changed,unchanged};
}
function filename(b){return 'udl-'+b.site+'-records-'+b.createdAt.slice(0,10)+'.json';}

function mount(host,site){
 const el=(tag,text,cls)=>{const n=document.createElement(tag);if(text!=null)n.textContent=text;if(cls)n.className=cls;return n;};
 const box=el('details',null,'record-box');box.id='preserve-records';
 const save=el('button','Save a backup file');save.type='button';
 const fileLabel=el('label','Restore from a backup file');const file=document.createElement('input');file.type='file';file.accept='.json,application/json';fileLabel.append(file);
 const preview=el('div',null,'record-box-result');preview.setAttribute('aria-live','polite');
 const confirmLabel=el('label');const confirm=document.createElement('input');confirm.type='checkbox';confirmLabel.append(confirm,document.createTextNode(' Replace these records in this browser'));confirmLabel.hidden=true;
 const restoreBtn=el('button','Restore records');restoreBtn.type='button';restoreBtn.hidden=true;
 const status=el('p');status.setAttribute('aria-live','polite');
 box.append(el('summary','Preserve my records'),
  el('p','Your records on '+SITES[site].name+' live only in this browser. Clearing it or changing device loses them. Save a backup file regularly and keep it private.'),
  save,fileLabel,preview,confirmLabel,restoreBtn,status);
 host.replaceChildren(box);
 const download=b=>{const blob=new Blob([JSON.stringify(b,null,2)],{type:'application/json'});const url=URL.createObjectURL(blob);const a=document.createElement('a');a.href=url;a.download=filename(b);document.body.append(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(url),10000);};
 save.onclick=()=>{try{const b=collect(site,localStorage);const n=Object.keys(b.records).length;download(b);status.textContent=n?'Saved '+n+' record'+(n===1?'':'s')+' to '+filename(b)+'.':'There are no records in this browser yet. An empty backup was saved.';}catch(e){status.textContent=e.message;}};
 let pending=null;
 file.onchange=async()=>{
  pending=null;preview.replaceChildren();confirm.checked=false;confirmLabel.hidden=true;restoreBtn.hidden=true;status.textContent='';
  const f=file.files&&file.files[0];if(!f)return;
  try{
   const b=parse(await f.text(),site);pending=b;
   const rows=Object.entries(b.records).map(([k,v])=>describe(k,v));
   preview.append(el('p','Backup from '+new Date(b.createdAt).toLocaleString()+' · '+rows.length+' record'+(rows.length===1?'':'s')+':'));
   const ul=el('ul');for(const r of rows)ul.append(el('li',r.label+' · '+r.size));preview.append(ul);
   preview.append(el('p','Restoring replaces these records in this browser with the backup. A copy of the current records is saved first.'));
   confirmLabel.hidden=false;restoreBtn.hidden=false;
  }catch(e){status.textContent=e.message;}
 };
 restoreBtn.onclick=()=>{
  if(!pending)return;
  if(!confirm.checked){status.textContent='Tick the box to confirm the replacement.';return;}
  try{
   download(collect(site,localStorage));
   const r=restore(pending,localStorage);
   status.textContent=r.changed.length+' record'+(r.changed.length===1?'':'s')+' restored'+(r.unchanged.length?', '+r.unchanged.length+' already matched':'')+'. Reload the page to see them.';
   pending=null;restoreBtn.hidden=true;confirmLabel.hidden=true;
   const reload=el('button','Reload now');reload.type='button';reload.onclick=()=>location.reload();status.append(document.createTextNode(' '),reload);
  }catch(e){status.textContent=e.message.includes('quota')?'This browser is out of storage space. Nothing more was restored.':e.message;}
 };
}

const api={SCHEMA,SITES,allowed,collect,parse,restore,describe,filename};
if(typeof module==='object'&&module.exports)module.exports=api;
else{
 root.UDLPreserve=api;
 const start=()=>{const host=document.getElementById('preserve-host');const m=/\/(mortals|knights|leadership)\/?[^/]*$/.exec(location.pathname);if(host&&m)mount(host,m[1]);};
 if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',start);else start();
}
})(typeof globalThis!=='undefined'?globalThis:this);
