'use strict';
// Both sites show the single handbook copy of the Black Ledger, Policy Register and Grand Campaigns.
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const base=process.env.UDL_BASE_URL||'http://127.0.0.1:8765';

(async()=>{
 const browser=await chromium.launch({headless:true});
 try{
  const page=await browser.newPage({viewport:{width:1280,height:900}});
  const errors=[];page.on('pageerror',e=>errors.push(e.message));
  const heading=name=>page.getByRole('heading',{name,exact:true}).first();

  // Sovereign Archive, opened straight onto each document.
  await page.goto(base+'/leadership/#ledger');
  await heading('Website handoff for approved Paths').waitFor();
  await heading('Proposed sample audit frequencies').waitFor();
  await page.goto(base+'/leadership/#policy');
  await page.getByText('Squire Sacred Order title',{exact:true}).waitFor();
  await page.goto(base+'/leadership/#campaigns');
  await heading('1. The Month of the Crimson Harvest').waitFor();

  // Opening a document after the page has loaded, and searching it.
  await page.goto(base+'/leadership/');
  await page.waitForFunction(()=>!/^Loading /.test(window.UDL_DATA.ledger.text));
  await page.locator('#search').fill('website handoff');
  await page.locator('[data-search-view="ledger"]').first().waitFor();
  await page.locator('#search').fill('');
  await page.goto(base+'/leadership/#deed-chamber');
  await page.locator('#deed-chamber').waitFor({state:'attached'});
  await heading('Website handoff for approved Paths').waitFor({state:'attached'});

  // Definitive Edition.
  await page.goto(base+'/preview/#ledger');
  await heading('Website handoff for approved Paths').waitFor();
  await page.goto(base+'/preview/#policy');
  await page.getByText('Squire Sacred Order title',{exact:true}).first().waitFor();

  assert.deepEqual(errors,[],'No page errors');
  console.log('Handbook documents passed');
 }finally{await browser.close();}
})().catch(error=>{console.error(error);process.exit(1);});
