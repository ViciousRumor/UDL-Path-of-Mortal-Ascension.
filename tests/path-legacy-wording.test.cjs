// Legacy Points are out of the Path (owner decision, December 12, 2026). The Path pages ask for
// Legacy Challenges through Path quests, and in-game Legacy Points never count toward Favor.
const test = require('node:test');
const assert = require('node:assert');
const fs = require('fs');
const path = require('path');
const root = path.join(__dirname, '..');
const read = f => fs.readFileSync(path.join(root, f), 'utf8');

test('the Path pages ask for Legacy Challenges, not Legacy Points or a spending cap', () => {
  for (const f of ['editions/ascension-path.js', 'editions/rank-rules.js', 'editions/promotion-readiness.js']) {
    const s = read(f);
    assert.ok(!/Legacy Points across|spending cap/.test(s), f + ' still asks for Legacy Points');
  }
  const quickRef = read('knights/index.html').match(/<summary>Initiate<\/summary><p>[^<]*<\/p>[\s\S]*?<summary>Squire<\/summary><p>[^<]*<\/p>/);
  assert.ok(quickRef, 'the Knight quick reference lists Initiate and Squire');
  assert.ok(!/Legacy Points|spending cap/.test(quickRef[0]), 'the Knight quick reference still asks for Legacy Points');
  assert.ok(/Legacy Challenges/.test(read('editions/ascension-path.js')), 'the planner names Legacy Challenges');
});
