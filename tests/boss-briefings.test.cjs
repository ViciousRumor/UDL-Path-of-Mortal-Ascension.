const test=require('node:test');
const assert=require('node:assert');
const fs=require('fs');
const data=JSON.parse(fs.readFileSync('handbook/proposals/boss-briefings.json','utf8'));
const lua=fs.readFileSync('addon/UDLBlackLedger/Sacrifice.lua','utf8');
const block=lua.slice(lua.indexOf('ns.DUNGEON_BOSSES'),lua.indexOf('ns.DUNGEON_ALIASES'));
const dungeons=[...block.matchAll(/\["([^"]+)"\] = \{bosses = \{([^}]*)\}/g)].map(m=>[m[1],[...m[2].matchAll(/"([^"]+)"/g)].map(b=>b[1])]);

test('Every dungeon boss the Black Ledger tracks has a briefing entry, and no others',()=>{
 assert.ok(dungeons.length>20);
 assert.deepEqual(Object.keys(data.dungeons).sort(),dungeons.map(d=>d[0]).sort());
 for(const [name,bosses] of dungeons)assert.deepEqual(Object.keys(data.dungeons[name].bosses).sort(),[...bosses].sort(),name);
});

test('Cards are at most three short one-line facts, and blank only where the dungeon is marked blank',()=>{
 for(const [name,d] of Object.entries(data.dungeons))for(const [boss,card] of Object.entries(d.bosses)){
  assert.ok(card.length<=3,boss+' has at most 3 lines');
  if(!d.blank)assert.ok(card.length>=1,name+': '+boss+' has a card');
  else assert.equal(card.length,0,name+' starts blank');
  for(const line of card){
   assert.ok(line.length<=100,boss+': line fits the tracker');
   assert.doesNotMatch(line,/[\u00B7\u2014\u2013\u2192\u2026]|\n/,boss+': plain punctuation');
   assert.match(line,/[.:]$|\.$/,boss+': ends as a sentence');
  }
 }
});
