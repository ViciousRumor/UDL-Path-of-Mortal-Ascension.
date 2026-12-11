'use strict';
(()=>{
const root=document.getElementById('ascension-mentor-review');if(!root)return;
const $=id=>document.getElementById(id);
let quests=null;
let preparedReview=null;
fetch('../editions/data.json').then(r=>{if(!r.ok)throw Error('Catalog unavailable');return r.json();}).then(d=>{quests=d.quests; $('path-review-status').textContent='Ready to validate a Squire draft.';}).catch(()=>{$('path-review-status').textContent='Catalog unavailable. Review disabled.';});
function read(){if(!quests)throw Error('Catalog unavailable');const d=JSON.parse($('path-review-input').value);const p=UDLPathReview.validatePath(d,quests);if(p.rank!=='Squire')throw Error('Only Squire Paths have a Mentor view');return {d,p};}
$('path-review-validate').onclick=()=>{try{const {p}=read();if(!$('path-review-name').value.trim())$('path-review-name').value=p.mentor;$('path-review-summary').textContent=[p.character+': '+p.rank,'Declared Mentor: '+p.mentor,'Mandatory assignments: '+p.mandatoryQuestIds.length,'Planned chosen-quest Favor: '+p.plannedElectiveFavor,...p.electiveQuestIds.map(id=>{const q=quests.find(x=>x.id===id);return q.name+': '+q.favor+' Favor';})].join('\n');$('path-review-status').textContent='This is the Path sent to Inner Council. You may add a note; Inner Council alone approves.';}catch(e){$('path-review-summary').textContent='';$('path-review-status').textContent=e.message;}};
function clearOutput() {
 preparedReview = null;
 $('path-review-output').value = '';
 $('path-review-copy').disabled = true;
 $('path-review-save').disabled = true;
}
$('path-review-save').onclick = () => {
 if (!preparedReview || !window.UDLRecordBox) return;
 UDLRecordBox.saveForAddon(JSON.stringify(preparedReview, null, 2), 'Mentor note ' + preparedReview.draft.character);
 $('path-review-status').textContent = 'Saved. Put the file in your Black Ledger Inbox folder and type /reload in game; the addon sends it to Inner Council.';
};
$('path-review-generate').onclick=()=>{clearOutput();try{const {d}=read();if(!$('path-review-confirm').checked)throw Error('Confirm you are the assigned Mentor first');const record=UDLPathReview.mentorNote(d,quests,{mentor:$('path-review-name').value,note:$('path-review-notes').value});preparedReview = record;
 $('path-review-output').value = JSON.stringify(record,null,2);
 $('path-review-copy').disabled = false;
 $('path-review-save').disabled = !window.UDLRecordBox;
 $('path-review-status').textContent = 'Note ready. Send it to Inner Council with the Black Ledger addon, or copy it.';
}catch(e){$('path-review-status').textContent=e.message}};
$('path-review-copy').onclick = async () => {
 const review = preparedReview;
 if (!review) return;
 const text = JSON.stringify(review,null,2);
 const next = 'Send the note privately to Inner Council.';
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
 $('path-review-status').textContent = 'Inputs updated. Prepare the note again.';
});
})();
