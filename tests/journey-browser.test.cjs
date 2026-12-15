'use strict';
// One Initiate's journey across all three sites, through the real interfaces:
// admission > The Bone Tree > Path draft > Inner Council approval > deed petition >
// deed judgment > Favor credit > sealed quest > Promotion Readiness. Favor must never count twice.
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const {pickInTree}=require('./pick-helper.cjs');
const base=process.env.UDL_BASE_URL||'http://127.0.0.1:8765';
const today=new Date().toLocaleDateString('en-CA');

(async()=>{
 const browser=await chromium.launch({headless:true});
 try{
  const context=await browser.newContext({viewport:{width:1280,height:900}});
  await context.grantPermissions(['clipboard-read','clipboard-write'],{origin:new URL(base).origin});
  const page=await context.newPage();
  const errors=[];page.on('pageerror',e=>errors.push(e.message));
  const receive=async text=>{
   const box=page.locator('#record-box');
   if(!(await box.evaluate(d=>d.open)))await box.locator('summary').click();
   await page.locator('#record-box-input').fill(text);
   await box.getByRole('button',{name:'Read record',exact:true}).click();
   await box.locator('.record-box-result').getByText('Placed in',{exact:false}).waitFor();
  };
  const reveal=async id=>{const panel=await page.locator('#'+id).evaluate(e=>e.closest('.udl-review-panel[hidden]')?.id||null);if(panel)await page.locator('button[aria-controls="'+panel+'"]').click();};
  const fill=async(id,v)=>{await reveal(id);await page.locator('#'+id).fill(v);};
  const click=async id=>{await reveal(id);await page.locator('#'+id).click();};
  const pick=async(id,v)=>{await reveal(id);await page.locator('#'+id).selectOption(v);};
  const check=async id=>{await reveal(id);await page.locator('#'+id).check();};
  const value=async id=>{await reveal(id);return page.locator('#'+id).inputValue();};
  const open=async(path,id)=>{await page.goto(base+path+'#'+id);const d=page.locator('#'+id);if(!(await d.evaluate(n=>n.open)))await d.locator(':scope > summary').click();};

  // 1. Inner Council admits the Recruit.
  await open('/leadership/','recruit-admission');
  await page.locator('#admit-character').fill('Journey');
  await page.locator('#admit-reviewer').fill('Journey Councillor');
  await page.locator('#admit-reference').fill('BL-JOURNEY-ADM');
  await page.locator('#admit-date').fill(today);
  await page.locator('#admit-confirm').check();
  await page.locator('#admit-prepare').click();
  const admission=await page.locator('#admit-output').inputValue();

  // 2. The new Initiate loads the admission and plans a Path on The Bone Tree.
  await page.goto(base+'/mortals/');
  await receive(admission);
  await page.locator('#admission-load').click();
  await page.locator('#admission-status').getByText('minimum service is met',{exact:false}).waitFor();
  const tree=page.locator('.path-tree');
  await tree.waitFor();
  // The Mandatory pool: pick 15 by the rules first.
  await pickInTree(tree,require('../editions/data.json').quests,'Initiate');
  for(let i=0;i<40;i++){
   if(await tree.locator('.path-tree-status.ready').count())break;
   await tree.locator('.path-branch-nodes .path-node-open').first().click();
  }
  await tree.locator('.path-tree-status.ready').waitFor();
  const planner=page.locator('#ascension-path');
  const panel=async title=>{const s=planner.locator('.mortal-workflow-panel > summary').filter({hasText:new RegExp('^'+title+'$')});if(!(await s.evaluate(n=>n.parentElement.open)))await s.click();};
  await panel('Draft your Path');
  await planner.getByLabel('Character name',{exact:true}).fill('Journey');
  await planner.getByRole('button',{name:'Generate Path submission draft'}).click();
  const draft=await planner.getByLabel('Path submission draft',{exact:true}).inputValue();
  assert.equal(JSON.parse(draft).rank,'Initiate');

  // 3. Inner Council approves the Path.
  await open('/leadership/','council-path-review');
  await page.waitForFunction(()=>document.querySelector('#council-path-status').textContent==='Ready for review.');
  await fill('council-path-input',draft);
  await fill('council-path-name','Journey Councillor');
  await fill('council-path-ref','BL-JOURNEY-PATH');
  await fill('council-path-notes','Approved');
  await pick('council-path-outcome','Approved');
  await check('council-path-confirm');
  await click('council-path-generate');
  await click('council-path-save');
  const decision=await value('council-path-output');
  assert.equal(JSON.parse(decision).status,'Approved');

  // 4. The Initiate receives the decision and petitions for the first mandatory deed.
  await page.goto(base+'/mortals/');
  await receive(decision);
  await page.getByRole('button',{name:'Review Path record',exact:true}).click();
  await page.locator('#ascension-path').getByText('Recorded decision: Approved',{exact:true}).waitFor();
  await page.locator('.path-tree').waitFor();
  const first=tree.locator('.path-spine .path-node').first();
  const questId=await first.getAttribute('data-quest');
  await first.click();
  await tree.locator('.path-inspector').getByRole('button',{name:'Read the full quest'}).click();
  const questName=(await tree.locator('.path-inspector h4').textContent()).trim();
  const quest=page.getByLabel('Evidence for '+questName,{exact:true}).locator('xpath=..');
  const objectives=quest.locator('input[type=checkbox]');
  for(let i=0;i<await objectives.count();i++)await objectives.nth(i).check();
  await page.getByLabel('Evidence for '+questName,{exact:true}).fill('Journey evidence reference BL-JOURNEY-EV');
  await quest.getByRole('button',{name:'Prepare deed evidence'}).click();
  const petition=await page.getByLabel('Deed petition for '+questName,{exact:true}).inputValue();
  assert.equal(JSON.parse(petition).questId,questId);

  // 5. Inner Council judges the deed and authorizes its Favor once.
  await open('/leadership/','deed-chamber');
  await page.waitForFunction(()=>document.querySelector('#deed-status').textContent==='Ready for manual review');
  await fill('deed-petition',petition);
  await click('deed-load-approval');
  await fill('deed-reviewer','Journey Councillor');
  await fill('deed-reference','BL-JOURNEY-DEED');
  await fill('deed-notes','Verified');
  await pick('deed-outcome','Verified');
  await check('deed-confirm');
  await click('deed-prepare');
  await click('deed-save');
  const judgment=await value('deed-output');
  assert.equal(JSON.parse(judgment).status,'Verified');
  await click('deed-credit-link');
  await page.getByText('Approved Path and verified judgment loaded.',{exact:false}).waitFor();
  await fill('credit-reviewer','Journey Councillor');
  await fill('credit-reference','BL-JOURNEY-FAVOR');
  await check('credit-confirm');
  await click('credit-prepare');
  await click('credit-save');
  const credits=()=>page.evaluate(()=>JSON.parse(localStorage.getItem('udl-favor-credits-v1')||'[]'));
  assert.equal((await credits()).length,1);
  await click('credit-prepare');
  await click('credit-save');
  assert.equal((await credits()).length,1,'The same deed cannot be credited twice');

  // 6. The Initiate loads the judgment twice: the quest is sealed once.
  await page.goto(base+'/mortals/');
  // The approved Path is remembered and re-checked on return, with no paste needed.
  await page.locator('#ascension-path').getByText('Recorded decision: Approved',{exact:true}).waitFor({state:'attached'});
  assert.equal(await page.locator('#ascension-path').getByLabel('Character name',{exact:true}).inputValue(),'Journey');
  for(let i=0;i<2;i++){
   await page.getByLabel('Deed judgment JSON or array',{exact:true}).evaluate(el=>{el.value='';});
   await receive(judgment);
   await page.getByRole('button',{name:'Inspect exported judgments',exact:true}).click();
   await tree.locator('.path-node-sealed').first().waitFor();
   assert.equal(await tree.locator('.path-node-sealed').count(),1);
   assert.equal(await tree.locator('.path-node-sealed').getAttribute('data-quest'),questId);
  }

  // 7. Promotion Readiness sees exactly one verified deed and its Favor.
  await open('/leadership/','promotion-readiness');
  await page.locator('#pr-path').fill(decision);
  await page.locator('#pr-saved').click();
  await page.locator('#pr-status').getByText('1 judgment and 1 Favor credit found',{exact:false}).waitFor();
  await page.locator('#pr-entry').fill(today);
  await page.locator('#pr-check').click();
  await page.locator('#pr-result').getByText('Mandatory quests verified: 1 / 16',{exact:false}).waitFor();
  // A Path planned with picks: every Initiate Mandatory pick is worth 10 Favor. Its 3 Legacy picks fill the Legacy Favor.
  const deedQuest=require('../editions/data.json').quests.find(q=>q.id===questId);
  const favor=require('../editions/mandatory-picks.js').favorOf(deedQuest,{mandatoryPicks:true});
  const legacyDeed=deedQuest.activity==='Legacy';
  const traditional=await page.locator('#pr-result li').filter({hasText:(legacyDeed?'Legacy':'Traditional')+' Favor authorized'}).locator('strong').textContent();
  assert.match(traditional,new RegExp('authorized: '+favor+' / '+(legacyDeed?30:120)));
  assert.equal(await page.locator('#pr-result .pr-ready').count(),0,'Readiness never declares a promotion early');

  // 8. One backup file holds the Archive's records exactly once.
  const backup=await page.evaluate(()=>UDLPreserve.collect('leadership',localStorage));
  assert.equal(JSON.parse(backup.records['udl-favor-credits-v1']).length,1);
  assert.equal(JSON.parse(backup.records['udl-deed-reviews-v1']).length,1);

  assert.deepEqual(errors,[]);
  console.log('Initiate journey passed');
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exit(1);});
