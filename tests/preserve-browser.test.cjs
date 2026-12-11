'use strict';
// Preserve my records: save, clear, restore and refuse a backup from another site.
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const fs=require('fs');
const base=process.env.UDL_BASE_URL||'http://127.0.0.1:8765';

(async()=>{
 const browser=await chromium.launch({headless:true});
 try{
  const context=await browser.newContext({viewport:{width:1280,height:900},acceptDownloads:true});
  const page=await context.newPage();
  const errors=[];page.on('pageerror',e=>errors.push(e.message));
  await page.goto(base+'/mortals/');
  const plan={'UDL-IE-0001':true,'UDL-IE-0002':true};
  await page.evaluate(p=>{localStorage.setItem('udl-ascension-plan-v1',JSON.stringify(p));localStorage.setItem('udl-member-directory-v1','[]');},plan);
  await page.reload();
  const panel=page.locator('#preserve-records');
  await panel.locator('summary').click();
  const [saved]=await Promise.all([page.waitForEvent('download'),panel.getByRole('button',{name:'Save a backup file'}).click()]);
  assert.match(saved.suggestedFilename(),/^udl-mortals-records-\d{4}-\d{2}-\d{2}\.json$/);
  const file=await saved.path();
  const backup=JSON.parse(fs.readFileSync(file,'utf8'));
  assert.deepEqual(Object.keys(backup.records),['udl-ascension-plan-v1'],'Knight records stay out of a Mortal backup');

  await page.evaluate(()=>localStorage.setItem('udl-ascension-plan-v1','{}'));
  await panel.locator('input[type=file]').setInputFiles(file);
  await panel.getByText('Path plan · 2 items',{exact:true}).waitFor();
  await panel.getByRole('button',{name:'Restore records'}).click();
  await panel.getByText('Tick the box to confirm the replacement.',{exact:true}).waitFor();
  await panel.getByLabel('Replace these records in this browser').check();
  const [safety]=await Promise.all([page.waitForEvent('download'),panel.getByRole('button',{name:'Restore records'}).click()]);
  assert.match(safety.suggestedFilename(),/^udl-mortals-records-/);
  await panel.getByText('1 record restored',{exact:false}).waitFor();
  assert.deepEqual(JSON.parse(await page.evaluate(()=>localStorage.getItem('udl-ascension-plan-v1'))),plan);

  await page.goto(base+'/knights/');
  const codex=page.locator('#preserve-records');
  await codex.locator('summary').click();
  await codex.locator('input[type=file]').setInputFiles(file);
  await codex.getByText('This backup belongs to The Mortal’s Path. Restore it there.',{exact:true}).waitFor();
  assert.equal(await codex.getByRole('button',{name:'Restore records'}).isVisible(),false);

  assert.deepEqual(errors,[]);
  console.log('Preserve my records passed');
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exit(1);});
