const test=require('node:test');
const assert=require('node:assert');
const fs=require('fs');
const data=JSON.parse(fs.readFileSync('handbook/proposals/boss-briefings.json','utf8'));
const lua=fs.readFileSync('addon/UDLBlackLedger/Sacrifice.lua','utf8');
const block=lua.slice(lua.indexOf('ns.DUNGEON_BOSSES'),lua.indexOf('ns.DUNGEON_ALIASES'));
const dungeons=[...block.matchAll(/\["([^"]+)"\] = \{bosses = \{([^}]*)\}/g)].map(m=>[m[1],[...m[2].matchAll(/"([^"]+)"/g)].map(b=>b[1])]);

test('Every dungeon boss the Black Ledger tracks has a briefing entry, and only raids and optional encounters stand beside them',()=>{
 assert.equal(dungeons.length,29);
 assert.deepEqual(Object.keys(data.dungeons).filter(n=>!data.dungeons[n].raid).sort(),dungeons.map(d=>d[0]).sort());
 for(const [name,bosses] of dungeons){
  // Jed is rare and Lord Valthalak is summoned. Both have cards but neither is needed for a clear.
  const optional=name==='Upper Blackrock Spire'?['Jed Runewatcher','Lord Valthalak']:[];
  assert.deepEqual(Object.keys(data.dungeons[name].bosses).sort(),[...bosses,...optional].sort(),name);
 }
});

test('Cards are at most three short one-line facts, and empty only for a boss listed as unknown',()=>{
 for(const [name,d] of Object.entries(data.dungeons))for(const [boss,card] of Object.entries(d.bosses)){
  assert.ok(card.length<=3,boss+' has at most 3 lines');
  assert.equal(card.length===0,(d.unknown||[]).includes(boss),name+': '+boss+' has a card unless listed as unknown');
  for(const line of card){
   assert.ok(line.length<=100,boss+': line fits the tracker');
   assert.doesNotMatch(line,/[\u00B7\u2014\u2013\u2192\u2026]|\n/,boss+': plain punctuation');
   assert.match(line,/[.:]$|\.$/,boss+': ends as a sentence');
  }
 }
});
