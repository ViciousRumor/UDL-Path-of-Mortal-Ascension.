'use strict';

(() => {
 const content = document.getElementById('content');
 if (!content) return;

 const keys = {
  paths:'udl-path-decisions-v1',
  deeds:'udl-deed-reviews-v1',
  epics:'udl-epic-judgments-v1',
  credits:'udl-favor-credits-v1'
 };
 const ranks = ['Initiate','Squire'];
 const text = value => typeof value === 'string' && value.trim();
 const identity = (character,rank) => [character.trim().toLowerCase(),rank];
 const pathId = draft => JSON.stringify([...identity(draft.character,draft.rank),draft.draftId]);
 const validReview = record => record?.version===1 && text(record.review?.reference) &&
  Number.isFinite(Date.parse(record.review?.recordedAt));
 let selected = 'revision';

 function read(key) {
  const records = JSON.parse(localStorage.getItem(key) || '[]');
  if (!Array.isArray(records) || records.length>2000) throw Error('A saved record history could not be read.');
  return records;
 }

 function creditId(subject, epic) {
  return JSON.stringify([...identity(subject.character,subject.rank),epic?'Epic':subject.questId]);
 }

 function buildQueue() {
  const paths = read(keys.paths).filter(record=>validReview(record) &&
   record.schema==='udl.ascension-council-review' && text(record.draft?.draftId) &&
   text(record.draft.character) && ranks.includes(record.draft.rank) &&
   ['Approved','Revision required','Rejected'].includes(record.status) && record.status===record.review.outcome);
  const superseded = new Map();
  const approvals = new Map();
  for (const record of paths) {
   const {draft} = record;
   if (record.status==='Approved') approvals.set(pathId(draft),record);
   if (!text(draft.previousDraftId)) continue;
   const previous = pathId({...draft,draftId:draft.previousDraftId});
   const time = Date.parse(record.review.recordedAt);
   if (!superseded.has(previous) || superseded.get(previous)<time) superseded.set(previous,time);
  }
  const queue = {revision:[],favor:[]};
  for (const record of paths) {
   if (record.status==='Revision required' && !(superseded.get(pathId(record.draft))>=Date.parse(record.review.recordedAt))) {
    queue.revision.push({subject:record.draft, record, type:'Path decision'});
   }
  }

  const credited = new Set(read(keys.credits).filter(record=>record?.schema==='udl.favor-credit' &&
   record.version===1 && ['Mandatory','Elective','Epic'].includes(record.category) &&
   text(record.character) && ranks.includes(record.rank) && text(record.questId) &&
   text(record.authorization?.reference)).map(record=>creditId(record,record.category==='Epic')));
  const latest = new Map();
  for (const record of [...read(keys.deeds),...read(keys.epics)]) {
   if (!validReview(record) || record.favorAwarded!==false || record.review.role!=='Inner Council' ||
       !['Verified','Revision required','Rejected'].includes(record.status)) continue;
   const epic = record.schema==='udl.epic-judgment';
   if (!epic && record.schema!=='udl.deed-review') continue;
   const subject = epic
    ? {...record.packet?.review?.customization,rank:'Squire'}
    : record.petition;
   if (!text(subject?.character) || !text(subject.draftId) || !text(subject.questId) || !ranks.includes(subject.rank)) continue;
   const key = JSON.stringify([pathId(subject),epic?'Epic':subject.questId]);
   const time = Date.parse(record.review.recordedAt);
   if (latest.has(key) && latest.get(key).time>time) continue;
   latest.set(key,{subject,record,time,type:epic?'Epic judgment':'Deed judgment',epic});
  }
  for (const item of latest.values()) {
   if (item.record.status==='Revision required') queue.revision.push(item);
   if (item.record.status==='Verified' && !credited.has(creditId(item.subject,item.epic))) {
    queue.favor.push({...item,path:approvals.get(pathId(item.subject))});
   }
  }
  for (const items of Object.values(queue)) {
   items.sort((a,b)=>Date.parse(a.record.review.recordedAt)-Date.parse(b.record.review.recordedAt));
  }
  return queue;
 }

 function node(tag,label) {
  const result = document.createElement(tag);
  if (label) result.textContent = label;
  return result;
 }

 function render() {
  const host = document.getElementById('council-review-queue');
  if (!host) return;
  const result = document.getElementById('council-queue-items');
  const output = document.getElementById('council-queue-copy');
  const status = document.getElementById('council-queue-status');
  const buttons = host.querySelectorAll('button[data-council-queue-view]');
  const copyLabel = host.querySelector('label[for="council-queue-copy"]');
  let copyAttempt = 0;
  result.replaceChildren();
  output.value = '';
  output.hidden = copyLabel.hidden = true;
  status.textContent = '';

  try {
   const queue = buildQueue();
   for (const button of buttons) {
    const view = button.dataset.councilQueueView;
    button.textContent = (view==='revision'?'Needs revision':'Favor to review')+' ('+queue[view].length+')';
    button.setAttribute('aria-pressed',String(view===selected));
    button.classList.toggle('selected',view===selected);
    button.disabled = false;
    button.onclick = () => { selected=view; render(); };
   }

   const items = queue[selected];
   if (!items.length) {
    result.append(node('p',selected==='revision'?'No current revision requests in this browser.':'No saved verified judgments awaiting a local Favor credit.'));
    return;
   }

   const list = node('ul');
   for (const item of items) {
    const {subject,record} = item;
    const row = node('li');
    const work = item.type==='Path decision' ? 'Path revision' : item.type+' · '+subject.questId;
    row.append(node('strong',subject.character+' / '+subject.rank),node('p',work+' · '+record.review.reference));
    if (selected==='revision') {
     const copy = node('button','Copy feedback record');
     copy.type = 'button';
     copy.onclick = async () => {
      const value = JSON.stringify(record,null,2);
      const attempt = ++copyAttempt;
      output.value = '';
      output.hidden = copyLabel.hidden = true;
      try {
       await navigator.clipboard.writeText(value);
       if (copy.isConnected && attempt===copyAttempt) status.textContent = 'Copied. Return the record privately to the member.';
      } catch {
       if (!copy.isConnected || attempt!==copyAttempt) return;
       output.value = value;
       output.hidden = copyLabel.hidden = false;
       output.focus();
       output.select();
       status.textContent = 'Copy the selected feedback and return it privately to the member.';
      }
     };
     row.append(copy);
    } else {
     const link = node('a','Open in Favor Credit Register');
     link.href = '#favor-credit-register';
     if (item.path) {
      link.addEventListener('click',event=>{
       if (event.button!==0 || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
       document.dispatchEvent(new CustomEvent('udl-credit-handoff',{detail:{
        path:JSON.stringify(item.path,null,2),judgment:JSON.stringify(record,null,2)
       }}));
      });
     } else {
      row.append(node('p','The matching approved Path is missing from this browser. Paste it and the judgment in the register.'));
     }
     row.append(link);
    }
    list.append(row);
   }
   result.append(list);
  } catch (error) {
   for (const button of buttons) button.disabled = true;
   status.textContent = error.message;
  }
 }

 content.addEventListener('udl-archive-view',render);
 document.addEventListener('udl-ledger-saved',render);
 window.addEventListener('storage',event=>{
  if (event.key===null || Object.values(keys).includes(event.key)) render();
 });
 render();
})();
