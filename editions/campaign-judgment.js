'use strict';

(() => {
 const root = document.getElementById('campaign-judgment');
 if (!root) return;

 const get = id => document.getElementById('cj-'+id);
 const status = message => { get('status').textContent = message; };
 const evidenceFields = ['operation','petition','testimony'];
 let handoff = null;

 function invalidate() {
  handoff = null;
  get('output').value = '';
  get('credit-link').hidden = true;
 }

 root.addEventListener('input', event => {
  if (!event.target.matches('input,select,textarea') || event.target === get('output')) return;
  if (event.target !== get('confirm')) get('confirm').checked = false;
  if (evidenceFields.some(id=>event.target===get(id))) get('summary').textContent = '';
  invalidate();
  status('Review the current inputs before preparing a judgment.');
 });

 get('credit-link').addEventListener('click', event => {
  if (!handoff || event.button!==0 || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
  if (get('output').value !== handoff.judgment) {
   event.preventDefault();
   event.stopPropagation();
   invalidate();
   status('Prepare the current judgment again before opening the register.');
   return;
  }
  document.dispatchEvent(new CustomEvent('udl-credit-handoff',{detail:handoff}));
 });

 fetch('./editions/data.json').then(response => {
  if (!response.ok) throw Error('Catalog unavailable.');
  return response.json();
 }).then(({quests}) => {
  function run(action) {
   try { action(); } catch (error) { status(error.message); }
  }

  function inspect() {
   const operation = JSON.parse(get('operation').value);
   const petition = JSON.parse(get('petition').value);
   const testimony = get('testimony').value.trim() ? JSON.parse(get('testimony').value) : null;
   UDLCampaign.inspectJudgmentEvidence(operation,quests,petition,testimony);
   const assignment = petition.assignment;
   get('summary').textContent = [
    assignment.character+' / '+assignment.rank,
    assignment.campaign+' · '+assignment.questId,
    ...petition.objectives,
    'Member evidence: '+petition.evidence,
    testimony ? 'Knight testimony: '+testimony.outcome+' · '+testimony.reference+'\n'+testimony.observations : 'No Knight testimony supplied.'
   ].join('\n');
   return {operation,petition,testimony};
  }

  get('load-operation').onclick = () => run(() => {
   if (get('operation').value.trim()) throw Error('Clear the operation field before loading a saved operation.');
   const petition = JSON.parse(get('petition').value);
   const assignment = petition?.assignment;
   if (!assignment) throw Error('Paste the member petition first.');
   const records = JSON.parse(localStorage.getItem('udl-campaign-registry-v1') || '[]');
   if (!Array.isArray(records) || records.length>500) throw Error('Invalid campaign registry.');
   const saved = records.find(record=>record?.campaign===assignment.campaign && record.createdAt===assignment.operationCreatedAt);
   if (!saved) throw Error('No matching operation in this browser. Paste the operation JSON.');
   const operation = UDLCampaign.validate(saved);
   UDLCampaign.inspectPetition(operation,quests,petition);
   if (!['Active','Under Review'].includes(operation.status)) throw Error('Judgment requires an active campaign or a campaign under review.');
   get('operation').value = JSON.stringify(operation,null,2);
   get('operation').dispatchEvent(new Event('input',{bubbles:true}));
   status('Matching operation loaded. Inspect the evidence before preparing a judgment.');
  });

  get('inspect').onclick = () => run(() => {
   inspect();
   status('Evidence loaded for independent review.');
  });

  get('prepare').onclick = () => run(() => {
   invalidate();
   const operation = JSON.parse(get('operation').value);
   const petition = JSON.parse(get('petition').value);
   const testimony = get('testimony').value.trim() ? JSON.parse(get('testimony').value) : null;
   const record = UDLCampaign.judge(operation,quests,petition,testimony,{
    role:'Inner Council',reviewer:get('reviewer').value,outcome:get('outcome').value,
    reference:get('reference').value,notes:get('notes').value,confirmed:get('confirm').checked
   });
   const judgment = JSON.stringify(record,null,2);
   get('output').value = judgment;
   if (record.status==='Verified') {
    handoff = {path:JSON.stringify(operation,null,2),judgment,source:'campaign'};
    get('credit-link').hidden = false;
    status('Verified judgment prepared. Open the Favor Credit Register for separate authorization.');
   } else {
    status('Judgment prepared. Return the decision and feedback to the member.');
   }
  });

  for (const id of ['load-operation','inspect','prepare']) get(id).disabled = false;
 }).catch(error => status(error.message));
})();
