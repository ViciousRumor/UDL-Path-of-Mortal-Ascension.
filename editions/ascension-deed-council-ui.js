'use strict';
(()=>{const $=s=>document.getElementById('deed-'+s);if(!$('chamber'))return;let quests,prepared,savedHandoff;const key='udl-deed-reviews-v1';
const status=s=>$('status').textContent=s;
fetch('../editions/data.json').then(r=>{if(!r.ok)throw Error('Catalog unavailable');return r.json()}).then(d=>{quests=d.quests;status('Ready for manual review')}).catch(e=>status(e.message));
function history(){const a=JSON.parse(localStorage.getItem(key)||'[]');if(!Array.isArray(a)||a.length>2000)throw Error('Invalid local deed history');return a}
function read(p = JSON.parse($('petition').value), path = JSON.parse($('path').value)) {
 if (!quests) throw Error('Catalog unavailable');
 if (path?.schema !== 'udl.ascension-council-review' || path.status !== 'Approved' ||
     path.review?.outcome !== 'Approved') throw Error('Approved Council Path required');
 UDLPathReview.councilReview(path.draft, quests, path.mentorReview, {...path.review, confirmed:true});
 const expected = UDLDeeds.petition(path, p.questId, p.evidence, quests);
 for (const key of Object.keys(expected)) {
  if (p[key] !== expected[key]) throw Error('Petition mismatch: ' + key);
 }
 return {p, path, q:quests.find(q => q.id === p.questId)};
}
function decision(){const {p,path}=read();return UDLDeeds.reviewDeed(p,path,quests,{confirmed:$('confirm').checked,role:'Inner Council',reviewer:$('reviewer').value,reference:$('reference').value,notes:$('notes').value,outcome:$('outcome').value},history())}
function showPetition({p, q}) {
 $('summary').textContent = [
  p.character + ': ' + p.rank, q.name + ': ' + q.favor + ' Favor',
  q.body, q.verification, 'Submitted evidence: ' + p.evidence
 ].join('\n\n');
 status('Petition ready for review. Check the evidence and confirm who is authorized to rule.');
}
$('inspect').onclick = () => {
 try {
  showPetition(read());
 } catch (error) {
  $('summary').textContent = '';
  status(error.message);
 }
};
$('queue').onclick = () => {
 try {
  const {p,path} = read();
  UDLCouncilQueue.saveSubmission({kind:'deed',subject:p,petition:p,path});
  status('Deed petition saved in Awaiting review.');
 } catch (error) { status(error.message); }
};
document.addEventListener('udl-queued-review-open',({detail})=>{
 if (detail.kind!=='deed') return;
 try {
  const occupied = ['reviewer','reference','notes'].some(id=>$(id).value.trim()) || $('confirm').checked;
  UDLCouncilQueue.loadSubmission([[$('path'),detail.path],[$('petition'),detail.petition]],occupied);
  const panel = $('petition').closest('.udl-review-panel');
  if (panel?.hidden) document.querySelector('[aria-controls="'+panel.id+'"]').click();
  $('inspect').click();
 } catch (error) { status(error.message); }
});
$('load-approval').onclick = () => {
 try {
  const field = $('path');
  if (field.value.trim()) {
   throw Error('This review already has a Path in its form. Clear it before loading a saved approval.');
  }
  const petition = JSON.parse($('petition').value || 'null');
  if (petition?.schema !== 'udl.deed-petition' || typeof petition.draftId !== 'string' || !petition.draftId.trim()) {
   throw Error('Paste the deed petition first.');
  }
  const rows = JSON.parse(localStorage.getItem('udl-path-decisions-v1') || '[]');
  if (!Array.isArray(rows) || rows.length > 2000) throw Error('Invalid local Path history.');
  const matches = rows.filter(row => row?.schema === 'udl.ascension-council-review' &&
   row.version === 1 && row.status === 'Approved' && row.draft?.draftId === petition.draftId);
  if (matches.length !== 1) {
   throw Error('No unique matching approval was found in this browser. Paste the approved Path manually.');
  }
  const record = read(petition, matches[0]);
  field.value = JSON.stringify(record.path, null, 2);
  field.dispatchEvent(new Event('input', {bubbles:true}));
  showPetition(record);
  status('Saved Path approval loaded. Check the evidence and confirm who is authorized to rule.');
 } catch (error) {
  status(error.message);
 }
};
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
  document.dispatchEvent(new Event('udl-ledger-saved'));
  const saved = prepared;
  prepared=null;
  render();
  $('confirm').checked=false;
  if (saved.status === 'Verified') {
   savedHandoff = {path: $('path').value, judgment: $('output').value};
   $('credit-link').hidden = false;
   status('Verified judgment saved locally. Reconcile it with the official Black Ledger, then open the Favor Credit Register for separate authorization.');
  } else {
   status('Judgment saved locally. Return the decision and feedback to the member privately.');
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