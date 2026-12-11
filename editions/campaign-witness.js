'use strict';

(() => {
 const root = document.getElementById('campaign-witness');
 if (!root) return;

 const get = id => document.getElementById('cw-'+id);
 const setStatus = message => { get('status').textContent = message; };
 let suggestedReviewer = '';

 function openFromLink() {
  if (location.hash==='#campaign-witness') root.open = true;
 }
 window.addEventListener('hashchange',openFromLink);
 openFromLink();

 function clearTestimony() {
  get('output').value = '';
  get('copy').hidden = true;
 }

 for (const id of ['operation','petition','reviewer','outcome','observations','reference','confirm']) {
  get(id).addEventListener('input', () => {
   clearTestimony();
   if (id!=='confirm') get('confirm').checked = false;
   if (id==='operation' || id==='petition') {
    get('summary').textContent = '';
    if (get('reviewer').value===suggestedReviewer) get('reviewer').value = '';
    suggestedReviewer = '';
   }
   setStatus('');
  });
 }

 get('copy').onclick = async () => {
  const field = get('output');
  const testimony = field.value;
  if (!testimony) return;
  try {
   await navigator.clipboard.writeText(testimony);
   if (field.value===testimony) setStatus('Testimony copied. Share it privately with Inner Council.');
  } catch {
   if (field.value!==testimony) return;
   field.focus();
   field.select();
   setStatus('Copy the selected testimony and share it privately with Inner Council.');
  }
 };

 fetch('../editions/data.json').then(response => {
  if (!response.ok) throw Error('Catalog unavailable.');
  return response.json();
 }).then(({quests}) => {
  function run(action) {
   try { action(); } catch (error) { setStatus(error.message); }
  }

  function readEvidence() {
   const operation = UDLCampaign.validate(JSON.parse(get('operation').value));
   const petition = JSON.parse(get('petition').value || 'null');
   if (!['Active','Under Review'].includes(operation.status)) throw Error('Testimony requires an active campaign or a campaign under review.');
   UDLCampaign.inspectPetition(operation,quests,petition);
   return {operation,petition};
  }

  get('load-operation').onclick = () => run(() => {
   if (get('operation').value.trim()) throw Error('Clear the operation field before loading a saved operation.');
   const petition = JSON.parse(get('petition').value || 'null');
   const operation = UDLCampaign.findRegisteredOperation(localStorage,petition?.assignment);
   UDLCampaign.inspectPetition(operation,quests,petition);
   if (!['Active','Under Review'].includes(operation.status)) throw Error('Testimony requires an active campaign or a campaign under review.');
   get('operation').value = JSON.stringify(operation,null,2);
   get('operation').dispatchEvent(new Event('input',{bubbles:true}));
   setStatus('Matching operation loaded. Inspect the member evidence.');
  });

  get('inspect').onclick = () => run(() => {
   const {operation,petition} = readEvidence();
   const {character,rank,questId} = petition.assignment;
   get('summary').textContent = [
    character+' / '+rank,operation.campaign+' · '+questId,
    'Appointed Knight: '+operation.leader,...petition.objectives,'Member evidence: '+petition.evidence
   ].join('\n');
   if (!get('reviewer').value.trim()) {
    suggestedReviewer = operation.leader;
    get('reviewer').value = suggestedReviewer;
    get('confirm').checked = false;
   }
   setStatus('Member evidence loaded. Open Knight observations to record what you witnessed.');
  });

  get('prepare').onclick = () => run(() => {
   clearTestimony();
   const {operation,petition} = readEvidence();
   const record = UDLCampaign.witness(operation,quests,petition,{
    role:'Knight',reviewer:get('reviewer').value,outcome:get('outcome').value,
    observations:get('observations').value,reference:get('reference').value,confirmed:get('confirm').checked
   });
   get('output').value = JSON.stringify(record,null,2);
   get('copy').hidden = false;
   setStatus('Testimony prepared for Inner Council review.');
  });

  for (const id of ['load-operation','inspect','prepare']) get(id).disabled = false;
 }).catch(error=>setStatus(error.message));
})();
