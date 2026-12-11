'use strict';
// The Black Ledger, Grand Campaigns and Policy Register exist once, in handbook/. Both sites read that copy.
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const root=path.join(__dirname,'..');
const read=file=>fs.readFileSync(path.join(root,file),'utf8');
const files=['Black_Ledger_Verification.md','Grand_Campaigns_of_Myrkul.md','Policy_Register.md'];

test('Handbook companion documents exist once',()=>{
 for(const file of files)assert.ok(read('handbook/'+file).length>1000,file);
 for(const old of ['ledger.md','policy.md','campaigns.md'])assert.equal(fs.existsSync(path.join(root,'preview/definitive/content',old)),false,'Definitive copy removed: '+old);
});

test('Sovereign Archive reads the handbook instead of a built-in copy',()=>{
 const html=read('leadership/index.html');
 const start=html.indexOf('window.UDL_DATA=')+'window.UDL_DATA='.length;
 const data=JSON.parse(html.slice(start,html.indexOf(';\n</script>',start)));
 for(const key of ['ledger','policy','campaigns'])assert.match(data[key].text,/^Loading /,key+' is not embedded');
 for(const file of files)assert.ok(html.includes(`'${file}'`),'Archive loads '+file);
 assert.ok(html.includes("fetch('../handbook/'+file"));
});

test('Definitive Edition reads the handbook',()=>{
 const js=read('preview/definitive/assets/website.js');
 assert.ok(js.includes("txt('../handbook/Black_Ledger_Verification.md')"));
 assert.ok(js.includes("txt('../handbook/Policy_Register.md')"));
 assert.ok(!/definitive\/content\/(ledger|policy)\.md/.test(js));
});
