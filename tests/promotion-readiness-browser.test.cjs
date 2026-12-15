'use strict';
// Promotion Readiness in the Sovereign Archive, using records saved in the browser.
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const fs=require('fs');
const path=require('path');
const review=require('../editions/ascension-review.js');
const base=process.env.UDL_BASE_URL||'http://127.0.0.1:8765';
const {quests}=JSON.parse(fs.readFileSync(path.join(__dirname,'..','editions','data.json'),'utf8'));

const mandatory=quests.filter(q=>q.rank==='Initiate'&&q.type==='Mandatory'&&!q.pool&&!q.finalStep);
const electives=quests.filter(q=>q.rank==='Initiate'&&q.type==='Elective').sort((a,b)=>b.favor-a.favor).slice(0,2);
const draft={schema:'udl.ascension-plan',version:1,draftId:'browser-initiate',createdAt:'2026-10-01T00:00:00.000Z',previousDraftId:null,proposedOrder:null,proposedEpicQuestId:null,character:'Synthetic Initiate',rank:'Initiate',mentor:null,mandatoryQuestIds:mandatory.map(q=>q.id),electiveQuestIds:electives.map(q=>q.id),plannedElectiveFavor:electives.reduce((n,q)=>n+q.favor,0),status:'Draft',requiredApprovals:['Inner Council']};
const decision=review.councilReview(draft,quests,null,{confirmed:true,outcome:'Approved',reviewer:'Synthetic Councillor',reference:'P-1',notes:'Approved'});
const judgments=[...mandatory,...electives].map(q=>({schema:'udl.deed-review',version:1,petition:{draftId:draft.draftId,character:draft.character,questId:q.id},status:'Verified',review:{role:'Inner Council',reference:'J-'+q.id}}));
const credits=[...mandatory.map(q=>[q,'Mandatory']),...electives.map(q=>[q,'Elective'])].map(([q,category])=>({schema:'udl.favor-credit',version:1,draftId:draft.draftId,character:draft.character,questId:q.id,category,favor:q.favor,authorization:{role:'Inner Council',reference:'C-'+q.id}}));

(async()=>{
 const browser=await chromium.launch({headless:true});
 try{
  const page=await browser.newPage({viewport:{width:1280,height:900}});
  const errors=[];page.on('pageerror',e=>errors.push(e.message));
  await page.goto(base+'/leadership/');
  await page.evaluate(([j,c])=>{localStorage.setItem('udl-deed-reviews-v1',JSON.stringify(j));localStorage.setItem('udl-favor-credits-v1',JSON.stringify(c));},[judgments,credits]);
  await page.reload();
  await page.locator('#promotion-readiness summary').click();
  await page.locator('#pr-path').fill(JSON.stringify(decision));
  await page.locator('#pr-saved').click();
  await page.locator('#pr-status').getByText('15 judgments and 15 Favor credits found in this browser for this Path.',{exact:true}).waitFor();
  await page.locator('#pr-entry').fill('2026-12-01');
  await page.locator('#pr-asof').fill('2026-12-11');
  await page.locator('#pr-check').click();
  await page.locator('#pr-result').getByText('1 requirement outstanding.',{exact:true}).waitFor();
  await page.locator('#pr-result').getByText('Met on 2026-12-31 (not yet)',{exact:true}).waitFor();
  await page.locator('#pr-entry').fill('2026-11-01');
  await page.locator('#pr-check').click();
  await page.locator('#pr-result').getByText('Every recorded requirement is met.',{exact:false}).waitFor();
  assert.equal(await page.locator('#pr-result .pr-gates li.met').count(),await page.locator('#pr-result .pr-gates li').count());
  assert.deepEqual(errors,[]);
  console.log('Promotion readiness passed');
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exit(1);});
