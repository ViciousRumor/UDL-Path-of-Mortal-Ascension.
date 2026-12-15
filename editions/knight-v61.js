const f=document.querySelector('#assign');let qs=[],progressionStages={};function list(){const r=val(f,'rank');f.elements.quest.innerHTML='<option value="custom">Custom / voluntary activity</option>'+qs.filter(q=>r!=='Recruit'&&q.rank===r).map(q=>'<option value="'+esc(q.id)+'">'+esc(q.name+': '+(q.type==='Elective'?'Sworn Oath':q.type))+'</option>').join('');select()}function select(){const q=qs.find(q=>q.id===val(f,'quest'));f.elements.title.closest('label').hidden=!!q;document.querySelector('#reference').innerHTML=q?'<details><summary>Full framework</summary><pre>'+esc(q.body)+'</pre><p>'+esc(q.verification)+'</p></details>':'';f.elements.objectives.value=q?q.body:'';f.elements.proof.value=q?q.verification:'';f.elements.favor.value=q?q.favor:0;invalidateCode();f.elements.favor.readOnly=!!q||val(f,'rank')==='Recruit';f.elements.output.value='';f.querySelector('[data-copy]').disabled=true}f.elements.rank.onchange=list;f.elements.quest.onchange=select;list();UDLCatalog.load('../editions/data.json').then(d=>{qs=d.quests;progressionStages=d.stages;const current=val(f,'quest');const custom=current==='custom';const saved=custom?['title','objectives','proof','favor'].map(n=>[n,f.elements[n].value]):[];list();if(custom){for(const [n,v] of saved)f.elements[n].value=v}autoAssignment();if(reviewAssignment){recommendNext();updateNextButton()}loadDirectoryStorage()}).catch(()=>{document.querySelector('#reference').textContent='Quest catalog unavailable. Reload before selecting a framework.'});function buildAssignment(f){const r=val(f,'rank'),q=qs.find(q=>q.id===val(f,'quest')),favor=Number(val(f,'favor'));if(r==='Recruit'&&favor!==0)throw Error('Recruits do not earn Favor.');if(q&&(q.rank!==r||favor!==q.favor))throw Error('Framework mismatch.');if(!q&&!val(f,'title'))throw Error('Enter custom title.');if(!Number.isInteger(favor)||favor<0)throw Error('Invalid Favor.');const code=UDLAssignment.encode({v:1,rank:r,character:val(f,'character'),knight:val(f,'knight'),assignment:val(f,'assignment'),quest:q?q.id+' '+q.name:val(f,'title'),objectives:val(f,'objectives'),proof:val(f,'proof'),deadline:val(f,'deadline'),favor});document.querySelector('#generated-code').value=code;document.querySelector('#copy-code').disabled=false;return ['**UDL '+(r==='Recruit'?'VOLUNTARY ACTIVITY':'QUEST ASSIGNMENT')+'**','Recipient: '+val(f,'character')+' / '+r,'Knight: '+val(f,'knight'),'Assignment: '+val(f,'assignment'),'Quest: '+(q?q.id+' '+q.name:val(f,'title')),'Objectives: '+val(f,'objectives'),'Evidence: '+val(f,'proof'),'Review date: '+val(f,'deadline'),'Proposed Favor: '+favor,'Draft only. Knight review and Inner Council judgment required.'].join('\n')}wire(f,buildAssignment);function invalidateCode(){document.querySelector('#generated-code').value='';document.querySelector('#copy-code').disabled=true}f.addEventListener('input',invalidateCode);f.addEventListener('change',invalidateCode);document.querySelector('#copy-code').onclick=async()=>{const el=document.querySelector('#generated-code');try{await navigator.clipboard.writeText(el.value)}catch{el.select()}};
function judgmentReport(a,b){if(!a)throw Error('Load the original assignment first.');if(!['Additional work required','Rejected','Recommend approval'].includes(b.decision))throw Error('Invalid decision.');for(const key of ['reviewer','report','evidence','reason'])if(!b[key]||!b[key].trim())throw Error('Complete the review fields.');const approve=b.decision==='Recommend approval';if(approve&&!(b.original&&b.objectives&&b.duplicate))throw Error('Confirm original assignment, objectives and duplicate check before recommending approval.');return ['**UDL JUDGMENT REPORT**','Assignment: '+a.assignment,'Recipient: '+a.character+' / '+a.rank,'Quest: '+a.quest,'Issuing Knight: '+a.knight,'Reviewing Knight: '+b.reviewer,'Member report: '+b.report,'Evidence reviewed: '+b.evidence,'Original confirmed: '+(b.original?'Yes':'No'),'Objectives verified: '+(b.objectives?'Yes':'No'),'Duplicate check: '+(b.duplicate?'Clear':'Not confirmed'),'Decision: '+b.decision,'Favor recommended: '+(approve?a.favor:0),'Judgment / remaining work: '+b.reason,'Next assignment: '+(b.next||'Not assigned'),'Draft recommendation only. Record authorized judgment separately. Follow applicable independent approval rules.'].join('\n')}
function showReviewSections(loaded) {
  document.getElementById('review-entry').open = !loaded;
  for (const id of ['review-form', 'review-authorized', 'review-next-action']) {
    document.getElementById(id).hidden = !loaded;
  }
}

const rf=document.querySelector('#review-form'),rc=document.querySelector('#review-code');let reviewAssignment=null,reviewDraftEdited=false;rf.addEventListener('input',()=>{reviewDraftEdited=true});rf.addEventListener('change',()=>{reviewDraftEdited=true});function resetReview(){reviewAssignment=null;reviewDraftEdited=false;showReviewSections(false);rf.reset();rf.elements.output.value='';rf.querySelector('[data-status]').textContent='';rf.querySelector('[data-copy]').disabled=true;document.querySelector('#review-summary').textContent='';document.querySelector('#review-status').textContent='Load original assignment.'}rc.addEventListener('input',resetReview);document.querySelector('#review-load').onclick=()=>{resetReview();try{reviewAssignment=UDLAssignment.decode(rc.value.trim());const a=reviewAssignment;const q=questDisplay(a.quest),summary=document.querySelector('#review-summary');summary.innerHTML='<div class="assignment-row"><div><strong>'+esc(q.name)+'</strong>'+(q.id?'<small class="quest-id">Quest ID: '+esc(q.id)+'</small>':'')+'</div></div>';const identity=document.createElement('p');identity.textContent=a.character+' / '+a.rank+' - '+a.assignment;
summary.append(identity);
const details=document.createElement('details'),label=document.createElement('summary'),requirements=document.createElement('pre');
label.textContent='Original objectives and evidence';
requirements.textContent=['Objectives: '+a.objectives,'Evidence: '+a.proof,'Proposed Favor: '+a.favor].join('\n\n');
details.append(label,requirements);summary.append(details);showReviewSections(true);
rf.elements.report.focus({preventScroll:true});document.querySelector('#review-status').textContent='Loaded. Verify against original assignment from the issuing Knight.'}catch(e){document.querySelector('#review-status').textContent=e.message}};wire(rf,f=>judgmentReport(reviewAssignment,{...Object.fromEntries(['reviewer','report','evidence','reason','next','decision'].map(n=>[n,val(f,n)])),...Object.fromEntries(['original','objectives','duplicate'].map(n=>[n,f.elements[n].checked]))}));
function recordDraft(b){if(!['Recruit','Initiate','Squire'].includes(b.rank)||!b.character||!b.knight||!b.refs)throw Error('Enter character, Knight and ledger references.');const r=b.rank,m=b.mandatoryFavor,e=b.electiveFavor;if(![m,e].every(n=>Number.isSafeInteger(n)&&n>=0))throw Error('Favor must be nonnegative whole numbers.');if(r==='Recruit'&&(m||e||b.epic)||r!=='Squire'&&b.epic)throw Error('Invalid Favor for rank.');if(r!=='Recruit'&&m>UDLRankRules[r].mandatoryFavor)throw Error('Mandatory Favor exceeds baseline. Review ledger.');let time=false;if(r!=='Recruit'){if(!b.entry||!b.asof)throw Error('Enter rank entry and review dates.');const start=new Date(b.entry+'T00:00:00Z'),end=new Date(b.asof+'T00:00:00Z');if(!Number.isFinite(+start)||!Number.isFinite(+end)||end<start)throw Error('Invalid dates.');const target=new Date(start);if(r==='Initiate')target.setUTCDate(target.getUTCDate()+UDLRankRules[r].days);else{const day=target.getUTCDate();target.setUTCDate(1);target.setUTCMonth(target.getUTCMonth()+UDLRankRules[r].months);const last=new Date(Date.UTC(target.getUTCFullYear(),target.getUTCMonth()+1,0)).getUTCDate();target.setUTCDate(Math.min(day,last))}time=end>=target}const total=m+e+(b.epic?100:0);if(!Number.isSafeInteger(total))throw Error('Favor total too large.');const gates=r==='Recruit'?[]:[['Minimum duration',time],['Mandatory quests',b.mandatory&&m===UDLRankRules[r].mandatoryFavor],['Oath Favor',e>=UDLRankRules[r].electiveFavor],['Legacy',b.legacy],['Authorized approval',b.approval],...(r==='Squire'?[['Mentor',b.mentor&&!!b.mentorName],['Epic Quest',b.epic],['Order responsibilities',b.order],['Conduct',b.conduct],['Ceremony arranged',b.ceremony]]:[])];return ['**UDL RECORD OF ASCENSION**','Character / rank: '+b.character+' / '+r,'Recording Knight: '+b.knight,'Entry / review: '+b.entry+' / '+b.asof,'Mentor: '+b.mentorName,'Verified Favor: '+total+' (mandatory '+m+', Oaths '+e+', Epic '+(b.epic?100:0)+')',...gates.map(([n,ok])=>(ok?'[x] ':'[ ] ')+n),'Status: '+(r==='Recruit'?'Voluntary participation. No Favor.':gates.every(x=>x[1])?'Checklist complete. Confirm official decision.':'Outstanding requirements remain.'),'Ledger references / exceptions: '+b.refs,'Next steps: '+b.next,'Manual summary only. Original authorized records govern.'].join('\n')}
const rec=document.querySelector('#record-form');wire(rec,f=>promotionReport({...Object.fromEntries(['rank','character','knight','entry','asof','mentorName','refs','next'].map(n=>[n,val(f,n)])),...Object.fromEntries(['mandatoryFavor','electiveFavor'].map(n=>[n,Number(val(f,n))])),...Object.fromEntries(['epic','mandatory','legacy','mentor','order','conduct','approval','ceremony'].map(n=>[n,f.elements[n].checked]))}));
const recruitTemplates=[{"name":"Meet the Covenant","objectives":"Play alongside guild members and ask a Knight about UDL history, conduct and joining.","proof":"Knight or member testimony."},{"name":"Stand with the Guild","objectives":"Join an agreed PvP, defense or dungeon outing appropriate to your level.","proof":"Participant testimony or event reference."},{"name":"Aid a Guildmate","objectives":"Offer practical assistance to a guildmate with an agreed activity.","proof":"Recipient confirmation."}];document.querySelector('main').addEventListener('click',e=>{const b=e.target.closest('button');if(!b)return;if(b.dataset.prepared){if(!qs.some(q=>q.id===b.dataset.prepared)){alert('Quest catalog is not loaded. Try again.');return}f.elements.rank.value=b.dataset.rank;list();f.elements.quest.value=b.dataset.prepared;select();f.elements.title.value=''}else if(b.dataset.recruit!==undefined){const t=recruitTemplates[Number(b.dataset.recruit)];f.elements.rank.value='Recruit';list();f.elements.title.value=t.name;f.elements.objectives.value=t.objectives;f.elements.proof.value=t.proof}else return;f.elements.assignment.value='';invalidateCode();f.scrollIntoView({block:'start'})});document.querySelector('#templates').addEventListener('click',async e=>{if(!e.target.matches('[data-template-copy]'))return;const t=e.target.parentElement.querySelector('textarea');try{await navigator.clipboard.writeText(t.value)}catch{t.select()}});
// Generate drafts automatically once the assignment is complete.
let assignmentIdentity='';function autoAssignment(){const identity=JSON.stringify(['rank','quest','character','knight','title'].map(n=>val(f,n)));if(identity!==assignmentIdentity||!val(f,'assignment')){assignmentIdentity=identity;f.elements.assignment.value='UDL-'+(globalThis.crypto?.randomUUID?.()||Date.now().toString(36)+'-'+Math.random().toString(36).slice(2)).toUpperCase()}try{localStorage.setItem('udl-issuing-knight',val(f,'knight'))}catch{}const out=f.elements.output,copy=f.querySelector('[data-copy]'),status=f.querySelector('[data-status]');try{out.value=buildAssignment(f);copy.disabled=false;status.textContent='Assignment ready to copy.'}catch(e){invalidateCode();out.value='';copy.disabled=true;status.textContent='Enter recipient, Knight and select a quest (or complete custom activity).'}}try{f.elements.knight.value=localStorage.getItem('udl-issuing-knight')||''}catch{}f.addEventListener('input',autoAssignment);f.addEventListener('change',autoAssignment);document.querySelector('main').addEventListener('click',e=>{const b=e.target.closest('button');if(b&&(b.dataset.prepared||b.dataset.recruit!==undefined))autoAssignment()});autoAssignment();

