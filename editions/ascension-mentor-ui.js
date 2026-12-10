'use strict';
(()=>{
const root=document.getElementById('ascension-mentor-review');if(!root)return;
const $=id=>document.getElementById(id);
let quests=null;
fetch('../editions/data.json').then(r=>{if(!r.ok)throw Error('Catalog unavailable');return r.json();}).then(d=>{quests=d.quests; $('path-review-status').textContent='Ready to validate a Squire draft.';}).catch(()=>{$('path-review-status').textContent='Catalog unavailable; review disabled.';});
function read(){if(!quests)throw Error('Catalog unavailable');const d=JSON.parse($('path-review-input').value);const p=UDLPathReview.validatePath(d,quests);if(p.rank!=='Squire')throw Error('Only Squire drafts require Mentor review');return {d,p};}
$('path-review-validate').onclick=()=>{try{const {p}=read();$('path-review-summary').textContent=[p.character+' — '+p.rank,'Declared Mentor: '+p.mentor,'Mandatory assignments: '+p.mandatoryQuestIds.length,'Planned elective Favor: '+p.plannedElectiveFavor,...p.electiveQuestIds.map(id=>{const q=quests.find(x=>x.id===id);return q.name+' — '+q.favor+' Favor';})].join('\n');$('path-review-status').textContent='Draft contents valid. Confirm the actual Mentor assignment independently.';}catch(e){$('path-review-summary').textContent='';$('path-review-status').textContent=e.message;}};
$('path-review-generate').onclick=()=>{try{const {d}=read();if(!$('path-review-confirm').checked)throw Error('Confirm independent assignment and decision records first');const record=UDLPathReview.mentorReview(d,quests,{reviewer:$('path-review-name').value,outcome:$('path-review-outcome').value,reference:$('path-review-ref').value,notes:$('path-review-notes').value});$('path-review-output').value=JSON.stringify(record,null,2);$('path-review-status').textContent='Manual review prepared. Forward to Inner Council; no official approval or Favor recorded.';}catch(e){$('path-review-output').value='';$('path-review-status').textContent=e.message;}};
$('path-review-input').oninput=()=>{$('path-review-confirm').checked=false;$('path-review-summary').textContent='';$('path-review-output').value='';};
})();
