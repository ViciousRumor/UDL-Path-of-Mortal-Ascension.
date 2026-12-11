'use strict';

(() => {
 const content = document.getElementById('content');
 if (!content) return;

 const keys = {
  paths:'udl-path-decisions-v1',
  deeds:'udl-deed-reviews-v1',
  epics:'udl-epic-judgments-v1',
  credits:'udl-favor-credits-v1',
  submissions:'udl-council-review-queue-v1'
 };
 const ranks = ['Initiate','Squire'];
 const text = value => typeof value === 'string' && value.trim();
 const identity = (character,rank) => [character.trim().toLowerCase(),rank];
 const pathId = draft => JSON.stringify([...identity(draft.character,draft.rank),draft.draftId]);
 const validReview = record => record?.version===1 && text(record.review?.reference) &&
  Number.isFinite(Date.parse(record.review?.recordedAt));
 let selected = 'awaiting';

 function read(key) {
  const records = JSON.parse(localStorage.getItem(key) || '[]');
  if (!Array.isArray(records) || records.length>2000) throw Error('A saved record history could not be read.');
  return records;
 }

 function creditId(subject, epic) {
  return JSON.stringify([...identity(subject.character,subject.rank),epic?'Epic':subject.questId]);
 }

 function samePetition(first, second) {
  return second && pathId(first)===pathId(second) && first.questId===second.questId &&
   first.evidence===second.evidence;
 }

 function epicSubject(packet) {
  const trial = packet?.review?.customization;
  if (!text(trial?.character) || !text(trial.draftId) || !text(trial.questId)) return null;
  return {character:trial.character, rank:'Squire', draftId:trial.draftId, questId:trial.questId};
 }

 function sameEpic(first, second) {
  const firstSubject = epicSubject(first);
  const secondSubject = epicSubject(second);
  return firstSubject && secondSubject && pathId(firstSubject)===pathId(secondSubject) &&
   firstSubject.questId===secondSubject.questId && first.evidence===second.evidence &&
   first.review.review?.recordedAt===second.review.review?.recordedAt;
 }

 function reviewed(item, paths, deeds, epics) {
  const subject = item.subject;
  if (item.kind==='path') return paths.some(record=>pathId(record.draft)===pathId(subject));
  if (item.kind==='epic') return epics.some(record=>{
   const judged = epicSubject(record?.packet);
   if (record?.schema!=='udl.epic-judgment' || !validReview(record) || !judged ||
       record.review.role!=='Inner Council' || !['Verified','Revision required','Rejected'].includes(record.status)) return false;
   return record.status==='Verified' ? pathId(judged)===pathId(subject) : sameEpic(item.packet,record.packet);
  });
  return deeds.some(record=>{
   const petition = record?.petition;
   if (record?.schema!=='udl.deed-review' || !validReview(record) || !text(petition?.character) ||
       !ranks.includes(petition.rank) || !text(petition.draftId) || !text(petition.questId)) return false;
   return samePetition(item.petition,petition) ||
    (record.status==='Verified' && creditId(subject,false)===creditId(petition,false));
  });
 }

 function awaiting(paths, deeds, epics) {
  return read(keys.submissions).filter(item=>{
   const subject = item?.subject;
   if (!text(item?.id) || !text(subject?.character) || !ranks.includes(subject.rank) ||
       !text(subject.draftId) || !Number.isFinite(Date.parse(item.queuedAt))) return false;
   const wellFormed = {
    path:item.submission,
    deed:item.path && text(item.petition?.character) && ranks.includes(item.petition.rank) &&
     text(item.petition.draftId) && text(subject.questId),
    epic:item.path && epicSubject(item.packet) && subject.rank==='Squire' && text(subject.questId)
   };
   return wellFormed[item.kind] && ['path','deed','epic'].includes(item.kind) && !reviewed(item,paths,deeds,epics);
  });
 }

 function validPaths() {
  return read(keys.paths).filter(record=>validReview(record) &&
   record.schema==='udl.ascension-council-review' && text(record.draft?.draftId) &&
   text(record.draft.character) && ranks.includes(record.draft.rank) &&
   ['Approved','Revision required','Rejected'].includes(record.status) && record.status===record.review.outcome);
 }

 function persistSubmissions(rows) {
  localStorage.setItem(keys.submissions,JSON.stringify(rows));
  document.dispatchEvent(new Event('udl-ledger-saved'));
 }

 function saveSubmission(item) {
  const id = typeof crypto.randomUUID==='function' ? crypto.randomUUID() : String(Date.now())+'-'+Math.random();
  const candidate = {...item,id,queuedAt:new Date().toISOString()};
  const paths = validPaths();
  const deeds = read(keys.deeds);
  const epics = read(keys.epics);
  const current = awaiting(paths,deeds,epics);
  const matches = {
   path:saved=>pathId(saved.subject)===pathId(item.subject),
   deed:saved=>samePetition(saved.petition,item.petition),
   epic:saved=>sameEpic(saved.packet,item.packet)
  };
  if (current.some(saved=>saved.kind===item.kind && matches[item.kind](saved))) {
   throw Error('This submission is already awaiting review.');
  }
  if (current.length>=100) throw Error('The local queue is full. Review or remove a submission first.');
  if (JSON.stringify(candidate).length>200000) throw Error('This submission is too large for the local queue.');
  if (reviewed(item,paths,deeds,epics)) throw Error('A matching decision is already saved in this browser.');
  persistSubmissions([...current,candidate]);
 }

 function buildQueue() {
  const paths = validPaths();
  const deeds = read(keys.deeds);
  const epics = read(keys.epics);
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
  const queue = {awaiting:awaiting(paths,deeds,epics),revision:[],favor:[]};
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
  for (const record of [...deeds,...epics]) {
   if (!validReview(record) || record.favorAwarded!==false || record.review.role!=='Inner Council' ||
       !['Verified','Revision required','Rejected'].includes(record.status)) continue;
   const epic = record.schema==='udl.epic-judgment';
   if (!epic && record.schema!=='udl.deed-review') continue;
   const subject = epic
    ? epicSubject(record.packet)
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
  for (const items of [queue.revision,queue.favor]) {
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
    const labels = {awaiting:'Awaiting review',revision:'Needs revision',favor:'Favor to review'};
    button.textContent = labels[view]+' ('+queue[view].length+')';
    button.setAttribute('aria-pressed',String(view===selected));
    button.classList.toggle('selected',view===selected);
    button.disabled = false;
    button.onclick = () => { selected=view; render(); };
   }

   const items = queue[selected];
   if (!items.length) {
    const empty = {awaiting:'No submissions set aside. Use Save for later from Path Review, Deed Review, or Epic Final Judgment.',
     revision:'No current revision requests in this browser.',favor:'No saved verified judgments awaiting a local Favor credit.'};
    result.append(node('p',empty[selected]));
    return;
   }

   const list = node('ul');
   for (const item of items) {
    const {subject,record} = item;
    const row = node('li');
    if (selected==='awaiting') {
     const [label, target, description] = {
      path:['Open Path review','#council-path-review','Path draft · '+subject.draftId],
      deed:['Open deed review','#deed-chamber','Deed petition · '+subject.questId],
      epic:['Open Epic Final Judgment','#epic-judgment','Epic evidence · '+subject.questId]
     }[item.kind];
     const open = node('a',label);
     open.href = target;
     open.addEventListener('click',event=>{
      if (event.button!==0 || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
      document.dispatchEvent(new CustomEvent('udl-queued-review-open',{detail:item}));
     });
     const remove = node('button','Remove from queue');
     remove.type = 'button';
     remove.onclick = () => {
      if (!confirm('Remove this submission from the local queue?')) return;
      try { persistSubmissions(read(keys.submissions).filter(saved=>saved?.id!==item.id)); }
      catch (error) { status.textContent = error.message; }
     };
     row.append(node('strong',subject.character+' / '+subject.rank),
      node('p',description),
      open,document.createTextNode(' '),remove);
     list.append(row);
     continue;
    }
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

 function loadSubmission(fields, occupied) {
  const preparedFields = fields.map(([field,value])=>{
   const json = JSON.stringify(value,null,2);
   // Formatting differences alone do not turn the same submission into a conflicting draft.
   let matches = false;
   try { matches = JSON.stringify(JSON.parse(field.value))===JSON.stringify(value); } catch {}
   return {field,json,matches};
  });
  if (preparedFields.every(({matches})=>matches)) return;
  if (occupied || preparedFields.some(({field,matches})=>field.value.trim() && !matches)) {
   throw Error('A different review is already open in this form. Clear its fields before reopening this submission.');
  }
  for (const {field,json,matches} of preparedFields) {
   if (matches) continue;
   field.value = json;
   field.dispatchEvent(new Event('input',{bubbles:true}));
  }
 }
 window.UDLCouncilQueue = {saveSubmission,loadSubmission};
 content.addEventListener('udl-archive-view',render);
 document.addEventListener('udl-ledger-saved',render);
 window.addEventListener('storage',event=>{
  if (event.key===null || Object.values(keys).includes(event.key)) render();
 });
 render();
})();