// Automatic previews retain all existing validation gates.
function autoPreview(form,build){const update=()=>{const out=form.elements.output,b=form.querySelector('[data-copy]'),s=form.querySelector('[data-status]');try{if(!form.checkValidity())throw Error('Complete required fields.');out.value=build(form);b.disabled=false;s.textContent='Draft ready to copy.'}catch(e){out.value='';b.disabled=true;s.textContent=e.message}};form.addEventListener('input',update);form.addEventListener('change',update);return update}const reviewPreview=autoPreview(rf,f=>judgmentReport(reviewAssignment,{...Object.fromEntries(['reviewer','report','evidence','reason','next','decision'].map(n=>[n,val(f,n)])),...Object.fromEntries(['original','objectives','duplicate'].map(n=>[n,f.elements[n].checked]))}));const recordPreview=autoPreview(rec,f=>promotionReport({...Object.fromEntries(['rank','character','knight','entry','asof','mentorName','refs','next'].map(n=>[n,val(f,n)])),...Object.fromEntries(['mandatoryFavor','electiveFavor'].map(n=>[n,Number(val(f,n))])),...Object.fromEntries(['epic','mandatory','legacy','mentor','order','conduct','approval','ceremony'].map(n=>[n,f.elements[n].checked]))}));rc.addEventListener('input',()=>{try{UDLAssignment.decode(rc.value.trim());document.querySelector('#review-load').click();rf.elements.reviewer.value=val(f,'knight');reviewPreview()}catch{}});rec.addEventListener('focusin',()=>{if(!val(rec,'knight')){rec.elements.knight.value=val(f,'knight');recordPreview()}});

document.querySelector('#copy-package').onclick=async()=>{autoAssignment();if(!f.elements.output.value)return;const value=f.elements.output.value+'\n\n'+document.querySelector('#generated-code').value;try{await navigator.clipboard.writeText(value);f.querySelector('[data-status]').textContent='Package copied. Send it privately to the assigned member.'}catch{const t=document.querySelector('#package-text');t.value=value;t.hidden=false;t.select()}};
const recordStrings=['rank','character','knight','entry','asof','mentorName','refs','next'],recordNumbers=['mandatoryFavor','electiveFavor'],recordFlags=['epic','mandatory','legacy','mentor','order','conduct','approval','ceremony'];function recordValues(){return {...Object.fromEntries(recordStrings.map(n=>[n,val(rec,n)])),...Object.fromEntries(recordNumbers.map(n=>[n,Number(val(rec,n))])),...Object.fromEntries(recordFlags.map(n=>[n,rec.elements[n].checked]))}}function decodeRecord(s){if(typeof s!=='string'||!s.startsWith('UDLR1:')||s.length>500000)throw Error('Invalid record code.');const b=UDLExchange.decode('UDLR1',s);if(!b||recordStrings.some(n=>typeof b[n]!=='string'||b[n].length>12000)||recordNumbers.some(n=>!Number.isSafeInteger(b[n]))||recordFlags.some(n=>typeof b[n]!=='boolean'))throw Error('Invalid record fields.');recordDraft(b);return b}document.querySelector('#record-export').onclick=async()=>{const status=document.querySelector('#record-transfer-status');try{const b=recordValues();recordDraft(b);const code=UDLExchange.encode('UDLR1',b);decodeRecord(code);document.querySelector('#record-transfer').value=code;try{await navigator.clipboard.writeText(code);status.textContent='Record code copied.'}catch{document.querySelector('#record-transfer').select();status.textContent='Select and copy the record code.'}}catch(e){status.textContent=e.message}};document.querySelector('#record-import').onclick=()=>{autosaveNow();loadedKey=null;autoStatus('Imported record: save explicitly after verification.');const status=document.querySelector('#record-transfer-status');try{const b=decodeRecord(document.querySelector('#record-transfer').value.trim());for(const n of [...recordStrings,...recordNumbers])rec.elements[n].value=b[n];for(const n of recordFlags)rec.elements[n].checked=false;rec.elements.asof.value=new Date().toISOString().slice(0,10);rec.elements.knight.value=val(f,'knight')||b.knight;recordPreview();renderReadiness();status.textContent='Imported unverified summary. Check ledger balances and reconfirm all promotion checks, including Epic approval.'}catch(e){status.textContent=e.message}};

function nextQuest(a,decision,quests,stages){if(!a)return '';if(decision!=='Recommend approval')return 'Complete or resolve current assignment: '+a.quest;const mandatory=quests.filter(q=>q.rank===a.rank&&q.type==='Mandatory'&&!q.pool&&!q.finalStep);const sequence=(stages[a.rank]||[]).flatMap(stage=>stage[1]).map(i=>mandatory[i-1]).filter(Boolean);const index=sequence.findIndex(q=>a.quest.startsWith(q.id+' '));if(index<0)return 'Review remaining progression requirements with the Knight or Mentor.';return sequence[index+1]?.name||'Review remaining Sworn Oaths, Legacy and promotion requirements.';}
let lastRecommendation='';function recommendNext(force=false){if(!reviewAssignment)return;const field=rf.elements.next;let suggestion=nextQuest(reviewAssignment,val(rf,'decision'),qs,progressionStages);if(history&&historyVerified&&history.character===reviewAssignment.character&&history.rank===reviewAssignment.rank&&val(rf,'decision')==='Recommend approval'){const done=historyTotals(history,qs).mandatory;const mandatory=qs.filter(q=>q.rank===history.rank&&q.type==='Mandatory'&&!q.pool&&!q.finalStep);const next=(progressionStages[history.rank]||[]).flatMap(s=>s[1]).map(i=>mandatory[i-1]).find(q=>q&&!done.has(q.id)&&!reviewAssignment.quest.startsWith(q.id+' '));suggestion=next?.name||'Review remaining Sworn Oaths, Legacy and promotion requirements.';}if(force||!field.value.trim()||field.value===lastRecommendation){field.value=suggestion;lastRecommendation=suggestion}reviewPreview()}document.querySelector('#review-load').addEventListener('click',()=>{lastRecommendation='';recommendNext(true)});rf.elements.decision.addEventListener('change',()=>recommendNext(true));

function eligibleNext(a,b,quests){if(!a||b.decision!=='Recommend approval'||!b.original||!b.objectives||!b.duplicate||!b.reviewer||!b.report||!b.evidence||!b.reason)return null;return quests.find(q=>q.rank===a.rank&&(q.name===b.next||q.id===b.next||q.id+' '+q.name===b.next)&&!a.quest.startsWith(q.id+' '))||null}
const nextButton=document.querySelector('#prepare-next'),nextStatus=document.querySelector('#next-status');function nextCandidate(){return eligibleNext(reviewAssignment,{...Object.fromEntries(['reviewer','report','evidence','reason','next','decision'].map(n=>[n,val(rf,n)])),...Object.fromEntries(['original','objectives','duplicate'].map(n=>[n,rf.elements[n].checked]))},qs)}function updateNextButton(){const q=nextCandidate();nextButton.disabled=!q||!rf.checkValidity();nextStatus.textContent=nextButton.disabled?'Complete a valid approval recommendation and select a matching next quest.':'Ready: '+q.name+'. Confirm the ledger before issuing.'}rf.addEventListener('input',updateNextButton);rf.addEventListener('change',updateNextButton);rc.addEventListener('input',updateNextButton);document.querySelector('#review-load').addEventListener('click',updateNextButton);nextButton.onclick=()=>{const q=nextCandidate();if(!q||!rf.checkValidity())return;f.elements.rank.value=reviewAssignment.rank;list();f.elements.quest.value=q.id;select();f.elements.character.value=reviewAssignment.character;refreshRecipients();f.elements.knight.value=val(rf,'reviewer');f.elements.title.value='';f.elements.deadline.value='';f.elements.assignment.value='';autoAssignment();f.scrollIntoView({block:'start'});nextStatus.textContent='Next assignment prepared. Review and copy it when authorized.'};updateNextButton();

function councilCompletionEntry(quest, assignment, decision) {
  if (decision.confirmed !== true) throw Error('Confirm final Inner Council authorization and the ledger reference.');
  const councilMember = typeof decision.councilMember === 'string' ? decision.councilMember.trim() : '';
  const ref = typeof decision.ref === 'string' ? decision.ref.trim() : '';
  if (!councilMember || councilMember.length > 200 || !ref || ref.length > 4000) {
    throw Error('Enter the authorizing Inner Council member and official judgment reference.');
  }
  return {quest, id: assignment, ref, councilMember};
}

function historyTotals(history, quests) {
  if (!history || !['Initiate', 'Squire'].includes(history.rank) ||
      typeof history.character !== 'string' || !history.character.trim() ||
      !Array.isArray(history.entries) || history.entries.length > 1000) throw Error('Invalid history.');
  const ids = new Set(), mandatory = new Set(), pathQuests = new Set(), refs = new Map();
  let m = 0, e = 0, campaign = 0, epic = false;
  for (const entry of history.entries) {
    if (!entry || typeof entry.id !== 'string' || !entry.id.trim() ||
        typeof entry.ref !== 'string' || !entry.ref.trim() ||
        ids.has(entry.id.trim().toLowerCase())) throw Error('Duplicate or invalid assignment.');
    ids.add(entry.id.trim().toLowerCase());
    if (entry.councilMember !== undefined &&
        (typeof entry.councilMember !== 'string' || !entry.councilMember.trim() ||
         entry.councilMember.length > 200 || entry.ref.length > 4000 || entry.pathCredit !== undefined)) {
      throw Error('Invalid Inner Council completion provenance.');
    }
    const quest = quests.find(q => q.id === entry.quest && q.rank === history.rank);
    if (!quest) throw Error('Unknown quest or wrong rank.');
    const referenceKey = JSON.stringify([quest.id, entry.ref.trim().toLowerCase()]);
    const previousPathCredit = refs.get(referenceKey);
    if (entry.pathCredit !== undefined) {
      UDLPromotionCredit.validateEntry(entry, quest);
      if (pathQuests.has(quest.id) || previousPathCredit !== undefined) {
        throw Error('Quest credit already recorded. Reconcile duplicate Favor against the ledger.');
      }
      pathQuests.add(quest.id);
    } else if (previousPathCredit) {
      throw Error('Ledger reference already recorded through a Path credit.');
    }
    refs.set(referenceKey, entry.pathCredit !== undefined);
    if (quest.type === 'Mandatory') {
      if (mandatory.has(quest.id)) throw Error('Mandatory quest already recorded.');
      mandatory.add(quest.id);
      m += entry.pathCredit !== undefined ? entry.pathCredit.favor : quest.favor;
    } else if (quest.type === 'Epic') {
      if (epic) throw Error('Epic Quest already recorded.');
      epic = true;
    } else if (quest.type === 'Elective') e += quest.favor;
    else if (quest.type === 'Campaign') campaign += quest.favor;
    else throw Error('Unsupported quest category.');
  }
  return {m, e, epic, mandatory, campaign};
}
let history=null,historyVerified=false;const he=id=>document.querySelector('#history-'+id);function historyRender(){if(!history)return;const t=historyTotals(history,qs);he('quest').innerHTML=qs.filter(q=>q.rank===history.rank).map(q=>'<option value="'+esc(q.id)+'">'+esc(q.name)+'</option>').join('');he('summary').textContent=[history.character+' / '+history.rank,'Mandatory Favor: '+t.m,'Oath Favor: '+t.e,'Campaign Favor (separate): '+t.campaign,'Epic Favor: '+(t.epic?100:0),...history.entries.map(x=>x.quest+' | '+x.id+' | '+x.ref+(x.pathCredit?' | Path: '+x.pathCredit.pathReference+' | Judgment: '+x.pathCredit.deedReference+' | '+x.pathCredit.reviewer+' | '+x.pathCredit.recordedAt:x.councilMember?' | Inner Council: '+x.councilMember:''))].join('\n');he('confirm').checked=false;recordPreview();renderReadiness();if(reviewAssignment){recommendNext(true);updateNextButton()}}function historyAction(fn){try{fn()}catch(e){he('status').textContent=e.message}}he('start').onclick=()=>historyAction(()=>{if(history&&!confirm('Replace current history? Copy it first if needed.'))return;const candidate={character:he('character').value.trim(),rank:he('rank').value,entries:[]};historyTotals(candidate,qs);history=candidate;historyVerified=true;historyRender();he('status').textContent='New empty history.'});he('load').onclick=()=>historyAction(()=>{const code=he('code').value.trim();if(!code.startsWith('UDLH1:')||code.length>500000)throw Error('Invalid history code.');const candidate=UDLExchange.decode('UDLH1',code);historyTotals(candidate,qs);history=candidate;historyVerified=false;he('character').value=history.character;he('rank').value=history.rank;historyRender();he('status').textContent='Imported unverified history. Verify all entries against the ledger before transferring totals.'});he('copy').onclick=async()=>{try{historyTotals(history,qs);const code=UDLExchange.encode('UDLH1',history);if(code.length>500000)throw Error('History too long.');he('code').value=code;try{await navigator.clipboard.writeText(code);he('status').textContent='History copied.'}catch{he('code').select()}}catch(e){he('status').textContent=e.message}};he('add').onclick=()=>historyAction(()=>{if(!history)throw Error('Load member history first.');const entry=councilCompletionEntry(he('quest').value,he('id').value.trim(),{councilMember:he('council').value,ref:he('ref').value,confirmed:he('confirm').checked});const candidate={...history,entries:[...history.entries,entry]};historyTotals(candidate,qs);history=candidate;historyVerified=false;historyRender();he('id').value='';he('ref').value='';he('council').value='';he('status').textContent='Completion recorded in draft history.';autosaveNow()});he('totals').onclick=()=>historyAction(()=>{if(!history||!confirm('Verify every entry against the ledger. Replace current member record totals with this history?'))return;const t=historyTotals(history,qs);if(val(rec,'character')!==history.character||val(rec,'rank')!==history.rank)throw Error('Set member record to matching character and rank first.');historyVerified=true;rec.elements.mandatoryFavor.value=t.m;rec.elements.electiveFavor.value=t.e;rec.elements.epic.checked=t.epic;for(const n of recordFlags.filter(n=>n!=='epic'))rec.elements[n].checked=false;recordPreview();renderReadiness();autosaveNow();he('status').textContent='Totals transferred. Reconfirm promotion requirements.';if(reviewAssignment){recommendNext(true);updateNextButton()}});

