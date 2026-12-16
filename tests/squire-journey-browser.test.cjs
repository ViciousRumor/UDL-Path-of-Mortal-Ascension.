'use strict';
// One Squire's journey across all three sites, through the real interfaces:
// Knight records the Squire > Squire drafts a Path > Knight Mentor views it and adds a note > Inner Council approval >
// deed petition > judgment > Favor credit > Codex reconciliation > Epic Quest customization >
// Inner Council Epic decision > Epic evidence > final judgment > Epic Favor > Promotion Readiness.
// Favor must never count twice, and readiness never declares a promotion early.
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const {pickInTree}=require('./pick-helper.cjs');
const base=process.env.UDL_BASE_URL||'http://127.0.0.1:8765';
const iso=d=>d.toLocaleDateString('en-CA');
const today=iso(new Date());
const entered=iso(new Date(Date.now()-120*86400000));
const catalog=require('../editions/data.json').quests;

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
  const reveal=async id=>{
   const panel=await page.locator('#'+id).evaluate(e=>e.closest('.udl-review-panel[hidden]')?.id||null);
   if(panel)await page.locator('button[aria-controls="'+panel+'"]').click();
   await page.locator('#'+id).evaluate(e=>{for(let d=e.closest('details');d;d=d.parentElement?.closest('details'))d.open=true;});
  };
  const fill=async(id,v)=>{await reveal(id);await page.locator('#'+id).fill(v);};
  const click=async id=>{await reveal(id);await page.locator('#'+id).click();};
  const pick=async(id,v)=>{await reveal(id);await page.locator('#'+id).selectOption(v);};
  const check=async id=>{await reveal(id);await page.locator('#'+id).check();};
  const value=async id=>{await reveal(id);return page.locator('#'+id).inputValue();};
  const open=async(path,id)=>{await page.goto(base+path+'#'+id);const d=page.locator('#'+id);if(await d.evaluate(n=>n.tagName==='DETAILS'&&!n.open))await d.locator(':scope > summary').click();};
  const credits=()=>page.evaluate(()=>JSON.parse(localStorage.getItem('udl-favor-credits-v1')||'[]'));
  const authorizeFavor=async reference=>{
   await page.getByText('verified judgment loaded.',{exact:false}).waitFor();
   await fill('credit-reviewer','Vigil Councillor');
   await fill('credit-reference',reference);
   await check('credit-confirm');
   await click('credit-prepare');
   await click('credit-save');
  };

  // 1. The recording Knight keeps the Squire's member record in the Codex.
  await page.goto(base+'/knights/');
  const form=page.locator('#record-form');
  await form.evaluate(f=>{for(let d=f.closest('details');d;d=d.parentElement?.closest('details'))d.open=true;});
  const field=name=>form.locator('[name="'+name+'"]');
  await field('rank').selectOption('Squire');
  await field('character').fill('Vigil');
  await field('knight').fill('Vigil Knight');
  await field('entry').fill(entered);
  await field('asof').fill(today);
  await field('mentorName').fill('Vigil Mentor');
  await field('refs').fill('BL-VIGIL-RECORD');
  await page.locator('#record-save').click();
  await page.waitForFunction(()=>JSON.parse(localStorage.getItem('udl-member-directory-v1')||'[]').some(i=>i.record?.character==='Vigil'));

  // 2. The Squire plans a Path on The Bone Tree and drafts it for the Mentor.
  await page.goto(base+'/mortals/');
  const planner=page.locator('#ascension-path');
  await planner.getByRole('button',{name:'Squire',exact:true}).click();
  const tree=page.locator('.path-tree');
  await tree.waitFor();
  // The Mandatory pool: pick 15 by the rules first.
  await pickInTree(tree,catalog,'Squire');
  for(let i=0;i<60;i++){
   if(await tree.locator('.path-tree-status.ready').count())break;
   const epic=planner.getByLabel('Proposed Epic Quest framework',{exact:true});
   if(await epic.count()&&!(await epic.inputValue())){
    const options=await epic.locator('option').evaluateAll(o=>o.map(x=>x.value).filter(Boolean));
    await epic.selectOption(options[0]);
    continue;
   }
   await tree.locator('.path-branch-nodes .path-node-open').first().click();
  }
  await tree.locator('.path-tree-status.ready').waitFor();
  const panel=async title=>{const s=planner.locator('.mortal-workflow-panel > summary').filter({hasText:new RegExp('^'+title+'$')});if(!(await s.evaluate(n=>n.parentElement.open)))await s.click();};
  await panel('Draft your Path');
  await planner.getByLabel('Character name',{exact:true}).fill('Vigil');
  await planner.getByLabel('Assigned Knight Mentor',{exact:true}).fill('Vigil Mentor');
  await planner.getByRole('button',{name:'Generate Path submission draft'}).click();
  const draft=await planner.getByLabel('Path submission draft',{exact:true}).inputValue();
  assert.equal(JSON.parse(draft).rank,'Squire');
  assert.ok(JSON.parse(draft).proposedEpicQuestId,'The draft names an Epic Quest');

  // 3. The Knight Mentor views the Path in the Codex and adds a note. The note approves nothing.
  await page.goto(base+'/knights/');
  await receive(draft);
  await click('path-review-validate');
  assert.equal(await page.locator('#path-review-outcome').count(),0,'The Mentor has no approval control');
  await fill('path-review-name','Vigil Mentor');
  await fill('path-review-notes','Strong PvP choices; watch the Legacy spending cap.');
  await check('path-review-confirm');
  await click('path-review-generate');
  const mentorNote=await value('path-review-output');
  assert.equal(JSON.parse(mentorNote).schema,'udl.ascension-mentor-note');
  assert.equal(JSON.parse(mentorNote).authority,'Non-binding Mentor note');

  // 4. Inner Council approves the Path. The Mentor's note travels with it.
  await open('/leadership/','council-path-review');
  await page.waitForFunction(()=>document.querySelector('#council-path-status').textContent==='Ready for review.');
  await fill('council-path-input',mentorNote);
  await click('council-path-validate');
  await page.locator('#council-path-summary').getByText('Strong PvP choices',{exact:false}).waitFor({state:'attached'});
  await fill('council-path-name','Vigil Councillor');
  await fill('council-path-ref','BL-VIGIL-PATH');
  await fill('council-path-notes','Approved');
  await pick('council-path-outcome','Approved');
  await check('council-path-confirm');
  await click('council-path-generate');
  await click('council-path-save');
  const decision=await value('council-path-output');
  assert.equal(JSON.parse(decision).status,'Approved');
  assert.equal(JSON.parse(decision).draft.rank,'Squire');
  assert.equal(JSON.parse(decision).mentorReview.schema,'udl.ascension-mentor-note');

  // 5. The Squire receives the decision and petitions for the first mandatory deed.
  await page.goto(base+'/mortals/');
  await receive(decision);
  await page.getByRole('button',{name:'Review Path record',exact:true}).click();
  await planner.getByText('Recorded decision: Approved',{exact:true}).waitFor();
  await tree.waitFor();
  const first=tree.locator('.path-spine .path-node').first();
  const questId=await first.getAttribute('data-quest');
  assert.match(questId,/^UDL-S-/);
  await first.click();
  await tree.locator('.path-inspector').getByRole('button',{name:'Read the full quest'}).click();
  const questName=(await tree.locator('.path-inspector h4').textContent()).trim();
  const quest=page.getByLabel('Evidence for '+questName,{exact:true}).locator('xpath=..');
  const objectives=quest.locator('input[type=checkbox]');
  for(let i=0;i<await objectives.count();i++)await objectives.nth(i).check();
  await page.getByLabel('Evidence for '+questName,{exact:true}).fill('Vigil evidence reference BL-VIGIL-EV');
  await quest.getByRole('button',{name:'Prepare deed evidence'}).click();
  const petition=await page.getByLabel('Deed petition for '+questName,{exact:true}).inputValue();
  assert.equal(JSON.parse(petition).questId,questId);

  // 6. Inner Council judges the deed and authorizes its Favor once.
  await open('/leadership/','deed-chamber');
  await page.waitForFunction(()=>document.querySelector('#deed-status').textContent==='Ready for manual review');
  await fill('deed-petition',petition);
  await click('deed-load-approval');
  await fill('deed-reviewer','Vigil Councillor');
  await fill('deed-reference','BL-VIGIL-DEED');
  await fill('deed-notes','Verified');
  await pick('deed-outcome','Verified');
  await check('deed-confirm');
  await click('deed-prepare');
  await click('deed-save');
  assert.equal(JSON.parse(await value('deed-output')).status,'Verified');
  await click('deed-credit-link');
  await authorizeFavor('BL-VIGIL-FAVOR');
  assert.equal((await credits()).length,1);
  const packet=await value('credit-packet');
  assert.equal(JSON.parse(packet).schema,'udl.path-credit-transfer');
  await click('credit-prepare');
  await click('credit-save');
  assert.equal((await credits()).length,1,'The same deed cannot be credited twice');

  // 7. The recording Knight reconciles the packet into the Squire's Codex history, once.
  await page.goto(base+'/knights/');
  await page.waitForFunction(()=>typeof directory!=='undefined'&&directory.length>0);
  await page.evaluate(()=>{const i=directory.findIndex(m=>m.record.character==='Vigil');de('select').value=String(i);loadDirectoryMember(directory[i]);});
  await receive(packet);
  await click('promotion-credit-load-packet');
  await click('promotion-credit-preview');
  await check('promotion-credit-ledger');
  await click('promotion-credit-save');
  await page.locator('#promotion-credit-status').getByText('reconciled credit',{exact:false}).waitFor();
  const history=()=>page.evaluate(()=>directory.find(m=>m.record.character==='Vigil').history.entries.filter(e=>e.pathCredit).length);
  assert.equal(await history(),1);
  await click('promotion-credit-preview');
  assert.equal(await history(),1,'A reconciled credit is never added twice');

  // 8. The Knight Mentor customizes the Epic Quest in the Codex.
  await open('/knights/','epic-customization');
  await fill('epic-path',decision);
  await click('epic-inspect');
  for(let i=0;i<6;i++)await fill('epic-chapter-'+i,'Chapter '+(i+1)+' of the Vigil trial');
  await fill('epic-benefit','A lasting watch over the guild crypt');
  await fill('epic-evidence','Screenshots and Knight witness for each chapter');
  await fill('epic-mentor','Vigil Mentor');
  await fill('epic-reference','BL-VIGIL-EPIC-PLAN');
  await check('epic-confirm');
  await click('epic-generate');
  const customization=await value('epic-output');
  assert.equal(JSON.parse(customization).schema,'udl.epic-customization');

  // 9. Inner Council approves the customized trial.
  await open('/leadership/','epic-council');
  await fill('ec-path',decision);
  await fill('ec-custom',customization);
  await click('ec-inspect');
  await fill('ec-reviewer','Vigil Councillor');
  await pick('ec-outcome','Approved');
  await fill('ec-reference','BL-VIGIL-EPIC-DECISION');
  await fill('ec-notes','Approved');
  await check('ec-confirm');
  await click('ec-generate');
  const epicDecision=await value('ec-output');
  assert.equal(JSON.parse(epicDecision).status,'Approved');

  // 10. The Squire completes the trial and prepares the final evidence packet.
  await open('/mortals/','epic-member');
  await fill('em-path',decision);
  await fill('em-review',epicDecision);
  await click('em-inspect');
  await page.locator('#em-work').waitFor();
  const chapters=page.locator('#em-chapters input[type=checkbox]');
  const chapterSections=page.locator('#em-chapters details');
  for(let i=0;i<await chapterSections.count();i++)if(!(await chapterSections.nth(i).evaluate(d=>d.open)))await chapterSections.nth(i).locator(':scope > summary').click();
  assert.equal(await chapters.count(),6,'Six chapters of the customized trial');
  for(let i=0;i<await chapters.count();i++)await chapters.nth(i).check();
  await fill('em-evidence','Vigil final offering BL-VIGIL-EPIC-EV');
  await click('em-prepare');
  const offering=await value('em-output');
  assert.equal(JSON.parse(offering).schema,'udl.epic-petition');

  // 11. Inner Council renders final judgment and authorizes the Epic Favor once.
  await open('/leadership/','epic-judgment');
  await fill('ej-path',decision);
  await fill('ej-packet',offering);
  await click('ej-inspect');
  await fill('ej-reviewer','Vigil Councillor');
  await pick('ej-outcome','Verified');
  await fill('ej-reference','BL-VIGIL-EPIC-JUDGMENT');
  await fill('ej-notes','Verified');
  await check('ej-confirm');
  await click('ej-generate');
  await click('ej-save');
  assert.equal(JSON.parse(await value('ej-output')).status,'Verified');
  await click('ej-credit-link');
  await authorizeFavor('BL-VIGIL-EPIC-FAVOR');
  assert.equal((await credits()).length,2);
  await click('credit-prepare');
  await click('credit-save');
  assert.equal((await credits()).length,2,'The Epic Quest cannot be credited twice');

  // 12. Promotion Readiness counts one deed and the Epic Quest, and does not declare a promotion.
  await open('/leadership/','promotion-readiness');
  await page.locator('#pr-path').fill(decision);
  await page.locator('#pr-saved').click();
  await page.locator('#pr-status').getByText('2 judgments and 2 Favor credits found',{exact:false}).waitFor();
  await page.locator('#pr-entry').fill(entered);
  await page.locator('#pr-check').click();
  const result=page.locator('#pr-result');
  await result.getByText('Mandatory quests verified: 1 / 15',{exact:false}).waitFor();
  // A Path planned with picks: every Squire Mandatory pick is worth the same (15 Favor since December 16, 2026).
  const squireRule=require('../editions/mandatory-picks.js').RULES.Squire;
  const deedFavor=require('../editions/mandatory-picks.js').favorOf(catalog.find(q=>q.id===questId),{mandatoryPicks:true});
  // Its 5 Legacy picks fill the Legacy Favor, the other 10 the Traditional.
  const legacyDeed=catalog.find(q=>q.id===questId).activity==='Legacy';
  const traditional=await result.locator('li').filter({hasText:(legacyDeed?'Legacy':'Traditional')+' Favor authorized'}).locator('strong').textContent();
  assert.match(traditional,new RegExp('authorized: '+deedFavor+' / '+(legacyDeed?squireRule.legacy:squireRule.picks-squireRule.legacy)*squireRule.favor));
  const text=await result.innerText();
  assert.match(text,/Epic Quest verified by Inner Council/);
  assert.match(text,/Epic Quest Favor authorized: 100 \/ 100/);
  assert.match(text,new RegExp('Path Favor authorized: '+(deedFavor+100)+' \\/ 480'),'Deed and Epic Favor each counted once');
  assert.equal(await result.locator('.pr-ready').count(),0,'Readiness never declares a promotion early');

  assert.deepEqual(errors,[]);
  console.log('Squire journey passed');
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exit(1);});
