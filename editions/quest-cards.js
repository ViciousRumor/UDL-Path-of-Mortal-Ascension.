const UDLQuestCards = (() => {
  function element(tag, text) {
    const node = document.createElement(tag);
    if (text !== undefined) node.textContent = text;
    return node;
  }

  function trigger(quest, tag = 'button') {
    const node = element(tag);
    if (tag === 'button') node.type = 'button';
    node.className = 'ascension-node';
    const symbol = element('span',
      {PvP: '⚔', PvE: '⛨', Legacy: '◆', Professions: '⚒', Logistics: '⚒'}[quest.activity] || '☠');
    symbol.setAttribute('aria-hidden', 'true');
    const reward = quest.favor + (quest.type === 'Campaign' ? ' potential Favor' : ' Favor');
    node.append(symbol, element('strong', quest.name), element('small', reward));
    return node;
  }

  function textParts(quest) {
    const lines = quest.body.split(/\r?\n/);
    const objectives = Array.isArray(quest.objectives) && quest.objectives.length
      ? quest.objectives
      : lines.filter(line => /^\s*-\s+/.test(line)).map(line => line.replace(/^\s*-\s+/, ''));
    const narrative = lines.filter(line => !/^\s*-\s+/.test(line) && line.trim() !== 'Objectives:').join('\n').trim();
    return {narrative, objectives};
  }

  function displayText(value) {
    return value.trim().replace(/;$/, '.').replace(/^>\s*/gm, '').replace(/\*\*([^*]+)\*\*/g, '$1').replace(/\n{3,}/g, '\n\n');
  }

  function appendList(panel, heading, items, listTag) {
    if (!items.length) return;
    const list = element(listTag);
    for (const item of items) list.append(element('li', displayText(item)));
    panel.append(element('h4', heading), list);
  }

  function questLinks(quest, cardId, chapterId) {
    const actions = element('div');
    actions.className = 'handbook-share';
    const link = element('a', 'Link to this quest');
    link.href = '#' + cardId;
    link.setAttribute('aria-label', 'Link to ' + quest.name);
    const button = element('button', 'Copy quest link');
    button.type = 'button';
    button.className = 'handbook-copy-link';
    button.dataset.copyFragment = cardId;
    const status = element('span');
    status.setAttribute('role', 'status');
    const field = element('input');
    field.type = 'text';
    field.setAttribute('aria-label', 'Quest link');
    field.readOnly = true;
    field.hidden = true;
    const chapter = element('a', 'Back to chapter');
    chapter.className = 'handbook-parent-link';
    chapter.href = '#' + chapterId;
    actions.append(link, button, status, field, chapter);
    return actions;
  }

  function questNeighbor(quest, relation, label) {
    const link = element('a');
    link.href = '#quest-' + quest.id;
    link.rel = relation;
    link.append(element('small', label), element('span', quest.name));
    return link;
  }

  function handbookGroup(quests, chapterId, groupId = chapterId) {
    const grid = element('div');
    grid.className = 'ascension-nodes handbook-quests';
    for (const [index, quest] of quests.entries()) {
      const card = element('details');
      card.className = 'handbook-quest';
      card.name = groupId;
      card.dataset.questId = quest.id;
      card.id = 'quest-' + quest.id;
      const panel = element('div');
      panel.className = 'handbook-quest-panel';
      const {narrative, objectives} = textParts(quest);
      const requirements = objectives.length ? objectives : [quest.body];
      const extraSteps = (quest.completionSteps || []).filter(step => !requirements.includes(step));
      const metadata = element('p', [quest.rank, quest.type, quest.activity].join(' · ') + ' · ');
      metadata.className = 'handbook-quest-meta';
      metadata.append(element('span', quest.id));
      panel.append(metadata);
      if (narrative && !requirements.includes(narrative)) {
        const flavor = element('p', displayText(narrative));
        flavor.className = 'handbook-quest-narrative';
        panel.append(flavor);
      }
      appendList(panel, 'Objectives', requirements, 'ul');
      appendList(panel, 'Before and after the quest', extraSteps, 'ol');
      panel.append(element('h4', 'Evidence and verification'), element('p', quest.verification));
      if (quest.instructionStatus) panel.append(element('p', quest.instructionStatus + '.'));
      panel.append(element('p', 'Catalog status: ' + quest.status.replace(/\.$/, '') + '.'));
      panel.append(questLinks(quest, card.id, chapterId));
      const previous = quests[index - 1];
      const next = quests[index + 1];
      if (previous || next) {
        const navigation = element('div');
        navigation.className = 'handbook-sequence handbook-quest-navigation';
        if (previous) navigation.append(questNeighbor(previous, 'prev', 'Previous quest'));
        if (next) navigation.append(questNeighbor(next, 'next', 'Next quest'));
        panel.append(navigation);
      }
      card.append(trigger(quest, 'summary'), panel);
      grid.append(card);
    }
    return grid;
  }

  return Object.freeze({trigger, textParts, handbookGroup});
})();