for (const name of ['character', 'rank', 'quest', 'id', 'council', 'ref']) {
  he(name).addEventListener('input', () => { he('confirm').checked = false; });
}

function reviewedCompletion(a,b,history,quests){if(!a||!history||history.character!==a.character||history.rank!==a.rank)throw Error('Load matching member history.');judgmentReport(a,b);if(b.decision!=='Recommend approval')throw Error('Approval recommendation required.');const q=quests.find(q=>q.rank===a.rank&&a.quest===q.id+' '+q.name);if(!q||q.favor!==a.favor)throw Error('Custom or adjusted award requires manual ledger handling.');const candidate={...history,entries:[...history.entries,councilCompletionEntry(q.id,a.assignment,b)]};historyTotals(candidate,quests);return candidate}
const awardRef=document.querySelector('#award-ref'),awardCouncil=document.querySelector('#award-council'),awardConfirm=document.querySelector('#award-confirm'),awardStatus=document.querySelector('#award-status'),reviewHistoryConfirm=document.querySelector('#review-history-confirm'),reviewHistorySummary=document.querySelector('#review-history-summary');let reviewHistorySnapshot=null;
function matchingReviewItem(){return reviewAssignment&&directory.find(x=>x.record.character===reviewAssignment.character&&x.record.rank===reviewAssignment.rank)}
function reviewHistoryState(){const item=matchingReviewItem();if(!item||!item.history)throw Error('Save the matching member and initialize their history first.');const t=historyTotals(item.history,qs);return {item,t,snapshot:JSON.stringify(item.history)}}
function showReviewHistory(){reviewHistoryConfirm.checked=false;reviewHistorySnapshot=null;awardConfirm.checked=false;try{const {item,t}=reviewHistoryState();reviewHistorySummary.textContent=item.record.character+' / '+item.record.rank+': '+(t.m+t.e+(t.epic?100:0))+' Favor; '+item.history.entries.length+' recorded completions.\n'+item.history.entries.map(x=>x.quest+' | '+x.id+' | '+x.ref).join('\n');reviewHistoryConfirm.disabled=false}catch(e){reviewHistorySummary.textContent=e.message;reviewHistoryConfirm.disabled=true}}
function resetAward(){awardRef.value='';awardCouncil.value='';awardConfirm.checked=false;awardStatus.textContent='';showReviewHistory()}
rc.addEventListener('input',resetAward);document.querySelector('#review-load').addEventListener('click',resetAward);
reviewHistoryConfirm.addEventListener('change',()=>{awardConfirm.checked=false;reviewHistorySnapshot=null;try{if(reviewHistoryConfirm.checked)reviewHistorySnapshot=reviewHistoryState().snapshot}catch(e){reviewHistoryConfirm.checked=false;awardStatus.textContent=e.message}});
for (const field of [rf, awardRef, awardCouncil]) {
  field.addEventListener('input', () => { awardConfirm.checked = false; awardStatus.textContent = ''; });
}
document.querySelector('#award-record').onclick=()=>{try{autosaveNow();const {item,snapshot}=reviewHistoryState();if(!reviewHistoryConfirm.checked||reviewHistorySnapshot!==snapshot)throw Error('Verify the matching history shown above against the ledger first.');const b={...Object.fromEntries(['reviewer','report','evidence','reason','next','decision'].map(n=>[n,val(rf,n)])),...Object.fromEntries(['original','objectives','duplicate'].map(n=>[n,rf.elements[n].checked])),confirmed:awardConfirm.checked,councilMember:awardCouncil.value,ref:awardRef.value};const candidate=reviewedCompletion(reviewAssignment,b,item.history,qs);closeRecordedAssignment(reviewAssignment,candidate);if(loadedKey===directoryKey(item.record)){history=candidate;historyVerified=true;historyRender();const t=historyTotals(candidate,qs);rec.elements.mandatoryFavor.value=t.m;rec.elements.electiveFavor.value=t.e;rec.elements.epic.checked=t.epic;for(const n of recordFlags.filter(n=>n!=='epic'))rec.elements[n].checked=false;recordPreview();renderReadiness()}showReviewHistory();const t=historyTotals(candidate,qs);awardStatus.textContent='Recorded locally. Total Favor: '+(t.m+t.e+(t.epic?100:0))+'. Copy a directory backup to retain it.'}catch(e){awardStatus.textContent=e.message}};


