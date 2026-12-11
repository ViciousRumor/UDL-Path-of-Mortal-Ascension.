'use strict';
(()=>{const $=id=>document.getElementById(id);if(!$('council-path-review'))return;let quests,prepared,savedDecision;
fetch('../editions/data.json').then(r=>{if(!r.ok)throw Error('Catalog unavailable');return r.json()}).then(d=>{quests=d.quests;$('council-path-status').textContent='Ready for review.'}).catch(e=>$('council-path-status').textContent=e.message);
function read(){if(!quests)throw Error('Catalog unavailable');const x=JSON.parse($('council-path-input').value),m=x.schema==='udl.ascension-mentor-review'?x:null,d=m?m.draft:x;return {d,m,p:UDLPathReview.validatePath(d,quests)}}
$('council-path-validate').onclick=()=>{try{const {p,m}=read();$('council-path-summary').textContent=[p.character+': '+p.rank,'Draft: '+p.draftId,'Planned elective Favor: '+p.plannedElectiveFavor,'Mentor record: '+(m?m.status:'None'),...p.electiveQuestIds.map(id=>quests.find(q=>q.id===id).name)].join('\n');$('council-path-status').textContent='The draft is ready to review. Check it against the official ledger.'}catch(e){$('council-path-summary').textContent='';$('council-path-status').textContent=e.message}};
$('council-path-queue').onclick = () => {
 try {
  const {d,m,p} = read();
  if (p.rank==='Squire') {
   if (m?.version!==1 || m.status!=='Awaiting Inner Council' ||
       m.review?.outcome!=='Approved' || !Number.isFinite(Date.parse(m.review.recordedAt))) {
    throw Error('Include the assigned Mentor’s approved review for this Squire draft.');
   }
   UDLPathReview.mentorReview(d,quests,m.review);
  }
  UDLCouncilQueue.saveSubmission({kind:'path',subject:p,submission:m||d});
  $('council-path-status').textContent = 'Path submission saved in Awaiting review.';
 } catch (error) { $('council-path-status').textContent = error.message; }
};
document.addEventListener('udl-queued-review-open',({detail})=>{
 if (detail.kind!=='path') return;
 try {
  const occupied = ['name','ref','notes'].some(id=>$('council-path-'+id).value.trim()) ||
   $('council-path-confirm').checked;
  UDLCouncilQueue.loadSubmission([[$('council-path-input'),detail.submission]],occupied);
  const panel = $('council-path-input').closest('.udl-review-panel');
  if (panel?.hidden) document.querySelector('[aria-controls="'+panel.id+'"]').click();
  $('council-path-validate').click();
 } catch (error) { $('council-path-status').textContent = error.message; }
});
function decision(){
 const {d,m}=read();
 return UDLPathReview.councilReview(d,quests,m,{
  confirmed:$('council-path-confirm').checked,
  reviewer:$('council-path-name').value,
  reference:$('council-path-ref').value,
  notes:$('council-path-notes').value,
  outcome:$('council-path-outcome').value
 });
}
function resetCopy() {
 savedDecision = null;
 $('council-path-copy').disabled = true;
}
function invalidate(){
 resetCopy();
 prepared=null;
 $('council-path-output').value='';
 $('council-path-confirm').checked=false;
}
$('council-path-generate').onclick=()=>{
 resetCopy();
 try{
  prepared=decision();
  $('council-path-output').value=JSON.stringify(prepared,null,2);
  $('council-path-status').textContent='Decision prepared. Save it in the official ledger. This step awards no Favor.';
 }catch(e){
  invalidate();
  $('council-path-status').textContent=e.message;
 }
};
$('council-path-input').oninput=()=>{invalidate();$('council-path-summary').textContent=''};
const key='udl-path-decisions-v1';
function history(){const rows=JSON.parse(localStorage.getItem(key)||'[]');if(!Array.isArray(rows))throw Error('Invalid stored history');return rows}
function clearHistoryCopy() {
 const field = $('council-path-history-output');
 field.value = '';
 field.hidden = true;
 $('council-path-history-copy').disabled = !$('council-path-history-choice').value;
}
function render() {
 const choice = $('council-path-history-choice');
 const selected = choice.value;
 choice.replaceChildren(new Option('Select a decision',''));
 try {
  const rows = history();
  const labels = rows.map(record => [
   record.draft.character, record.draft.rank, record.status, record.review.reference, record.review.recordedAt
  ].join(' | '));
  $('council-path-history').textContent = labels.join('\n') || 'No local decisions recorded.';
  rows.forEach((record,index) => choice.add(new Option(labels[index],record.draft.draftId)));
  if (rows.some(record => record.draft.draftId === selected)) choice.value = selected;
 } catch (error) {
  $('council-path-history').textContent = error.message;
 }
 clearHistoryCopy();
}
$('council-path-history-choice').onchange = clearHistoryCopy;
$('council-path-save').onclick=()=>{
 try{
  if(!prepared)throw Error('Prepare the current decision before saving.');
  const fresh=decision();
  fresh.review.recordedAt=prepared.review.recordedAt;
  const serialized=JSON.stringify(prepared);
  if(JSON.stringify(JSON.parse($('council-path-output').value))!==serialized ||
     JSON.stringify(fresh)!==serialized)throw Error('Prepared decision changed. Prepare it again.');
  const rows=UDLPathReview.appendPathDecision(history(),prepared,quests);
  localStorage.setItem(key,JSON.stringify(rows));
  document.dispatchEvent(new Event('udl-ledger-saved'));
  savedDecision = $('council-path-output').value;
  $('council-path-copy').disabled = false;
  prepared=null;
  $('council-path-confirm').checked=false;
  render();
  $('council-path-status').textContent='Decision saved locally. Confirm the official Black Ledger reference, then return the decision privately to the member.';
 }catch(e){$('council-path-status').textContent=e.message}
};
async function copyDecision(text, field, isCurrent) {
 try {
  await navigator.clipboard.writeText(text);
  if (isCurrent()) $('council-path-status').textContent = 'Copied. Return the decision privately to the member.';
 } catch {
  if (!isCurrent()) return;
  field.value = text;
  field.hidden = false;
  field.focus();
  field.select();
  $('council-path-status').textContent = 'Copy the selected decision manually and return it privately to the member.';
 }
}
$('council-path-copy').onclick = () => {
 const current = savedDecision;
 if (current) copyDecision(current, $('council-path-output'), () => savedDecision === current);
};
$('council-path-history-copy').onclick = () => {
 const choice = $('council-path-history-choice');
 const selected = choice.value;
 try {
  const matches = history().filter(record=>record?.draft?.draftId === selected);
  const [record] = matches;
  if (!selected || matches.length !== 1 || record.schema !== 'udl.ascension-council-review' ||
      record.version !== 1 || record.status !== record.review?.outcome) {
   throw Error('Choose a valid saved Council decision.');
  }
  copyDecision(JSON.stringify(record,null,2), $('council-path-history-output'), () => choice.value === selected);
 } catch (error) {
  $('council-path-status').textContent = error.message;
 }
};
$('council-path-backup').onclick=()=>{
 try{
  invalidate();
  $('council-path-output').value=JSON.stringify({schema:'udl.path-history',version:1,records:history()},null,2);
  $('council-path-status').textContent='Local decision history ready to copy.';
 }catch(e){$('council-path-status').textContent=e.message}
};
for(const id of ['council-path-name','council-path-ref','council-path-notes','council-path-outcome'])$(id).addEventListener('input',invalidate);
render();
})();