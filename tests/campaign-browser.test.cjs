const {chromium, webkit} = require('playwright');
const {tabletViewports, verifyTabletRecordRefresh} = require('./tablet-browser.test.cjs');
const assert = require('node:assert/strict');
const C = require('../editions/campaign-command.js');
const {quests} = require('../editions/data.json');
const base = process.env.UDL_BASE_URL || 'http://127.0.0.1:8765';
const useWebKit = process.env.UDL_BROWSER === 'webkit';
const input = {
 campaign: C.names[0], start: '2027-01-01', end: '2027-01-31', leader: 'TestKnight', objectives: 'Test operation',
 reviewer: 'TestCouncil', reference: 'TEST', role: 'Inner Council', confirmed: true
};

async function openPlannerPanel(planner, title, activate) {
 const summary = planner.locator('.mortal-workflow-panel > summary').filter({hasText:new RegExp('^'+title+'$')});
 if (!await summary.evaluate(node=>node.parentElement.open)) await activate(summary);
}

async function verifySavedCouncilRecords(page, {open, fill, click, output, activate}) {
 const R = require('../editions/ascension-review.js');
 const D = require('../editions/ascension-deeds.js');
 const rank = 'Initiate';
 const mandatory = quests.filter(q => q.rank === rank && q.type === 'Mandatory' && !q.pool && !q.finalStep);
 const elective = quests.filter(q => q.rank === rank && q.type === 'Elective');
 const draft = {
  schema: 'udl.ascension-plan', version: 1, draftId: 'archive-judgment-test',
  rank, character: 'ArchiveTest', status: 'Draft', createdAt: new Date().toISOString(),
  mandatoryQuestIds: mandatory.map(q => q.id), electiveQuestIds: elective.map(q => q.id),
  plannedElectiveFavor: elective.reduce((sum,q) => sum + q.favor, 0), requiredApprovals: ['Inner Council']
 };
 const prepareRejectSave = async ({prefix, prepare, save, status, store}) => {
  await click(prepare);
  const expected = await output(prefix + '-output');
  const textarea = page.locator('#' + prefix + '-output');
  await textarea.evaluate((el, record) => {el.value = JSON.stringify({...record,
   review: {...record.review, recordedAt: '2000-01-01T00:00:00.000Z'}});}, expected);
  await click(save);
  assert.match(await page.locator('#' + status).textContent(), /Prepared .* changed/);
  assert.equal(await page.evaluate(key => localStorage.getItem(key), store), null);
  await click(prepare);
  const pending = await output(prefix + '-output');
  await click(save);
  assert.deepEqual(await page.evaluate(key => JSON.parse(localStorage.getItem(key)), store), [pending]);
  return pending;
 };

 await open('/leadership/', 'council-path-review');
 await page.waitForFunction(() => document.querySelector('#council-path-status').textContent === 'Ready for review.');
 await fill('council-path-input', draft);
 await click('council-path-queue');
 await page.getByText('Path submission saved in Awaiting review.',{exact:true}).waitFor();
 await click('council-path-queue');
 await page.getByText('This submission is already awaiting review.',{exact:true}).waitFor();
 const queue = page.getByRole('region',{name:'Council review queue',exact:true});
 const queueLink = page.getByRole('navigation',{name:'Council tools'}).getByRole('link',{name:/Council review queue/});
 await click('council-path-queue-link');
 await page.waitForURL(url=>url.hash==='#council-review-queue');
 await queue.getByRole('button',{name:'Awaiting review (1)',exact:true}).waitFor();
 await fill('council-path-input',{...draft,draftId:'unsaved-different-path'});
 const openPendingPath = queue.getByRole('link',{name:'Open Path review',exact:true});
 await activate(openPendingPath);
 await page.getByText('A different review is already open in this form.',{exact:false}).waitFor();
 assert.equal((await output('council-path-input')).draftId,'unsaved-different-path');
 await fill('council-path-input','');
 await activate(openPendingPath);
 await page.getByText('The draft is ready to review.',{exact:false}).waitFor();
 assert.deepEqual(await output('council-path-input'),draft);
 assert.equal(await page.locator('#council-path-confirm').isChecked(),false);
 await fill('council-path-name', 'ArchiveCouncil');
 await fill('council-path-ref', 'TEST-PATH-AUTHORIZATION');
 await fill('council-path-notes', 'Synthetic Council review');
 await page.locator('#council-path-outcome').selectOption('Approved');
 await page.locator('#council-path-confirm').check();
 const copyPath = page.locator('#council-path-copy');
 assert.equal(await copyPath.isDisabled(),true);
 const path = await prepareRejectSave({prefix:'council-path', prepare:'council-path-generate',
  save:'council-path-save', status:'council-path-status', store:'udl-path-decisions-v1'});
 R.validatePath(path.draft,quests);
 await queue.getByRole('button',{name:'Awaiting review (0)',exact:true}).waitFor();
 assert.equal(await copyPath.isEnabled(),true);
 await page.evaluate(()=>{
  Object.defineProperty(navigator,'clipboard',{configurable:true,value:{
   writeText:async text=>{window.testCopiedPath=text;}
  }});
 });
 await click('council-path-copy');
 await page.getByText('Copied. Return the decision privately to the member.',{exact:true}).waitFor();
 assert.deepEqual(JSON.parse(await page.evaluate(()=>window.testCopiedPath)),path);
 await page.evaluate(()=>{
  Object.defineProperty(navigator,'clipboard',{configurable:true,value:{
   writeText:async()=>{throw Error('Clipboard blocked');}
  }});
 });
 await click('council-path-copy');
 await page.getByText('Copy the selected decision manually', {exact:false}).waitFor();
 const selection=await page.locator('#council-path-output').evaluate(field=>
  field.value.slice(field.selectionStart,field.selectionEnd));
 assert.deepEqual(JSON.parse(selection),path);
 await click('council-path-backup');
 assert.equal(await copyPath.isDisabled(),true);
 assert.deepEqual((await output('council-path-output')).records,[path]);

 await open('/leadership/', 'council-path-review');
 const council = page.locator('#council-path-review');
 await council.getByText('Ready for review.',{exact:true}).waitFor();
 const unsavedDraft={...draft,draftId:'archive-unsaved-draft'};
 await fill('council-path-input',unsavedDraft);
 await council.getByRole('button',{name:'History',exact:true}).click();
 const choice=council.getByLabel('Saved Council decision',{exact:true});
 const copySaved=council.getByRole('button',{name:'Copy selected Council decision'});
 assert.equal(await copySaved.isDisabled(),true);
 await choice.selectOption(path.draft.draftId);
 await page.evaluate(()=>{
  Object.defineProperty(navigator,'clipboard',{configurable:true,value:{
   writeText:async text=>{window.savedCouncilCopy=text;}
  }});
 });
 await click('council-path-history-copy');
 await council.getByText('Copied. Return the decision privately to the member.',{exact:true}).waitFor();
 assert.deepEqual(JSON.parse(await page.evaluate(()=>window.savedCouncilCopy)),path);
 await page.evaluate(()=>{
  Object.defineProperty(navigator,'clipboard',{configurable:true,value:{
   writeText:async()=>{throw Error('Clipboard blocked');}
  }});
 });
 await click('council-path-history-copy');
 await council.getByText('Copy the selected decision manually', {exact:false}).waitFor();
 const historyOutput=council.getByRole('textbox',{name:'Saved Council decision text'});
 const copiedHistory=await historyOutput.evaluate(field=>field.value.slice(field.selectionStart,field.selectionEnd));
 assert.deepEqual(JSON.parse(copiedHistory),path);
 assert.deepEqual(await output('council-path-input'),unsavedDraft);
 assert.equal(await page.locator('#council-path-output').inputValue(),'');
 await choice.selectOption('');
 assert.equal(await copySaved.isDisabled(),true);
 assert.equal(await historyOutput.count(),0);

 await open('/leadership/', 'deed-chamber');
 await page.waitForFunction(() => document.querySelector('#deed-status').textContent === 'Ready for manual review');
 const submitted = D.petition(path,mandatory[0].id,'Synthetic deed evidence',quests);
 await fill('deed-petition',submitted);
 await fill('deed-path','Unsubmitted Path text');
 await click('deed-load-approval');
 await page.getByText('This review already has a Path in its form.',{exact:false}).waitFor();
 assert.equal(await page.locator('#deed-path').inputValue(),'Unsubmitted Path text');

 await fill('deed-path','');
 await fill('deed-petition',{...submitted, draftId:'missing-approval'});
 await click('deed-load-approval');
 await page.getByText('No unique matching approval was found in this browser.',{exact:false}).waitFor();
 assert.equal(await page.locator('#deed-path').inputValue(),'');

 await fill('deed-petition',submitted);
 await click('deed-load-approval');
 await page.getByText('Saved Path approval loaded.',{exact:false}).waitFor();
 assert.deepEqual(await output('deed-path'),path);
 assert.equal(await page.locator('#deed-confirm').isChecked(),false);
 await click('deed-queue');
 await page.getByText('Deed petition saved in Awaiting review.',{exact:true}).waitFor();
 await click('deed-queue-link');
 await queue.getByRole('button',{name:'Awaiting review (1)',exact:true}).waitFor();
 await fill('deed-path','');
 await fill('deed-petition','');
 await activate(queue.getByRole('link',{name:'Open deed review',exact:true}));
 await page.getByText('Petition ready for review.',{exact:false}).waitFor();
 assert.deepEqual(await output('deed-petition'),submitted);
 assert.deepEqual(await output('deed-path'),path);
 assert.equal(await page.locator('#deed-confirm').isChecked(),false);
 await fill('deed-reviewer','ArchiveCouncil');
 await fill('deed-reference','TEST-DEED-AUTHORIZATION');
 await fill('deed-notes','Synthetic deed review');
 await page.locator('#deed-outcome').selectOption('Verified');
 await page.locator('#deed-confirm').check();
 const deed = await prepareRejectSave({prefix:'deed', prepare:'deed-prepare', save:'deed-save',
  status:'deed-status', store:'udl-deed-reviews-v1'});
 await queue.getByRole('button',{name:'Awaiting review (0)',exact:true}).waitFor();
 const handoff = page.locator('#deed-credit-link');
 assert.equal(await handoff.evaluate(link=>link.hidden),false);
 const existingCredits = await page.evaluate(() => localStorage.getItem('udl-favor-credits-v1'));
 const creditPath = page.locator('#credit-path');
 await creditPath.evaluate(field => { field.value = 'Another open credit draft'; });
 await click('deed-credit-link');
 await page.waitForURL(url=>url.hash==='#favor-credit-register');
 await page.getByText('The register already has entries in its form.',{exact:false}).waitFor();
 assert.equal(await creditPath.inputValue(),'Another open credit draft');
 assert.equal(await page.locator('#credit-deed').inputValue(),'');

 await fill('credit-path','');
 await click('deed-credit-link');
 await page.getByText('Approved Path and verified judgment loaded.',{exact:false}).waitFor();
 assert.deepEqual(JSON.parse(await creditPath.inputValue()),path);
 assert.deepEqual(JSON.parse(await page.locator('#credit-deed').inputValue()),deed);
 assert.equal(await page.locator('#credit-confirm').isChecked(),false);
 assert.equal(await page.locator('#credit-output').inputValue(),'');
 assert.equal(await page.evaluate(() => localStorage.getItem('udl-favor-credits-v1')),existingCredits);

 await click('deed-export');
 assert.deepEqual(await output('deed-output'),[deed]);
 assert.equal(await handoff.evaluate(link=>link.hidden),true);
 await click('deed-save');
 assert.match(await page.locator('#deed-status').textContent(),/Prepare the current judgment/);

 await fill('deed-petition',D.petition(path,mandatory[1].id,'Synthetic deed evidence',quests));
 await fill('deed-notes','Needs additional evidence');
 await page.locator('#deed-outcome').selectOption('Revision required');
 await page.locator('#deed-confirm').check();
 await click('deed-prepare');
 await click('deed-save');
 assert.equal(await handoff.evaluate(link=>link.hidden),true);
 assert.match(await page.locator('#deed-status').textContent(),/Return the decision and feedback/);

 await activate(queueLink);
 await page.waitForURL(url=>url.hash==='#council-review-queue');
 await activate(queue.getByRole('button',{name:'Needs revision (1)',exact:true}));
 await page.evaluate(()=>{
  Object.defineProperty(navigator,'clipboard',{configurable:true,value:{
   writeText:async()=>{throw Error('Clipboard unavailable');}
  }});
 });
 await activate(queue.getByRole('button',{name:'Copy feedback record',exact:true}));
 await queue.getByText('Copy the selected feedback and return it privately to the member.').waitFor();
 const copiedFeedback = await queue.getByLabel('Selected feedback JSON',{exact:true}).inputValue();
 assert.equal(JSON.parse(copiedFeedback).petition.questId,mandatory[1].id);
 assert.equal(JSON.parse(copiedFeedback).status,'Revision required');

 await activate(queue.getByRole('button',{name:'Favor to review (1)',exact:true}));
 await creditPath.evaluate(field=>{field.value='Another open credit draft';});
 await activate(queue.getByRole('link',{name:'Open in Favor Credit Register',exact:true}));
 await page.waitForURL(url=>url.hash==='#favor-credit-register');
 assert.equal(await creditPath.inputValue(),'Another open credit draft');
 await fill('credit-path','');
 await fill('credit-deed','');
 await activate(queue.getByRole('link',{name:'Open in Favor Credit Register',exact:true}));
 await page.getByText('Approved Path and verified judgment loaded.',{exact:false}).waitFor();
 assert.deepEqual(await output('credit-path'),path);
 assert.deepEqual(await output('credit-deed'),deed);
 assert.equal(await page.locator('#credit-confirm').isChecked(),false);

 await fill('credit-reviewer','ArchiveCouncil');
 await fill('credit-reference','TEST-CODEX-HANDOFF');
 await page.locator('#credit-confirm').check();
 await click('credit-prepare');
 const credit = await output('credit-output');
 const packetPanel = page.locator('#credit-packet-panel');
 assert.equal(await packetPanel.evaluate(panel=>panel.hidden),true);
 await click('credit-save');
 await queue.getByRole('button',{name:'Favor to review (0)',exact:true}).waitFor();
 await packetPanel.waitFor();
 const packet = await page.locator('#credit-packet').inputValue();
 assert.deepEqual(JSON.parse(packet),{schema:'udl.path-credit-transfer',version:1,path,judgment:deed,credit});

 const storedRegister = await page.evaluate(()=>localStorage.getItem('udl-favor-credits-v1'));
 const storedJudgments = await page.evaluate(()=>localStorage.getItem('udl-deed-reviews-v1'));
 await page.reload();
 const register = page.locator('#favor-credit-register');
 await register.getByRole('button',{name:'History',exact:true}).click();
 const recoveryChoice = register.getByLabel('Saved Path credit');
 await recoveryChoice.selectOption({label:[credit.character,credit.rank,credit.questId,credit.authorization.reference].join(' - ')});
 const recover = register.getByRole('button',{name:'Recover Codex packet'});
 await page.evaluate(()=>localStorage.removeItem('udl-deed-reviews-v1'));
 await recover.click();
 await register.getByText('Paste the matching judgment', {exact:false}).waitFor();
 assert.equal(await packetPanel.evaluate(panel=>panel.hidden),true);
 await page.evaluate(saved=>localStorage.setItem('udl-deed-reviews-v1',saved),storedJudgments);
 await recover.click();
 await packetPanel.waitFor();
 assert.equal(await page.locator('#credit-packet').inputValue(),packet);
 assert.equal(await page.evaluate(()=>localStorage.getItem('udl-favor-credits-v1')),storedRegister);
 await page.evaluate(()=>{
  Object.defineProperty(navigator,'clipboard',{configurable:true,value:{
   writeText:async()=>{throw Error('Clipboard unavailable');}
  }});
 });
 await packetPanel.getByRole('button',{name:'Copy Codex packet'}).click();
 await page.getByText('Copy the selected packet manually', {exact:false}).waitFor();
 assert.deepEqual(await page.locator('#credit-packet').evaluate(field=>[field.selectionStart,field.selectionEnd]),[0,packet.length]);
 await packetPanel.getByRole('link',{name:'Open Codex reconciliation'}).click();
 await page.waitForURL(url=>url.hash==='#promotion-credit');
 const codex = page.locator('#promotion-credit');
 assert.equal(await codex.evaluate(panel=>panel.open),true);
 await page.waitForFunction(()=>qs.length>0);
 await page.evaluate(({rank,character})=>{
  const record={rank,character,knight:'TestKnight',entry:'2025-01-01',asof:'2025-01-02',
   mentorName:'',refs:'TEST',next:'',mandatoryFavor:0,electiveFavor:0,epic:false,mandatory:false,
   legacy:false,mentor:false,order:false,conduct:false,approval:false,ceremony:false};
  directoryCommit([{record,history:{character,rank,entries:[]}}]);
  de('select').value='0';
  loadDirectoryMember(directory[0]);
 },{rank,character:path.draft.character});
 const packetInput=page.locator('#promotion-credit-packet');
 const loadPacket=codex.getByRole('button',{name:'Load reconciliation packet'});
 await packetInput.fill(packet);
 await loadPacket.click();
 assert.equal(await page.locator('#promotion-credit-path').isVisible(),false);
 assert.deepEqual(await output('promotion-credit-path'),path);
 assert.deepEqual(await output('promotion-credit-judgments'),deed);
 assert.deepEqual(await output('promotion-credit-register'),[credit]);
 await packetInput.fill('{"schema":"invalid","version":1}');
 await loadPacket.click();
 assert.match(await page.locator('#promotion-credit-status').textContent(),/Use a Codex reconciliation packet/);
 assert.deepEqual(await output('promotion-credit-register'),[credit]);
 await codex.getByRole('button',{name:'Preview Path credits'}).click();
 assert.match(await page.locator('#promotion-credit-summary').textContent(),/TEST-CODEX-HANDOFF/);
 const saveCredits=codex.getByRole('button',{name:'Save credits to member history'});
 assert.equal(await saveCredits.isDisabled(),true);
 await codex.getByRole('checkbox').check();
 await saveCredits.click();
 assert.match(await page.locator('#promotion-credit-status').textContent(),/Saved 1 reconciled credit/);

 await open('/#deed-chamber','deed-chamber');
 const archiveDeeds=page.locator('#deed-chamber');
 await archiveDeeds.getByText('Ready for manual review',{exact:true}).waitFor();
 const unsavedPetition=D.petition(path,mandatory[2].id,'Synthetic unsaved petition',quests);
 await fill('deed-petition',unsavedPetition);
 await archiveDeeds.getByRole('button',{name:'History',exact:true}).click();
 const judgmentChoice=archiveDeeds.getByLabel('Saved deed judgment',{exact:true});
 const copyJudgment=archiveDeeds.getByRole('button',{name:'Copy selected deed judgment'});
 const [verified,needsRevision]=JSON.parse(storedJudgments);
 assert.equal(needsRevision.status,'Revision required');
 assert.equal(await copyJudgment.isDisabled(),true);

 await judgmentChoice.selectOption('0');
 await page.evaluate(()=>{
  Object.defineProperty(navigator,'clipboard',{configurable:true,value:{
   writeText:async text=>{window.testSavedDeedCopy=text;}
  }});
 });
 await click('deed-history-copy');
 await archiveDeeds.getByText('Copied. Share the judgment privately with the member.',{exact:true}).waitFor();
 assert.deepEqual(JSON.parse(await page.evaluate(()=>window.testSavedDeedCopy)),verified);

 await judgmentChoice.selectOption('1');
 await page.evaluate(()=>{
  Object.defineProperty(navigator,'clipboard',{configurable:true,value:{
   writeText:async()=>{throw Error('Clipboard blocked');}
  }});
 });
 await click('deed-history-copy');
 await archiveDeeds.getByText('Copy the selected judgment manually',{exact:false}).waitFor();
 const historyText=archiveDeeds.getByRole('textbox',{name:'Saved deed judgment text',exact:true});
 const selectedJudgment=await historyText.evaluate(field=>field.value.slice(field.selectionStart,field.selectionEnd));
 assert.deepEqual(JSON.parse(selectedJudgment),needsRevision);
 assert.deepEqual(await output('deed-petition'),unsavedPetition);
 assert.equal(await page.evaluate(()=>localStorage.getItem('udl-deed-reviews-v1')),storedJudgments);
 await judgmentChoice.selectOption('');
 assert.equal(await copyJudgment.isDisabled(),true);
 assert.equal(await historyText.count(),0);

 const plan = Object.fromEntries(path.draft.electiveQuestIds.map(id => [id,true]));
 await page.evaluate(plan => localStorage.setItem('udl-ascension-plan-v1',JSON.stringify(plan)),plan);
 await open('/mortals/#quest-planner','quest-planner');
 const planner = page.locator('#ascension-path');
 await openPlannerPanel(planner,'Draft your Path',activate);
 await planner.getByLabel('Character name',{exact:true}).fill(path.draft.character);
 await openPlannerPanel(planner,'Review a Path decision',activate);
 await planner.getByLabel('Path review JSON',{exact:true}).fill(JSON.stringify(path));
 await planner.getByRole('button',{name:'Review Path record',exact:true}).click();
 const next = planner.getByRole('region',{name:'What should I do next?',exact:true});
 await activate(next.getByRole('button',{name:'Load saved deed judgments',exact:true}));
 const revisionAction = next.getByRole('button',{name:'Revise deed evidence',exact:true});
 await revisionAction.waitFor();
 await next.getByText(mandatory[1].name+' needs changes.',{exact:false}).waitFor();
 await activate(revisionAction);
 const updateEvidence = planner.getByRole('button',{name:'Update evidence for '+mandatory[1].name,exact:true});
 await updateEvidence.waitFor();
 await page.waitForFunction(label=>document.activeElement?.textContent===label,'Update evidence for '+mandatory[1].name);
 assert.equal(await planner.getByRole('button',{name:'Update evidence for ',exact:false}).count(),1);

 const judgmentInput = planner.getByLabel('Deed judgment JSON or array',{exact:true});
 const inspectJudgments = planner.getByRole('button',{name:'Inspect exported judgments',exact:true});
 const laterJudgment = D.reviewDeed(needsRevision.petition,path,quests,{
  ...needsRevision.review,outcome:'Rejected',confirmed:true
 });
 await judgmentInput.fill(JSON.stringify([needsRevision,laterJudgment]));
 await activate(inspectJudgments);
 await planner.getByText(mandatory[1].name+': Rejected',{exact:false}).waitFor();
 assert.equal(await updateEvidence.count(),0);
 assert.equal(await revisionAction.count(),0);
 await activate(next.getByRole('button',{name:'Open next quest',exact:true}));
 const nextQuest = page.locator('#ascension-quest-'+mandatory[0].id);
 await nextQuest.waitFor();
 for (const checkbox of await nextQuest.locator('ul input[type=checkbox]').all()) await checkbox.check();
 await next.getByRole('button',{name:'Open evidence form',exact:true}).waitFor();

 await judgmentInput.fill(selectedJudgment);
 await activate(inspectJudgments);
 const evidence = planner.getByLabel('Evidence for '+mandatory[1].name,{exact:true});
 assert.equal(await evidence.isVisible(),false);
 await activate(updateEvidence);
 await evidence.waitFor();
 assert.equal(await evidence.evaluate(field=>document.activeElement===field),true);
 const questPanel = page.locator('#ascension-quest-'+mandatory[1].id);
 for (const checkbox of await questPanel.locator('ul input[type=checkbox]').all()) await checkbox.check();
 const revisedEvidence = 'Additional evidence addressing Inner Council feedback';
 await evidence.fill(revisedEvidence);
 await activate(updateEvidence);
 await page.waitForFunction(label=>document.activeElement?.getAttribute('aria-label')===label,'Evidence for '+mandatory[1].name);
 assert.equal(await evidence.inputValue(),revisedEvidence);
 await questPanel.getByRole('button',{name:'Prepare deed evidence'}).click();
 const revisedPetition = JSON.parse(await questPanel.getByLabel('Deed petition for '+mandatory[1].name).inputValue());
 assert.deepEqual(revisedPetition,{...needsRevision.petition,evidence:revisedEvidence});
 assert.deepEqual(await page.evaluate(()=>JSON.parse(localStorage.getItem('udl-ascension-plan-v1'))),plan);
 assert.equal(await page.evaluate(()=>localStorage.getItem('udl-deed-reviews-v1')),storedJudgments);
}