function directoryKey(b){return JSON.stringify([b.character.trim().toLowerCase(),b.rank])}function validatePromotionAudit(item){const p=item.promotion;if(p===undefined)return;if(p&&p.from==='Recruit'&&p.to==='Initiate'&&item.record.rank==='Initiate'&&p.date===item.record.entry&&['knight','ref'].every(k=>typeof p[k]==='string'&&p[k].trim()&&p[k].length<=12000))return;if(!p||p.from!=='Initiate'||p.to!=='Squire'||item.record.rank!=='Squire'||p.date!==item.record.entry||['knight','ref','mentor','officer','officerRef'].some(k=>typeof p[k]!=='string'||!p[k].trim()||p[k].length>12000))throw Error('Invalid promotion audit record.');}
function validateMentorHistory(item){const a=item.mentorHistory;if(a===undefined)return;if(item.record.rank!=='Squire'||!Array.isArray(a)||a.length>500)throw Error('Invalid Mentor history.');let previous=item.promotion?.mentor||'',date=item.record.entry;for(const x of a){if(!x||['previous','mentor','officer','ref','date'].some(k=>typeof x[k]!=='string'||x[k].length>12000)||!x.mentor.trim()||!x.officer.trim()||!x.ref.trim()||x.previous!==previous||x.mentor===previous||!/^\d{4}-\d{2}-\d{2}$/.test(x.date)||!Number.isFinite(Date.parse(x.date))||new Date(x.date).toISOString().slice(0,10)!==x.date||x.date<date)throw Error('Invalid Mentor assignment history.');previous=x.mentor;date=x.date;}if(previous&&item.record.mentorName!==previous)throw Error('Mentor must match documented Inner Council assignment.');}
function prepareMentorChange(items,key,d){const item=items.find(x=>directoryKey(x.record)===key);if(!item||item.record.rank!=='Squire'||item.knighthood)throw Error('Select a current Squire record.');if(!d||d.confirmed!==true||['mentor','officer','ref','date'].some(k=>typeof d[k]!=='string'||!d[k].trim()))throw Error('Document Inner Council assignment authorization.');const a=item.mentorHistory||[],previous=a.length?a[a.length-1].mentor:item.promotion?.mentor||'';const next={...item,record:{...item.record,mentorName:d.mentor.trim(),mentor:false,approval:false},mentorHistory:[...a,{previous,mentor:d.mentor.trim(),officer:d.officer.trim(),ref:d.ref.trim(),date:d.date}]};validateMentorHistory(next);return items.map(x=>x===item?next:x);}
function validateMentorReviews(item){const a=item.mentorReviews;if(a===undefined)return;if(item.record.rank!=='Squire'||!Array.isArray(a)||a.length>500)throw Error('Invalid mentorship reviews.');for(const x of a){if(!x||!['Weekly review','Monthly plan','Epic Quest supervision','Final evaluation'].includes(x.type)||['mentor','date','ref','notes'].some(k=>typeof x[k]!=='string'||!x[k].trim()||x[k].length>12000)||!/^\d{4}-\d{2}-\d{2}$/.test(x.date)||!Number.isFinite(Date.parse(x.date))||new Date(x.date).toISOString().slice(0,10)!==x.date||x.date<item.record.entry)throw Error('Invalid mentorship review.');}}
function prepareMentorReview(items,key,d){const item=items.find(x=>directoryKey(x.record)===key);if(!item||item.record.rank!=='Squire'||item.knighthood)throw Error('Select a current Squire record.');const mentor=item.mentorHistory?.at(-1)?.mentor||item.promotion?.mentor;if(!mentor||mentor!==item.record.mentorName||d.mentor!==mentor||d.confirmed!==true)throw Error('Document review by the assigned Knight Mentor.');const next={...item,mentorReviews:[...(item.mentorReviews||[]),{type:d.type,mentor:d.mentor,date:d.date,ref:d.ref,notes:d.notes}]};validateMentorReviews(next);return items.map(x=>x===item?next:x);}
function validateDirectory(items,quests){if(!Array.isArray(items)||items.length>500)throw Error('Invalid directory.');const seen=new Set(),owners=new Map();function claim(id,key){const normalized=id.trim().toLowerCase();if(owners.has(normalized)&&owners.get(normalized)!==key)throw Error('Assignment identifier belongs to another member or rank.');owners.set(normalized,key)}for(const item of items){if(!item||!item.record)throw Error('Invalid member.');const b=decodeRecord(UDLExchange.encode('UDLR1',item.record));validatePromotionAudit(item);validateMentorHistory(item);validateMentorReviews(item);if(item.promotion?.to==='Squire'&&!item.mentorHistory&&b.mentorName!==item.promotion.mentor)throw Error('Mentor must match documented Inner Council assignment.');if(item.knighthood!==undefined){const k=item.knighthood;if(!k||b.rank!=='Squire'||k.from!=='Squire'||k.to!=='Knight'||['date','knight','ref','ceremonyRef'].some(n=>typeof k[n]!=='string'||!k[n].trim()||k[n].length>12000)||!/^\d{4}-\d{2}-\d{2}$/.test(k.date)||!Number.isFinite(Date.parse(k.date))||new Date(k.date).toISOString().slice(0,10)!==k.date||k.date<b.entry)throw Error('Invalid Knighthood audit record.');}const key=directoryKey(b);if(seen.has(key))throw Error('Duplicate member and rank.');seen.add(key);for(const row of validateAssignments(item)){const a=UDLAssignment.decode(row.code);claim(a.assignment,key);const entry=item.history?.entries?.find(e=>e.id.trim().toLowerCase()===a.assignment.trim().toLowerCase());if(row.status==='Authorized completion'&&!entry)throw Error('Authorized assignment lacks matching completion history.');if(entry){const q=quests.find(q=>q.id===entry.quest&&q.rank===a.rank);if(!q||a.quest!==q.id+' '+q.name||a.favor!==q.favor)throw Error('Assignment contradicts completion history.');if(row.status==='Cancelled')throw Error('Cancelled assignment cannot have a completion record.')}}if(item.history!==null){historyTotals(item.history,quests);for(const entry of item.history.entries)claim(entry.id,key);if(item.history.character!==b.character||item.history.rank!==b.rank)throw Error('History does not match member.')}}return items}
const de=id=>document.querySelector('#directory-'+id),directoryStorage='udl-member-directory-v1';let directory=[];function directoryStatus(s){de('status').textContent=s}function selectedDirectoryKey(){const i=de('select').value;return i!==''&&directory[Number(i)]?directoryKey(directory[Number(i)].record):null}function renderPromotionAudit(){const out=document.querySelector('#promotion-audit-output');if(!out)return;const item=directory.find(x=>directoryKey(x.record)===selectedDirectoryKey());const rows=[];if(item){const p=item.promotion;if(p){const fields=[['Date',p.date],['Recording Knight',p.knight],['Official reference',p.ref]];if(p.from==='Initiate')fields.push(['Original Knight Mentor',p.mentor],['Assigning Inner Council member',p.officer],['Assignment reference',p.officerRef]);rows.push({name:p.from+' > '+p.to,date:p.date,fields});}for(const x of item.mentorHistory||[])rows.push({name:'Mentor assignment change',date:x.date,fields:[['Date',x.date],['Previous Mentor',x.previous||'Unrecorded'],['New Mentor',x.mentor],['Inner Council member',x.officer],['Reference',x.ref]]});for(const x of item.mentorReviews||[])rows.push({name:x.type,date:x.date,fields:[['Date',x.date],['Mentor',x.mentor],['Reference',x.ref],['Notes',x.notes]]});const k=item.knighthood;if(k)rows.push({name:'Squire > Knight',date:k.date,fields:[['Date',k.date],['Recording Knight',k.knight],['Promotion reference',k.ref],['Ceremony reference',k.ceremonyRef]]});}rows.sort((a,b)=>a.date.localeCompare(b.date));renderAdminRecords(out,rows,item?'No structured promotion audit for selected record.':'Select a member in the directory.');}
function directoryRender(key=selectedDirectoryKey()){refreshRecipients();de('select').innerHTML='<option value="">Select member</option>'+directory.map((x,i)=>'<option value="'+i+'">'+esc(x.record.character+' / '+x.record.rank)+'</option>').join('');const index=key===null?-1:directory.findIndex(x=>directoryKey(x.record)===key);de('select').value=index<0?'':String(index);renderPromotionAudit();renderKnightDirectory();renderMentorshipDashboard()}
function closedRank(item, items) {
  if (!item) return false;
  if (item.knighthood) return true;
  const nextRank = {Recruit: 'Initiate', Initiate: 'Squire'}[item.record.rank];
  if (!nextRank) return false;
  const nextKey = directoryKey({...item.record, rank: nextRank});
  return items.some(candidate => directoryKey(candidate.record) === nextKey);
}
function directoryCommit(items, restoring = false) {
  validateDirectory(items, qs);
  if (!restoring) {
    const incoming = new Map(items.map(item => [directoryKey(item.record), item]));
    for (const saved of directory) {
      const replacement = incoming.get(directoryKey(saved.record));
      if (replacement && replacement !== saved && closedRank(saved, directory) &&
          JSON.stringify(replacement) !== JSON.stringify(saved)) {
        throw Error('Finalized rank history is read-only.');
      }
    }
  }
  const raw = localStorage.getItem(directoryStorage);
  if (JSON.stringify(raw === null ? [] : JSON.parse(raw)) !== JSON.stringify(directory)) {
    throw Error('Directory changed elsewhere. Reload before saving.');
  }
  const key = selectedDirectoryKey();
  localStorage.setItem(directoryStorage, JSON.stringify(items));
  directory = items;
  directoryRender(key);
  dashboardRender();
  recordPreview();
  renderReadiness();
}
function directoryAction(fn){try{fn()}catch(e){directoryStatus(e.message)}}function selectedMember(){const s=de('select').value;if(s===''||!directory[Number(s)])throw Error('Select a member.');return directory[Number(s)]}function loadDirectoryMember(item) {
  const key = directoryKey(item.record);
  autosaveNow();
  item = directory.find(x => directoryKey(x.record) === key) || item;
  const archived = closedRank(item, directory);
  loadedKey = key;
  autoStatus(archived ? 'Finalized rank history is read-only.' : 'Automatic saving enabled for ' + item.record.character);
  const b = item.record;
  for (const n of [...recordStrings, ...recordNumbers]) rec.elements[n].value = b[n];
  for (const n of recordFlags) rec.elements[n].checked = archived && b[n];
  if (!archived) {
    rec.elements.asof.value = new Date().toISOString().slice(0, 10);
    rec.elements.knight.value = val(f, 'knight') || b.knight;
  }
  history = item.history ? JSON.parse(JSON.stringify(item.history)) : null;
  historyVerified = false;
  he('character').value = b.character;
  he('rank').value = b.rank;
  he('code').value = '';
  he('confirm').checked = false;
  he('id').value = '';
  he('ref').value = '';
  he('council').value = '';
  he('summary').textContent = 'No history saved.';
  he('quest').innerHTML = '';
  if (history) historyRender();
  recordPreview();
  renderReadiness();
  directoryStatus(archived ? 'Loaded finalized rank history for review.'
    : 'Loaded local copy. Verify history and balances. Reconfirm promotion checks.');
}
de('load').onclick=()=>directoryAction(()=>loadDirectoryMember(selectedMember()));de('save').onclick=()=>directoryAction(()=>{const b=recordValues();recordDraft(b);const matching=history&&history.character===b.character&&history.rank===b.rank;const key=directoryKey(b),old=directory.find(x=>directoryKey(x.record)===key);if(closedRank(old,directory))throw Error('Finalized rank history is read-only.');if(old&&!confirm('Replace saved copy for '+b.character+' / '+b.rank+'?'))return;const item={...old,record:b,history:matching?history:old?.history||null,assignments:old?.assignments||[]};directoryCommit([...directory.filter(x=>directoryKey(x.record)!==key),item]);de('select').value=String(directory.length-1);loadedKey=directoryKey(b);autoStatus('Automatic saving enabled for '+b.character);dashboardRender();directoryStatus('Saved on this device. Copy a backup regularly.')});de('delete').onclick=()=>directoryAction(()=>{const item=selectedMember();if(confirm('Remove local copy of '+item.record.character+'?')){directoryCommit(directory.filter(x=>x!==item));if(loadedKey===directoryKey(item.record)){loadedKey=null;clearTimeout(saveTimer);autoStatus('Local member removed.')}directoryStatus('Local member copy removed.')}});de('assign').onclick=()=>directoryAction(()=>{if(openMemberAssignment(selectedMember()))directoryStatus('Recipient prepared. Select the next quest after checking the ledger.')});de('export').onclick=async()=>{try{validateDirectory(directory,qs);const code=UDLExchange.encode('UDLD1',directory);de('backup').value=code;try{await navigator.clipboard.writeText(code);directoryStatus('Backup copied.')}catch{de('backup').select()}}catch(e){directoryStatus(e.message)}};de('import').onclick=()=>directoryAction(()=>{const code=de('backup').value.trim();if(!code.startsWith('UDLD1:')||code.length>5000000)throw Error('Invalid directory backup.');const items=validateDirectory(UDLExchange.decode('UDLD1',code),qs);if(confirm('Replace entire local directory with '+items.length+' records? A recovery copy of the current directory will be retained in this browser.')){const recovery=UDLExchange.encode('UDLD1',directory);localStorage.setItem(directoryStorage+'-recovery',recovery);historyVerified=false;history=null;he('confirm').checked=false;he('summary').textContent='Load restored member history.';directoryCommit(items,true);loadedKey=null;clearTimeout(saveTimer);autoStatus('Load a restored member before editing.');directoryStatus('Backup restored. All records require ledger verification.')}});de('recover').onclick=()=>directoryAction(()=>{const code=localStorage.getItem(directoryStorage+'-recovery');if(!code)throw Error('No previous directory recovery copy is available.');validateDirectory(UDLExchange.decode('UDLD1',code),qs);de('backup').value=code;directoryStatus('Previous directory loaded into backup field. Review and select Restore directory backup to replace current records.');});function loadDirectoryStorage(){try{const raw=localStorage.getItem(directoryStorage);const key=selectedDirectoryKey();directory=raw?validateDirectory(JSON.parse(raw),qs):[];directoryRender(key);dashboardRender()}catch(e){directoryStatus('Saved directory unavailable: '+e.message)}}

