'use strict';
// The websites read the Black Ledger addon's saved file and save records for its inbox.
// The saved files in tests/fixtures/addon come from the simulated guild (tests/addon/simulate.lua).
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const {pickInTree}=require('./pick-helper.cjs');
const path=require('node:path');
const fs=require('node:fs');
const base=process.env.UDL_BASE_URL||'http://127.0.0.1:8765';
const fixture=name=>path.join(__dirname,'fixtures','addon','SavedVariables-'+name+'.lua');

(async()=>{
 const browser=await chromium.launch({headless:true});
 try{
  const context=await browser.newContext({viewport:{width:1280,height:900},acceptDownloads:true});
  const page=await context.newPage();
  const errors=[];page.on('pageerror',e=>errors.push(e.message));
  const openBox=async()=>{const box=page.locator('#record-box');if(!(await box.evaluate(d=>d.open)))await box.locator('summary').click();return box;};

  // Inner Council loads the Paths and decisions its addon received.
  await page.goto(base+'/leadership/');
  let box=await openBox();
  await page.locator('#record-box-addon-file').setInputFiles(fixture('Rumor'));
  const list=box.locator('.record-box-addon-list');
  await list.getByText('76 records found.',{exact:false}).waitFor();
  const draftItem=list.locator('li').filter({hasText:'Path draft'}).filter({hasText:'Vigil'});
  await draftItem.getByRole('button',{name:'Use this record'}).click();
  await box.locator('.record-box-result').getByText('Placed in',{exact:false}).waitFor();
  assert.equal(JSON.parse(await page.locator('#council-path-input').inputValue()).character,'Vigil');

  // The Mentor's file gives the Codex the Squire's Path to view.
  await page.goto(base+'/knights/');
  box=await openBox();
  await page.locator('#record-box-addon-file').setInputFiles(fixture('Morth'));
  const mentorList=box.locator('.record-box-addon-list');
  await mentorList.locator('li').filter({hasText:'Path draft'}).getByRole('button',{name:'Use this record'}).click();
  await box.locator('.record-box-result').getByText('Placed in',{exact:false}).waitFor();
  assert.equal(JSON.parse(await page.locator('#path-review-input').inputValue()).rank,'Squire');

  // A file with no records says so.
  const empty=path.join(require('node:os').tmpdir(),'UDLBlackLedger-empty.lua');
  fs.writeFileSync(empty,'UDLBlackLedgerCharDB = {\n["judgments"] = {},\n}\n');
  await page.locator('#record-box-addon-file').setInputFiles(empty);
  await box.locator('.record-box-addon-list').getByText('No UDL records were found in that file.',{exact:true}).waitFor();

  // The member's file carries the approved decision back to the Mortal's Path.
  await page.goto(base+'/mortals/');
  box=await openBox();
  await page.locator('#record-box-addon-file').setInputFiles(fixture('Vigil'));
  await box.locator('.record-box-addon-list li').filter({hasText:'Inner Council Path decision'}).getByRole('button',{name:'Use this record'}).click();
  await box.locator('.record-box-result').getByText('Placed in',{exact:false}).waitFor();

  // A Path drafted on the Mortal's Path can be saved for the addon's inbox.
  const planner=page.locator('#ascension-path');
  await page.goto(base+'/mortals/');
  // The Mandatory pool: 15 picks by the rules, saved in this browser's plan as the planner keeps them.
  const {picksFor}=require('./pick-helper.cjs');
  const allQuests=require('../editions/data.json').quests;
  const picked=[...picksFor(allQuests,'Initiate'),...picksFor(allQuests,'Squire')];
  await page.evaluate(ids=>{const plan=JSON.parse(localStorage.getItem('udl-ascension-plan-v1')||'{}');for(const id of ids)plan[id]=true;localStorage.setItem('udl-ascension-plan-v1',JSON.stringify(plan));},picked);
  await page.reload();
  const tree=page.locator('.path-tree');
  await tree.waitFor();
  for(let i=0;i<40;i++){if(await tree.locator('.path-tree-status.ready').count())break;await tree.locator('.path-branch-nodes .path-node-open').first().click();}
  const draftPanel=planner.locator('.mortal-workflow-panel > summary').filter({hasText:/^Draft your Path$/});
  if(!(await draftPanel.evaluate(n=>n.parentElement.open)))await draftPanel.click();
  const save=planner.getByRole('button',{name:'Save for the Black Ledger addon',exact:true});
  assert.equal(await save.isDisabled(),true,'nothing to save before a draft exists');
  await planner.getByLabel('Character name',{exact:true}).fill('Ashen');
  await planner.getByRole('button',{name:'Generate Path submission draft'}).click();
  const [download]=await Promise.all([page.waitForEvent('download'),save.click()]);
  assert.equal(download.suggestedFilename(),'Path draft Ashen.json');
  const saved=JSON.parse(fs.readFileSync(await download.path(),'utf8'));
  assert.equal(saved.schema,'udl.ascension-plan');
  assert.equal(saved.character,'Ashen');
  await planner.getByText('Put the file in your Black Ledger Inbox folder',{exact:false}).waitFor();

  assert.deepEqual(errors,[]);
  console.log('Addon files passed');
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exit(1);});
