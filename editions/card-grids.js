'use strict';

(() => {
  if (!('ResizeObserver' in window)) return;

  const layouts = [
    {selector: '.codex-tool-grid, .archive-tool-grid', minimum: 150, maximum: 4},
    {selector: '.ascension-nodes:not(.sacred-grid), .udl-review-grid', minimum: 130},
    {selector: '.chapter-tabs', minimum: 155},
    {selector: '.admin-jump, .udl-editions, .handbook-sequence', minimum: 160, maximum: 3},
    {selector: '.metrics, .tiles, .workflow-links', minimum: 180},
    {selector: '.codex-metrics, .codex div.links', minimum: 180, maximum: 2},
    {selector: '.legacy-grid', minimum: 180, maximum: 3},
    {selector: '.ledger-nav', minimum: 210},
    {selector: '.toc, .admin-grid', minimum: 240}
  ];
  const selector = layouts.map(layout => layout.selector).join(', ');
  const grids = new Map();
  const pending = new Set();
  let animationFrame;

  function placeCards(cards, columns, row) {
    const rowCount = Math.ceil(cards.length / columns);
    if (!rowCount) return row;
    const baseSize = Math.floor(cards.length / rowCount);
    const extras = cards.length % rowCount;
    let index = 0;
    for (let rowIndex = 0; rowIndex < rowCount; rowIndex++) {
      const size = baseSize + Number(rowIndex < extras);
      const start = columns - size + 1;
      for (let offset = 0; offset < size; offset++) {
        const {style} = cards[index++];
        style.setProperty('--card-grid-start', start + offset * 2);
        style.setProperty('--card-grid-row', row);
      }
      row++;
    }
    return row;
  }

  function layoutGrid(grid, {width, minimum, maximum = Infinity}) {
    if (width <= 0) return;
    const cards = [...grid.children].filter(card => !card.hidden && getComputedStyle(card).display !== 'none');
    if (!cards.length) return;
    const gap = parseFloat(getComputedStyle(grid).columnGap) || 0;
    const capacity = Math.max(1, Math.min(maximum, Math.floor((width + gap) / (minimum + gap))));
    const columns = Math.ceil(cards.length / Math.ceil(cards.length / capacity));
    grid.style.setProperty('--card-grid-tracks', columns * 2);
    grid.dataset.cardGrid = '';
    let row = 1;
    let collapsed = [];

    for (const card of cards) {
      if (!card.matches('.handbook-quest[open]')) {
        collapsed.push(card);
        continue;
      }
      row = placeCards(collapsed, columns, row);
      collapsed = [];
      card.style.setProperty('--card-grid-row', row++);
    }
    placeCards(collapsed, columns, row);
  }

  function schedule(grid) {
    if (!grids.has(grid)) return;
    pending.add(grid);
    if (animationFrame) return;
    animationFrame = requestAnimationFrame(() => {
      animationFrame = undefined;
      for (const grid of pending) {
        const dimensions = grids.get(grid);
        if (dimensions) layoutGrid(grid, dimensions);
      }
      pending.clear();
    });
  }

  const resize = new ResizeObserver(entries => {
    for (const {target, contentRect} of entries) {
      const grid = grids.get(target);
      if (!grid || grid.width === contentRect.width) continue;
      grid.width = contentRect.width;
      schedule(target);
    }
  });

  function observe(grid) {
    if (grids.has(grid)) return;
    const layout = layouts.find(({selector}) => grid.matches(selector));
    grids.set(grid, {...layout, width: 0});
    resize.observe(grid);
  }

  document.querySelectorAll(selector).forEach(observe);
  new MutationObserver(records => {
    for (const record of records) {
      const grid = record.target.closest(selector);
      schedule(grid);
      for (const node of record.addedNodes) {
        if (!(node instanceof Element)) continue;
        if (node.matches(selector)) observe(node);
        node.querySelectorAll(selector).forEach(observe);
      }
      for (const node of record.removedNodes) {
        if (!(node instanceof Element) || node.isConnected) continue;
        const removed = [...node.querySelectorAll(selector)];
        if (grids.has(node)) removed.push(node);
        for (const grid of removed) {
          resize.unobserve(grid);
          grids.delete(grid);
          pending.delete(grid);
        }
      }
    }
  }).observe(document.body, {subtree: true, childList: true, attributes: true, attributeFilter: ['hidden', 'open']});
})();
