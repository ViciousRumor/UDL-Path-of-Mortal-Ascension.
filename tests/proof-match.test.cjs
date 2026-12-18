const test=require('node:test');
const assert=require('node:assert/strict');
const P=require('../editions/proof-match.js');
const evidence=['Game log:','[BL-PROOF] 2026-12-18 02:40:09 - WoWScrnShot_121726_204009.jpg, Vigil, Squire','[BL-LOG 1] other'].join('\n');
test('Uploads match Black Ledger proof records by file name',()=>{
 assert.equal(P.records(evidence).length,1);
 const r=P.match(evidence,['C:\\Games\\Screenshots\\WoWScrnShot_121726_204009.jpg','WoWScrnShot_121726_204010.jpg','cat.png']);
 assert.equal(r.results[0].record.character,'Vigil');
 assert.equal(r.results[1].record,null,'one record matches one upload');
 assert.equal(r.results[2].record,null);
 assert.equal(r.missing.length,0);
 const near=P.match(evidence,['WoWScrnShot_121726_204011.jpg']);
 assert.equal(near.results[0].record.file,'WoWScrnShot_121726_204009.jpg','a name two seconds off still matches');
 assert.equal(P.match(evidence,[]).missing.length,1,'a capture with no upload is listed as missing');
});
