'use strict';

(() => {
  const root = document.getElementById('epic-customization');
  if (!root) return;
  const field = id => document.getElementById('epic-' + id);
  const pathInput = field('path');
  const savedChoice = field('saved-path');
  const loadSaved = field('load-saved');
  const status = field('status');
  const fields = UDLEpic.chapters.map((name, index) => {
    const label = document.createElement('label');
    const input = document.createElement('textarea');
    input.rows = 3;
    input.id = 'epic-chapter-' + index;
    label.htmlFor = input.id;
    label.textContent = name;
    field('chapters').append(label, input);
    return input;
  });

  fetch('../editions/data.json').then(response => {
    if (!response.ok) throw Error('Catalog unavailable');
    return response.json();
  }).then(({quests}) => {
    const historyKey = 'udl-path-decisions-v1';
    let saved = [];
    // The Mentor chooses the Epic Quest with the Squire (owner decision, December 15, 2026).
    // The Squire's proposal, if the Path has one, is where it starts.
    const frameworks = quests.filter(q => q.type === 'Epic' && q.rank === 'Squire');
    const pick = document.createElement('select');
    pick.id = 'epic-quest';
    pick.setAttribute('aria-label', 'Epic Quest framework');
    pick.add(new Option('Choose the Epic Quest with your Squire', ''));
    for (const q of frameworks) pick.add(new Option(q.name, q.id));
    pick.disabled = true;
    const pickLabel = document.createElement('label');
    pickLabel.htmlFor = pick.id;
    pickLabel.textContent = 'Epic Quest';
    field('framework').before(pickLabel, pick);
    let loaded = null;
    function showFramework() {
      const quest = frameworks.find(q => q.id === pick.value);
      field('framework').textContent = loaded.draft.character + ': ' + (quest ? quest.name : 'no Epic Quest chosen yet') +
        '\nAssigned Mentor: ' + loaded.draft.mentor + (quest ? '\n' + quest.body : '');
    }
    pick.onchange = () => { if (loaded) showFramework(); };

    function approvedPath(record) {
      if (record?.schema !== 'udl.ascension-council-review' || record.status !== 'Approved' ||
          record.review?.outcome !== 'Approved' || record.draft?.rank !== 'Squire') {
        throw Error('Approved Squire Path required');
      }
      UDLPathReview.councilReview(record.draft, quests, record.mentorReview, {...record.review, confirmed:true});
      return record;
    }

    function showSavedPaths() {
      const selected = savedChoice.value ? saved[Number(savedChoice.value)]?.draft.draftId : null;
      try {
        const history = JSON.parse(localStorage.getItem(historyKey) || '[]');
        if (!Array.isArray(history)) throw Error('Invalid stored Path history');
        saved = history.filter(record => {
          try {
            approvedPath(record);
            return true;
          } catch {
            return false;
          }
        });
      } catch {
        saved = [];
      }
      const placeholder = saved.length ? 'Choose a saved Path' : 'No approved Squire Paths saved in this browser';
      savedChoice.replaceChildren(new Option(placeholder, ''));
      saved.forEach((record, index) => {
        const option = new Option(record.draft.character + ' - ' + record.review.reference, String(index));
        savedChoice.add(option);
        if (record.draft.draftId === selected) savedChoice.value = option.value;
      });
      savedChoice.disabled = saved.length === 0;
      loadSaved.disabled = !savedChoice.value;
    }

    function inspectPath() {
      const record = approvedPath(JSON.parse(pathInput.value));
      loaded = record;
      pick.disabled = false;
      pick.value = frameworks.some(q => q.id === record.draft.proposedEpicQuestId) ? record.draft.proposedEpicQuestId : '';
      if (!field('mentor').value.trim()) field('mentor').value = record.draft.mentor;
      showFramework();
      status.textContent = pick.value ? 'Path loaded. Confirm the Epic Quest, then customize all six chapters.'
        : 'Path loaded. Choose the Epic Quest with your Squire, then customize all six chapters.';
    }

    function run(action) {
      try {
        action();
      } catch (error) {
        status.textContent = error.message;
      }
    }

    showSavedPaths();
    window.addEventListener('storage', event => {
      if (event.key === historyKey || event.key === null) showSavedPaths();
    });
    savedChoice.onchange = () => { loadSaved.disabled = !savedChoice.value; };
    loadSaved.onclick = () => run(() => {
      const record = saved[Number(savedChoice.value)];
      if (!savedChoice.value || !record) return;
      const text = JSON.stringify(record, null, 2);
      if (pathInput.value.trim() && pathInput.value !== text) {
        throw Error('Clear the current Path field before loading a different saved Path.');
      }
      if (pathInput.value !== text) {
        pathInput.value = text;
        pathInput.dispatchEvent(new Event('input', {bubbles:true}));
      }
      inspectPath();
    });
    field('inspect').onclick = () => run(inspectPath);
    field('generate').onclick = () => run(() => {
      const record = UDLEpic.customize(approvedPath(JSON.parse(pathInput.value)), quests, {
        questId: pick.value || undefined,
        mentor: field('mentor').value,
        confirmed: field('confirm').checked,
        reference: field('reference').value,
        benefit: field('benefit').value,
        evidence: field('evidence').value,
        chapters: fields.map((input, index) => ({name:UDLEpic.chapters[index], objective:input.value}))
      });
      field('output').value = JSON.stringify(record, null, 2);
      status.textContent = 'Customization prepared for manual Inner Council review. No approval or Favor recorded.';
    });
    root.addEventListener('input', event => {
      if (event.target === field('output') || event.target === savedChoice) return;
      if (event.target === pathInput) { loaded = null; pick.value = ''; pick.disabled = true; }
      field('output').value = '';
      if (event.target === pathInput) {
        field('framework').textContent = 'Inspect the new Path.';
        for (const input of fields) input.value = '';
        for (const id of ['benefit', 'evidence', 'reference', 'mentor']) field(id).value = '';
      }
      if (event.target !== field('confirm')) field('confirm').checked = false;
      status.textContent = 'Inputs changed. Prepare a fresh record.';
    });
    status.textContent = 'Ready.';
  }).catch(error => { status.textContent = error.message; });
})();
