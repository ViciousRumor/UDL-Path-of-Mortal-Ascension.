'use strict';
// Admission of Recruits: Sovereign Archive → Mortal's Path → Knight's Codex.
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const base=process.env.UDL_BASE_URL||'http://127.0.0.1:8765';

(async()=>{
 const browser=await chromium.launch({headless:true});
 try{
  const page=await browser.newPage({viewport:{width:1280,height:900}});
  const errors=[];page.on('pageerror',e=>errors.push(e.message));

  await page.goto(base+'/leadership/');
  const tool=page.locator('#recruit-admission');
  await tool.locator('summary').click();
  await page.locator('#admit-prepare').click();
  await page.locator('#admit-status').getByText('Confirm that Inner Council authorized this admission').waitFor();
  await page.locator('#admit-character').fill('Synthetic Recruit');
  await page.locator('#admit-reviewer').fill('Synthetic Councillor');
  await page.locator('#admit-reference').fill('BL-ADM-0001');
  await page.locator('#admit-confirm').check();
  await page.locator('#admit-prepare').click();
  await page.locator('#admit-status').getByText('is admitted as an Initiate',{exact:false}).waitFor();
  const record=await page.locator('#admit-output').inputValue();
  assert.equal(JSON.parse(record).review.role,'Inner Council');

  await page.goto(base+'/mortals/');
  await page.locator('#record-box summary').click();
  await page.locator('#record-box-input').fill(record);
  await page.locator('#record-box').getByRole('button',{name:'Read record'}).click();
  await page.locator('#record-box .record-box-result').getByText('Placed in Your admission',{exact:false}).waitFor();
  await page.locator('#admission-load').click();
  await page.locator('#admission-status').getByText('Your 30-day minimum service is met on',{exact:false}).waitFor();
  assert.equal(await page.locator('#rank').inputValue(),'Initiate');
  await page.reload();
  // The admission date is the day the page filled in, so the test holds on any day.
  const admittedOn=JSON.parse(record).admittedOn;
  const since=new Date(admittedOn+'T00:00:00Z').toLocaleDateString('en-US',{timeZone:'UTC',year:'numeric',month:'long',day:'numeric'});
  await page.locator('#admission-member > summary').getByText('Your admission · Initiate since '+since,{exact:false}).waitFor();

  await page.goto(base+'/knights/');
  const codex=page.locator('#admission-codex');
  await codex.locator('summary').click();
  await page.locator('#admission-codex-input').fill(record);
  await page.locator('#admission-codex-knight').fill('Synthetic Knight');
  await page.locator('#admission-codex-prepare').click();
  await page.locator('#admission-codex-status').getByText('Member record prepared for Synthetic Recruit',{exact:false}).waitFor();
  assert.match(await page.locator('#record-transfer').inputValue(),/^UDLR1:/);
  await page.locator('#record-import').click();
  await page.locator('#record-transfer-status').getByText('Imported unverified summary',{exact:false}).waitFor();

  assert.deepEqual(errors,[]);
  console.log('Admission passed');
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exit(1);});