function favorReconciliation(item,quests){const b=item.record;if(!item.history)return {state:'unavailable',message:'Quest history unavailable. Reconcile recorded Favor against the official ledger.'};const t=historyTotals(item.history,quests);const differences=[['mandatory',b.mandatoryFavor-t.m],['elective',b.electiveFavor-t.e],['Epic',(b.epic?100:0)-(t.epic?100:0)]].filter(x=>x[1]!==0);return differences.length?{state:'mismatch',message:'Favor discrepancy (record minus history): '+differences.map(([n,v])=>n+' '+(v>0?'+':'')+v).join(', ')+'. Verify ledger and approved exceptions before promotion review.'}:{state:'matched',message:'Recorded Favor matches local quest history. Independent ledger verification still required.'}}function dashboardData(item,quests,stages){const b=item.record;const t=item.history?historyTotals(item.history,quests):null;const mandatory=quests.filter(q=>q.rank===b.rank&&q.type==='Mandatory'&&!q.pool&&!q.finalStep);const sequence=(stages[b.rank]||[]).flatMap(s=>s[1].map(i=>({stage:s[0],q:mandatory[i-1]}))).filter(x=>x.q);const active=new Set((item.assignments||[]).filter(isOpen).map(x=>UDLAssignment.decode(x.code).quest));const first=sequence.find(x=>!t?.mandatory.has(x.q.id));const next=first&&!active.has(first.q.id+' '+first.q.name)?first:undefined;const open=(item.assignments||[]).filter(isOpen).map(x=>({status:x.status,quest:UDLAssignment.decode(x.code).quest}));return {sequence,next,first,open,total:b.mandatoryFavor+b.electiveFavor+(b.epic?100:0),target:UDLRankRules[b.rank].totalFavor,done:t?.mandatory.size??null}}
function dashboardGuidance(d,b){const names=d.open.map(x=>x.quest.replace(/^UDL-[A-Z]+-\d+\s+/,'')+' ('+x.status+')');const actions={'Assigned':'Await member progress report','In progress':'Monitor progress and offer assistance','Awaiting review':'Review member report and evidence','Additional work required':'Await revised progress report'};return [['Current assignment',names.join(', ')||'No active assignments'],['Current stage',d.first?.stage||'Review remaining requirements'],['Next action',d.open.length?d.open.map(x=>actions[x.status]||'Review assignment').filter((x,i,a)=>a.indexOf(x)===i).join(', '):d.next?'Prepare '+d.next.q.name:'Review remaining requirements'],...(b.next?[['Knight notes',b.next]]:[])];}
function dashboardSacredOrder(item){
 if(item.record.rank!=='Squire')return '';
 const standings=UDLCatalog.squireOrderStandings(item.history,qs);
 const title=standings.title||(standings.leaders.length?'Pending - tied between '+standings.leaders.join(' and '):'Pending - no Order quests recorded');
 const counts=[...standings.counts].map(([order,count])=>`<li>${esc(order)} - ${count}</li>`).join('');
 return `<section class="codex-note"><h4>Sacred Order title</h4><p>${esc(title)}</p>
  <details><summary>Completed Order quests</summary><ul>${counts}</ul></details></section>`;
}
let mentorDraftKey=null;
const da=id=>document.querySelector('#dash-'+id);function dashboardRender(){const s=de('select').value;da('member').innerHTML='<option value="">Select saved member</option>'+directory.map((x,i)=>'<option value="'+i+'">'+esc(x.record.character+' / '+x.record.rank)+'</option>').join('');da('member').value=s;renderMemberWorkspace(s===''?null:directory[Number(s)]);da('prepare').disabled=true;da('summary').textContent='';da('checklist').textContent='';if(s===''||!directory[Number(s)]){da('status').textContent='Select a saved member or create a member record.';document.querySelector('#active-list').textContent='Select a member.';document.querySelector('#active-select').innerHTML='';syncActiveStatus();return}const item=directory[Number(s)],b=item.record,d=dashboardData(item,qs,progressionStages);da('status').textContent='Saved snapshot. Verify against the ledger. '+favorReconciliation(item,qs).message;const lines=[b.character+' / '+b.rank,'Rank entry: '+b.entry,'Mentor: '+(b.mentorName||'Not recorded'),'Recorded Favor: '+d.total+' / '+d.target,'Mandatory quests recorded: '+(d.done===null?'History unavailable':d.done+' / '+d.sequence.length),'Current assignment / next steps: '+(b.next||'Not recorded'),'Suggested stage: '+(d.next?.stage||'Review remaining requirements'),'Suggested quest: '+(d.next?.q.name||'Review remaining requirements'),'Promotion: review all time, Favor, Legacy and approval requirements in member record.'];da('summary').innerHTML='<div class="member-identity"><strong>'+esc(b.character)+'</strong><span>'+esc(b.rank)+'</span></div><div class="codex-metrics">'+[['Recorded Favor',d.total+' / '+d.target],['Mandatory quests',d.done===null?'History unavailable':d.done+' / '+d.sequence.length],['Rank entry',b.entry],['Mentor',b.mentorName||'Not recorded']].map(([k,v])=>'<div><small>'+esc(k)+'</small><strong>'+esc(v)+'</strong></div>').join('')+'</div><div class="codex-next">'+dashboardGuidance(d,b).map(([k,v])=>'<div><small>'+esc(k)+'</small><strong>'+esc(v)+'</strong></div>').join('')+'</div>'+dashboardSacredOrder(item)+'<p class="codex-note">'+esc(lines[8])+'</p>';const done=item.history?historyTotals(item.history,qs).mandatory:null;da('checklist').innerHTML=d.sequence.map(x=>'<p>'+esc((done?.has(x.q.id)?'Recorded: ':done?'Outstanding: ':'Unknown: ')+x.q.name)+'</p>').join('');da('prepare').disabled=!d.next||!item.history;activeRender(); }da('member').onchange=()=>{de('select').value=da('member').value;if(de('select').value!=='')directoryAction(()=>loadDirectoryMember(selectedMember()));dashboardRender()};de('select').addEventListener('change',dashboardRender);da('save').onclick=()=>{de('save').click();dashboardRender()};da('prepare').onclick=()=>directoryAction(()=>{const item=selectedMember(),d=dashboardData(item,qs,progressionStages);if(!d.next||!item.history)return;if(!confirm('Check the current ledger: is '+d.next.q.name+' outstanding and eligible to assign?'))return;f.elements.rank.value=item.record.rank;list();f.elements.quest.value=d.next.q.id;select();f.elements.character.value=item.record.character;refreshRecipients();f.elements.title.value='';f.elements.deadline.value='';f.elements.assignment.value='';autoAssignment();f.scrollIntoView({block:'start'})});dashboardRender();

const activeStates=['Assigned','In progress','Awaiting review','Additional work required','Cancelled','Authorized completion'];function isOpen(x){return !['Cancelled','Authorized completion'].includes(x.status)}function validateAssignments(item){const rows=item.assignments??[];if(!Array.isArray(rows)||rows.length>1000)throw Error('Invalid assignments.');const ids=new Set(),open=new Set();for(const x of rows){const a=UDLAssignment.decode(x.code);if(a.character!==item.record.character||a.rank!==item.record.rank||!activeStates.includes(x.status)||ids.has(a.assignment.toLowerCase()))throw Error('Invalid or duplicate assignment.');ids.add(a.assignment.toLowerCase());if(isOpen(x)){if(open.has(a.quest))throw Error('Quest already active.');open.add(a.quest)}}return rows}function addIssued(item,code){const a=UDLAssignment.decode(code),rows=validateAssignments(item);if(rows.some(x=>UDLAssignment.decode(x.code).assignment.toLowerCase()===a.assignment.toLowerCase()))throw Error('Assignment already recorded.');if(item.history?.entries.some(x=>a.quest.startsWith(x.quest+' ')&&/^UDL-[IS]-/.test(x.quest)))throw Error('Mandatory quest already completed.');const next={...item,assignments:[...rows,{code,status:'Assigned'}]};validateAssignments(next);return next}
function ac(id){return document.querySelector('#active-'+id)}function questDisplay(value){const m=String(value).match(/^(UDL-[A-Z]+-\d+)\s+(.+)$/);return m?{name:m[2],id:m[1]}:{name:String(value),id:''}}let activeSelectionCode=null;function activeRender(){const s=de('select').value,item=s===''?null:directory[Number(s)],rows=item?validateAssignments(item):[];ac('list').innerHTML=rows.filter(isOpen).map(x=>{const a=UDLAssignment.decode(x.code),q=questDisplay(a.quest);return '<div class="assignment-row"><div><strong>'+esc(q.name)+'</strong>'+(q.id?'<small class="quest-id">Quest ID: '+esc(q.id)+'</small>':'')+'</div><span>'+esc(x.status)+'</span>'+(a.deadline?'<small>'+esc(a.deadline)+'</small>':'')+'</div>'}).join('')||'<p>No active assignments recorded.</p>';ac('select').innerHTML='<option value="">Select assignment</option>'+rows.map((x,i)=>isOpen(x)?'<option value="'+i+'">'+esc(questDisplay(UDLAssignment.decode(x.code).quest).name)+'</option>':'').join('');const retained=rows.findIndex(x=>x.code===activeSelectionCode&&isOpen(x));ac('select').value=retained<0?'':String(retained);syncActiveStatus()}function syncActiveStatus(){const member=de('select').value,item=member===''?null:directory[Number(member)],i=ac('select').value,row=item&&i!==''?validateAssignments(item)[Number(i)]:null,valid=!!row&&isOpen(row);ac('status').value=valid?row.status:'';ac('status').disabled=!valid;ac('update').disabled=true;ac('review').disabled=!valid}function replaceDirectoryItem(item,next){directoryCommit(directory.map(x=>x===item?next:x))}document.querySelector('#mark-issued').onclick=()=>{const s=document.querySelector('#issued-status');try{autoAssignment();const code=document.querySelector('#generated-code').value,a=UDLAssignment.decode(code),item=directory.find(x=>x.record.character===a.character&&x.record.rank===a.rank);if(!item)throw Error('Save matching member first.');if(!confirm('Confirm the assignment was sent to the member and checked against the Black Ledger.'))return;replaceDirectoryItem(item,addIssued(item,code));s.textContent='Issued assignment recorded locally.'}catch(e){s.textContent=e.message}};function selectedActive(){const item=selectedMember(),rows=validateAssignments(item),i=ac('select').value;if(i===''||!rows[Number(i)]||!isOpen(rows[Number(i)]))throw Error('Select active assignment.');return {item,rows,i:Number(i)}}ac('update').onclick=()=>directoryAction(()=>{const {item,rows,i}=selectedActive(),status=ac('status').value;if(!activeStates.slice(0,5).includes(status))throw Error('Invalid status.');const code=rows[i].code;activeSelectionCode=code;replaceDirectoryItem(item,{...item,assignments:rows.map((x,j)=>j===i?{...x,status}:x)});const current=selectedMember(),saved=validateAssignments(current),index=saved.findIndex(x=>x.code===code&&isOpen(x));ac('select').value=index<0?'':String(index);syncActiveStatus();ac('message').textContent='Local status updated.'});ac('review').onclick=()=>directoryAction(()=>{const {rows,i}=selectedActive();openSavedAssignmentReview(rows[i].code)});function closeRecordedAssignment(a,candidate){const item=directory.find(x=>x.record.character===a.character&&x.record.rank===a.rank);if(!item)return;const rows=validateAssignments(item),t=historyTotals(candidate,qs);const record={...item.record,mandatoryFavor:t.m,electiveFavor:t.e,epic:t.epic};for(const n of recordFlags.filter(n=>n!=='epic'))record[n]=false;replaceDirectoryItem(item,{...item,record,history:JSON.parse(JSON.stringify(candidate)),assignments:rows.map(x=>UDLAssignment.decode(x.code).assignment===a.assignment?{...x,status:'Authorized completion'}:x)})}ac('select').addEventListener('change',()=>{try{const {rows,i}=selectedActive();activeSelectionCode=rows[i].code}catch{activeSelectionCode=null}syncActiveStatus()});ac('status').addEventListener('change',()=>{try{const {rows,i}=selectedActive();ac('update').disabled=ac('status').value===rows[i].status}catch{ac('update').disabled=true}});activeRender();

