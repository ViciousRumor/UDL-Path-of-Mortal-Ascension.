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

  function questLink(cardId) {
    const actions = element('div');
    actions.className = 'handbook-share';
    const link = element('a', 'Copy quest link');
    link.href = '#' + cardId;
    link.className = 'handbook-copy-link';
    const status = element('span');
    status.setAttribute('role', 'status');
    const field = element('input');
    field.type = 'text';
    field.setAttribute('aria-label', 'Quest link');
    field.readOnly = true;
    field.hidden = true;
    actions.append(link, status, field);
    return actions;
  }

  function questNeighbor(quest, relation, label) {
    const link = element('a');
    link.href = '#quest-' + quest.id;
    link.rel = relation;
    link.append(element('small', label), element('span', quest.name));
    return link;
  }

  function handbookGroup(quests, groupId) {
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
      const metadata = element('p', [quest.rank, quest.type === 'Elective' ? 'Sworn Oath' : quest.type, quest.activity].join(' · ') + ' · ');
      metadata.className = 'handbook-quest-meta';
      metadata.append(element('span', quest.id));
      panel.append(metadata);
      const order = UDLCatalog.sacredOrder(quest);
      if (order) panel.append(element('p', 'Sacred Order · ' + order));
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
      panel.append(questLink(card.id));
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

  function sacredSection(source, markdown) {
    const list = /^(?:- [^\r\n]+ \| [^\r\n]+(?:\r?\n|$))+/m.exec(source);
    if (!list) return markdown(source);
    const grid = element('div');
    grid.className = 'ascension-nodes sacred-grid';
    for (const row of list[0].trimEnd().split(/\r?\n/)) {
      const delimiter = row.indexOf(' | ');
      const title = row.slice(2, delimiter);
      const description = row.slice(delimiter + 3);
      const card = element('details');
      card.className = 'sacred-card';
      const summary = element('summary');
      summary.className = 'ascension-node';
      summary.append(element('strong', title));
      const panel = element('div', description);
      panel.className = 'sacred-card-description';
      card.append(summary, panel);
      grid.append(card);
    }
    return markdown(source.slice(0, list.index)) + grid.outerHTML +
      markdown(source.slice(list.index + list[0].length));
  }

  return Object.freeze({trigger, textParts, handbookGroup, sacredSection});
})();
