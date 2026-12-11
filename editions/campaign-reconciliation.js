'use strict';

(() => {
 const root = document.getElementById('campaign-reconciliation');
 if (!root) return;

 const get = id => document.getElementById('cr-'+id);
 const setStatus = message => { get('status').textContent = message; };
 const recordFields = ['operation','judgments','credits'];
 const result = get('result');

 function clearResult() {
  result.replaceChildren();
  setStatus('Inspect updated records.');
 }

 for (const id of [...recordFields,'character']) get(id).addEventListener('input', clearResult);

 function openResults() {
  const panel = result.closest('.udl-review-panel[hidden]');
  if (panel) root.querySelector('button[aria-controls="'+panel.id+'"]').click();
 }

 const archive = Boolean(document.getElementById('campaign-command'));
 fetch((archive?'./':'../')+'editions/data.json').then(response => {
  if (!response.ok) throw Error('Catalog unavailable.');
  return response.json();
 }).then(({quests}) => {
  function reconcile() {
   result.replaceChildren();
   const [operation, judgments, credits] = recordFields.map(id=>JSON.parse(get(id).value));
   const op = UDLCampaign.validate(operation);
   const rows = UDLCampaign.reconcile(op,quests,judgments,credits);
   const name = get('character').value.trim().toLowerCase();
   const filtered = rows.filter(row=>!name||row.character.toLowerCase()===name);
   const lines = [
    op.campaign+' · '+op.status,
    filtered.length+' matching campaign '+(filtered.length===1?'credit':'credits')+' in the supplied records.',
    ...['Initiate','Squire'].map(rank=>rank+' campaign Favor: '+filtered.filter(row=>row.rank===rank).reduce((sum,row)=>sum+row.favor,0)),
    ...filtered.map(row=>[row.character,row.rank,row.questId,row.favor+' Favor',row.authorization.reference].join(' · '))
   ];
   for (const line of lines) {
    const p = document.createElement('p');
    p.textContent = line;
    result.append(p);
   }
   openResults();
   setStatus('Compare these campaign credits with the official Black Ledger.');
  }

  function run(action) {
   try { action(); } catch (error) { setStatus(error.message); }
  }

  get('inspect').onclick = () => run(reconcile);
  get('inspect').disabled = false;

  if (archive) document.addEventListener('udl-campaign-reconciliation-open', ({detail}) => run(() => {
   const fields = [[get('operation'), detail.operation], [get('judgments'), [detail.judgment]], [get('credits'), [detail.credit]]];
   UDLCouncilQueue.loadSubmission(fields, Boolean(get('character').value.trim()));
   reconcile();
  }));
 }).catch(error => setStatus(error.message));
})();