function mentorshipDashboard(items){const groups=new Map();for(const x of items){if(x.record.rank!=='Squire'||x.knighthood)continue;const mentor=x.mentorHistory?.at(-1)?.mentor||x.promotion?.mentor||'';const key=mentor&&mentor===x.record.mentorName?mentor:'Unverified assignment';if(!groups.has(key))groups.set(key,[]);const reviews=x.mentorReviews||[];groups.get(key).push({character:x.record.character,entry:x.record.entry,weekly:reviews.filter(r=>r.type==='Weekly review').map(r=>r.date).sort().at(-1)||'',monthly:reviews.filter(r=>r.type==='Monthly plan').map(r=>r.date).sort().at(-1)||'',evaluation:reviews.filter(r=>r.type==='Final evaluation'&&r.mentor===mentor).map(r=>r.date).sort().at(-1)||''});}return [...groups].map(([mentor,squires])=>({mentor,squires}));}
function renderMentorshipDashboard(){const out=document.querySelector('#mentorship-dashboard-output');if(!out)return;const groups=mentorshipDashboard(directory);out.replaceChildren();if(!groups.length){out.textContent='No current Squire records in this local directory.';return;}for(const g of groups){const section=document.createElement('section'),heading=document.createElement('h4');heading.textContent=g.mentor+': '+g.squires.length+' Squire(s)';section.append(heading);for(const x of g.squires){const card=document.createElement('div'),name=document.createElement('strong'),details=document.createElement('dl');card.className='admin-record';name.textContent=x.character;card.append(name);for(const [label,value] of [['Entry',x.entry],['Weekly review',x.weekly],['Monthly plan',x.monthly],['Final evaluation',x.evaluation]]){const dt=document.createElement('dt'),dd=document.createElement('dd');dt.textContent=label;dd.textContent=value||'Not recorded';details.append(dt,dd);}card.append(details);section.append(card);}out.append(section);}}
function validateExistingKnights(rows){if(!Array.isArray(rows)||rows.length>500)throw Error('Invalid existing Knight registry.');const seen=new Set();for(const x of rows){if(!x||['character','recorder','ref','date'].some(k=>typeof x[k]!=='string'||!x[k].trim()||x[k].length>1000)||!/^\d{4}-\d{2}-\d{2}$/.test(x.date)||!Number.isFinite(Date.parse(x.date))||new Date(x.date).toISOString().slice(0,10)!==x.date)throw Error('Invalid existing Knight record.');const key=x.character.trim().toLowerCase();if(seen.has(key))throw Error('Duplicate existing Knight.');seen.add(key);}return rows;}
function existingKnightRegistry(){return validateExistingKnights(JSON.parse(localStorage.getItem('udl-existing-knights-v1')||'[]'));}
function prepareExistingKnight(rows,completed,d){if(!d||d.confirmed!==true||['character','recorder','ref','date'].some(k=>typeof d[k]!=='string'||!d[k].trim()||d[k].length>1000)||!/^\d{4}-\d{2}-\d{2}$/.test(d.date)||!Number.isFinite(Date.parse(d.date))||new Date(d.date).toISOString().slice(0,10)!==d.date)throw Error('Document existing Knighthood against official records.');const character=d.character.trim();if([...rows,...completed].some(x=>x.character.trim().toLowerCase()===character.toLowerCase()))throw Error('Knight already recorded.');return [...rows,{character,recorder:d.recorder.trim(),ref:d.ref.trim(),date:d.date}];}
function knightDirectory(items){return items.filter(x=>x.record.rank==='Squire'&&x.knighthood?.to==='Knight').map(x=>({character:x.record.character,date:x.knighthood.date,ref:x.knighthood.ref}));}
function validateMembershipReviews(rows){if(!Array.isArray(rows)||rows.length>2000)throw Error('Invalid membership history.');for(const x of rows){if(!x||!['Confirmed current','Not confirmed'].includes(x.status)||['character','recorder','ref','date'].some(k=>typeof x[k]!=='string'||!x[k].trim()||x[k].length>1000)||!/^\d{4}-\d{2}-\d{2}$/.test(x.date)||!Number.isFinite(Date.parse(x.date))||new Date(x.date).toISOString().slice(0,10)!==x.date)throw Error('Invalid membership review.');}return rows;}
function membershipReviews(){return validateMembershipReviews(JSON.parse(localStorage.getItem('udl-knight-membership-v1')||'[]'));}
function latestMembership(rows,name){return rows.filter(x=>x.character.trim().toLowerCase()===name.trim().toLowerCase()).reduce((last,x)=>!last||x.date>=last.date?x:last,null);}
function prepareMembershipReview(rows,names,d){if(d?.confirmed!==true||typeof d.character!=='string'||!names.some(n=>n.trim().toLowerCase()===d.character.trim().toLowerCase()))throw Error('Select a recorded Knight and confirm the official reference.');const x={character:d.character.trim(),recorder:d.recorder,ref:d.ref,date:d.date,status:d.status};return validateMembershipReviews([...rows,x]);}
function recordedMentorNames(){return [...new Set([...knightDirectory(directory),...existingKnightRegistry()].map(x=>x.character))].sort((a,b)=>a.localeCompare(b));}
function refreshMentorSuggestions(){const list=document.querySelector('#recorded-mentor-names');if(!list)return;try{list.replaceChildren(...recordedMentorNames().map(name=>{const option=document.createElement('option');option.value=name;return option;}));}catch(e){list.replaceChildren();}}
function renderKnightDirectory(){refreshMentorSuggestions();renderMembershipReviews();const out=document.querySelector('#knight-directory-output');if(!out)return;try{const knights=knightDirectory(directory),existing=existingKnightRegistry();renderAdminRecords(out,[...knights.map(k=>({name:k.character,fields:[['Record type','Knighted through progression'],['Date',k.date],['Reference',k.ref]]})),...existing.map(k=>({name:k.character,fields:[['Record type','Existing Knight documented'],['Date',k.date],['Reference',k.ref],['Recorder',k.recorder]]}))],'No Knight records in this local directory.');}catch(e){out.textContent=e.message;}}
function prepareKnightCompletion(items,b,h,verified,decision,quests){recordDraft(b);if(b.rank!=='Squire')throw Error('Squire record required.');if(!decision||decision.confirmed!==true||['knight','ref','ceremonyRef','date'].some(k=>typeof decision[k]!=='string'||!decision[k].trim())||!/^\d{4}-\d{2}-\d{2}$/.test(decision.date)||!Number.isFinite(Date.parse(decision.date))||new Date(decision.date).toISOString().slice(0,10)!==decision.date||decision.date<b.asof)throw Error('Document official Knighthood decision and completed ceremony.');if(!promotionReadiness(b).gates.every(g=>g.ok))throw Error('Outstanding promotion requirements.');if(!verified||!h||h.character!==b.character||h.rank!==b.rank||favorReconciliation({record:b,history:h},quests).state!=='matched')throw Error('Reconcile matching history against the ledger first.');const prior=items.find(x=>directoryKey(x.record)===directoryKey(b));if(!prior)throw Error('Save Squire record first.');if(prior.knighthood)throw Error('Knighthood already recorded.');return items.map(x=>x===prior?{...x,record:{...b},history:JSON.parse(JSON.stringify(h)),knighthood:{from:'Squire',to:'Knight',date:decision.date,knight:decision.knight.trim(),ref:decision.ref.trim(),ceremonyRef:decision.ceremonyRef.trim()}}:x);}
function prepareInitiateAdmission(items,b,decision){recordDraft(b);if(b.rank!=='Recruit')throw Error('Recruit record required.');if(!decision||decision.confirmed!==true||typeof decision.knight!=='string'||!decision.knight.trim()||typeof decision.ref!=='string'||!decision.ref.trim()||typeof decision.date!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(decision.date)||!Number.isFinite(Date.parse(decision.date))||new Date(decision.date).toISOString().slice(0,10)!==decision.date)throw Error('Document formal admission, recording Knight, date and ledger reference.');const prior=items.find(x=>directoryKey(x.record)===directoryKey(b));if(!prior)throw Error('Save Recruit record first.');const next={...b,rank:'Initiate',entry:decision.date,asof:decision.date,knight:decision.knight.trim(),refs:decision.ref.trim(),mentorName:'',next:'Begin Initiate progression.',mandatoryFavor:0,electiveFavor:0,epic:false,mandatory:false,legacy:false,mentor:false,order:false,conduct:false,approval:false,ceremony:false};recordDraft(next);if(items.some(x=>directoryKey(x.record)===directoryKey(next)))throw Error('Initiate record already exists.');return [...items.map(x=>x===prior?{...x,record:{...b}}:x),{record:next,history:{character:b.character,rank:'Initiate',entries:[]},assignments:[],promotion:{from:'Recruit',to:'Initiate',date:decision.date,knight:decision.knight.trim(),ref:decision.ref.trim()}}];}
function prepareSquireTransition(items,b,h,verified,decision,quests){recordDraft(b);if(b.rank!=='Initiate')throw Error('Initiate record required.');if(!decision||decision.confirmed!==true||typeof decision.knight!=='string'||!decision.knight.trim()||typeof decision.ref!=='string'||!decision.ref.trim()||typeof decision.mentor!=='string'||!decision.mentor.trim())throw Error('Document Inner Council decision reference, recording Knight and assigned Mentor.');if(typeof decision.officer!=='string'||!decision.officer.trim()||typeof decision.officerRef!=='string'||!decision.officerRef.trim())throw Error('Document Inner Council Mentor assignment and reference.');if(!promotionReadiness(b).gates.every(g=>g.ok))throw Error('Outstanding promotion requirements.');if(!verified||!h||h.character!==b.character||h.rank!==b.rank||favorReconciliation({record:b,history:h},quests).state!=='matched')throw Error('Reconcile matching history against the ledger first.');const key=directoryKey(b),prior=items.find(x=>directoryKey(x.record)===key);if(!prior)throw Error('Save Initiate record first.');const next={...b,rank:'Squire',entry:b.asof,knight:decision.knight.trim(),mentorName:decision.mentor.trim(),refs:decision.ref.trim()+'\nMentor assigned by Inner Council: '+decision.officer.trim()+' | '+decision.officerRef.trim(),next:'Begin Squire progression with assigned Mentor.',mandatoryFavor:0,electiveFavor:0,epic:false,mandatory:false,legacy:false,mentor:false,order:false,conduct:false,approval:false,ceremony:false};if(items.some(x=>directoryKey(x.record)===directoryKey(next)))throw Error('Squire record already exists.');return [...items.map(x=>x===prior?{...x,record:{...b},history:JSON.parse(JSON.stringify(h))}:x),{record:next,history:{character:b.character,rank:'Squire',entries:[]},assignments:[],promotion:{from:'Initiate',to:'Squire',date:b.asof,knight:decision.knight.trim(),ref:decision.ref.trim(),mentor:decision.mentor.trim(),officer:decision.officer.trim(),officerRef:decision.officerRef.trim()}}];}
function promotionReconciliation(b){const saved=directory.find(x=>directoryKey(x.record)===directoryKey(b));const matching=history&&history.character===b.character&&history.rank===b.rank;const result=favorReconciliation({record:b,history:matching?history:saved?.history??null},qs);if(result.state==='matched'&&(!matching||!historyVerified))return {...result,state:'unverified',message:result.message+' Current history has not been confirmed against the ledger in this session.'};return result;}function promotionReport(b){const draft=recordDraft(b);if(b.rank==='Recruit')return draft;const result=promotionReconciliation(b);return draft+'\nFavor reconciliation: '+result.message+(result.state==='matched'?'':'\nPromotion review: reconciliation required before authorized decision.');}function promotionReadiness(b){const draft=recordDraft(b);if(b.rank==='Recruit')return {gates:[],status:'Recruit: voluntary participation. Formal entry is Initiate.'};const gates=draft.split('\n').filter(x=>/^\[[x ]\] /.test(x)).map(x=>({name:x.slice(4),ok:x.startsWith('[x]')}));return {gates,status:gates.every(x=>x.ok)?'Checklist complete. Authorized decision still required.':'Outstanding requirements remain.'}}
function renderReadiness(){const status=document.querySelector('#readiness-status'),list=document.querySelector('#readiness-list');try{const b=recordValues(),r=promotionReadiness(b);const reconciliation=b.rank==='Recruit'?null:promotionReconciliation(b);status.textContent=r.status+(r.gates.length?' '+r.gates.filter(x=>x.ok).length+' / '+r.gates.length+' checks satisfied in current draft.':'')+(reconciliation?' '+reconciliation.message:'');list.innerHTML=r.gates.map(x=>'<div class="gate-row"><span class="gate-symbol">'+(x.ok?'✓':'○')+'</span><strong>'+esc(x.name)+'</strong><small>'+ (x.ok?'Satisfied':'Outstanding')+'</small></div>').join('')}catch(e){status.textContent='Complete member record: '+e.message;list.textContent=''}}rec.addEventListener('input',renderReadiness);rec.addEventListener('change',renderReadiness);renderReadiness();

function autosaveCandidate(item,b,h,verified){if(!item||item.record.character!==b.character||item.record.rank!==b.rank)throw Error('Identity changed. Save explicitly.');recordDraft(b);const next={...item,record:{...b},history:verified&&h&&h.character===b.character&&h.rank===b.rank?JSON.parse(JSON.stringify(h)):item.history};return next}
let loadedKey=null,saveTimer=null;const autoStatus=s=>document.querySelector('#autosave-status').textContent=s;function autosaveNow(){clearTimeout(saveTimer);saveTimer=null;if(!loadedKey)return;try{const b=recordValues(),item=directory.find(x=>directoryKey(x.record)===loadedKey);if(closedRank(item,directory)){autoStatus('Finalized rank history is read-only.');return;}const next=autosaveCandidate(item,b,history,historyVerified);if(JSON.stringify(next)===JSON.stringify(item))return;replaceDirectoryItem(item,next);autoStatus('Saved locally.')}catch(e){autoStatus('Not saved: '+e.message)}}function scheduleAutosave(){if(loadedKey&&closedRank(directory.find(x=>directoryKey(x.record)===loadedKey),directory))return;clearTimeout(saveTimer);saveTimer=setTimeout(autosaveNow,400);autoStatus('Unsaved edits...')}rec.addEventListener('input',e=>{if(e.target!==rec.elements.output)scheduleAutosave()});rec.addEventListener('change',autosaveNow);window.addEventListener('pagehide',autosaveNow);let administrativeSession=false;document.addEventListener('input',e=>{if(e.isTrusted&&e.target.matches('input,textarea,select'))administrativeSession=true});document.addEventListener('change',e=>{if(e.isTrusted&&e.target.matches('input,textarea,select'))administrativeSession=true});window.addEventListener('storage',e=>{if(e.key===directoryStorage||e.key===null){if(!administrativeSession&&!loadedKey&&!saveTimer&&!reviewAssignment&&de('select').value===''){loadDirectoryStorage();return;}clearTimeout(saveTimer);saveTimer=null;loadedKey=null;autoStatus('Directory changed in another tab. Reload before saving.');directoryStatus('External directory change detected. Reload before editing or saving.');da('status').textContent='Saved snapshot may be outdated. Reload to view current records.'}});

// Open collapsed reference sections when reached by a navigation link.
function openReference(){const id=location.hash.slice(1);const target=document.getElementById(id);if(target){for(let parent=target;parent;parent=parent.parentElement){if(parent instanceof HTMLDetailsElement)parent.open=true;}const detail=target.querySelector('details');if(detail&&['packages','electives','templates','quick'].includes(id))detail.open=true}}window.addEventListener('hashchange',openReference);openReference();

document.querySelector('#record-save').onclick=()=>{de('status').textContent='';de('save').click();document.querySelector('#record-save-status').textContent=de('status').textContent||'Save cancelled.'};