async function verifyCodexMemberWorkspace(page, {open, activate}) {
 await open('/knights/#dashboard','dashboard');
 await page.waitForFunction(()=>qs.length>0);
 const workspace = page.locator('#member-workspace');
 assert.equal(await workspace.isVisible(),false);
 const members = ['WorkspaceOne','WorkspaceTwo'];
 const mentor = 'WorkspaceMentor';
 const codes = await page.evaluate(({members,mentor})=>{
  const records = members.map((character,index)=>{
   const record = {character,rank:'Squire',knight:'TestKnight',entry:'2025-01-01',asof:'2025-02-01',
    mentorName:mentor,refs:'TEST',next:'',mandatoryFavor:0,electiveFavor:0,epic:false,mandatory:false,
    legacy:false,mentor:false,order:false,conduct:false,approval:false,ceremony:false};
   const code = UDLAssignment.encode({v:1,rank:record.rank,character,knight:record.knight,
    assignment:'TEST-WORKSPACE-'+index,quest:'Workspace task '+index,objectives:'Test objective',
    proof:'Test evidence',deadline:'',favor:0});
   return {record,history:null,assignments:[{code,status:'Awaiting review'}],
    mentorHistory:[{previous:'',mentor,officer:'Council',ref:'MENTOR-TEST',date:record.entry}]};
  });
  directoryCommit(records);
  return records.map(item=>item.assignments[0].code);
 },{members,mentor});
 const member = page.locator('#dash-member');
 const choose = async character => member.selectOption({label:character+' / Squire'});
 await choose(members[0]);
 await workspace.locator('[data-card-grid]').waitFor();
 const tool = name => workspace.getByRole('button',{name:new RegExp(name)});

 await activate(tool('Issue an assignment'));
 const assignment = page.locator('#assign');
 assert.equal(await assignment.locator('[name=rank]').inputValue(),'Squire');
 assert.equal(await assignment.locator('[name=character]').inputValue(),members[0]);
 await assignment.locator('[name=objectives]').fill('Unsaved assignment details');
 await activate(tool('Issue an assignment'));
 assert.equal(await assignment.locator('[name=objectives]').inputValue(),'Unsaved assignment details');
 await choose(members[1]);
 page.once('dialog',dialog=>dialog.dismiss());
 await activate(tool('Issue an assignment'));
 assert.equal(await assignment.locator('[name=character]').inputValue(),members[0]);

 await choose(members[0]);
 assert.equal(await page.locator('#review-form').isVisible(),false);
 await activate(tool('Review an active assignment'));
 const review = page.locator('#review-form');
 await page.locator('#review-summary').getByText('Workspace task 0',{exact:true}).waitFor();
 assert.equal(await page.locator('#review-code').inputValue(),codes[0]);
 assert.equal(await page.locator('#review-code').isVisible(),false);
 assert.equal(await review.isVisible(),true);
 await review.locator('[name=report]').fill('Unsaved report review');
 await choose(members[1]);
 page.once('dialog',dialog=>dialog.dismiss());
 await activate(tool('Review an active assignment'));
 assert.equal(await review.locator('[name=report]').inputValue(),'Unsaved report review');
 assert.equal(await page.locator('#review-code').inputValue(),codes[0]);

 await choose(members[0]);
 await activate(tool('Record mentorship'));
 const form = page.locator('#mentor-review-form');
 await form.waitFor();
 assert.equal(await page.locator('#promotion-transition-form').isVisible(),false);
 assert.equal(await form.locator('[name=mentor]').inputValue(),mentor);
 await form.locator('[name=date]').fill('2025-02-02');
 await form.locator('[name=ref]').fill('REVIEW-TEST');
 await form.locator('[name=notes]').fill('Mentorship draft for the first Squire');
 await form.locator('[name=confirmed]').check();

 await choose(members[1]);
 await activate(tool('Record mentorship'));
 assert.equal(await form.locator('[name=notes]').inputValue(),'Mentorship draft for the first Squire');
 await form.getByText('Draft for '+members[0],{exact:false}).waitFor();
 await activate(form.getByRole('button',{name:'Save mentorship record'}));
 await form.getByText('Return to the member for this mentorship draft or clear it first.',{exact:true}).waitFor();
 assert.deepEqual(await page.evaluate(()=>directory.map(item=>item.mentorReviews?.length||0)),[0,0]);

 await choose(members[0]);
 await activate(tool('Record mentorship'));
 await activate(form.getByRole('button',{name:'Save mentorship record'}));
 await form.getByText('Mentorship record saved locally.',{exact:false}).waitFor();
 assert.deepEqual(await page.evaluate(()=>directory.map(item=>item.mentorReviews?.length||0)),[1,0]);
}

