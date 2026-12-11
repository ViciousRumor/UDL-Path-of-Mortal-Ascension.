'use strict';

(() => {
 const root = document.getElementById('campaign-archive');
 if (!root) return;

 const get = id => document.getElementById('ca-'+id);
 const setStatus = message => { get('status').textContent = message; };
 const archiveKey = 'udl-campaign-archives-v1';
 const registryKey = 'udl-campaign-registry-v1';
 const rosterKey = 'udl-campaign-assignments-v1';
 const operationId = operation => JSON.stringify([operation.campaign,operation.createdAt]);

 function read(key, limit, message) {
  const records = JSON.parse(localStorage.getItem(key) || '[]');
  if (!Array.isArray(records) || records.length>limit) throw Error(message);
  return records;
 }

 function savedOperations() {
  return read(registryKey,500,'Invalid campaign registry.')
   .filter(record=>record?.status==='Concluded').map(UDLCampaign.validate);
 }

 function refreshOperations() {
  const choice = get('saved-operation');
  const previous = choice.value;
  choice.replaceChildren(new Option('Select a concluded operation',''));
  get('load-operation').disabled = true;
  try {
   for (const operation of savedOperations()) {
    const label = [operation.campaign,operation.start+' to '+operation.end,operation.authorization.reference].join(' · ');
    choice.add(new Option(label,operationId(operation)));
   }
  } catch (error) {
   setStatus(error.message);
  }
  if (Array.from(choice.options).some(option=>option.value===previous)) choice.value = previous;
  get('load-operation').disabled = !choice.value || get('save').disabled;
 }

 function run(action) {
  try { action(); } catch (error) { setStatus(error.message); }
 }

 function readArchives() {
  return read(archiveKey,500,'Invalid archive history.');
 }

 for (const id of ['operation','roster','judgments','credits','reviewer','reference','confirm']) {
  get(id).addEventListener('input', () => {
   if (id!=='confirm') get('confirm').checked = false;
   get('output').value = '';
  });
 }

 get('saved-operation').addEventListener('focus',refreshOperations);
 get('saved-operation').addEventListener('change', () => {
  get('load-operation').disabled = !get('saved-operation').value || get('save').disabled;
 });
 root.addEventListener('toggle', () => { if (root.open) refreshOperations(); });
 window.addEventListener('storage', event => {
  if (root.open && (event.key===registryKey || event.key===null)) refreshOperations();
 });

 get('export').onclick = () => run(() => {
  get('output').value = JSON.stringify(readArchives(),null,2);
 });

 fetch('../editions/data.json').then(response => {
  if (!response.ok) throw Error('Catalog unavailable.');
  return response.json();
 }).then(({quests}) => {
  get('load-operation').onclick = () => run(() => {
   const operation = savedOperations().find(record=>operationId(record)===get('saved-operation').value);
   if (!operation) throw Error('Select a concluded operation from this browser.');
   const roster = read(rosterKey,2000,'Invalid local assignment roster.')
    .filter(record=>record && record.campaign===operation.campaign && record.operationCreatedAt===operation.createdAt)
    .map(record=>UDLCampaign.inspectAssignment(operation,quests,record));
   const fields = [[get('operation'),operation]];
   if (roster.length) fields.push([get('roster'),roster]);
   const occupied = ['judgments','credits','reviewer','reference'].some(id=>get(id).value.trim()) || get('confirm').checked;
   if (!roster.length && !get('operation').value.trim() && get('roster').value.trim()) {
    throw Error('Clear the current roster before loading a different operation.');
   }
   UDLCouncilQueue.loadSubmission(fields,occupied);
   setStatus(roster.length
    ? 'Concluded operation and '+roster.length+' local '+(roster.length===1?'assignment':'assignments')+' loaded. Check the official roster before preserving.'
    : 'Concluded operation loaded. Paste the official roster or enter [] if there were no assignments.');
  });

  get('save').onclick = () => run(() => {
   get('output').value = '';
   const [operation,roster,judgments,credits] = ['operation','roster','judgments','credits'].map(id=>JSON.parse(get(id).value));
   const archive = UDLCampaign.archive(operation,quests,roster,judgments,credits,{
    role:'Inner Council',reviewer:get('reviewer').value,reference:get('reference').value,confirmed:get('confirm').checked
   });
   const rows = readArchives();
   if (rows.length>=500 || rows.some(record=>operationId(record.operation)===operationId(archive.operation))) {
    throw Error('Archive full or operation already archived.');
   }
   localStorage.setItem(archiveKey,JSON.stringify([...rows,archive]));
   get('output').value = JSON.stringify(archive,null,2);
   get('confirm').checked = false;
   setStatus('Local archive preserved with '+archive.summary.participants+' participants and '+archive.summary.creditedFavor+' campaign Favor.');
  });

  get('save').disabled = false;
  refreshOperations();
 }).catch(error => setStatus(error.message));
})();
