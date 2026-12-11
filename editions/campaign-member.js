'use strict';

(() => {
 const host = document.getElementById('campaign-member');
 if (!host) return;

 function openAssignmentFromLink() {
  if (location.hash==='#campaign-member') host.open = true;
 }
 window.addEventListener('hashchange',openAssignmentFromLink);
 openAssignmentFromLink();

 const get = id => document.getElementById('cm-'+id);
 const setStatus = message => { get('status').textContent = message; };
 let assignment = null;
 let checks = [];
 let ready = false;

 function clearPacket() {
  get('output').value = '';
  get('packet').hidden = true;
 }

 for (const id of ['transfer','operation','assignment','character']) {
  get(id).addEventListener('input', () => {
   ready = false;
   get('prepare').disabled = true;
   clearPacket();
   setStatus('Load the updated assignment before preparing evidence.');
  });
 }
 get('evidence').addEventListener('input',clearPacket);

 get('copy').onclick = async () => {
  const field = get('output');
  const packet = field.value;
  if (!packet) return;
  try {
   await navigator.clipboard.writeText(packet);
   if (field.value===packet) setStatus('Evidence packet copied. Send it and supporting proof privately.');
  } catch {
   if (field.value!==packet) return;
   field.focus();
   field.select();
   setStatus('Copy the selected packet and send it with your supporting proof.');
  }
 };

 fetch('../editions/data.json').then(response => {
  if (!response.ok) throw Error('Catalog unavailable.');
  return response.json();
 }).then(({quests}) => {
  function run(action) {
   try { action(); } catch (error) { setStatus(error.message); }
  }

  function load(next) {
   if (JSON.stringify(next)!==JSON.stringify(assignment)) {
    if (assignment && get('evidence').value.trim()) {
     throw Error('Clear the evidence below before loading a different assignment.');
    }
    assignment = next;
    const quest = quests.find(row=>row.id===assignment.questId);
    get('summary').textContent = [assignment.character,assignment.rank,quest.name,quest.favor+' potential Favor'].join(' · ');
    get('objectives').replaceChildren();
    const objectives = quest.objectives?.length ? quest.objectives : [quest.body];
    checks = objectives.map(objective => {
     const label = document.createElement('label');
     const check = document.createElement('input');
     check.type = 'checkbox';
     check.addEventListener('change',clearPacket);
     label.append(check,document.createTextNode(objective));
     get('objectives').append(label);
     return {check,objective};
    });
   }
   clearPacket();
   ready = true;
   get('work').hidden = false;
   get('intake').open = false;
   get('prepare').disabled = false;
   setStatus('Assignment loaded. Mark the completed objectives and add your evidence.');
   get('summary').focus();
  }

  get('load-transfer').onclick = () => run(() => {
   const transfer = JSON.parse(get('transfer').value);
   if (transfer?.schema!=='udl.campaign-assignment-transfer' || transfer.version!==1) throw Error('Paste the campaign assignment packet from Council.');
   load(UDLCampaign.assignmentTransfer(transfer.operation,quests,transfer.assignment).assignment);
  });

  get('inspect').onclick = () => run(() => {
   const operation = JSON.parse(get('operation').value);
   const record = JSON.parse(get('assignment').value);
   const {assignment} = UDLCampaign.assignmentTransfer(operation,quests,record);
   if (assignment.character.toLowerCase()!==get('character').value.trim().toLowerCase()) {
    throw Error('Character does not match assignment.');
   }
   load(assignment);
  });

  get('prepare').onclick = () => run(() => {
   clearPacket();
   if (!ready || !checks.length || checks.some(({check})=>!check.checked)) throw Error('Mark all completed objectives first.');
   const evidence = get('evidence').value.trim();
   if (!evidence || evidence.length>12000) throw Error('Evidence required (maximum 12000 characters).');
   get('output').value = JSON.stringify({
    schema:'udl.campaign-petition',version:1,assignment,objectives:checks.map(({objective})=>objective),evidence,
    createdAt:new Date().toISOString(),status:'Prepared',authority:'Unverified manual record',favorAwarded:false
   },null,2);
   get('packet').hidden = false;
   setStatus('Evidence packet prepared for independent review.');
  });

  get('inspect').disabled = get('load-transfer').disabled = false;
 }).catch(error=>setStatus(error.message));
})();
