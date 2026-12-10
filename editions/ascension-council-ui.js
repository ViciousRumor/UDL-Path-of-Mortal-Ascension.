'use strict';
(()=>{const $=id=>document.getElementById(id);if(!$('council-path-review'))return;let quests,prepared,savedDecision;
fetch('./editions/data.json').then(r=>{if(!r.ok)throw Error('Catalog unavailable');return r.json()}).then(d=>{quests=d.quests;$('council-path-status').textContent='Ready for review.'}).catch(e=>$('council-path-status').textContent=e.message);
function read(){if(!quests)throw Error('Catalog unavailable');const x=JSON.parse($('council-path-input').value),m=x.schema==='udl.ascension-mentor-review'?x:null,d=m?m.draft:x;return {d,m,p:UDLPathReview.validatePath(d,quests)}}
$('council-path-validate').onclick=()=>{try{const {p,m}=read();$('council-path-summary').textContent=[p.character+': '+p.rank,'Draft: '+p.draftId,'Planned elective Favor: '+p.plannedElectiveFavor,'Mentor record: '+(m?m.status:'None'),...p.electiveQuestIds.map(id=>quests.find(q=>q.id===id).name)].join('\n');$('council-path-status').textContent='The draft is ready to review. Check it against the official ledger.'}catch(e){$('council-path-summary').textContent='';$('council-path-status').textContent=e.message}};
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
function render(){try{$('council-path-history').textContent=history().map(x=>[x.draft.character,x.draft.rank,x.status,x.review.reference,x.review.recordedAt].join(' | ')).join('\n')||'No local decisions recorded.'}catch(e){$('council-path-history').textContent=e.message}}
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
  savedDecision = $('council-path-output').value;
  $('council-path-copy').disabled = false;
  prepared=null;
  $('council-path-confirm').checked=false;
  render();
  $('council-path-status').textContent='Decision saved locally. Confirm the official Black Ledger reference, then return the decision privately to the member.';
 }catch(e){$('council-path-status').textContent=e.message}
};
$('council-path-copy').onclick = async () => {
 const decision = savedDecision;
 if (!decision) return;
 try {
  await navigator.clipboard.writeText(decision);
  if (savedDecision === decision) $('council-path-status').textContent = 'Copied. Return the decision privately to the member.';
 } catch {
  if (savedDecision !== decision) return;
  const field = $('council-path-output');
  field.value = decision;
  field.focus();
  field.select();
  $('council-path-status').textContent = 'Copy the selected decision manually and return it privately to the member.';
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