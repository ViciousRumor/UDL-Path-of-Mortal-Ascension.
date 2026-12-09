const {chromium}=require('playwright');
const assert=require('node:assert/strict');
(async()=>{
 const browser=await chromium.launch({headless:true});
 try{
 for(const viewport of [{width:1280,height:900},{width:800,height:1280},{width:390,height:844}]){
 const page=await browser.newPage({viewport});
 const errors=[];page.on('pageerror',e=>errors.push(e.message));
 await page.goto('http://127.0.0.1:8765/mortals/');
 await page.locator('#rank').selectOption('Initiate');
 await page.waitForFunction(()=>document.querySelector('#requirements').textContent.includes('150 Favor'));
 const code=await page.evaluate(()=>UDLAssignment.encode({v:1,rank:'Initiate',character:'BrowserTest',knight:'TestKnight',assignment:'TEST-BROWSER-1',quest:'UDL-I-0001 The Covenant of Bones',objectives:'Test only',proof:'Witness',deadline:'2026-12-31',favor:10}));
 await page.locator('#assignment-code').fill(code);
 await page.locator('#report [name=progress]').fill('Simulated completion');
 await page.locator('#report [name=attest]').check();
 await page.waitForFunction(()=>document.querySelector('#report [name=output]').value.includes('TEST-BROWSER-1'));
 assert.match(await page.locator('#report [name=output]').inputValue(),/Awaiting Knight review/);
 await page.locator('.udl-editions a').nth(1).click();
 await page.locator('#assign').waitFor();
 await page.locator('.udl-editions a').nth(2).click();
 await page.locator('.udl-masthead').waitFor();
 await page.locator('.udl-editions a').nth(0).click();
 await page.locator('#report').waitFor();
 assert.deepEqual(errors,[],JSON.stringify(viewport));
 await page.close();
 console.log('Passed viewport',viewport);
 }
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
