// Draws the line icons of the Modern skin, white on clear, 32 by 32 each, four to a row and eight rows.
// The shapes are the ones in design/final-look/source. Run: node tools/build-modern-icons.cjs out.png
// then: python3 tools/build-modern-art.py --icons out.png
const { chromium } = require('playwright');
const ICONS = [
  ['home', '<path d="M3 11l9-7 9 7v9h-6v-6H9v6H3z"/>'],
  ['path', '<path d="M12 21V8M12 8L7 4M12 8l5-4M12 14l-4-3M12 14l4-3"/>'],
  ['guild', '<path d="M5 21V4h12l-2 4 2 4H5"/>'],
  ['pvp', '<path d="M4 4l12 12M20 4L8 16M14 18l4-4M6 14l4 4"/>'],
  ['pve', '<path d="M12 3a7.5 7.5 0 0 0-7.5 7.5c0 2.6 1.3 4.3 3 5.3V19h9v-3.2c1.7-1 3-2.7 3-5.3A7.5 7.5 0 0 0 12 3z"/><circle cx="9" cy="11" r="1.4"/><circle cx="15" cy="11" r="1.4"/><path d="M10.5 19v-2M13.5 19v-2"/>'],
  ['order', '<path d="M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6z"/>'],
  ['council', '<path d="M4 18h16l1-10-5 4-4-7-4 7-5-4z"/>'],
  ['settings', '<circle cx="12" cy="12" r="3.5"/><path d="M12 2v4M12 18v4M2 12h4M18 12h4M5 5l3 3M16 16l3 3M19 5l-3 3M8 16l-3 3"/>'],
  ['search', '<circle cx="10.5" cy="10.5" r="6.5" stroke-width="2.4"/><path d="M15.5 15.5L21 21" stroke-width="2.4"/>'],
  ['close', '<path d="M5 5l14 14M19 5L5 19" stroke-width="2.5"/>'],
  ['calendar', '<rect x="4" y="5" width="16" height="15"/><path d="M4 10h16M8 3v4M16 3v4"/>'],
  ['help', '<path d="M8.5 9a3.5 3.5 0 1 1 5.2 3c-1 .6-1.7 1.3-1.7 2.5" stroke-width="2.4"/><circle cx="12" cy="18.5" r=".6" stroke-width="2.4"/>'],
  // 0.234.0: the three marks. Check is done or yours, plus is click to add, lock is locked. The ring is not done yet.
  ['check', '<circle cx="12" cy="12" r="9.5" fill="#fff" stroke="none"/><path d="M7.5 12.5l3.2 3.2 5.8-7" stroke="#000" stroke-width="2.4"/>'],
  ['ring', '<circle cx="12" cy="12" r="8.5"/>'],
  ['lock', '<rect x="6" y="11" width="12" height="9" rx="1.5"/><path d="M8.5 11V8a3.5 3.5 0 0 1 7 0v3"/>'],
  ['plus', '<path d="M12 6v12M6 12h12"/>'],
  // 0.243.0: the search results and the floating pieces.
  ['coin', '<circle cx="12" cy="12" r="8"/><path d="M12 7v10M9 9.5h4.5a1.8 1.8 0 010 3.6H9.5"/>'],
  ['target', '<circle cx="12" cy="12" r="7"/><path d="M12 2v5M12 17v5M2 12h5M17 12h5"/>'],
  ['bell', '<path d="M6 17V11a6 6 0 0112 0v6l2 2H4zM10 21h4"/>'],
  ['doc', '<path d="M6 3h12v18H6zM9 8h6M9 12h6M9 16h3"/>'],
  ['people', '<circle cx="9" cy="9" r="3"/><path d="M3 20c0-4 3-6 6-6s6 2 6 6"/><circle cx="17" cy="8" r="2.5"/><path d="M16 14c3 0 5 2 5 5"/>'],
  ['camera', '<rect x="3" y="7" width="18" height="13"/><circle cx="12" cy="13.5" r="3.5"/><path d="M8 7l2-3h4l2 3"/>'],
  ['helm', '<path d="M12 3c-5 0-8 4-8 9v9h16v-9c0-5-3-9-8-9z"/><path d="M8 13c0-3 2-5 4-5s4 2 4 5v4H8z"/>'],
  ['down', '<path d="M6 9l6 6 6-6" stroke-width="2.4"/>'],
];
(async () => {
  const cells = ICONS.map(([, d], i) => `<svg style="position:absolute;left:${(i % 4) * 32}px;top:${Math.floor(i / 4) * 32}px" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${d}</svg>`).join('');
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 128, height: 256 }, deviceScaleFactor: 1 });
  await p.setContent(`<body style="margin:0;background:transparent">${cells}</body>`);
  await p.screenshot({ path: process.argv[2], omitBackground: true });
  await b.close();
  console.log(ICONS.map(i => i[0]).join(' '));
})();