function rankRecipients(items,rank){return [...new Set(items.filter(x=>x.record.rank===rank).map(x=>x.record.character))].sort((a,b)=>a.localeCompare(b))}
const recipientSelect=document.querySelector('#recipient-name'),recipientManual=document.querySelector('#recipient-manual-label');function refreshRecipients(){const names=rankRecipients(directory,val(f,'rank')),current=val(f,'character');recipientSelect.replaceChildren(new Option('Select saved member',''),...names.map(n=>new Option(n,'member:'+n)),new Option('Enter name manually','manual'));recipientSelect.value=names.includes(current)?'member:'+current:current?'manual':'';recipientSelect.closest('label').hidden=names.length===0;recipientManual.hidden=recipientSelect.value!=='manual'&&names.length>0;document.querySelector('#recipient-hint').textContent=names.length?'':'Enter a character name to assign a quest at this rank.'}recipientSelect.addEventListener('change',()=>{const v=recipientSelect.value;f.elements.character.value=v.startsWith('member:')?v.slice(7):'';recipientManual.hidden=v!=='manual'&&rankRecipients(directory,val(f,'rank')).length>0;if(v==='manual')f.elements.character.focus();autoAssignment()});f.elements.character.addEventListener('change',refreshRecipients);f.elements.rank.addEventListener('change',()=>{f.elements.character.value='';refreshRecipients();autoAssignment()});refreshRecipients();

showReviewHistory();

const transitionForm=document.querySelector('#promotion-transition-form');if(transitionForm)transitionForm.addEventListener('submit',e=>{e.preventDefault();const status=document.querySelector('#promotion-transition-status');try{const b=recordValues(),decision={knight:val(transitionForm,'knight'),mentor:val(transitionForm,'mentor'),officer:val(transitionForm,'officer'),officerRef:val(transitionForm,'officerRef'),ref:val(transitionForm,'ref'),confirmed:transitionForm.elements.confirmed.checked};const items=prepareSquireTransition(directory,b,history,historyVerified,decision,qs);if(!confirm('Record authorized Squire promotion for '+b.character+'? Initiate history is retained and Squire Favor starts at zero.'))return;directoryCommit(items);clearTimeout(saveTimer);loadedKey=null;de('select').value=String(directory.length-1);loadDirectoryMember(directory[directory.length-1]);dashboardRender();transitionForm.reset();status.textContent='Local Squire transition recorded. Use the official Inner Council decision.'}catch(err){status.textContent=err.message}});

de('select').addEventListener('change',renderPromotionAudit);de('load').addEventListener('click',renderPromotionAudit);transitionForm?.addEventListener('submit',renderPromotionAudit);

const admissionForm=document.querySelector('#admission-form');if(admissionForm)admissionForm.addEventListener('submit',e=>{e.preventDefault();const status=document.querySelector('#admission-status');try{const b=recordValues(),decision={knight:val(admissionForm,'knight'),ref:val(admissionForm,'ref'),date:val(admissionForm,'date'),confirmed:admissionForm.elements.confirmed.checked};const items=prepareInitiateAdmission(directory,b,decision);if(!confirm('Record formal admission for '+b.character+'?'))return;directoryCommit(items);clearTimeout(saveTimer);loadedKey=null;de('select').value=String(directory.length-1);loadDirectoryMember(directory[directory.length-1]);renderPromotionAudit();admissionForm.reset();status.textContent='Local admission recorded. Official guild records govern.'}catch(err){status.textContent=err.message}});

const knightCompletionForm=document.querySelector('#knight-completion-form');if(knightCompletionForm)knightCompletionForm.addEventListener('submit',e=>{e.preventDefault();const status=document.querySelector('#knight-completion-status');try{const b=recordValues(),decision={...Object.fromEntries(['knight','ref','ceremonyRef','date'].map(n=>[n,val(knightCompletionForm,n)])),confirmed:knightCompletionForm.elements.confirmed.checked};const items=prepareKnightCompletion(directory,b,history,historyVerified,decision,qs);if(!confirm('Record completed Knighthood for '+b.character+'?'))return;directoryCommit(items);clearTimeout(saveTimer);loadedKey=null;renderPromotionAudit();knightCompletionForm.reset();status.textContent='Local Knighthood completion recorded. Official guild records govern.'}catch(err){status.textContent=err.message}});

const mentorChangeForm=document.querySelector('#mentor-change-form');if(mentorChangeForm)mentorChangeForm.addEventListener('submit',e=>{e.preventDefault();const status=document.querySelector('#mentor-change-status');try{const key=selectedDirectoryKey(),d={...Object.fromEntries(['mentor','officer','ref','date'].map(n=>[n,val(mentorChangeForm,n)])),confirmed:mentorChangeForm.elements.confirmed.checked};const items=prepareMentorChange(directory,key,d);if(!confirm('Record documented Inner Council Mentor assignment?'))return;directoryCommit(items);clearTimeout(saveTimer);loadedKey=null;loadDirectoryMember(directory.find(x=>directoryKey(x.record)===key));mentorChangeForm.reset();status.textContent='Local assignment recorded. Verify against official guild records.'}catch(err){status.textContent=err.message}});

const mentorReviewForm=document.querySelector('#mentor-review-form');if(mentorReviewForm)mentorReviewForm.addEventListener('submit',e=>{e.preventDefault();const status=document.querySelector('#mentor-review-status');try{const key=selectedDirectoryKey();if(mentorDraftKey!==null&&mentorDraftKey!==key)throw Error('Return to the member for this mentorship draft or clear it first.');const d={...Object.fromEntries(['type','mentor','date','ref','notes'].map(n=>[n,val(mentorReviewForm,n)])),confirmed:mentorReviewForm.elements.confirmed.checked};directoryCommit(prepareMentorReview(directory,key,d));mentorReviewForm.reset();status.textContent='Mentorship record saved locally. No Favor or promotion approval awarded.'}catch(err){status.textContent=err.message}});

const mentorTemplates={'Weekly review':'Progress since last review:\nEvidence and ledger references:\nChallenges and support needed:\nNext agreed objectives:','Monthly plan':'Development priorities:\nPvP / PvE objectives:\nLegacy and Sacred Order objectives:\nSupport and review dates:','Epic Quest supervision':'Quest and chapter:\nObjectives reviewed:\nIndependent evidence / witnesses:\nGuidance and next steps:','Final evaluation':'Strengths and development:\nOutstanding requirements:\nEvidence and official references:\nRecommendation and rationale:'};if(mentorReviewForm){const type=mentorReviewForm.elements.type,notes=mentorReviewForm.elements.notes;const templateButton=document.querySelector('#mentor-template');templateButton?.addEventListener('click',()=>{if(notes.value.trim()&&!confirm('Replace current notes with the selected template?'))return;notes.value=mentorTemplates[type.value]||'';notes.dispatchEvent(new Event('input',{bubbles:true}));notes.focus()});}

function renderMemberWorkspace(item) {
  const workspace = document.getElementById('member-workspace');
  const member = item ? item.record.character + ' / ' + item.record.rank : '';
  for (const id of ['records-member', 'rank-record-member']) {
    document.getElementById(id).textContent = member ? 'Selected member: ' + member : '';
  }
  workspace.hidden = !item;
  document.getElementById('member-workspace-status').textContent = '';
  document.getElementById('member-issue').disabled = !item || closedRank(item, directory);
  document.getElementById('member-review').disabled = !item?.assignments?.some(isOpen);
  const mentor = item?.mentorHistory?.at(-1)?.mentor || item?.promotion?.mentor;
  document.getElementById('member-mentor').disabled = !item || closedRank(item, directory) ||
    item.record.rank !== 'Squire' || !mentor || mentor !== item.record.mentorName;
  const mentorship = document.getElementById('mentor-review-member');
  if (mentorDraftKey !== null && mentorDraftKey !== selectedDirectoryKey()) {
    const owner = directory.find(row => directoryKey(row.record) === mentorDraftKey);
    mentorship.textContent = owner
      ? 'Draft for ' + owner.record.character + ' / ' + owner.record.rank + '. Select that member to save it.'
      : 'Select the member for this draft or clear it before recording a new review.';
  } else {
    mentorship.textContent = item ? 'Selected member: ' + item.record.character + ' / ' + item.record.rank : 'Select a saved Squire in the Command Dashboard.';
  }
}

function showMemberTool(target, focus) {
  for (let parent = target.parentElement; parent; parent = parent.parentElement) {
    if (parent instanceof HTMLDetailsElement) parent.open = true;
  }
  target.scrollIntoView({block:'start'});
  focus.focus({preventScroll:true});
}

function openMemberAssignment(item) {
  if (closedRank(item, directory)) throw Error('Select a current member rank.');
  const {character, rank} = item.record;
  const same = val(f, 'character').toLowerCase() === character.toLowerCase() && val(f, 'rank') === rank;
  const hasDraft = ['title', 'objectives', 'proof', 'deadline'].some(name => val(f, name));
  if (!same && hasDraft && !confirm('Replace the assignment draft currently open in this form?')) return false;
  if (!same) {
    f.elements.rank.value = rank;
    list();
    f.elements.character.value = character;
    refreshRecipients();
    for (const name of ['assignment', 'title', 'deadline']) f.elements[name].value = '';
    autoAssignment();
  }
  showMemberTool(document.getElementById('assignment-panel'), f.elements.quest);
  return true;
}

function openSavedAssignmentReview(code) {
  const hasDraft = reviewDraftEdited || (rc.value.trim() && !reviewAssignment);
  if (rc.value.trim() !== code && hasDraft && !confirm('Replace the review draft currently open in this form?')) return;
  if (rc.value.trim() !== code || !reviewAssignment) {
    rc.value = code;
    document.getElementById('review-load').click();
  }
  showMemberTool(document.getElementById('judgment'), rf.elements.report);
}

function withWorkspaceMember(action) {
  try {
    document.getElementById('member-workspace-status').textContent = '';
    action(selectedMember());
  } catch (error) {
    document.getElementById('member-workspace-status').textContent = error.message;
  }
}

document.getElementById('member-issue').onclick = () => withWorkspaceMember(openMemberAssignment);
document.getElementById('member-review').onclick = () => withWorkspaceMember(item => {
  const open = validateAssignments(item).filter(isOpen);
  if (open.length === 1) {
    openSavedAssignmentReview(open[0].code);
  } else {
    showMemberTool(document.getElementById('active-assignments'), ac('select'));
  }
});
document.getElementById('member-mentor').onclick = () => withWorkspaceMember(item => {
  const key = directoryKey(item.record);
  if (mentorDraftKey !== null && mentorDraftKey !== key) {
    showMemberTool(mentorReviewForm, mentorReviewForm.elements.notes);
    document.getElementById('mentor-review-status').textContent = 'Return to the member for the open mentorship draft or clear it before starting another.';
    return;
  }
  if (mentorDraftKey === null) mentorReviewForm.elements.mentor.value = item.record.mentorName;
  showMemberTool(mentorReviewForm, mentorReviewForm.elements.notes);
});
mentorReviewForm.addEventListener('input', () => {
  if (mentorDraftKey !== null) return;
  mentorDraftKey = selectedDirectoryKey() || '';
  renderMemberWorkspace(directory.find(item => directoryKey(item.record) === selectedDirectoryKey()));
});
mentorReviewForm.addEventListener('reset', () => {
  mentorDraftKey = null;
  document.getElementById('mentor-review-status').textContent = '';
  renderMemberWorkspace(directory.find(item => directoryKey(item.record) === selectedDirectoryKey()));
});


function mentorshipReport(item){if(!item||item.record.rank!=='Squire')throw Error('Select a Squire record.');const p=item.promotion;return ['**UDL MENTORSHIP RECORD**','Squire: '+item.record.character,'Entry: '+item.record.entry,'Recorded Mentor: '+item.record.mentorName,'Initial assignment: '+(p?.mentor?p.mentor+' | Inner Council: '+p.officer+' | '+p.officerRef:'Not documented'),...(item.mentorHistory||[]).map(x=>x.date+' | '+x.previous+' > '+x.mentor+' | Inner Council: '+x.officer+' | '+x.ref),...(item.mentorReviews||[]).map(x=>x.date+' | '+x.type+' | '+x.mentor+' | '+x.ref+'\n'+x.notes),'Local summary only. Official guild records govern.'].join('\n');}
const mentorExport=document.querySelector('#mentor-export');if(mentorExport)mentorExport.addEventListener('click',()=>{const out=document.querySelector('#mentor-export-output');try{out.value=mentorshipReport(selectedMember());out.focus();out.select()}catch(err){out.value=err.message}});

