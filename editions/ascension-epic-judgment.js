'use strict';
(() => {
 const root = document.getElementById('epic-judgment');
 if (!root) return;

 const $ = id => document.getElementById('ej-' + id);
 const historyKey = 'udl-epic-judgments-v1';
 const setStatus = message => { $('status').textContent = message; };
 let prepared = null;
 let savedHandoff = null;

 function invalidate() {
  prepared = null;
  savedHandoff = null;
  $('output').value = '';
  $('save').disabled = true;
  $('credit-link').hidden = true;
 }

 $('credit-link').addEventListener('click', event => {
  if (!savedHandoff || event.button !== 0 || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
  document.dispatchEvent(new CustomEvent('udl-credit-handoff', {detail:savedHandoff}));
 });

 fetch('../editions/data.json').then(response => {
  if (!response.ok) throw Error('Catalog unavailable');
  return response.json();
 }).then(({quests}) => {
  function read() {
   const path = JSON.parse($('path').value);
   const packet = JSON.parse($('packet').value);
   UDLPathReview.councilReview(path.draft, quests, path.mentorReview, {...path.review, confirmed:true});
   return {path, packet};
  }

  function judge(path, packet) {
   return UDLEpic.judge(path, packet, quests, {
    role:'Inner Council',
    confirmed:$('confirm').checked,
    outcome:$('outcome').value,
    reviewer:$('reviewer').value,
    reference:$('reference').value,
    notes:$('notes').value
   });
  }

  function run(action) {
   try {
    action();
   } catch (error) {
    setStatus(error.message);
   }
  }

  $('inspect').onclick = () => run(() => {
   const {path, packet} = read();
   const trial = UDLEpic.inspectPetition(path, packet, quests);
   $('summary').textContent = [
    path.draft.character, trial.questId, ...trial.frameworkObjectives,
    ...trial.chapters.map(chapter => chapter.name + ': ' + chapter.objective),
    'Guild benefit: ' + trial.benefit, 'Required evidence: ' + trial.evidence,
    'Submitted evidence: ' + packet.evidence
   ].join('\n');
   setStatus('Inspect original evidence independently. Preview is not verification.');
  });

  $('queue').onclick = () => run(() => {
   const {path, packet} = read();
   const {character, draftId, questId} = UDLEpic.inspectPetition(path, packet, quests);
   UDLCouncilQueue.saveSubmission({kind:'epic', subject:{character, rank:'Squire', draftId, questId}, path, packet});
   setStatus('Epic evidence packet saved in Awaiting review.');
  });

  document.addEventListener('udl-queued-review-open', ({detail}) => {
   if (detail.kind !== 'epic') return;
   run(() => {
    const occupied = ['reviewer','reference','notes'].some(id => $(id).value.trim()) || $('confirm').checked;
    UDLCouncilQueue.loadSubmission([[$('path'),detail.path],[$('packet'),detail.packet]], occupied);
    $('inspect').click();
   });
  });

  $('generate').onclick = () => run(() => {
   invalidate();
   const {path, packet} = read();
   prepared = judge(path, packet);
   $('output').value = JSON.stringify(prepared, null, 2);
   $('save').disabled = false;
   setStatus('Manual judgment prepared. Preserve it locally to continue.');
  });

  $('save').onclick = () => run(() => {
   if (!prepared) throw Error('Prepare the current Epic judgment before saving.');
   const {path, packet} = read();
   const current = judge(path, packet);
   current.review.recordedAt = prepared.review.recordedAt;
   const serialized = JSON.stringify(prepared);
   if (JSON.stringify(current) !== serialized || JSON.stringify(JSON.parse($('output').value)) !== serialized) {
    throw Error('Prepared Epic judgment changed. Prepare it again.');
   }
   const history = JSON.parse(localStorage.getItem(historyKey) || '[]');
   if (!Array.isArray(history) || history.length >= 2000) throw Error('Invalid or full Epic judgment history.');
   const draftId = path.draft.draftId;
   if (history.some(record => record.status === 'Verified' && record.packet?.review?.customization?.draftId === draftId)) {
    throw Error('A verified Epic judgment already exists for this Path. Check the official Black Ledger.');
   }
   localStorage.setItem(historyKey, JSON.stringify([...history, prepared]));
   document.dispatchEvent(new Event('udl-ledger-saved'));
   const saved = prepared;
   prepared = null;
   $('save').disabled = true;
   $('confirm').checked = false;
   if (saved.status === 'Verified') {
    savedHandoff = {path:$('path').value, judgment:$('output').value};
    $('credit-link').hidden = false;
    setStatus('Verified Epic judgment saved locally. Open the Favor Credit Register for separate authorization.');
   } else {
    setStatus('Epic judgment saved locally. Return the decision and feedback to the Squire.');
   }
  });

  root.addEventListener('input', event => {
   if (event.target === $('output')) return;
   invalidate();
   if (event.target !== $('confirm')) $('confirm').checked = false;
   if (event.target === $('path') || event.target === $('packet')) $('summary').textContent = 'Inspect updated evidence.';
   setStatus('Inputs changed. Prepare the current judgment.');
  });
  $('queue').disabled = false;
  setStatus('Ready.');
 }).catch(error => setStatus(error.message));
})();
