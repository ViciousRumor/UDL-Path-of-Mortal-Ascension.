'use strict';

(() => {
 const host = document.getElementById('campaign-command');
 if (!host) return;

 const get = id => document.getElementById('cc-'+id);
 const registryKey = 'udl-campaign-registry-v1';
 const assignmentKey = 'udl-campaign-assignments-v1';
 const registry = get('registry');
 const fields = ['campaign','start','end','leader','objectives','reviewer','reference'];
 const operationId = operation => JSON.stringify([operation.campaign,operation.createdAt]);
 const assignmentId = record => JSON.stringify([record.character,record.rank,record.questId]);
 const assignmentStages = ['Scheduled','Active'];
 let quests = null;
 let next = null;

 for (const name of UDLCampaign.names) get('campaign').add(new Option(name,name));

 function read(key, limit, error) {
  const records = JSON.parse(localStorage.getItem(key) || '[]');
  if (!Array.isArray(records) || records.length>limit) throw Error(error);
  return records;
 }

 function operations() {
  return read(registryKey,500,'Invalid campaign registry.').map(UDLCampaign.validate);
 }

 function assignments() {
  return read(assignmentKey,2000,'Invalid local assignment roster.');
 }

 function run(status, action) {
  try { action(); } catch (error) { get(status).textContent = error.message; }
 }

 function clearTransfer() {
  get('assignment-transfer').value = '';
  get('transfer-panel').hidden = true;
  get('transfer-status').textContent = '';
 }

 function syncTransfer(operation, records) {
  const choice = get('transfer-choice');
  const previous = choice.value;
  choice.replaceChildren(new Option('Select a member assignment',''));
  if (operation?.status==='Active' && quests) {
   for (const record of records) {
    choice.add(new Option([record.character,record.rank,record.questId].join(' · '),assignmentId(record)));
   }
   if (previous && Array.from(choice.options).some(option=>option.value===previous)) choice.value = previous;
   else if (records.length===1) choice.selectedIndex = 1;
  }
  choice.disabled = choice.options.length===1;
  get('transfer-copy').disabled = !choice.value;
  clearTransfer();
 }

 function syncAssignment(operation) {
  const choice = get('assignment-quest');
  const previousQuest = choice.value;
  choice.replaceChildren();
  get('assignment-confirm').checked = false;
  get('assignment-save').disabled = true;
  get('assignment-roster').replaceChildren();
  get('assignment-output').value = '[]';
  get('assignment-status').textContent = operation && !assignmentStages.includes(operation.status)
   ? 'Assignments are available during Scheduled and Active stages.'
   : '';

  if (!operation) {
   syncTransfer(null,[]);
   return;
  }
  const scoped = assignments().filter(record=>record.campaign===operation.campaign && record.operationCreatedAt===operation.createdAt);
  for (const row of scoped) {
   const item = document.createElement('li');
   item.textContent = [row.character,row.rank,row.questId,row.potentialFavor+' potential Favor'].join(' · ');
   get('assignment-roster').append(item);
  }
  get('assignment-output').value = JSON.stringify(scoped,null,2);
  syncTransfer(operation,scoped);

  if (!quests || !assignmentStages.includes(operation.status)) return;
  const index = UDLCampaign.names.indexOf(operation.campaign);
  const first = index*8+1;
  const last = index===5?49:first+7;
  for (const quest of quests) {
   const number = Number(quest.id.split('-').at(-1));
   if (quest.type==='Campaign' && quest.rank===get('assignment-rank').value && number>=first && number<=last) {
    choice.add(new Option(quest.name+' · '+quest.favor+' Favor',quest.id));
   }
  }
  if (Array.from(choice.options).some(option=>option.value===previousQuest)) choice.value = previousQuest;
  get('assignment-save').disabled = !choice.value;
 }

 function syncSelection(records) {
  const operation = records.find(row=>operationId(row)===registry.value);
  next = operation ? UDLCampaign.states[UDLCampaign.states.indexOf(operation.status)+1] : null;
  get('current').textContent = operation ? operation.status : 'Select a registered operation.';
  get('next').textContent = next ? 'Next stage · '+next : (operation ? 'Lifecycle complete' : 'Select a registered operation.');
  get('advance').disabled = !next;
  get('decision-confirm').checked = false;
  get('registry-status').textContent = '';
  run('assignment-status',()=>syncAssignment(operation));
 }

 function render(records, previous=registry.value) {
  registry.replaceChildren(new Option('Select an operation',''));
  for (const operation of records) {
   const label = [operation.campaign,operation.start,operation.status,operation.authorization.reference].join(' · ');
   registry.add(new Option(label,operationId(operation)));
  }
  if (records.some(operation=>operationId(operation)===previous)) registry.value = previous;
  syncSelection(records);
 }

 function invalidatePrepared() {
  get('output').value = '';
  get('save').disabled = true;
 }

 for (const id of fields) get(id).addEventListener('input', () => {
  invalidatePrepared();
  get('confirm').checked = false;
  get('status').textContent = '';
 });
 get('confirm').addEventListener('change',invalidatePrepared);
 get('prepare').onclick = () => run('status',() => {
  invalidatePrepared();
  const input = Object.fromEntries(fields.map(id=>[id,get(id).value]));
  const operation = UDLCampaign.prepare({...input,role:'Inner Council',confirmed:get('confirm').checked});
  get('output').value = JSON.stringify(operation,null,2);
  get('save').disabled = false;
  get('status').textContent = 'Operation prepared. Register it to add it to this browser.';
 });

 get('save').onclick = () => run('status',() => {
  const operation = UDLCampaign.validate(JSON.parse(get('output').value));
  const records = operations();
  if (operation.status!=='Prepared') throw Error('Only prepared operations can be registered.');
  if (records.length>=500 || records.some(row=>operationId(row)===operationId(operation))) {
   throw Error('Registry full or duplicate operation.');
  }
  records.push(operation);
  localStorage.setItem(registryKey,JSON.stringify(records));
  render(records,operationId(operation));
  get('save').disabled = true;
  get('confirm').checked = false;
  get('status').textContent = 'Operation registered and selected. Open Advance stage to schedule it.';
 });

 registry.addEventListener('change',()=>run('registry-status',()=>syncSelection(operations())));
 for (const id of ['decision-reviewer','decision-reference']) get(id).addEventListener('input',()=>{get('decision-confirm').checked=false;});

 get('advance').onclick = () => run('registry-status',() => {
  const records = operations();
  const index = records.findIndex(operation=>operationId(operation)===registry.value);
  if (index<0) throw Error('Select a registered operation.');
  const advanced = UDLCampaign.transition(records[index],{
   to:next,role:'Inner Council',reviewer:get('decision-reviewer').value,
   reference:get('decision-reference').value,confirmed:get('decision-confirm').checked
  });
  records[index] = advanced;
  localStorage.setItem(registryKey,JSON.stringify(records));
  render(records);
  get('registry-status').textContent = 'Stage recorded locally as '+advanced.status+'.';
 });

 get('backup').onclick = () => run('export-status',() => {
  get('registry-output').value = JSON.stringify(operations(),null,2);
  get('export-status').textContent = 'Registry JSON ready to copy.';
 });

 get('assignment-rank').addEventListener('change',()=>run('assignment-status',()=>{
  syncAssignment(operations().find(operation=>operationId(operation)===registry.value));
 }));
 for (const id of ['assignment-character','assignment-quest','assignment-reviewer','assignment-reference']) {
  get(id).addEventListener('input',()=>{get('assignment-confirm').checked=false;});
 }

 get('assignment-save').onclick = () => run('assignment-status', () => {
  const operation = operations().find(row=>operationId(row)===registry.value);
  if (!operation) throw Error('Select a registered operation.');
  const records = assignments();
  const assignment = UDLCampaign.authorizeAssignment(operation,quests,{
   character:get('assignment-character').value,rank:get('assignment-rank').value,questId:get('assignment-quest').value,
   reviewer:get('assignment-reviewer').value,reference:get('assignment-reference').value,
   role:'Inner Council',confirmed:get('assignment-confirm').checked
  },records);
  localStorage.setItem(assignmentKey,JSON.stringify([...records,assignment]));
  syncAssignment(operation);
  get('assignment-status').textContent = 'Assignment recorded in this browser.';
 });

 get('transfer-choice').addEventListener('change', () => {
  clearTransfer();
  get('transfer-copy').disabled = !get('transfer-choice').value;
 });

 async function copyTransfer(packet) {
  const field = get('assignment-transfer');
  const status = get('transfer-status');
  try {
   await navigator.clipboard.writeText(packet);
   if (field.value===packet) status.textContent = 'Assignment packet copied. Send it privately to the assigned member.';
  } catch {
   if (field.value!==packet) return;
   field.focus();
   field.select();
   status.textContent = 'Copy the selected assignment packet and send it privately to the assigned member.';
  }
 }

 get('transfer-copy').onclick = () => run('transfer-status', () => {
  clearTransfer();
  const operation = operations().find(row=>operationId(row)===registry.value);
  if (!operation || operation.status!=='Active') throw Error('Select an active operation.');
  const selected = assignments().find(record=>record.campaign===operation.campaign &&
   record.operationCreatedAt===operation.createdAt && assignmentId(record)===get('transfer-choice').value);
  if (!selected) throw Error('Select a saved assignment for this operation.');
  const packet = JSON.stringify(UDLCampaign.assignmentTransfer(operation,quests,selected),null,2);
  get('assignment-transfer').value = packet;
  get('transfer-panel').hidden = false;
  copyTransfer(packet);
 });

 window.addEventListener('storage',event=>{
  if ([registryKey,assignmentKey,null].includes(event.key)) run('registry-status',()=>render(operations()));
 });
 run('registry-status',()=>render(operations()));

 fetch('../editions/data.json').then(response=>{
  if (!response.ok) throw Error('Quest catalog unavailable.');
  return response.json();
 }).then(data=>{
  quests = data.quests;
  syncAssignment(operations().find(operation=>operationId(operation)===registry.value));
 }).catch(error=>{get('assignment-status').textContent=error.message;});
})();