async function verifyMemberEpicProgress(page, path, judgment, revision, activate) {
 await page.goto(base+'/mortals/#quest-planner');
 const alternate=quests.find(quest=>quest.rank==='Squire'&&quest.type==='Elective'&&!path.draft.electiveQuestIds.includes(quest.id));
 const initiate=quests.find(quest=>quest.rank==='Initiate'&&quest.type==='Elective');
 const priorSelections={[alternate.id]:true,[initiate.id]:true};
 await page.evaluate(plan=>localStorage.setItem('udl-ascension-plan-v1',JSON.stringify(plan)),priorSelections);
 await page.reload();
 const planner=page.locator('#ascension-path');
 await planner.getByRole('button',{name:'Squire',exact:true}).click();
 await openPlannerPanel(planner,'Draft your Path',activate);
 await planner.getByLabel('Character name',{exact:true}).fill(path.draft.character);
 await openPlannerPanel(planner,'Review a Path decision',activate);
 const reviewInput=planner.getByLabel('Path review JSON',{exact:true});
 const reviewRecord=planner.getByRole('button',{name:'Review Path record',exact:true});
 const loadRecords=planner.getByRole('button',{name:'Load saved judgments and Favor',exact:true});

 await reviewInput.fill(JSON.stringify(revision));
 await activate(reviewRecord);
 await planner.getByRole('heading',{name:'Mentor requests revisions',exact:true}).waitFor();
 await planner.getByText('Mentor feedback: '+revision.review.notes,{exact:true}).waitFor();
 assert.deepEqual(await page.evaluate(()=>JSON.parse(localStorage.getItem('udl-ascension-plan-v1'))),priorSelections);
 await activate(planner.getByRole('button',{name:'Return to your Path draft'}));
 const draftHeading=planner.getByRole('heading',{name:'Prepare your Path for Ascension',exact:true});
 await page.waitForFunction(()=>document.activeElement?.textContent==='Prepare your Path for Ascension');
 assert.equal(await draftHeading.evaluate(heading=>document.activeElement===heading),true);
 const mentorName=planner.getByLabel('Assigned Knight Mentor',{exact:true});
 await mentorName.fill('AlternateMentor');
 await activate(planner.getByRole('button',{name:'Restore reviewed draft choices',exact:true}));
 await planner.getByText('Reviewed choices restored.',{exact:false}).waitFor();
 assert.equal(await mentorName.inputValue(),revision.draft.mentor);
 assert.equal(await planner.getByLabel('Proposed Epic Quest framework',{exact:true}).inputValue(),revision.draft.proposedEpicQuestId);
 await planner.getByText('Proposed Order: '+revision.draft.proposedOrder,{exact:true}).waitFor();
 const selected=await page.evaluate(()=>Object.entries(JSON.parse(localStorage.getItem('udl-ascension-plan-v1')))
  .filter(([,checked])=>checked).map(([id])=>id).sort());
 // A draft planned with picks brings its picks back with its Oaths.
 const revisionPicks=revision.draft.mandatoryPicks?revision.draft.mandatoryQuestIds:[];
 assert.deepEqual(selected,[...revision.draft.electiveQuestIds,...revisionPicks,initiate.id].sort());
 assert.equal(await loadRecords.count(),0);
 await activate(planner.getByRole('button',{name:'Generate Path submission draft',exact:true}));
 await planner.getByText('Draft ready. Share it privately with Inner Council for review.',{exact:true}).waitFor();
 const regenerated=JSON.parse(await planner.getByRole('textbox',{name:'Path submission draft'}).inputValue());
 assert.notEqual(regenerated.draftId,revision.draft.draftId);
 for (const key of ['electiveQuestIds','mentor','proposedOrder','proposedEpicQuestId','previousDraftId']) {
  assert.deepEqual(regenerated[key],revision.draft[key]);
 }

 const CouncilReview = require('../editions/ascension-review.js');
 const councilRevision = CouncilReview.councilReview(path.draft,quests,path.mentorReview,
  {...path.review,confirmed:true,outcome:'Revision required',notes:'Synthetic Council feedback'});
 await mentorName.fill('AnotherMentor');
 await reviewInput.fill(JSON.stringify(councilRevision));
 await activate(reviewRecord);
 await planner.getByRole('heading',{name:'Recorded decision: Revision required',exact:true}).waitFor();
 await activate(planner.getByRole('button',{name:'Restore reviewed draft choices',exact:true}));
 await planner.getByText('Reviewed choices restored.',{exact:false}).waitFor();
 assert.equal(await mentorName.inputValue(),councilRevision.draft.mentor);
 assert.equal(await loadRecords.count(),0);
 await activate(planner.getByRole('button',{name:'Generate Path submission draft',exact:true}));
 await planner.getByText('Draft ready. Share it privately with Inner Council for review.',{exact:true}).waitFor();
 const councilRegenerated=JSON.parse(await planner.getByRole('textbox',{name:'Path submission draft'}).inputValue());
 assert.equal(councilRegenerated.previousDraftId,councilRevision.draft.draftId);
 assert.deepEqual(councilRegenerated.electiveQuestIds,councilRevision.draft.electiveQuestIds);

 await reviewInput.fill(JSON.stringify(path.mentorReview));
 await activate(reviewRecord);
 await planner.getByRole('heading',{name:'Mentor note - Awaiting Inner Council',exact:true}).waitFor();
 await planner.getByText('Mentor note: '+path.mentorReview.note.text,{exact:true}).waitFor();
 assert.equal(await loadRecords.count(),0);

 await reviewInput.fill(JSON.stringify({...path.mentorReview,authority:'Approved'}));
 await activate(reviewRecord);
 await planner.getByText('Invalid Mentor note.',{exact:true}).waitFor();
 assert.equal(await loadRecords.count(),0);

 await reviewInput.fill(JSON.stringify(path));
 await activate(reviewRecord);
 await planner.getByText('Your current Oaths match this draft.').waitFor();
 await page.evaluate(record=>localStorage.setItem('udl-deed-reviews-v1',JSON.stringify([record])),judgment);
 await openPlannerPanel(planner,'Deed judgments',activate);
 await openPlannerPanel(planner,'Promotion checklist',activate);
 const loadJudgments=planner.getByRole('button',{name:'Load local deed judgments'});
 await loadJudgments.click();
 await planner.getByText('Verified Epic judgment loaded. Load the matching Favor credit for reconciliation.').waitFor();
 const display=planner.getByText('Verified - '+judgment.review.reference+' - '+judgment.review.notes,{exact:false});
 assert.equal(await display.count(),1);
 await page.evaluate(()=>localStorage.removeItem('udl-deed-reviews-v1'));
 await loadJudgments.click();
 await display.waitFor();
 await openPlannerPanel(planner,'Favor records',activate);
 const loadCredits=planner.getByRole('button',{name:'Load local Favor credits'});
 await loadCredits.click();
 await planner.getByText('100 / 100 Epic Favor from imported credits. Confirm against the official Black Ledger.').waitFor();
 await loadJudgments.click();
 assert.equal(await planner.getByText('1 matching manual credits reconciled.',{exact:false}).count(),0);
 await planner.getByText('Verified Epic judgment loaded. Load the matching Favor credit for reconciliation.').waitFor();

 const refreshSaved=planner.getByRole('button',{name:'Load saved judgments and Favor'});
 const savedCredits=await page.evaluate(()=>localStorage.getItem('udl-favor-credits-v1'));
 await refreshSaved.click();
 await planner.getByText('Loaded judgments and Favor credits for this Path.',{exact:false}).waitFor();
 await planner.getByText('100 / 100 Epic Favor from imported credits.',{exact:false}).waitFor();
 await page.evaluate(()=>localStorage.setItem('udl-favor-credits-v1','invalid JSON'));
 await refreshSaved.click();
 await planner.getByText('Invalid local Favor credit history.',{exact:true}).waitFor();
 assert.equal(await planner.getByText('100 / 100 Epic Favor from imported credits.',{exact:false}).count(),0);
 await page.evaluate(saved=>localStorage.setItem('udl-favor-credits-v1',saved),savedCredits);
 await refreshSaved.click();
 await planner.getByText('100 / 100 Epic Favor from imported credits.',{exact:false}).waitFor();
 assert.equal(await page.evaluate(()=>localStorage.getItem('udl-favor-credits-v1')),savedCredits);
}

