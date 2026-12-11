'use strict';
(() => {
 const root = document.getElementById('favor-credit-register');
 if (!root) return;

 const $ = id => document.getElementById('credit-' + id);
 const key = 'udl-favor-credits-v1';
 const pathCategories = ['Mandatory', 'Elective', 'Epic'];
 const epicJudgmentHistory = 'udl-epic-judgments-v1';
 const setStatus = message => { $('status').textContent = message; };
 let prepared = null;
 let campaignReconciliation = null;
 let recoverable = [];

 function readHistory(storageKey) {
  const records = JSON.parse(localStorage.getItem(storageKey) || '[]');
  if (!Array.isArray(records) || records.length > 2000) throw Error('Invalid stored record history.');
  return records;
 }

 function displayHistory() {
  const records = readHistory(key);
  $('history').textContent = records.map(credit => [
   credit.character, credit.rank, credit.questId, credit.category, credit.favor,
   credit.authorization.reference, credit.authorization.recordedAt
  ].join(' · ')).join('\n') || 'No local credits recorded.';
  recoverable = records.filter(credit => credit.schema === 'udl.favor-credit' && pathCategories.includes(credit.category));
  $('recovery-choice').replaceChildren(new Option('Select a credit', ''));
  recoverable.forEach((credit, index) => {
   const label = [credit.character, credit.rank, credit.questId, credit.authorization.reference].join(' · ');
   $('recovery-choice').add(new Option(label, String(index)));
  });
 }

 function clearPacket() {
  $('packet').value = '';
  $('packet-panel').hidden = true;
  campaignReconciliation = null;
  $('campaign-reconciliation-link').hidden = true;
 }

 function showPacket(path, judgment, credit) {
  $('packet').value = JSON.stringify({schema: 'udl.path-credit-transfer', version: 1, path, judgment, credit}, null, 2);
  $('packet-panel').hidden = false;
 }

 $('campaign-reconciliation-link').addEventListener('click', event => {
  if (!campaignReconciliation || event.button!==0 || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
  document.dispatchEvent(new CustomEvent('udl-campaign-reconciliation-open',{detail:campaignReconciliation}));
 });

 $('copy-packet').onclick = async () => {
  const packet = $('packet').value;
  if (!packet) return;
  try {
   await navigator.clipboard.writeText(packet);
   if ($('packet').value === packet) setStatus('Codex packet copied. Share it privately with the recording Knight.');
  } catch {
   if ($('packet').value !== packet) return;
   $('packet').focus();
   $('packet').select();
   setStatus('Copy the selected packet manually and share it with the recording Knight.');
  }
 };

 document.addEventListener('udl-credit-handoff', ({detail}) => {
  const fields = [[$('path'), detail.path], [$('deed'), detail.judgment]];
  if (fields.every(([field, value]) => field.value.trim() === value.trim())) return;
  if (fields.some(([field]) => field.value.trim()) || $('reviewer').value.trim() ||
      $('reference').value.trim() || $('confirm').checked) {
   setStatus('The register already has entries in its form. Clear the existing fields before loading another judgment.');
   return;
  }
  for (const [field, value] of fields) {
   field.value = value;
   field.dispatchEvent(new Event('input', {bubbles:true}));
  }
  const source = detail.source === 'campaign' ? 'Campaign operation' : 'Approved Path';
  setStatus(source+' and verified judgment loaded. Confirm the official record, then open Authorization to prepare a credit.');
 });

 function matchesStoredCredit(expected, stored) {
  return Object.keys(expected).every(field => field === 'authorization'
   ? Object.keys(expected.authorization).every(key => expected.authorization[key] === stored.authorization[key])
   : expected[field] === stored[field]);
 }

 function sourceRecords(field, storageKey) {
  const records = readHistory(storageKey);
  if (!$(field).value.trim()) return records;
  try {
   return [JSON.parse($(field).value), ...records];
  } catch {
   return records;
  }
 }

 fetch('../editions/data.json').then(response => {
  if (!response.ok) throw Error('Catalog unavailable');
  return response.json();
 }).then(data => {
  function pathCredit(path, judgment, authorization, history) {
   UDLPathReview.councilReview(path.draft, data.quests, path.mentorReview, {...path.review, confirmed: true});
   const credit = judgment.schema === 'udl.epic-judgment' ? UDLEpic.credit : UDLDeeds.creditFavor;
   return credit(path, judgment, data.quests, authorization, history);
  }

  function prepare() {
   const path = JSON.parse($('path').value);
   const judgment = JSON.parse($('deed').value);
   const authorization = {
    role: 'Inner Council',
    reviewer: $('reviewer').value,
    reference: $('reference').value,
    confirmed: $('confirm').checked
   };
   const history = readHistory(key);
   if (judgment.schema === 'udl.campaign-judgment') {
    return UDLCampaign.credit(path, data.quests, judgment, authorization, history);
   }
   return pathCredit(path, judgment, authorization, history);
  }

  function run(action) {
   try {
    action();
   } catch (error) {
    setStatus(error.message);
   }
  }

  $('prepare').onclick = () => run(() => {
   clearPacket();
   prepared = prepare();
   $('output').value = JSON.stringify(prepared, null, 2);
   setStatus('Prepared manual credit. Not yet saved.');
  });

  $('save').onclick = () => run(() => {
   if (!prepared) throw Error('Prepare a new credit first');
   const old = JSON.parse($('output').value);
   const fresh = prepare();
   if (JSON.stringify(old) !== JSON.stringify(prepared)) throw Error('Prepared credit was edited. Prepare again');
   fresh.authorization.recordedAt = prepared.authorization.recordedAt;
   if (JSON.stringify(old) !== JSON.stringify(fresh)) throw Error('Prepare the current credit again');
   const rows = readHistory(key);
   if (rows.length >= 2000) throw Error('Credit register capacity reached');
   localStorage.setItem(key, JSON.stringify([...rows, fresh]));
   document.dispatchEvent(new Event('udl-ledger-saved'));
   prepared = null;
   $('confirm').checked = false;
   $('output').value = '';
   displayHistory();
   clearPacket();
   if (pathCategories.includes(fresh.category)) {
    showPacket(JSON.parse($('path').value), JSON.parse($('deed').value), fresh);
    setStatus('Credit saved locally. Copy the Codex packet for reconciliation against the official Black Ledger.');
   } else {
    campaignReconciliation = {operation:JSON.parse($('path').value),judgment:JSON.parse($('deed').value),credit:fresh};
    $('campaign-reconciliation-link').hidden = false;
    setStatus('Campaign credit saved locally. Open it in Campaign Favor Reconciliation.');
   }
  });

  $('recover').onclick = () => run(() => {
   clearPacket();
   const credit = recoverable[$('recovery-choice').value];
   if (!credit) throw Error('Select a saved Path credit first.');
   if (!readHistory(key).some(saved => JSON.stringify(saved) === JSON.stringify(credit))) {
    displayHistory();
    throw Error('The saved register changed. Select the credit again.');
   }

   const path = sourceRecords('path', 'udl-path-decisions-v1').find(record =>
    record?.schema === 'udl.ascension-council-review' && record.status === 'Approved' &&
    record.draft?.draftId === credit.draftId && record.draft.character === credit.character &&
    record.draft.rank === credit.rank
   );
   if (!path) throw Error('Paste the matching approved Path in the Approved Path section, then recover the packet again.');

   const judgmentHistory = credit.category === 'Epic' ? epicJudgmentHistory : 'udl-deed-reviews-v1';
   const judgment = sourceRecords('deed', judgmentHistory).find(record => {
    const subject = record?.schema === 'udl.epic-judgment' ? record.packet?.review?.customization : record?.petition;
    return record?.status === 'Verified' && record.review?.reference === credit.deedReference &&
     subject?.draftId === credit.draftId && subject.questId === credit.questId;
   });
   if (!judgment) throw Error('Paste the matching judgment in the Verified deed section, then recover the packet again.');

   const recovered = pathCredit(path, judgment, {...credit.authorization, confirmed: true}, []);
   const approvedAt = Date.parse(path.review.recordedAt);
   const judgedAt = Date.parse(judgment.review.recordedAt);
   const authorizedAt = Date.parse(credit.authorization.recordedAt);
   if (!(approvedAt <= judgedAt && judgedAt <= authorizedAt)) {
    throw Error('Path approval, judgment and Favor authorization must be in order.');
   }
   recovered.authorization.recordedAt = credit.authorization.recordedAt;
   if (!matchesStoredCredit(recovered, credit)) throw Error('The Path and judgment do not match the saved credit.');
   showPacket(path, judgment, credit);
   $('packet').focus();
   setStatus('Codex packet recovered. Confirm the credit against the official Black Ledger.');
  });

  $('export').onclick = () => run(() => {
   clearPacket();
   prepared = null;
   $('output').value = JSON.stringify(readHistory(key), null, 2);
   setStatus('Copy the local register export.');
  });

  for (const id of ['path', 'deed', 'reviewer', 'reference', 'confirm']) {
   $(id).addEventListener('input', () => {
    clearPacket();
    prepared = null;
    $('output').value = '';
    if (id !== 'confirm') $('confirm').checked = false;
   });
  }

  displayHistory();
  setStatus('Ready for manual credit reconciliation.');
 }).catch(error => setStatus(error.message));
})();
