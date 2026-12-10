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
let historyChoices = [];
function resetHistoryCopy() {
 const output = $('history-output');
 output.value = '';
 output.hidden = true;
 $('history-copy').disabled = !$('history-choice').value;
}
function render() {
 const choice = $('history-choice');
 choice.replaceChildren(new Option('Select a judgment',''));
 historyChoices = [];
 try {
  const rows = history();
  const labels = rows.map(record=>[
   record.petition.character, record.petition.questId, record.status, record.review.reference, record.review.recordedAt
  ].join(' | '));
  $('history').textContent = labels.join('\n') || 'No local deed reviews.';
  historyChoices = rows;
  labels.forEach((label,index)=>choice.add(new Option(label,String(index))));
 } catch (error) {
  status(error.message);
 }
 resetHistoryCopy();
}
$('history-choice').onchange = resetHistoryCopy;
$('history-copy').onclick = async () => {
 const choice = $('history-choice');
 const selected = choice.value;
 const record = historyChoices[selected];
 try {
  if (!record || record.schema !== 'udl.deed-review' || record.version !== 1) {
   throw Error('Choose a valid saved deed judgment.');
  }
  const text = JSON.stringify(record,null,2);
  if (!history().some(item=>JSON.stringify(item,null,2)===text)) {
   render();
   throw Error('The saved history changed. Select the judgment again.');
  }
  const isCurrent = () => choice.value === selected && historyChoices[selected] === record;
  try {
   await navigator.clipboard.writeText(text);
   if (isCurrent()) status('Copied. Share the judgment privately with the member.');
  } catch {
   if (!isCurrent()) return;
   const output = $('history-output');
   output.value = text;
   output.hidden = false;
   output.focus();
   output.select();
   status('Copy the selected judgment manually and share it privately with the member.');
  }
 } catch (error) {
  status(error.message);
 }
};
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
 if (!savedHandoff || event.button !== 0 || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
 document.dispatchEvent(new CustomEvent('udl-credit-handoff', {detail:savedHandoff}));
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