async function prepareSquireDraft(page, template, activate) {
 await page.goto(base+'/mortals/#quest-planner');
 // The Mandatory pool: the template's own picks, or 15 by the rules for a template from before the pool.
 const pickIds=template.mandatoryPicks?template.mandatoryQuestIds:require('./pick-helper.cjs').picksFor(quests,'Squire');
 await page.evaluate(ids=>localStorage.setItem('udl-ascension-plan-v1',JSON.stringify(
  Object.fromEntries(ids.map(id=>[id,true]))
 )),[...template.electiveQuestIds,...pickIds]);
 await page.reload();
 const planner = page.locator('#ascension-path');
 await activate(planner.getByRole('button',{name:'Squire',exact:true}));
 await openPlannerPanel(planner,'Draft your Path',activate);
 await planner.getByLabel('Character name',{exact:true}).fill(template.character);
 const mentor = planner.getByLabel('Assigned Knight Mentor',{exact:true});
 await mentor.fill(template.mentor);
 const epic = planner.getByLabel('Proposed Epic Quest framework',{exact:true});
 await epic.selectOption(template.proposedEpicQuestId);
 // The Path at a glance: the same four cells as the Black Ledger planner.
 const cells = planner.locator('.path-cells .path-cell');
 assert.deepEqual(await cells.locator('small').allTextContents(),['Mandatory','Sworn Oaths','Epic Quest','Oath Favor']);
 assert.equal(await cells.nth(2).locator('strong').textContent(),'Proposed');
 assert.match(await cells.nth(3).locator('span').textContent(),/^\d+ with the Epic Quest$/);
 await activate(planner.locator('.sacred-grid').getByRole('button',{name:/The Reapers/}));
 await activate(planner.getByRole('button',{name:'Propose this Order',exact:true}));
 const generate = planner.getByRole('button',{name:'Generate Path submission draft'});
 const copy = planner.getByRole('button',{name:'Copy Path draft'});
 const draftField = planner.getByLabel('Path submission draft',{exact:true});
 assert.equal(await copy.isDisabled(),true);
 await activate(generate);
 await planner.getByText('Draft ready. Share it privately with Inner Council for review.',{exact:true}).waitFor();
 assert.equal(await copy.isEnabled(),true);

 await mentor.fill('UnconfirmedMentor');
 assert.equal(await copy.isDisabled(),true);
 assert.equal(await draftField.inputValue(),'');
 await mentor.fill(template.mentor);
 await activate(generate);
 await epic.selectOption('');
 assert.equal(await copy.isDisabled(),true);
 await epic.selectOption(template.proposedEpicQuestId);
 await activate(generate);

 const draft = JSON.parse(await draftField.inputValue());
 assert.equal(draft.mentor,template.mentor);
 assert.equal(draft.proposedEpicQuestId,template.proposedEpicQuestId);
 assert.equal(draft.proposedOrder,'The Reapers');
 assert.deepEqual(draft.electiveQuestIds,template.electiveQuestIds);
 await page.evaluate(()=>{
  Object.defineProperty(navigator,'clipboard',{configurable:true,value:{
   writeText:async()=>{throw Error('Clipboard blocked');}
  }});
 });
 await activate(copy);
 await planner.getByText('Copy the selected draft manually. Share it privately with Inner Council for review.',{exact:true}).waitFor();
 const selected=await draftField.evaluate(field=>field.value.slice(field.selectionStart,field.selectionEnd));
 assert.deepEqual(JSON.parse(selected),draft);
 return draft;
}

