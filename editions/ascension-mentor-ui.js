'use strict';
(()=>{
const root=document.getElementById('ascension-mentor-review');if(!root)return;
const $=id=>document.getElementById(id);
let quests=null;
let preparedReview=null;
fetch('../editions/data.json').then(r=>{if(!r.ok)throw Error('Catalog unavailable');return r.json();}).then(d=>{quests=d.quests; $('path-review-status').textContent='Ready to validate a Squire draft.';}).catch(()=>{$('path-review-status').textContent='Catalog unavailable. Review disabled.';});
function read(){if(!quests)throw Error('Catalog unavailable');const d=JSON.parse($('path-review-input').value);const p=UDLPathReview.validatePath(d,quests);if(p.rank!=='Squire')throw Error('Only Squire drafts require Mentor review');return {d,p};}
$('path-review-validate').onclick=()=>{try{const {p}=read();if(!$('path-review-name').value.trim())$('path-review-name').value=p.mentor;$('path-review-summary').textContent=[p.character+': '+p.rank,'Declared Mentor: '+p.mentor,'Mandatory assignments: '+p.mandatoryQuestIds.length,'Planned elective Favor: '+p.plannedElectiveFavor,...p.electiveQuestIds.map(id=>{const q=quests.find(x=>x.id===id);return q.name+': '+q.favor+' Favor';})].join('\n');$('path-review-status').textContent='Draft contents valid. Confirm the actual Mentor assignment independently.';}catch(e){$('path-review-summary').textContent='';$('path-review-status').textContent=e.message;}};
function clearOutput() {
 preparedReview = null;
 $('path-review-output').value = '';
 $('path-review-copy').disabled = true;
}
$('path-review-generate').onclick=()=>{clearOutput();try{const {d}=read();if(!$('path-review-confirm').checked)throw Error('Confirm independent assignment and decision records first');const record=UDLPathReview.mentorReview(d,quests,{reviewer:$('path-review-name').value,outcome:$('path-review-outcome').value,reference:$('path-review-ref').value,notes:$('path-review-notes').value});preparedReview = record;
 $('path-review-output').value = JSON.stringify(record,null,2);
 $('path-review-copy').disabled = false;
 $('path-review-status').textContent = record.review.outcome === 'Approved'
  ? 'Mentor review ready. Copy it and send it privately to Inner Council for a Path decision.'
  : 'Mentor feedback ready. Copy it and return it privately to the Squire for revision.';
}catch(e){$('path-review-status').textContent=e.message}};
$('path-review-copy').onclick = async () => {
 const review = preparedReview;
 if (!review) return;
 const text = JSON.stringify(review,null,2);
 const next = review.review.outcome === 'Approved'
  ? 'Send the approved review privately to Inner Council.'
  : 'Return the feedback privately to the Squire.';
 try {
  await navigator.clipboard.writeText(text);
  if (preparedReview === review) $('path-review-status').textContent = 'Copied. ' + next;
 } catch {
  if (preparedReview !== review) return;
  const output = $('path-review-output');
  output.value = text;
  output.focus();
  output.select();
  $('path-review-status').textContent = 'Copy the selected review manually. ' + next;
 }
};
root.addEventListener('input', event => {
 const id = event.target.id;
 if (id === 'path-review-output') return;
 clearOutput();
 if (id !== 'path-review-confirm') $('path-review-confirm').checked = false;
 if (id === 'path-review-input') {
  $('path-review-summary').textContent = '';
  $('path-review-name').value = '';
 }
 $('path-review-status').textContent = 'Inputs updated. Prepare the current Mentor review.';
});
})();
