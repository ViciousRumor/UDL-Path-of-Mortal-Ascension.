'use strict';
/* Admission of Recruits: Inner Council admits a Recruit as an Initiate (owner decision, December 11, 2026).
   No requirements precede admission. The record is a manual Black Ledger record, not proof of identity. */
(function(root){
const SCHEMA='udl.admission';
const DATE=/^\d{4}-\d{2}-\d{2}$/;
const text=(v,max,label)=>{if(typeof v!=='string'||!v.trim()||v.length>max)throw Error(label+' required');return v.trim();};
function serviceDays(){try{return UDLRankRules.Initiate.days;}catch{return 30;}}
function addDays(day,n){const d=new Date(day+'T00:00:00Z');if(!Number.isFinite(+d)||d.toISOString().slice(0,10)!==day)throw Error('Invalid admission date');d.setUTCDate(d.getUTCDate()+n);return d.toISOString().slice(0,10);}

function prepare(input,now=new Date()){
 if(!input||input.confirmed!==true)throw Error('Confirm that Inner Council authorized this admission');
 const character=text(input.character,100,'Character name');
 const reviewer=text(input.reviewer,200,'Inner Council member');
 const reference=text(input.reference,4000,'Official admission reference');
 const admittedOn=String(input.admittedOn||'');
 if(!DATE.test(admittedOn))throw Error('Admission date required');
 const minimumServiceMet=addDays(admittedOn,serviceDays());
 if(admittedOn>now.toISOString().slice(0,10))throw Error('Admission date cannot be in the future');
 const notes=typeof input.notes==='string'?input.notes.trim().slice(0,4000):'';
 return {schema:SCHEMA,version:1,character,previousRank:'Recruit',rank:'Initiate',admittedOn,minimumServiceMet,
  review:{role:'Inner Council',reviewer,reference,notes,recordedAt:now.toISOString()},
  status:'Admitted',authority:'Unverified manual record'};
}
function validate(r){
 if(!r||r.schema!==SCHEMA||r.version!==1||r.status!=='Admitted'||r.authority!=='Unverified manual record'||r.previousRank!=='Recruit'||r.rank!=='Initiate')throw Error('Not an Inner Council admission record');
 text(r.character,100,'Character name');
 if(!r.review||r.review.role!=='Inner Council')throw Error('Admission must come from Inner Council');
 text(r.review.reviewer,200,'Inner Council member');text(r.review.reference,4000,'Official admission reference');
 if(!DATE.test(r.admittedOn||'')||r.minimumServiceMet!==addDays(r.admittedOn,serviceDays()))throw Error('Admission dates do not match the 30-day minimum');
 if(!Number.isFinite(Date.parse(r.review.recordedAt)))throw Error('Missing recorded time');
 return r;
}
function memberRecord(r,knight){
 validate(r);
 const k=text(knight,100,'Your Knight name');
 const flags=['epic','mandatory','legacy','mentor','order','conduct','approval','ceremony'];
 return {rank:'Initiate',character:r.character.trim(),knight:k,entry:r.admittedOn,asof:r.admittedOn,mentorName:'',
  refs:'Admission '+r.review.reference.trim()+' · Inner Council: '+r.review.reviewer.trim(),next:'',mandatoryFavor:0,electiveFavor:0,
  ...Object.fromEntries(flags.map(f=>[f,false]))};
}
function readable(day){return new Date(day+'T00:00:00Z').toLocaleDateString('en-US',{timeZone:'UTC',year:'numeric',month:'long',day:'numeric'});}

function mountArchive(host){
 const $=id=>document.getElementById('admit-'+id);
 $('date').value=new Date().toLocaleDateString('en-CA');
 const clear=()=>{$('output').value='';$('output').hidden=true;$('copy').disabled=true;};
 host.addEventListener('input',e=>{if(e.target!==$('output'))clear();});
 $('prepare').onclick=()=>{
  clear();
  try{
   const record=prepare({character:$('character').value,reviewer:$('reviewer').value,reference:$('reference').value,admittedOn:$('date').value,notes:$('notes').value,confirmed:$('confirm').checked});
   $('output').value=JSON.stringify(record,null,2);$('output').hidden=false;$('copy').disabled=false;
   $('status').textContent=record.character+' is admitted as an Initiate. The 30-day minimum is met on '+readable(record.minimumServiceMet)+'. Share this record privately with the new Initiate and their Knight.';
  }catch(e){$('status').textContent=e.message;}
 };
 $('copy').onclick=async()=>{try{await navigator.clipboard.writeText($('output').value);$('status').textContent='Admission record copied.';}catch{$('output').select();$('status').textContent='Select and copy the admission record.';}};
}
function mountMember(host){
 const key='udl-admission-v1',input=document.getElementById('admission-input'),out=document.getElementById('admission-status');
 const summary=host.querySelector(':scope > summary');
 const show=r=>{if(summary)summary.textContent='Your admission · Initiate since '+readable(r.admittedOn)+' · minimum service met '+readable(r.minimumServiceMet);out.textContent='Admitted as an Initiate on '+readable(r.admittedOn)+' by Inner Council ('+r.review.reference+'). Your 30-day minimum service is met on '+readable(r.minimumServiceMet)+'. Favor and quests still count only once verified in the Black Ledger.';};
 const rank=document.getElementById('rank');
 try{const saved=JSON.parse(localStorage.getItem(key)||'null');if(saved)show(validate(saved));}catch{}
 document.getElementById('admission-load').onclick=()=>{
  try{
   const r=validate(JSON.parse(input.value));show(r);
   try{localStorage.setItem(key,JSON.stringify(r));}catch{out.textContent+=' This browser could not save it.';}
   if(rank&&rank.value!=='Initiate'){rank.value='Initiate';rank.dispatchEvent(new Event('change',{bubbles:true}));}
  }catch(e){out.textContent=e instanceof SyntaxError?'Paste the admission record JSON exactly as you received it.':e.message;}
 };
}
function mountCodex(host){
 const input=document.getElementById('admission-codex-input'),knight=document.getElementById('admission-codex-knight'),out=document.getElementById('admission-codex-status');
 document.getElementById('admission-codex-prepare').onclick=()=>{
  try{
   const r=JSON.parse(input.value);const b=memberRecord(r,knight.value);
   const target=document.getElementById('record-transfer');
   target.value=UDLExchange.encode('UDLR1',b);
   for(let p=target.parentElement;p;p=p.parentElement)if(p instanceof HTMLDetailsElement)p.open=true;
   target.scrollIntoView({block:'center'});
   out.textContent='Member record prepared for '+b.character+' (Initiate since '+readable(b.entry)+'). Select Load previous record, check it against the ledger, then save the member.';
  }catch(e){out.textContent=e instanceof SyntaxError?'Paste the admission record JSON exactly as you received it.':e.message;}
 };
}

const api={SCHEMA,prepare,validate,memberRecord,addDays};
if(typeof module==='object'&&module.exports)module.exports=api;
else{
 root.UDLAdmission=api;
 const start=()=>{
  const archive=document.getElementById('recruit-admission');if(archive)mountArchive(archive);
  const member=document.getElementById('admission-member');if(member)mountMember(member);
  const codex=document.getElementById('admission-codex');if(codex)mountCodex(codex);
 };
 if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',start);else start();
}
})(typeof globalThis!=='undefined'?globalThis:this);