async function approveSquirePathThroughReview(page, {open, fill, click, output, activate}, draft, decision) {
 // The Mentor sees the Path and may send Inner Council a note. Only Inner Council approves.
 await open('/knights/','ascension-mentor-review');
 const mentor = page.locator('#ascension-mentor-review');
 await mentor.getByText('Ready to validate a Squire draft.',{exact:true}).waitFor();
 await fill('path-review-input',draft);
 await click('path-review-validate');
 assert.equal(await mentor.locator('#path-review-name').inputValue(),draft.mentor);
 assert.equal(await mentor.locator('#path-review-outcome').count(),0,'The Mentor has no approval control');
 const copyButton = mentor.locator('#path-review-copy');
 await click('path-review-generate');
 await mentor.getByText('Confirm you are the assigned Mentor first',{exact:false}).waitFor();
 await fill('path-review-notes','Test Mentor note');
 await mentor.locator('#path-review-confirm').check();
 assert.equal(await copyButton.isDisabled(),true);
 await click('path-review-generate');
 await mentor.getByText('Note ready.',{exact:false}).waitFor();
 const note = await output('path-review-output');
 assert.equal(note.schema,'udl.ascension-mentor-note');
 assert.equal(note.note.text,'Test Mentor note');
 await fill('path-review-notes','Test Mentor note, revised');
 assert.equal(await copyButton.isDisabled(),true);
 assert.equal(await mentor.locator('#path-review-confirm').isChecked(),false);
 assert.equal(await mentor.locator('#path-review-output').inputValue(),'');
 await mentor.locator('#path-review-confirm').check();
 await click('path-review-generate');
 const revised = await output('path-review-output');
 await page.evaluate(()=>{
  Object.defineProperty(navigator,'clipboard',{configurable:true,value:{
   writeText:async text=>{window.testCopiedMentorNote=text;}
  }});
 });
 await click('path-review-copy');
 await mentor.getByText('Send the note privately to Inner Council.',{exact:false}).waitFor();
 const copied = await page.evaluate(()=>window.testCopiedMentorNote);
 assert.deepEqual(JSON.parse(copied),revised);
 await activate(mentor.getByRole('link',{name:'Inner Council Path Review',exact:true}));
 await page.waitForURL(url=>url.hash==='#council-path-review');
 await page.locator('#council-path-review').getByText('Ready for review.',{exact:true}).waitFor();
 // A revision request needs no Mentor involvement.
 await fill('council-path-input',draft);
 await fill('council-path-name',decision.reviewer);
 await fill('council-path-ref',decision.reference);
 await fill('council-path-notes','Test revision feedback');
 await page.locator('#council-path-outcome').selectOption('Revision required');
 await page.locator('#council-path-confirm').check();
 await click('council-path-generate');
 const councilRevision = await output('council-path-output');
 assert.equal(councilRevision.status,'Revision required');
 // Mentor reviews made before December 11 still reach the Squire as feedback.
 const revision = require('../editions/ascension-review.js').mentorReview(draft,quests,
  {reviewer:draft.mentor,outcome:'Revision required',reference:'TEST-MENTOR-DECISION',notes:'Test revision feedback'});
 await fill('council-path-input',copied);
 await fill('council-path-name',decision.reviewer);
 await fill('council-path-ref',decision.reference);
 await fill('council-path-notes',decision.notes);
 await page.locator('#council-path-outcome').selectOption('Approved');
 await page.locator('#council-path-confirm').check();
 await click('council-path-generate');
 const path = await output('council-path-output');
 assert.equal(path.status,'Approved');
 assert.deepEqual(path.mentorReview,revised);
 return {path,revision};
}

