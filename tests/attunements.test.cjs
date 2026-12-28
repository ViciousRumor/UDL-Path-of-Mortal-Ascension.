const test=require('node:test');
const assert=require('node:assert');
const fs=require('fs');
const data=JSON.parse(fs.readFileSync('handbook/proposals/attunements.json','utf8'));
test('Attunement walkthroughs are complete, short and plain',()=>{
 assert.ok(data.walkthroughs.length>=12);
 const keys=new Set();
 for(const w of data.walkthroughs){
  assert.ok(!keys.has(w.key),w.key+' is unique');keys.add(w.key);
  for(const f of ['name','kind','opens'])assert.ok(typeof w[f]==='string'&&w[f],w.key+' has '+f);
  assert.ok(['Attunement','Key','Summon'].includes(w.kind));
  assert.ok(Number.isInteger(w.level)&&w.level>=1&&w.level<=60);
  assert.equal(!!w.item,Number.isInteger(w.itemId),w.key+' item and id go together');
  assert.ok(w.steps.length>=1);
  for(const s of w.steps)for(const text of [s.text,s.where,s.quest,w.opens,w.note].filter(Boolean)){
   assert.ok(text.length<=110,w.key+': one line');
   assert.doesNotMatch(text,/[\u00B7\u2014\u2013\u2192\u2026]|\n/,w.key+': plain punctuation');
  }
 }
});