const existingKnightForm=document.querySelector('#existing-knight-form');if(existingKnightForm)existingKnightForm.addEventListener('submit',e=>{e.preventDefault();const out=document.querySelector('#existing-knight-status');try{const d={...Object.fromEntries(['character','recorder','ref','date'].map(n=>[n,val(existingKnightForm,n)])),confirmed:existingKnightForm.elements.confirmed.checked};const rows=prepareExistingKnight(existingKnightRegistry(),knightDirectory(directory),d);localStorage.setItem('udl-existing-knights-v1',JSON.stringify(rows));renderKnightDirectory();existingKnightForm.reset();out.textContent='Existing Knighthood documented locally. No rank granted.'}catch(err){out.textContent=err.message}});

const registryBackup=document.querySelector('#knight-registry-backup');if(registryBackup){const field=document.querySelector('#knight-registry-data'),status=document.querySelector('#knight-registry-status');registryBackup.addEventListener('click',()=>{try{field.value=JSON.stringify(existingKnightRegistry(),null,2);field.focus();field.select();status.textContent='Registry backup ready to copy.'}catch(e){status.textContent=e.message}});document.querySelector('#knight-registry-restore').addEventListener('click',()=>{try{const rows=validateExistingKnights(JSON.parse(field.value));const completed=new Set(knightDirectory(directory).map(x=>x.character.trim().toLowerCase()));if(rows.some(x=>completed.has(x.character.trim().toLowerCase())))throw Error('Registry overlaps completed Knighthood records.');if(!confirm('Replace local existing Knight registry with this backup?'))return;localStorage.setItem('udl-existing-knights-v1',JSON.stringify(rows));renderKnightDirectory();status.textContent='Registry restored locally. Verify official references.'}catch(e){status.textContent=e.message}});}

function renderAdminRecords(out,rows,empty){out.replaceChildren();if(!rows.length){out.textContent=empty;return;}for(const row of rows){const card=document.createElement('div'),name=document.createElement('strong'),details=document.createElement('dl');card.className='admin-record';name.textContent=row.name;card.append(name);for(const [label,value] of row.fields){const dt=document.createElement('dt'),dd=document.createElement('dd');dt.textContent=label;dd.textContent=value||'Not recorded';details.append(dt,dd);}card.append(details);out.append(card);}}
function renderMembershipReviews(){const out=document.querySelector('#knight-membership-output');if(!out)return;try{const rows=membershipReviews();renderAdminRecords(out,recordedMentorNames().map(name=>{const x=latestMembership(rows,name);return {name,fields:x?[['Membership check',x.status],['Date',x.date],['Reference',x.ref],['Recorder',x.recorder]]:[['Membership check','Current membership not documented']]};}),'No recorded Knights.');}catch(e){out.textContent=e.message;}}
const membershipForm=document.querySelector('#knight-membership-form');if(membershipForm)membershipForm.addEventListener('submit',e=>{e.preventDefault();const out=document.querySelector('#knight-membership-status');try{const d={...Object.fromEntries(['character','recorder','ref','date','status'].map(n=>[n,val(membershipForm,n)])),confirmed:membershipForm.elements.confirmed.checked};const rows=prepareMembershipReview(membershipReviews(),recordedMentorNames(),d);localStorage.setItem('udl-knight-membership-v1',JSON.stringify(rows));renderMembershipReviews();membershipForm.reset();out.textContent='Membership review documented locally. No rank or assignment changed.'}catch(err){out.textContent=err.message}});

function administrativeBackup(){return {version:1,directory,existingKnights:existingKnightRegistry(),membership:membershipReviews()};}
function validateAdministrativeBackup(b,quests){if(!b||b.version!==1)throw Error('Unsupported administrative backup version.');validateDirectory(b.directory,quests);validateExistingKnights(b.existingKnights);validateMembershipReviews(b.membership);const names=new Set(knightDirectory(b.directory).map(x=>x.character.trim().toLowerCase()));for(const x of b.existingKnights){const k=x.character.trim().toLowerCase();if(names.has(k))throw Error('Overlapping Knight records.');names.add(k);}if(b.membership.some(x=>!names.has(x.character.trim().toLowerCase())))throw Error('Membership review lacks a recorded Knight.');return b;}
const unifiedBackupButton=document.querySelector('#admin-backup-generate');if(unifiedBackupButton){const field=document.querySelector('#admin-backup-data'),status=document.querySelector('#admin-backup-status');unifiedBackupButton.addEventListener('click',()=>{try{autosaveNow();if(loadedKey&&document.querySelector('#autosave-status').textContent.startsWith('Not saved:'))throw Error('Resolve unsaved member edits before exporting.');field.value=JSON.stringify(validateAdministrativeBackup(administrativeBackup(),qs),null,2);field.focus();field.select();status.textContent='Backup ready to copy. Keep it private.'}catch(e){status.textContent=e.message}});document.querySelector('#admin-backup-restore').addEventListener('click',()=>{try{const b=validateAdministrativeBackup(JSON.parse(field.value),qs);if(!confirm('Replace all local member directory, Knight registry and membership records?'))return;const keys=[directoryStorage,'udl-existing-knights-v1','udl-knight-membership-v1'],old=keys.map(k=>localStorage.getItem(k));if(JSON.stringify(old[0]===null?[]:JSON.parse(old[0]))!==JSON.stringify(directory))throw Error('Directory changed elsewhere. Reload first.');try{[b.directory,b.existingKnights,b.membership].forEach((v,i)=>localStorage.setItem(keys[i],JSON.stringify(v)))}catch(e){keys.forEach((k,i)=>{if(old[i]===null)localStorage.removeItem(k);else localStorage.setItem(k,old[i])});throw e;}clearTimeout(saveTimer);loadedKey=null;history=null;historyVerified=false;directory=b.directory;he('confirm').checked=false;he('summary').textContent='Load a restored member to review history.';directoryRender(null);dashboardRender();recordPreview();renderReadiness();status.textContent='Administrative backup restored locally. Reconfirm official records before decisions.'}catch(e){status.textContent=e.message}});}

{
  const panel = document.querySelector('#promotion-credit');
  const field = name => panel.querySelector('#promotion-credit-' + name);
  let preview = null;

  function invalidate() {
    preview = null;
    field('ledger').checked = false;
    field('save').disabled = true;
    field('summary').textContent = '';
    field('status').textContent = 'Review the credit records before saving.';
  }

  function prepareImport() {
    const item = selectedMember();
    const {record} = item;
    if (loadedKey !== directoryKey(record) || recordValues().character !== record.character ||
        recordValues().rank !== record.rank || saveTimer != null || (history && !item.history) ||
        (history && JSON.stringify(history) !== JSON.stringify(item.history))) {
      throw Error('Load the selected member and resolve unsaved record or history edits first.');
    }
    if (!['Initiate', 'Squire'].includes(record.rank) || closedRank(item, directory)) {
      throw Error('Select a current Initiate or Squire record.');
    }
    if (item.history ? favorReconciliation(item, qs).state !== 'matched'
                     : record.mandatoryFavor !== 0 || record.electiveFavor !== 0 || record.epic) {
      throw Error('Reconcile the saved Favor totals and existing history before importing credits.');
    }
    const judgmentInput = JSON.parse(field('judgments').value);
    const judgments = ['udl.deed-review', 'udl.epic-judgment'].includes(judgmentInput?.schema)
      ? [judgmentInput] : judgmentInput;
    const reconciled = UDLPromotionCredit.reconcile(
      record, JSON.parse(field('path').value), judgments, JSON.parse(field('register').value), qs);
    const previousEntries = item.history?.entries ?? [];
    const previousById = new Map(previousEntries.map(entry => [entry.id, entry]));
    const entries = reconciled.filter(entry => {
      const saved = previousById.get(entry.id);
      if (!saved) return true;
      if (!saved.pathCredit || saved.quest !== entry.quest || saved.ref !== entry.ref ||
          Object.keys(entry.pathCredit).some(key => entry.pathCredit[key] !== saved.pathCredit[key])) {
        throw Error('Saved credit conflicts with the register. Reconcile against the official ledger.');
      }
      return false;
    });
    if (!entries.length) throw Error('All matching credits are already in the saved history.');
    const active = new Set(validateAssignments(item).filter(isOpen).map(row => UDLAssignment.decode(row.code).quest));
    const completed = new Set(previousEntries.map(entry => entry.quest));
    for (const entry of entries) {
      if (completed.has(entry.quest)) {
        throw Error('Quest already appears in history. Reconcile it against the ledger before importing its credit.');
      }
      const quest = qs.find(q => q.id === entry.quest && q.rank === record.rank);
      if (active.has(quest.id + ' ' + quest.name)) {
        throw Error('Resolve the active Codex assignment for ' + quest.name + ' before importing its credit.');
      }
    }
    const candidate = {
      character: record.character,
      rank: record.rank,
      entries: [...previousEntries, ...entries]
    };
    const totals = historyTotals(candidate, qs);
    const updatedRecord = {...record, mandatoryFavor: totals.m, electiveFavor: totals.e, epic: totals.epic};
    for (const flag of recordFlags.filter(n => n !== 'epic')) updatedRecord[flag] = false;
    recordDraft(updatedRecord);
    return {item, next: {...item, record: updatedRecord, history: candidate}, entries, totals};
  }

  field('load-packet').onclick = () => {
    try {
      const packet = JSON.parse(field('packet').value);
      if (packet?.schema !== 'udl.path-credit-transfer' || packet.version !== 1 ||
          packet.path?.schema !== 'udl.ascension-council-review' ||
          !['udl.deed-review', 'udl.epic-judgment'].includes(packet.judgment?.schema) ||
          packet.credit?.schema !== 'udl.favor-credit' ||
          !['Mandatory', 'Elective', 'Epic'].includes(packet.credit.category)) {
        throw Error('Use a Codex reconciliation packet from a saved Path credit.');
      }
      field('path').value = JSON.stringify(packet.path, null, 2);
      field('judgments').value = JSON.stringify(packet.judgment, null, 2);
      field('register').value = JSON.stringify([packet.credit], null, 2);
      invalidate();
      field('status').textContent = 'Packet loaded. Select the matching member, then preview the credit.';
    } catch (error) {
      field('status').textContent = error instanceof SyntaxError ? 'Paste the complete Codex reconciliation packet.' : error.message;
    }
  };

  for (const name of ['path', 'judgments', 'register']) field(name).addEventListener('input', invalidate);
  for (const target of [de('select'), da('member')]) target.addEventListener('change', invalidate);
  de('load').addEventListener('click', invalidate);
  field('preview').onclick = () => {
    invalidate();
    try {
      const result = prepareImport();
      preview = JSON.stringify(result);
      const {record} = result.item;
      const {m, e, epic} = result.totals;
      field('summary').textContent = [
        record.character + ' / ' + record.rank,
        ...result.entries.map(entry => [entry.quest, entry.pathCredit.category, entry.pathCredit.favor + ' Favor',
          'Judgment ' + entry.pathCredit.deedReference, 'Authorization ' + entry.ref].join(' - ')),
        'Updated totals: ' + m + ' Mandatory / ' + e + ' Oath / ' + (epic ? 100 : 0) + ' Epic Favor'
      ].join('\n');
      field('status').textContent = 'Compare the existing history and each proposed credit with the official ledger.';
    } catch (error) {
      field('status').textContent = error.message;
    }
  };
  field('ledger').onchange = () => {
    field('save').disabled = !preview || !field('ledger').checked;
  };
  field('save').onclick = () => {
    try {
      if (!preview || !field('ledger').checked) throw Error('Review and confirm the ledger first.');
      const result = prepareImport();
      if (JSON.stringify(result) !== preview) throw Error('Member or credits changed. Preview and confirm again.');
      replaceDirectoryItem(result.item, result.next);
      history = result.next.history;
      historyVerified = true;
      for (const n of recordNumbers) rec.elements[n].value = result.next.record[n];
      for (const n of recordFlags) rec.elements[n].checked = result.next.record[n];
      historyRender();
      showReviewHistory();
      invalidate();
      field('status').textContent = 'Saved ' + result.entries.length + ' reconciled credit(s) to local member history. Reconfirm the promotion checks.';
    } catch (error) {
      invalidate();
      field('status').textContent = error.message;
    }
  };
}