async function verifyApprovedElectiveRestore(page, path) {
 const approvedIds = path.draft.electiveQuestIds;
 const extraSquireQuest = quests.find(quest =>
  quest.rank === 'Squire' && quest.type === 'Elective' && !approvedIds.includes(quest.id)
 );
 const initiateQuest = quests.find(quest => quest.rank === 'Initiate' && quest.type === 'Elective');
 const oldPlan = {[extraSquireQuest.id]:true,[initiateQuest.id]:true};
 const personalProgress = {[approvedIds[0]]:['A local objective mark']};
 const readPlan = () => page.evaluate(() => JSON.parse(localStorage.getItem('udl-ascension-plan-v1')));
 await page.goto(base+'/mortals/#quest-planner');
 await page.evaluate(({oldPlan,personalProgress})=>{
  localStorage.setItem('udl-ascension-plan-v1',JSON.stringify(oldPlan));
  localStorage.setItem('udl-ascension-objectives-v1',JSON.stringify(personalProgress));
 },{oldPlan,personalProgress});
 await page.reload();
 const planner = page.locator('#ascension-path');
 await planner.getByRole('button',{name:'Squire',exact:true}).click();
 await openPlannerPanel(planner,'Draft your Path',locator=>locator.click());
 await openPlannerPanel(planner,'Review a Path decision',locator=>locator.click());
 const character = planner.getByLabel('Character name',{exact:true});
 const decision = planner.getByLabel('Path review JSON',{exact:true});
 const review = planner.getByRole('button',{name:'Review Path record',exact:true});
 const restore = planner.getByRole('button',{name:'Use approved Sworn Oaths',exact:true});
 await character.fill('Different Squire');
 await decision.fill(JSON.stringify(path));
 await review.click();
 await planner.getByText('Decision does not match the entered character and explored rank').waitFor();
 assert.equal(await restore.count(),0);

 await character.fill(path.draft.character);
 await decision.fill(JSON.stringify(path));
 await review.click();
 await restore.waitFor();
 await planner.getByRole('region',{name:'What should I do next?',exact:true}).getByRole('button',{name:'Open Path feedback',exact:true}).waitFor();
 assert.deepEqual(await readPlan(),oldPlan);
 await decision.fill('{}');
 assert.equal(await restore.count(),0);
 await decision.fill(JSON.stringify(path));
 await review.click();
 await restore.click();
 const restored = await readPlan();
 assert.deepEqual(Object.keys(restored).filter(id=>restored[id]).sort(),[...approvedIds,initiateQuest.id].sort());
 const marks = await page.evaluate(() => JSON.parse(localStorage.getItem('udl-ascension-objectives-v1')));
 assert.deepEqual(marks,personalProgress);
 await planner.getByText('Your current Oaths match this draft.').waitFor();
 const chosenPath=planner.locator('.ascension-chosen-path');
 await chosenPath.getByText(/^Mandatory assignments/).click();
 const mandatory = quests.find(quest=>quest.id===path.draft.mandatoryQuestIds[0]);
 await chosenPath.getByRole('button',{name:mandatory.name,exact:true}).press('Enter');
 await planner.locator('#ascension-quest-'+mandatory.id).getByRole('button',{name:'Prepare deed evidence'}).waitFor();

 const firstQuest = quests.find(quest=>quest.id===approvedIds[0]);
 const openElective = chosenPath.getByRole('button',{name:firstQuest.name,exact:true});
 await openElective.press('Enter');
 const electivePanel=planner.locator('#ascension-quest-'+firstQuest.id);
 const electiveHeading=electivePanel.getByRole('heading',{name:firstQuest.name+': '+firstQuest.favor+' Favor',exact:true});
 assert.equal(await electiveHeading.evaluate(heading=>heading===document.activeElement),true);
 assert.equal(await electivePanel.getByLabel('Include in my planned path').isChecked(),true);
 await openElective.press('Enter');
 // The Bone Tree: an Oath's evidence waits until its branch's Marrow is verified.
 for (const objective of await electivePanel.locator('ul input[type="checkbox"]').all()) await objective.check();
 await electivePanel.getByRole('textbox',{name:'Evidence for '+firstQuest.name,exact:true}).fill('TEST private evidence reference');
 await electivePanel.getByRole('button',{name:'Prepare deed evidence'}).click();
 await electivePanel.getByText(/^The Marrow of The Branch of (Dread|War|Skulls) holds 0 of \d+ verified\. Finish its Mandatory quests first\.$/).waitFor();
 assert.equal(await electivePanel.getByLabel('Deed petition for '+firstQuest.name,{exact:true}).inputValue(),'');
 // A Marrow quest's evidence may always be prepared.
 const deedQuest = mandatory;
 const deedButton = chosenPath.getByRole('button',{name:deedQuest.name,exact:true});
 if (!(await deedButton.isVisible())) await chosenPath.getByText(/^Mandatory assignments/).click();
 const deedPanel = planner.locator('#ascension-quest-'+deedQuest.id);
 if (!(await deedPanel.getByRole('button',{name:'Prepare deed evidence'}).isVisible())) await deedButton.press('Enter');
 await deedPanel.getByRole('button',{name:'Prepare deed evidence'}).waitFor();
 const prepare = deedPanel.getByRole('button',{name:'Prepare deed evidence'});
 const copy = deedPanel.getByRole('button',{name:'Copy evidence petition'});
 const evidence = deedPanel.getByRole('textbox',{name:'Evidence for '+deedQuest.name,exact:true});
 const packet = deedPanel.getByLabel('Deed petition for '+deedQuest.name,{exact:true});
 assert.equal(await copy.isDisabled(),true);
 const objectives = await deedPanel.locator('ul input[type="checkbox"]').all();
 assert.ok(objectives.length>0);
 for (const objective of objectives) await objective.check();
 await evidence.fill('TEST private evidence reference');
 await prepare.click();
 const exported = await packet.inputValue();
 const petition = JSON.parse(exported);
 assert.equal(petition.draftId,path.draft.draftId);
 assert.equal(petition.questId,deedQuest.id);
 await page.evaluate(()=>{
  Object.defineProperty(navigator,'clipboard',{configurable:true,value:{
   writeText:async text=>{window.copiedTestPetition=text;}
  }});
 });
 await copy.click();
 await deedPanel.getByText('Copied. Send the petition and proof privately to Inner Council.').waitFor();
 assert.equal(await page.evaluate(()=>window.copiedTestPetition),exported);
 await page.evaluate(()=>{
  Object.defineProperty(navigator,'clipboard',{configurable:true,value:{
   writeText:async()=>{throw Error('Clipboard unavailable');}
  }});
 });
 await copy.click();
 await deedPanel.getByText('Copy the selected petition manually, then send it and your proof privately to Inner Council.').waitFor();
 assert.deepEqual(await packet.evaluate(field=>[field.selectionStart,field.selectionEnd]),[0,exported.length]);
 await evidence.fill('TEST revised evidence reference');
 assert.equal(await copy.isDisabled(),true);
 await prepare.click();
 await objectives[0].uncheck();
 assert.equal(await copy.isDisabled(),true);
 assert.equal(await packet.inputValue(),'');
 await objectives[0].check();
 await prepare.click();
 assert.equal(await copy.isEnabled(),true);
 await decision.fill('{}');
 assert.equal(await copy.isDisabled(),true);
 assert.equal(await packet.inputValue(),'');
}

