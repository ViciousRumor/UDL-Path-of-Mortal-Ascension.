'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('fs');
const path=require('path');
const box=require('../editions/record-box.js');
const read=f=>fs.readFileSync(path.join(__dirname,'..',f),'utf8');
const pages={mortals:read('mortals/index.html'),knights:read('knights/index.html'),leadership:read('leadership/index.html')};
const scripts=fs.readdirSync(path.join(__dirname,'..','editions')).filter(f=>f.endsWith('.js')).map(f=>read('editions/'+f)).join('\n');

test('Every routing target exists on its site',()=>{
 for(const [schema,route] of Object.entries(box.ROUTES)){
  for(const [site,fields] of Object.entries(route.fields)){
   assert.ok(box.SITES[site],schema+' names a known site');
   for(const f of fields){
    if(f.id)assert.match(pages[site],new RegExp('id="'+f.id+'"'),schema+' → '+site+' #'+f.id);
    else assert.ok(scripts.includes("'aria-label','"+f.aria+"'"),schema+' → '+site+' ['+f.aria+']');
   }
  }
 }
});

test('Every record schema the sites produce has a route',()=>{
 const produced=new Set([...scripts.matchAll(/schema:\s*'(udl\.[a-z-]+)'/g)].map(m=>m[1]));
 for(const schema of produced)if(schema!=='udl.path-history')assert.ok(box.ROUTES[schema],schema);
});

test('Codes are decoded and routed',()=>{
 const code='UDL1:'+encodeURIComponent(JSON.stringify({v:1,character:'Synthetic',rank:'Initiate',quest:'UDL-I-0001 The Covenant of Bones'}));
 const info=box.identify(code);
 assert.equal(info.ok,true);
 assert.equal(info.label,'Quest assignment');
 assert.equal(info.home,'mortals');
 assert.equal(info.facts.character,'Synthetic');
 assert.equal(box.identify('UDLD1:%7Bbroken').ok,false);
});

test('Every Path draft goes to Inner Council; a Mentor note goes there too',()=>{
 const squire=box.identify(JSON.stringify({schema:'udl.ascension-plan',version:1,rank:'Squire',character:'S'}));
 assert.equal(squire.home,'leadership');assert.match(squire.who,/^Inner Council/);
 const note=box.identify(JSON.stringify({schema:'udl.ascension-mentor-note',version:1,draft:{character:'S',rank:'Squire'},note:{mentor:'M',text:'Advice'}}));
 assert.equal(note.home,'leadership');assert.equal(note.who,'Inner Council');
 const initiate=box.identify(JSON.stringify({schema:'udl.ascension-plan',version:1,rank:'Initiate',character:'I'}));
 assert.equal(initiate.home,'leadership');assert.equal(initiate.who,'Inner Council');
 const returned=box.identify(JSON.stringify({schema:'udl.ascension-mentor-review',version:1,status:'Revision required',draft:{character:'S',rank:'Squire'}}));
 assert.equal(returned.home,'mortals');assert.equal(returned.facts.character,'S');
});

test('Lists, mixed lists and unknown records',()=>{
 const list=box.identify(JSON.stringify([{schema:'udl.deed-review'},{schema:'udl.deed-review'}]));
 assert.equal(list.ok,true);assert.equal(list.count,2);assert.match(list.label,/2 records/);
 assert.match(box.identify(JSON.stringify([{schema:'udl.deed-review'},{schema:'udl.favor-credit'}])).error,/mixes/);
 assert.match(box.identify(JSON.stringify({schema:'udl.unknown'})).error,/not recognised/);
 assert.match(box.identify('hello').error,/not a UDL record/);
 assert.match(box.identify('   ').error,/Paste a record/);
 assert.match(box.identify('[]').error,/empty/);
});

test('Site detection follows the folder',()=>{
 assert.equal(box.siteOf('/mortals/'),'mortals');
 assert.equal(box.siteOf('/UDL-Path-of-Mortal-Ascension./leadership/index.html'),'leadership');
 assert.equal(box.siteOf('/'),null);
 assert.equal(box.siteOf('/preview/'),null);
});

test('Each working site hosts the record box once',()=>{
 for(const [site,html] of Object.entries(pages)){
  assert.equal((html.match(/id="record-box-host"/g)||[]).length,1,site);
  assert.match(html,/editions\/record-box\.js/,site);
 }
});
