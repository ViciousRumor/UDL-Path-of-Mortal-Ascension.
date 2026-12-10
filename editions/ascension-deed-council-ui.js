'use strict';
(()=>{const $=s=>document.getElementById('deed-'+s);if(!$('chamber'))return;let quests,prepared,savedHandoff;const key='udl-deed-reviews-v1';
const status=s=>$('status').textContent=s;
fetch('./editions/data.json').then(r=>{if(!r.ok)throw Error('Catalog unavailable');return r.json()}).then(d=>{quests=d.quests;status('Ready for manual review')}).catch(e=>status(e.message));
function history(){const a=JSON.parse(localStorage.getItem(key)||'[]');if(!Array.isArray(a)||a.length>2000)throw Error('Invalid local deed history');return a}
function read(){if(!quests)throw Error('Catalog unavailable');const p=JSON.parse($('petition').value),path=JSON.parse($('path').value);if(path.schema!=='udl.ascension-council-review'||path.status!=='Approved')throw Error('Approved Council Path required');UDLPathReview.councilReview(path.draft,quests,path.mentorReview,{...path.review,confirmed:true});const expected=UDLDeeds.petition(path,p.questId,p.evidence,quests);for(const k of Object.keys(expected))if(p[k]!==expected[k])throw Error('Petition mismatch: '+k);return {p,path,q:quests.find(q=>q.id===p.questId)}}
function decision(){const {p,path}=read();return UDLDeeds.reviewDeed(p,path,quests,{confirmed:$('confirm').checked,role:'Inner Council',reviewer:$('reviewer').value,reference:$('reference').value,notes:$('notes').value,outcome:$('outcome').value},history())}
$('inspect').onclick=()=>{try{const {p,q}=read();$('summary').textContent=[p.character+': '+p.rank,q.name+': '+q.favor+' Favor',q.body,q.verification,'Submitted evidence: '+p.evidence].join('\n\n');status('Petition ready for review. Check the evidence and confirm who is authorized to rule.')}catch(e){$('summary').textContent='';status(e.message)}};
function resetHandoff() {
 savedHandoff = null;
 $('credit-link').hidden = true;
}
function invalidate(){
 resetHandoff();
 prepared=null;
 $('output').value='';
 $('confirm').checked=false;
}
$('prepare').onclick=()=>{
 resetHandoff();
 try{
  prepared=decision();
  $('output').value=JSON.stringify(prepared,null,2);
  status('Manual review prepared. No Favor awarded.');
 }catch(e){invalidate();status(e.message)}
};
function render(){try{$('history').textContent=history().map(r=>[r.petition.character,r.petition.questId,r.status,r.review.reference].join(' | ')).join('\n')||'No local deed reviews.'}catch(e){status(e.message)}}
$('save').onclick=()=>{
 try{
  if(!prepared)throw Error('Prepare the current judgment before saving.');
  const fresh=decision();
  fresh.review.recordedAt=prepared.review.recordedAt;
  const serialized=JSON.stringify(prepared);
  if(JSON.stringify(JSON.parse($('output').value))!==serialized ||
     JSON.stringify(fresh)!==serialized)throw Error('Prepared judgment changed. Prepare it again.');
  const rows=history();
  if(rows.length>=2000)throw Error('Local deed history capacity reached.');
  localStorage.setItem(key,JSON.stringify([...rows,prepared]));
  const saved = prepared;
  prepared=null;
  render();
  $('confirm').checked=false;
  if (saved.status === 'Verified') {
   savedHandoff = {path: $('path').value, judgment: $('output').value};
   $('credit-link').hidden = false;
   status('Verified judgment saved locally. Reconcile it with the official Black Ledger, then open the Favor Credit Register for separate authorization.');
  } else {
   status('Judgment saved locally. Return the decision and feedback to the member through the private Black Ledger thread.');
  }
 }catch(e){status(e.message)}
};
$('credit-link').addEventListener('click', event => {
 if (event.button !== 0 || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
 const pathField = document.getElementById('credit-path');
 const judgmentField = document.getElementById('credit-deed');
 const creditStatus = document.getElementById('credit-status');
 if (!savedHandoff) {
  event.preventDefault();
  return;
 }
 const fields = [[pathField, savedHandoff.path], [judgmentField, savedHandoff.judgment]];
 if (fields.every(([field, value]) => field.value.trim() === value.trim())) return;
 const authorizationFields = ['credit-reviewer','credit-reference'].map(id => document.getElementById(id));
 const registerHasDraft = fields.some(([field]) => field.value.trim()) ||
  authorizationFields.some(field => field.value.trim()) || document.getElementById('credit-confirm').checked;
 if (registerHasDraft) {
  creditStatus.textContent = 'The register already has entries in its form. Clear the existing fields before loading another judgment.';
  return;
 }
 for (const [field, value] of fields) {
  field.value = value;
  field.dispatchEvent(new Event('input', {bubbles:true}));
 }
 creditStatus.textContent = 'Approved Path and verified judgment loaded. Confirm the official record, then open Authorization to prepare a credit.';
});
$('export').onclick=()=>{
 try{
  invalidate();
  $('output').value=JSON.stringify(history(),null,2);
  status('Local deed history ready to copy.');
 }catch(e){status(e.message)}
};
for(const id of ['petition','path','reviewer','reference','notes','outcome'])$(id).addEventListener('input',()=>{
 invalidate();
 if(id==='petition'||id==='path')$('summary').textContent='';
});
render();
})();