(async()=>{
const browser = await (useWebKit ? webkit : chromium).launch();
const viewports = useWebKit ? tabletViewports : [{width:390,height:900},{width:1280,height:900}];
const activate = locator => useWebKit ? locator.tap() : locator.click();
try {
for (const viewport of viewports) {
const page = await browser.newPage({viewport,hasTouch:useWebKit,isMobile:useWebKit});
const errors=[];page.on('pageerror',e=>errors.push(e.message));const open=async(path,id)=>{await page.goto(base+path);await page.locator('#'+id).evaluate(e=>{for(let p=e;p;p=p.parentElement)if(p.tagName==='DETAILS')p.open=true;});};const reveal=async(id)=>{const loc=page.locator('#'+id);const panel=await loc.evaluate(e=>e.closest('.udl-review-panel[hidden]')?.id||null);if(panel)await activate(page.locator('button[aria-controls="'+panel+'"]'));};const fill=async(id,v)=>{await reveal(id);await page.locator('#'+id).fill(typeof v==='string'?v:JSON.stringify(v));};const click=async(id)=>{await reveal(id);await activate(page.locator('#'+id));};const output=async(id)=>JSON.parse(await page.locator('#'+id).inputValue());
await page.goto(base+'/leadership/#campaign-command');
const campaignCommand=page.locator('#campaign-command');
assert.equal(await campaignCommand.evaluate(panel=>panel.open),true);
for(const id of ['start','end','leader','objectives','reviewer','reference']) await fill('cc-'+id,input[id]);
await page.locator('#cc-confirm').check();
await click('cc-prepare');
await click('cc-save');
const registry=page.locator('#cc-registry');
const registered=await registry.inputValue();
assert.ok(registered);
assert.equal(await page.locator('#cc-current').innerText(),'Prepared');
await reveal('cc-next');
assert.equal(await page.locator('#cc-next').innerText(),'Next stage - Scheduled');
await fill('cc-decision-reviewer',input.reviewer);
await fill('cc-decision-reference','TEST schedule');
await click('cc-advance');
assert.equal(await page.locator('#cc-current').innerText(),'Prepared');
await page.locator('#cc-decision-confirm').check();
await click('cc-advance');
assert.equal(await registry.inputValue(),registered);
assert.equal(await page.locator('#cc-current').innerText(),'Scheduled');
assert.equal(await page.locator('#cc-next').innerText(),'Next stage - Active');
assert.equal(await page.locator('#cc-decision-confirm').isChecked(),false);
await fill('cc-assignment-character','TestMortal');
await page.locator('#cc-assignment-quest').selectOption('UDL-C-0001');
await fill('cc-assignment-reviewer',input.reviewer);
await fill('cc-assignment-reference','TEST assignment');
await page.locator('#cc-assignment-confirm').check();
await click('cc-assignment-save');
await campaignCommand.locator('#cc-assignment-roster').getByText(/TestMortal.*UDL-C-0001/).waitFor();
const [a]=await output('cc-assignment-output');
await fill('cc-decision-reference','TEST activate');
await page.locator('#cc-decision-confirm').check();
await click('cc-advance');
assert.equal(await registry.inputValue(),registered);
assert.equal(await page.locator('#cc-current').innerText(),'Active');
assert.equal(await page.locator('#cc-next').innerText(),'Next stage - Under Review');
await click('cc-backup');
let [op]=await output('cc-registry-output');
assert.equal(op.status,'Active');
await click('cc-transfer-copy');
const transfer=await output('cc-assignment-transfer');
assert.deepEqual(transfer,{schema:'udl.campaign-assignment-transfer',version:1,operation:op,assignment:a});
await page.goto(base+'/mortals/#campaign-member');
assert.equal(await page.locator('#campaign-member').evaluate(panel=>panel.open),true);
assert.equal(await page.locator('#cm-evidence').isVisible(),false);
assert.equal(await page.locator('#cm-character').isVisible(),false);
await fill('cm-transfer',{...transfer,assignment:{...a,operationCreatedAt:'2000-01-01T00:00:00Z'}});
await click('cm-load-transfer');
assert.match(await page.locator('#cm-status').innerText(),/Assignment does not match operation/);
assert.equal(await page.locator('#cm-evidence').isVisible(),false);
await fill('cm-transfer',transfer);
await click('cm-load-transfer');
await page.locator('#cm-evidence').waitFor();
assert.match(await page.locator('#cm-summary').innerText(),new RegExp(a.character));
await click('cm-prepare');
assert.equal(await page.locator('#cm-packet').evaluate(panel=>panel.hidden),true);
for(const checkbox of await page.locator('#cm-objectives input').all())await checkbox.check();
await fill('cm-evidence','TEST evidence');
await click('cm-prepare');
const p=await output('cm-output');
assert.equal(p.favorAwarded,false);
assert.deepEqual(p.assignment,a);
await page.locator('#cm-intake').evaluate(panel=>panel.open=true);
await page.locator('#cm-manual').evaluate(panel=>panel.open=true);
await fill('cm-character',a.character);
await fill('cm-operation',op);
await fill('cm-assignment',a);
await click('cm-inspect');
assert.equal(await page.locator('#cm-evidence').inputValue(),'TEST evidence');
await click('cm-prepare');
assert.deepEqual((await output('cm-output')).assignment,a);
await activate(page.locator('#cm-packet a'));
await page.waitForURL(url=>url.hash==='#campaign-witness');
assert.equal(await page.locator('#campaign-witness').evaluate(panel=>panel.open),true);
await fill('cw-petition',p);
await fill('cw-operation','Unsaved operation');
await click('cw-load-operation');
assert.equal(await page.locator('#cw-operation').inputValue(),'Unsaved operation');
await fill('cw-operation','');
await click('cw-load-operation');
assert.deepEqual(await output('cw-operation'),op);
await click('cw-inspect');
assert.match(await page.locator('#cw-summary').innerText(),/TestMortal.*Initiate/);
assert.match(await page.locator('#cw-summary').innerText(),/TEST evidence/);
await fill('cw-observations','TEST observation');
assert.equal(await page.locator('#cw-reviewer').inputValue(),op.leader);
await fill('cw-reference','TEST witness');
await page.locator('#cw-confirm').check();
await click('cw-prepare');
await click('cw-copy');
await page.waitForFunction(()=>/testimony/i.test(document.getElementById('cw-status').textContent));
const w=await output('cw-output');
await fill('cw-reference','Edited witness reference');
assert.equal(await page.locator('#cw-confirm').isChecked(),false);
assert.equal(await page.locator('#cw-output').inputValue(),'');
assert.equal(await page.locator('#cw-copy').isVisible(),false);
await page.goto(base+'/leadership/#campaign-judgment');
const campaignJudgment=page.locator('#campaign-judgment');
assert.equal(await campaignJudgment.evaluate(panel=>panel.open),true);
const previousRegistry=await page.evaluate(operation=>{
 const key='udl-campaign-registry-v1';
 const old=localStorage.getItem(key);
 localStorage.setItem(key,JSON.stringify([{...operation,createdAt:'2000-01-01T00:00:00.000Z'},operation]));
 return old;
},op);
await fill('cj-petition',p);
await fill('cj-operation','Unsaved operation');
await click('cj-load-operation');
assert.equal(await page.locator('#cj-operation').inputValue(),'Unsaved operation');
await fill('cj-operation','');
await click('cj-load-operation');
assert.deepEqual(await output('cj-operation'),op);
await page.evaluate(old=>{
 const key='udl-campaign-registry-v1';
 if(old===null)localStorage.removeItem(key);else localStorage.setItem(key,old);
},previousRegistry);
await fill('cj-testimony',w);
await click('cj-inspect');
assert.match(await page.locator('#cj-summary').innerText(),/TEST observation/);
await fill('cj-reviewer',input.reviewer);
await fill('cj-reference','TEST judgment');
await fill('cj-notes','TEST review');
await page.locator('#cj-outcome').selectOption('Revision required');
await page.locator('#cj-confirm').check();
await click('cj-prepare');
assert.equal(await campaignJudgment.locator('#cj-credit-link').evaluate(link=>link.hidden),true);
await page.locator('#cj-outcome').selectOption('Verified');
assert.equal(await page.locator('#cj-confirm').isChecked(),false);
await page.locator('#cj-confirm').check();
await click('cj-prepare');
const j=await output('cj-output');
assert.equal(j.status,'Verified');
assert.equal(j.favorAwarded,false);
await click('cj-credit-link');
await page.waitForURL(url=>url.hash==='#favor-credit-register');
assert.deepEqual(await output('credit-path'),op);
assert.deepEqual(await output('credit-deed'),j);
assert.equal(await page.locator('#credit-confirm').isChecked(),false);
assert.equal(await page.evaluate(()=>localStorage.getItem('udl-favor-credits-v1')),null);
await fill('credit-reviewer',input.reviewer);await fill('credit-reference','TEST credit');await page.locator('#credit-confirm').check();await click('credit-prepare');const c=await output('credit-output');assert.equal(c.favor,a.potentialFavor);await reveal('credit-output');await page.locator('#credit-output').evaluate((el,value)=>{el.value=JSON.stringify(value);},{...c,authorization:{...c.authorization,recordedAt:'2000-01-01T00:00:00.000Z'}});await click('credit-save');assert.match(await page.locator('#credit-status').innerText(),/edited/);await click('credit-prepare');const valid=await output('credit-output');Object.assign(c,valid);await click('credit-save');
assert.equal(await page.locator('#credit-packet-panel').evaluate(panel=>panel.hidden),true);
const reconciliationLink=page.locator('#credit-campaign-reconciliation-link');
await click('credit-campaign-reconciliation-link');
await page.waitForURL(url=>url.hash==='#campaign-reconciliation');
assert.deepEqual(await output('cr-operation'),op);
assert.deepEqual(await output('cr-judgments'),[j]);
assert.deepEqual(await output('cr-credits'),[c]);
assert.match(await page.locator('#cr-result').innerText(),/1 matching campaign credit in the supplied records/);
assert.match(await page.locator('#cr-result').innerText(),new RegExp('Initiate campaign Favor: '+c.favor));
await fill('cr-operation','Unsaved reconciliation');
await reconciliationLink.evaluate(link=>link.closest('details').open=true);
await click('credit-campaign-reconciliation-link');
assert.equal(await page.locator('#cr-operation').inputValue(),'Unsaved reconciliation');
assert.match(await page.locator('#cr-status').innerText(),/different review is already open/);
assert.deepEqual(await page.evaluate(()=>JSON.parse(localStorage.getItem('udl-favor-credits-v1'))),[c]);
await click('credit-export');
assert.equal(await reconciliationLink.evaluate(link=>link.hidden),true);assert.deepEqual(await output('credit-output'),[c]);await open('/mortals/','campaign-reconciliation');await fill('cr-operation',op);await fill('cr-judgments',[j]);await fill('cr-credits',[c]);await fill('cr-character',a.character);await click('cr-inspect');assert.match(await page.locator('#cr-result').innerText(),new RegExp('Initiate campaign Favor: '+c.favor));
const activeOperation=op;
op=C.transition(op,{...input,to:'Under Review'});
op=C.transition(op,{...input,to:'Concluded'});
await page.goto(base+'/leadership/#campaign-archive');
const archivePanel=page.locator('#campaign-archive');
assert.equal(await archivePanel.evaluate(panel=>panel.open),true);
const archiveSourceKeys=await page.evaluate(({op,activeOperation,assignment})=>{
 const registry='udl-campaign-registry-v1', roster='udl-campaign-assignments-v1';
 const original=[registry,roster].map(key=>[key,localStorage.getItem(key)]);
 localStorage.setItem(registry,JSON.stringify([activeOperation,op]));
 localStorage.setItem(roster,JSON.stringify([{...assignment,operationCreatedAt:'2000-01-01T00:00:00Z'},assignment]));
 window.dispatchEvent(new StorageEvent('storage',{key:registry}));
 return original;
},{op,activeOperation,assignment:a});
await reveal('ca-saved-operation');
const savedOperationChoice=page.locator('#ca-saved-operation');
assert.equal(await savedOperationChoice.locator('option').count(),2);
await savedOperationChoice.selectOption(JSON.stringify([op.campaign,op.createdAt]));
await fill('ca-roster','Unsaved roster');
await click('ca-load-operation');
assert.equal(await page.locator('#ca-roster').inputValue(),'Unsaved roster');
assert.equal(await page.locator('#ca-operation').inputValue(),'');
await fill('ca-roster','');
await click('ca-load-operation');
assert.deepEqual(await output('ca-operation'),op);
assert.deepEqual(await output('ca-roster'),[a]);
assert.equal(await page.locator('#ca-confirm').isChecked(),false);
await page.evaluate(entries=>{
 for(const [key,value] of entries){
  if(value===null)localStorage.removeItem(key);else localStorage.setItem(key,value);
 }
},archiveSourceKeys);
await fill('ca-judgments',[j]);await fill('ca-credits',[c]);await fill('ca-reviewer',input.reviewer);await fill('ca-reference','TEST archive');await page.locator('#ca-confirm').check();await click('ca-save');const archive=await output('ca-output');assert.equal(archive.summary.creditedFavor,c.favor);assert.equal(archive.summary.participants,1);
await click('ca-export');
assert.deepEqual(await output('ca-output'),[archive]);
const E=require('../editions/ascension-epic.js');const mqs=quests.filter(q=>q.rank==='Squire'&&q.type==='Mandatory'&&!q.pool&&!q.finalStep),eqs=((r,need)=>{const T=require('../editions/bone-tree.js');const pool=quests.filter(q=>q.rank===r&&q.type==='Elective').sort((a,b)=>a.favor-b.favor);const out=[];let n=0;while(n<need){const q=pool.find(x=>!out.includes(x)&&T.canAdd(quests,x,out.map(y=>y.id)));if(!q)break;out.push(q);n+=q.favor;}return out.sort((a,b)=>quests.indexOf(a)-quests.indexOf(b));})('Squire',require('../editions/mandatory-picks.js').RULES.Squire.oath);const d={schema:'udl.ascension-plan',version:1,draftId:'epic-browser-test',createdAt:new Date().toISOString(),character:'TestSquire',rank:'Squire',mentor:'TestKnight',status:'Draft',mandatoryQuestIds:mqs.map(q=>q.id),electiveQuestIds:eqs.map(q=>q.id),plannedElectiveFavor:eqs.reduce((n,q)=>n+q.favor,0),requiredApprovals:['Assigned Knight Mentor','Inner Council'],proposedEpicQuestId:'UDL-E-0001'};const dec={...input,outcome:'Approved',notes:'TEST review'};const draft=await prepareSquireDraft(page,d,activate);
const {path,revision}=await approveSquirePathThroughReview(page,{open,fill,click,output,activate},draft,dec);
const originalPathHistory = await page.evaluate(()=>localStorage.getItem('udl-path-decisions-v1'));
await click('council-path-save');
const ready=async(id)=>page.waitForFunction(id=>document.getElementById(id)?.textContent==='Ready.',id);await verifyApprovedElectiveRestore(page,path);
await page.goto(base+'/leadership/#ledger');
const followEpicLink=async(name,id,scope=page)=>{
 await activate(scope.getByRole('link',{name,exact:true}));
 await page.waitForURL(url=>url.hash==='#'+id);
 const panel=page.locator('#'+id);
 await panel.waitFor();
 assert.equal(await panel.evaluate(element=>element.tagName!=='DETAILS'||element.open),true);
};
await followEpicLink('Mentor customizes the framework','epic-customization');
await ready('epic-status');
await fill('epic-path','Unsaved Path text');
await page.locator('#epic-saved-path').selectOption({label:path.draft.character+' - '+path.review.reference});
await click('epic-load-saved');
await page.getByText('Clear the current Path field before loading a different saved Path.',{exact:true}).waitFor();
assert.equal(await page.locator('#epic-path').inputValue(),'Unsaved Path text');
await fill('epic-path','');
await click('epic-load-saved');
// The Mentor chooses the Epic Quest with the Squire, starting from the Squire's proposal.
await page.getByText('Path loaded. Confirm the Epic Quest, then customize all six chapters.',{exact:true}).waitFor();
assert.equal(await page.locator('#epic-quest').inputValue(),d.proposedEpicQuestId);
assert.deepEqual(await output('epic-path'),path);
assert.equal(await page.locator('#epic-mentor').inputValue(),d.mentor);
assert.equal(await page.locator('#epic-confirm').isChecked(),false);
await fill('epic-reference','TEST mentor');await fill('epic-benefit','TEST benefit');await fill('epic-evidence','TEST evidence requirements');for(let i=0;i<6;i++)await fill('epic-chapter-'+i,'TEST '+E.chapters[i]);await reveal('epic-confirm');await page.locator('#epic-confirm').check();await click('epic-generate');const custom=await output('epic-output');
await page.evaluate(history=>{
 const key = 'udl-path-decisions-v1';
 if (history === null) localStorage.removeItem(key);
 else localStorage.setItem(key,history);
},originalPathHistory);
await followEpicLink('Inner Council Epic Quest Approval','epic-council');
await ready('ec-status');await fill('ec-path',path);await fill('ec-custom',custom);await click('ec-inspect');await fill('ec-reviewer',input.reviewer);await fill('ec-reference','TEST approval');await fill('ec-notes','TEST notes');await page.locator('#ec-outcome').selectOption('Approved');await page.locator('#ec-confirm').check();await click('ec-generate');const review=await output('ec-output');await followEpicLink('Your Approved Epic Quest','epic-member');
await ready('em-status');assert.equal(await page.locator('#em-evidence').isVisible(),false);await fill('em-path',path);await fill('em-review',review);await click('em-inspect');for(const box of await page.locator('#em-chapters input').all()){await box.evaluate(e=>e.closest('details').open=true);await box.check();}await fill('em-evidence','TEST completed evidence');await click('em-prepare');const packet=await output('em-output');await followEpicLink('Epic Quest Final Judgment','epic-judgment');
await ready('ej-status');
await fill('ej-path',path);
await fill('ej-packet',{...packet,chapters:[]});
await click('ej-queue');
assert.match(await page.locator('#ej-status').textContent(),/Six chapter declarations/);
await fill('ej-packet',packet);
await click('ej-queue');
assert.match(await page.locator('#ej-status').textContent(),/Epic evidence packet saved/);
await fill('ej-packet',{...packet,createdAt:'2026-01-01T00:00:00Z'});
await click('ej-queue');
assert.match(await page.locator('#ej-status').textContent(),/already awaiting review/);
assert.equal(await page.evaluate(()=>localStorage.getItem('udl-epic-judgments-v1')),null);
await fill('ej-packet','Unsaved packet');
await click('ej-queue-link');
const epicQueue=page.getByRole('region',{name:'Council review queue',exact:true});
const awaitingEpic=epicQueue.getByRole('button',{name:'Awaiting review (1)',exact:true});
await activate(awaitingEpic);
await followEpicLink('Open Epic Final Judgment','epic-judgment',epicQueue);
assert.match(await page.locator('#ej-status').textContent(),/different review is already open/);
assert.equal(await page.locator('#ej-packet').inputValue(),'Unsaved packet');
await fill('ej-path','');
await fill('ej-packet','');
await click('ej-queue-link');
await followEpicLink('Open Epic Final Judgment','epic-judgment',epicQueue);
assert.deepEqual(await output('ej-path'),path);
assert.deepEqual(await output('ej-packet'),packet);
assert.match(await page.locator('#ej-summary').textContent(),/TEST completed evidence/);
assert.equal(await page.locator('#ej-confirm').isChecked(),false);
assert.equal(await page.locator('#ej-output').inputValue(),'');
await fill('ej-reviewer',input.reviewer);await fill('ej-reference','TEST judgment');await fill('ej-notes','TEST notes');await page.locator('#ej-outcome').selectOption('Verified');await page.locator('#ej-confirm').check();await click('ej-generate');const epic=await output('ej-output');assert.equal(epic.favorAwarded,false);
const epicHandoff=page.locator('#ej-credit-link');
assert.equal(await epicHandoff.evaluate(link=>link.hidden),true);
await page.locator('#ej-output').evaluate((field,judgment)=>{
 field.value=JSON.stringify({...judgment,favorProposed:999});
},epic);
await click('ej-save');
assert.match(await page.locator('#ej-status').textContent(),/Prepared Epic judgment changed/);
assert.equal(await page.evaluate(()=>localStorage.getItem('udl-epic-judgments-v1')),null);
await page.locator('#ej-output').evaluate((field,judgment)=>{field.value=JSON.stringify(judgment);},epic);
await click('ej-save');
assert.deepEqual(await page.evaluate(()=>JSON.parse(localStorage.getItem('udl-epic-judgments-v1'))),[epic]);
await epicQueue.getByRole('button',{name:'Awaiting review (0)',exact:true}).waitFor({state:'attached'});
await followEpicLink('Open Epic judgment in the Favor Credit Register','favor-credit-register',page.locator('#epic-judgment'));
assert.deepEqual(await output('credit-path'),path);
assert.deepEqual(await output('credit-deed'),epic);
assert.equal(await page.locator('#credit-confirm').isChecked(),false);
assert.deepEqual(await page.evaluate(()=>JSON.parse(localStorage.getItem('udl-favor-credits-v1'))),[c]);

await fill('credit-reviewer',input.reviewer);await fill('credit-reference','TEST Epic credit');await page.locator('#credit-confirm').check();await click('credit-prepare');const epicCredit=await output('credit-output');assert.equal(epicCredit.favor,100);assert.equal(epicCredit.category,'Epic');await click('credit-save');
await fill('credit-deed','');
const favorRegister=page.locator('#favor-credit-register');
await favorRegister.getByRole('button',{name:'History',exact:true}).click();
await favorRegister.getByLabel('Saved Path credit').selectOption({label:[epicCredit.character,epicCredit.rank,epicCredit.questId,epicCredit.authorization.reference].join(' - ')});
await click('credit-recover');
assert.deepEqual(await output('credit-packet'),{schema:'udl.path-credit-transfer',version:1,path,judgment:epic,credit:epicCredit});
await click('credit-export');assert.deepEqual(await output('credit-output'),[c,epicCredit]);await verifyMemberEpicProgress(page,path,epic,revision,activate);
if (useWebKit || viewport.width === 1280) {
 if (!useWebKit) await page.setViewportSize(tabletViewports[0]);
 await verifySavedCouncilRecords(page,{open,fill,click,output,activate});
 await verifyCodexMemberWorkspace(page,{open,activate});
}
assert.deepEqual(errors,[]);
await page.close();
console.log('Campaign browser exchange passed',viewport);
}
await verifyTabletRecordRefresh(browser,base);
}finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});