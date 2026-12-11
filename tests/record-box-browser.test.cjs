'use strict';
// Receive a record: placement on the current site and handoff to the record's home site.
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const base=process.env.UDL_BASE_URL||'http://127.0.0.1:8765';

async function receive(page,text){
 const box=page.locator('#record-box');
 if(!(await box.evaluate(d=>d.open)))await box.locator('summary').click();
 await page.locator('#record-box-input').fill(text);
 await box.getByRole('button',{name:'Read record',exact:true}).click();
 return box.locator('.record-box-result');
}

(async()=>{
 const browser=await chromium.launch({headless:true});
 try{
  for(const viewport of [{width:1280,height:900},{width:390,height:844}]){
   const page=await browser.newPage({viewport});
   const errors=[];page.on('pageerror',e=>errors.push(e.message));
   await page.goto(base+'/mortals/');
   await page.locator('#record-box').waitFor();

   let result=await receive(page,'not a record');
   await result.getByText('This is not a UDL record.',{exact:false}).waitFor();

   const assignment='UDL1:'+encodeURIComponent(JSON.stringify({v:1,favor:10,rank:'Initiate',character:'Synthetic Initiate',knight:'Synthetic Knight',assignment:'A-1',quest:'UDL-I-0001 The Covenant of Bones',objectives:'Test',proof:'Test',deadline:'2026-12-31'}));
   result=await receive(page,assignment);
   await result.getByText('Placed in',{exact:false}).waitFor();
   assert.equal(await page.locator('#assignment-code').inputValue(),assignment);

   const petition=JSON.stringify({schema:'udl.deed-petition',version:1,character:'Synthetic Initiate',questId:'UDL-I-0002'});
   result=await receive(page,petition);
   await result.getByText('This record belongs in The Sovereign Archive.',{exact:true}).waitFor();
   await result.getByRole('button',{name:'Take it to The Sovereign Archive'}).click();
   await page.waitForURL(url=>url.pathname.endsWith('/leadership/'));
   const target=page.locator('#deed-petition');
   await page.waitForFunction(text=>document.getElementById('deed-petition')?.value===text,petition);
   assert.equal(await target.evaluate(el=>el.closest('details')?.open??true),true);
   await page.locator('#record-box .record-box-result').getByText('Placed in',{exact:false}).waitFor();
   assert.equal(await page.evaluate(()=>sessionStorage.getItem('udl-record-handoff')),null,'The handoff is cleared once used');

   await page.goto(base+'/knights/');
   const packet=JSON.stringify({schema:'udl.path-credit-transfer',version:1});
   result=await receive(page,packet);
   await result.getByText('Placed in',{exact:false}).waitFor();
   assert.equal(await page.locator('#promotion-credit-packet').inputValue(),packet);

   assert.deepEqual(errors,[],JSON.stringify(viewport));
   await page.close();
   console.log('Record box passed',viewport);
  }
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exit(1);});
