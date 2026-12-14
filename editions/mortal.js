'use strict';

const rank = document.getElementById('rank');
const f = document.getElementById('report');
const reportAssignment = document.getElementById('report-assignment');
const assignmentInput = document.getElementById('assignment-code');
const importStatus = document.getElementById('import-status');
const manualButton = document.getElementById('report-manual');
const clearButton = document.getElementById('clear-code');
const reportPreview = document.getElementById('report-preview');
const copyReport = f.querySelector('[data-copy]');
const reportStatus = f.querySelector('[data-status]');
const identityFields = ['character', 'assignment', 'quest', 'knight'];
const progressFields = ['progress', 'remaining', 'witness'];
let data;
let imported = null;

function mortalQuestParts(value) {
  const match = String(value).match(/^(UDL-[A-Z]+-\d+)\s+(.+)$/);
  return match ? {name:match[2], id:match[1]} : {name:String(value), id:''};
}

function renderRank() {
  const name = rank.value;
  document.getElementById('requirements').textContent = UDLRankRules[name].description;
  document.getElementById('stages').innerHTML = data?.stages[name]
    ? data.stages[name].map(([stage, ids])=>'<details><summary>'+esc(stage)+'</summary>'+ids.map(id=>{
      const quest = data.quests.filter(q=>q.rank===name&&q.type==='Mandatory')[id-1];
      return '<p>'+esc(quest.name)+'</p>';
    }).join('')+'</details>').join('')
    : name === 'Recruit' ? 'Ask a Knight for voluntary activities.' : 'Loading progression stages...';
}

function buildReport(form) {
  const questId = imported && mortalQuestParts(imported.quest).id;
  return [
    '**UDL PROGRESS REPORT**',
    'Character / rank: '+val(form,'character')+' / '+rank.value,
    'Assignment: '+(val(form,'assignment')||'Not assigned'),
    ...(imported ? ['Review date: '+imported.deadline, 'Proposed Favor (unverified): '+imported.favor] : []),
    'Quest / activity: '+val(form,'quest'),
    ...(questId ? ['Quest ID: '+questId] : []),
    'Knight: '+(val(form,'knight')||'Not assigned'),
    'Status: '+val(form,'state'),
    'Progress: '+val(form,'progress'),
    'Remaining / help: '+val(form,'remaining'),
    'Witnesses / evidence: '+val(form,'witness'),
    'Truthful report. No duplicate Favor claim. '+(rank.value==='Recruit'?'Voluntary activity. No Favor.':'Awaiting Knight review.')
  ].join('\n');
}

function updateReport() {
  const available = !f.hidden && f.checkValidity() && val(f,'progress') && val(f,'character') && val(f,'quest');
  f.elements.output.value = available ? buildReport(f) : '';
  copyReport.disabled = !available;
  reportPreview.hidden = !available;
  reportStatus.textContent = available ? 'Report ready to copy.' : '';
}

function updateReportMode() {
  document.getElementById('report-manual-details').hidden = Boolean(imported);
  document.getElementById('quest-assigned-display').hidden = !imported;
  document.getElementById('report-original').hidden = !imported;
  clearButton.hidden = !imported;
  manualButton.hidden = Boolean(imported) || !f.hidden;
  rank.disabled = Boolean(imported);
  for (const name of identityFields) f.elements[name].readOnly = Boolean(imported);
}

function tryImport(confirmed) {
  const raw = assignmentInput.value.trim();
  if (!raw) {
    importStatus.textContent = imported ? 'The current assignment remains loaded.' : '';
    return;
  }

  try {
    const assignment = UDLAssignment.decode(raw);
    const unchanged = imported && UDLAssignment.encode(imported) === UDLAssignment.encode(assignment);
    if (!unchanged && progressFields.some(name=>val(f,name))) {
      if (!confirmed) {
        importStatus.textContent = 'Select Load assignment to replace the open report.';
        return;
      }
      if (!confirm('Replace the progress report you have already entered?')) return;
    }
    if (!unchanged) {
      imported = assignment;
      rank.value = assignment.rank;
      renderRank();
      const quest = mortalQuestParts(assignment.quest);
      for (const name of identityFields) f.elements[name].value = name==='quest' ? quest.name : assignment[name];
      for (const name of progressFields) f.elements[name].value = '';
      f.elements.state.value = 'In progress';
      f.elements.attest.checked = false;
      document.getElementById('quest-name-display').textContent = quest.name;
      const identifier = document.getElementById('quest-id-display');
      identifier.textContent = quest.id ? 'Quest ID: '+quest.id : '';
      identifier.hidden = !quest.id;
      document.getElementById('report-assigned-member').textContent = assignment.character+' / '+assignment.rank+' - '+assignment.knight;
      document.getElementById('import-details').textContent = [
        'Assignment ID: '+assignment.assignment,
        'Objectives: '+assignment.objectives,
        'Evidence required: '+assignment.proof,
        'Review date: '+assignment.deadline,
        'Proposed Favor: '+assignment.favor
      ].join('\n\n');
    }
    f.hidden = false;
    reportAssignment.open = false;
    updateReportMode();
    updateReport();
    importStatus.textContent = 'Assignment loaded. Confirm it with the issuing Knight.';
    f.elements.progress.focus({preventScroll:true});
  } catch (error) {
    importStatus.textContent = confirmed ? error.message : 'Paste a complete assignment package or code.';
    if (imported) importStatus.textContent += ' The current assignment remains loaded.';
  }
}

rank.addEventListener('change', () => { renderRank(); updateReport(); });
manualButton.onclick = () => {
  f.hidden = false;
  reportAssignment.open = false;
  updateReportMode();
  f.elements.character.focus();
};
clearButton.onclick = () => {
  imported = null;
  for (const name of [...identityFields,...progressFields]) f.elements[name].value = '';
  f.elements.state.value = 'In progress';
  f.elements.attest.checked = false;
  f.hidden = true;
  assignmentInput.value = '';
  reportAssignment.open = true;
  importStatus.textContent = '';
  updateReportMode();
  updateReport();
  assignmentInput.focus({preventScroll:true});
};
document.getElementById('import-code').onclick = () => tryImport(true);
assignmentInput.addEventListener('input', () => tryImport(false));

wire(f, buildReport);
f.addEventListener('input', updateReport);
f.addEventListener('change', updateReport);
copyReport.onclick = async () => {
  const output = f.elements.output;
  const value = output.value;
  if (!value) return;
  try {
    await navigator.clipboard.writeText(value);
    if (output.value === value) reportStatus.textContent = 'Copied. Send your report privately to the issuing Knight.';
  } catch {
    if (output.value !== value) return;
    reportPreview.open = true;
    output.focus();
    output.select();
    reportStatus.textContent = 'Copy the selected report manually.';
  }
};
renderRank();
UDLCatalog.load('../editions/data.json').then(catalog=>{
  data = catalog;
  renderRank();
  updateReport();
}).catch(()=>{
  document.getElementById('stages').textContent = 'Progression catalog unavailable. Reload to retry.';
});
