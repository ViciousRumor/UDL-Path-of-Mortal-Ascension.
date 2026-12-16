const assert = require('node:assert/strict');
const {quests} = require('../editions/data.json');
const PathReview = require('../editions/ascension-review.js');
const Deeds = require('../editions/ascension-deeds.js');

const tabletViewports = [{width: 800, height: 1024}, {width: 1024, height: 800}];

async function verifyTabletRecordRefresh(browser, base) {
 const rank = 'Initiate';
 const mandatory = quests.filter(quest => quest.rank === rank && quest.type === 'Mandatory' && !quest.pool && !quest.finalStep);
 // A Path that follows The Bone Tree: open rows only, lowest first, until the Initiate Oath Favor target.
 const electives = ((r,need)=>{const T=require('../editions/bone-tree.js');const pool=quests.filter(q=>q.rank===r&&q.type==='Elective').sort((a,b)=>a.favor-b.favor);const out=[];let n=0;while(n<need){const q=pool.find(x=>!out.includes(x)&&T.canAdd(quests,x,out.map(y=>y.id)));if(!q)break;out.push(q);n+=q.favor;}return out.sort((a,b)=>quests.indexOf(a)-quests.indexOf(b));})(rank, require('../editions/mandatory-picks.js').RULES[rank].oath);
 const draft = {
  schema: 'udl.ascension-plan',
  version: 1,
  draftId: 'tablet-touch-test',
  createdAt: new Date().toISOString(),
  character: 'TabletTest',
  rank,
  status: 'Draft',
  mandatoryQuestIds: mandatory.map(quest => quest.id),
  electiveQuestIds: electives.map(quest => quest.id),
  plannedElectiveFavor: electives.reduce((sum, quest) => sum + quest.favor, 0),
  requiredApprovals: ['Inner Council']
 };
 const approval = {
  confirmed: true, role: 'Inner Council', reviewer: 'TestCouncil',
  reference: 'TEST-PATH', notes: 'Tablet test', outcome: 'Approved'
 };
 const path = PathReview.councilReview(draft, quests, null, approval);
 const revision = PathReview.councilReview({...draft,draftId:'tablet-council-revision'}, quests, null,
  {...approval,outcome:'Revision required',notes:'Review the elective choices.'});
 // An extra Oath the tree allows beside the Path's own (retired Oaths are no longer offered).
 const extra = quests.find(quest=>quest.rank===rank&&quest.type==='Elective'&&!draft.electiveQuestIds.includes(quest.id)&&require('../editions/bone-tree.js').canAdd(quests,quest,draft.electiveQuestIds));
 const petition = Deeds.petition(path, mandatory[0].id, 'Synthetic tablet evidence', quests);
 const judgment = Deeds.reviewDeed(petition, path, quests, {...approval, outcome: 'Verified', reference: 'TEST-TABLET-DEED'});
 const credit = Deeds.creditFavor(path, judgment, quests, {...approval, reference: 'TEST-TABLET-CREDIT'});

 for (const viewport of tabletViewports) {
  const page = await browser.newPage({viewport, hasTouch: true, isMobile: true});
  try {
   await page.goto(base + '/mortals/#quest-planner');
   // The Mandatory pool: 15 picks by the rules come with the plan.
   const picks = require('./pick-helper.cjs').picksFor(quests, path.draft.rank);
   await page.evaluate(({path, judgment, credit, extraId, picks}) => {
    const plan = Object.fromEntries([...path.draft.electiveQuestIds,extraId,...picks].map(id => [id, true]));
    localStorage.setItem('udl-ascension-plan-v1', JSON.stringify(plan));
    localStorage.setItem('udl-deed-reviews-v1', JSON.stringify([judgment]));
    localStorage.setItem('udl-favor-credits-v1', JSON.stringify([credit]));
   }, {path, judgment, credit, extraId:extra.id, picks});
   await page.reload();

   const planner = page.locator('#ascension-path');
   const refresh = planner.getByRole('button', {name: 'Load saved judgments and Favor', exact: true});
   await planner.locator('.mortal-workflow-panel > summary').filter({hasText:/^Draft your Path$/}).tap();
   await planner.getByLabel('Character name', {exact: true}).fill(path.draft.character);
   assert.equal(await refresh.count(), 0);
   const copyDraft = planner.getByRole('button', {name: 'Copy Path draft', exact: true});
   assert.equal(await copyDraft.isDisabled(), true);
   await planner.getByRole('button', {name: 'Generate Path submission draft'}).tap();
   await planner.getByText('Draft ready. Share it privately with Inner Council for review.', {exact: true}).waitFor();
   assert.equal(await copyDraft.isEnabled(), true);
   await planner.locator('.mortal-workflow-panel > summary').filter({hasText:/^Review a Path decision$/}).tap();
   const reviewInput = planner.getByLabel('Path review JSON', {exact: true});
   const review = planner.getByRole('button', {name: 'Review Path record', exact: true});
   await reviewInput.fill(JSON.stringify(revision));
   await review.tap();
   await planner.getByRole('button',{name:'Restore reviewed draft choices',exact:true}).tap();
   await planner.getByText('Reviewed choices restored.',{exact:false}).waitFor();
   assert.equal(await copyDraft.isDisabled(),true);
   assert.equal(await refresh.count(),0);
   await planner.getByRole('button',{name:'Generate Path submission draft'}).tap();
   await planner.getByText('Draft ready. Share it privately with Inner Council for review.',{exact:true}).waitFor();
   const newDraft=JSON.parse(await planner.getByRole('textbox',{name:'Path submission draft'}).inputValue());
   assert.deepEqual(newDraft.electiveQuestIds,draft.electiveQuestIds);
   assert.equal(newDraft.previousDraftId,revision.draft.draftId);
   assert.notEqual(newDraft.draftId,revision.draft.draftId);
   await reviewInput.fill(JSON.stringify(path));
   await review.tap();
   await refresh.tap();
   await planner.getByText('Loaded judgments and Favor credits for this Path.', {exact: false}).waitFor();
   await planner.locator('.mortal-workflow-panel > summary').filter({hasText:/^Favor records$/}).tap();
   await planner.getByText('1 matching manual credits reconciled.', {exact: false}).waitFor();
   assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), true,
    'The tablet planner must fit the viewport horizontally');
   console.log('Tablet touch passed', viewport);
  } finally {
   await page.close();
  }
 }
}

module.exports = {tabletViewports, verifyTabletRecordRefresh};

if (require.main === module) {
 const {webkit} = require('playwright');
 const base = process.env.UDL_BASE_URL || 'http://127.0.0.1:8765';

 (async () => {
  const browser = await webkit.launch();
  try {
   await verifyTabletRecordRefresh(browser, base);
  } finally {
   await browser.close();
  }
 })().catch(error => {
  console.error(error);
  process.exitCode = 1;
 });
}
