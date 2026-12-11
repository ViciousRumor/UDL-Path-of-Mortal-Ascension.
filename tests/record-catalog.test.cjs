'use strict';
// The Black Ledger record catalog in docs/data-exchange-standard.md lists every record the sites exchange, and nothing else.
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const root=path.join(__dirname,'..');
const box=require('../editions/record-box.js');

const doc=fs.readFileSync(path.join(root,'docs/data-exchange-standard.md'),'utf8');
const catalogText=doc.slice(doc.indexOf('## Black Ledger record catalog'),doc.indexOf('## Existing version 1 formats'));
const listed=new Set([...catalogText.matchAll(/^\| `(udl\.[a-z-]+|UDL[A-Z0-9]*:)/gm)].map(m=>m[1].replace(/:$/,'')));

const produced=new Set();
for(const dir of ['editions','leadership','knights','mortals']){
 for(const file of fs.readdirSync(path.join(root,dir))){
  if(!/\.(js|html)$/.test(file))continue;
  const text=fs.readFileSync(path.join(root,dir,file),'utf8');
  for(const m of text.matchAll(/schema\s*:\s*['"](udl\.[a-z-]+)['"]/g))produced.add(m[1]);
  for(const m of text.matchAll(/(?:SCHEMA|schema)\s*=\s*['"](udl\.[a-z-]+)['"]/g))produced.add(m[1]);
 }
}

test('Catalog section exists and lists records',()=>{
 assert.ok(catalogText.length>500);
 assert.ok(listed.size>=20,'catalog rows: '+listed.size);
});

test('Every record type in the code is in the catalog',()=>{
 for(const schema of [...produced,...Object.keys(box.ROUTES)])assert.ok(listed.has(schema),'Missing from the catalog: '+schema);
});

test('Every catalog entry exists in the code',()=>{
 for(const name of listed)assert.ok(produced.has(name)||box.ROUTES[name],'Catalog lists an unknown record: '+name);
});
