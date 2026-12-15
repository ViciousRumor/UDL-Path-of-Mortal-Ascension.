const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const base=process.env.UDL_BASE_URL||'http://127.0.0.1:8765';

async function verifyUniformQuestCards(grid) {
 const cards = await grid.locator('.ascension-node').evaluateAll(nodes => nodes.map(node => {
  const bounds = node.getBoundingClientRect();
  const fields = [...node.querySelectorAll('strong, small')];
  return {
   height: bounds.height,
   width: bounds.width,
   centered: fields.every(field => getComputedStyle(field).textAlign === 'center'),
   fits: fields.every(field => {
    const text = field.getBoundingClientRect();
    return text.top >= bounds.top && text.bottom <= bounds.bottom &&
           text.left >= bounds.left && text.right <= bounds.right;
   })
  };
 }));
 assert.ok(cards.length > 1);
 const [first] = cards;
 for (const card of cards) {
  assert.equal(card.height, first.height, 'Quest cards have the same height across rows');
  assert.ok(Math.abs(card.width - first.width) < 1, 'Quest columns have the same width');
  assert.ok(card.centered && card.fits, 'Quest card text is centered and fits');
 }
}

async function verifyCenteredGrid(grid) {
 await grid.waitFor();
 const layout = await grid.evaluate(async element => {
  function measure() {
    const bounds = element.getBoundingClientRect();
    const rows = new Map();
    const cards = [...element.children].filter(card => card.getClientRects().length);
    for (const card of cards) {
     const rect = card.getBoundingClientRect();
     const row = rows.get(rect.top);
     if (row) {
      row.right = rect.right;
      row.count++;
     } else {
      rows.set(rect.top, {left:rect.left, right:rect.right, count:1});
     }
    }
    const first = cards[0].getBoundingClientRect();
    return {
     uniform: cards.every(card => {
      const rect = card.getBoundingClientRect();
      return Math.abs(rect.width-first.width)<1 && Math.abs(rect.height-first.height)<1;
     }),
     counts: [...rows.values()].map(row => row.count),
     centered: [...rows.values()].every(row => Math.abs(row.left+row.right-bounds.left-bounds.right)<2)
    };
  }
  // The shared grid recalculates the rows on the next frame after a size change.
  let result = measure();
  for (let attempt = 0; attempt < 30; attempt++) {
   if (result.uniform && result.centered && Math.max(...result.counts)-Math.min(...result.counts)<=1) break;
   await new Promise(resolve=>requestAnimationFrame(resolve));
   result = measure();
  }
  return result;
 });
 assert.ok(layout.uniform && layout.centered, JSON.stringify(layout));
 assert.ok(Math.max(...layout.counts)-Math.min(...layout.counts)<=1, JSON.stringify(layout));
}

async function verifyPromotionCreditImport(context, completeKnighthood) {
 const R = require('../editions/ascension-review.js');
 const D = require('../editions/ascension-deeds.js');
 const E = require('../editions/ascension-epic.js');
 const {quests} = require('../editions/data.json');
 const character = 'PathCreditTest', rank = 'Squire';
 const mandatory = quests.filter(q => q.rank === rank && q.type === 'Mandatory' && !q.pool && !q.finalStep);
 const electives = quests.filter(q => q.rank === rank && q.type === 'Elective');
 const draft = {
  schema: 'udl.ascension-plan', version: 1, draftId: 'browser-promotion-credit',
  createdAt: new Date().toISOString(), character, rank, status: 'Draft', mentor: 'TestMentor',
  mandatoryQuestIds: mandatory.map(q => q.id), electiveQuestIds: electives.map(q => q.id),
  plannedElectiveFavor: electives.reduce((sum, q) => sum + q.favor, 0),
  requiredApprovals: ['Assigned Knight Mentor', 'Inner Council'],
  proposedEpicQuestId: quests.find(q => q.type === 'Epic').id
 };
 const decision = {role: 'Inner Council', confirmed: true, reviewer: 'TestCouncil',
  reference: 'TEST-PATH', outcome: 'Approved', notes: 'Synthetic review'};
 const path = R.councilReview(draft, quests, R.mentorReview(draft, quests, {...decision, reviewer: draft.mentor}), decision);
 const quest = electives[0];
 const deed = D.reviewDeed(D.petition(path, quest.id, 'Synthetic evidence', quests), path, quests,
  {...decision, outcome: 'Verified', reference: 'TEST-DEED'});
 const credit = D.creditFavor(path, deed, quests, {...decision, reference: 'TEST-CREDIT'});
 const customization = E.customize(path, quests, {...decision, mentor: draft.mentor, benefit: 'Test benefit',
  evidence: 'Test evidence', chapters: E.chapters.map(name => ({name, objective: 'Test objective'}))});
 const packet = {schema: 'udl.epic-petition', version: 1, status: 'Prepared', authority: 'Unverified manual record',
  createdAt: new Date().toISOString(), evidence: 'Test evidence', chapters: E.chapters,
  review: E.review(path, customization, quests, decision)};
 const epic = E.judge(path, packet, quests, {...decision, outcome: 'Verified', reference: 'TEST-EPIC'});
 const epicCredit = E.credit(path, epic, quests, {...decision, reference: 'TEST-EPIC-CREDIT'});
 const page = await context.newPage();
 try {
  await page.goto(base + '/knights/');
  await page.waitForFunction(() => qs.length > 0);
  const prior = {quest: mandatory[0].id, id: 'TEST-EXISTING', ref: 'TEST-HISTORICAL'};
  const before = await page.evaluate(({character, rank, prior, favor}) => {
   const record = {rank, character, knight: 'TestKnight', entry: '2025-01-01', asof: '2025-01-02',
    mentorName: 'TestMentor', refs: 'TEST', next: '', mandatoryFavor: favor, electiveFavor: 0,
    epic: false, mandatory: false, legacy: false, mentor: false, order: false, conduct: false,
    approval: false, ceremony: false};
   const item = {record, history: {character, rank, entries: [prior]}};
   directoryCommit([item]);
   de('select').value = '0';
   loadDirectoryMember(directory[0]);
   return localStorage.getItem(directoryStorage);
  }, {character, rank, prior, favor: mandatory[0].favor});
  const input = name => page.locator('#promotion-credit-' + name);
  const status = () => input('status').textContent();
  await page.locator('#promotion-credit > summary').click();
  await page.getByText('Enter Path, judgments and Favor register separately',{exact:true}).click();
  await input('path').fill(JSON.stringify(path));
  await input('judgments').fill(JSON.stringify(deed));
  await input('register').fill(JSON.stringify([credit]));
  await input('preview').click();
  assert.match(await input('summary').textContent(), /TEST-CREDIT/);
  assert.equal(await input('save').isDisabled(), true);
  await input('ledger').check();
  const failed = await page.evaluate(() => {
   const set = Storage.prototype.setItem;
   try {
    Storage.prototype.setItem = () => {throw Error('Simulated save failure');};
    document.querySelector('#promotion-credit-save').click();
    return localStorage.getItem(directoryStorage);
   } finally { Storage.prototype.setItem = set; }
  });
  assert.equal(failed, before);
  assert.match(await status(), /Simulated save failure/);

  await input('preview').click();
  await input('ledger').check();
  await input('save').click();
  assert.match(await status(), /Saved 1 reconciled credit/);
  await input('preview').click();
  assert.match(await status(), /already in the saved history/);
  await input('judgments').fill(JSON.stringify([deed, epic]));
  await input('register').fill(JSON.stringify([credit, epicCredit]));
  await input('preview').click();
  await input('ledger').check();
  await input('save').click();
  assert.match(await status(), /Saved 1 reconciled credit/);
  const snapshot = await page.evaluate(() => {
   const after = validateAdministrativeBackup(administrativeBackup(), qs).directory[0];
   return {record: after.record, entries: after.history.entries, verified: historyVerified};
  });
  assert.deepEqual(snapshot.entries[0], prior);
  assert.equal(snapshot.entries.length, 3);
  assert.equal(snapshot.entries[2].pathCredit.deedReference, 'TEST-EPIC');
  assert.equal(snapshot.record.mandatoryFavor, mandatory[0].favor);
  assert.equal(snapshot.record.electiveFavor, quest.favor);
  assert.equal(snapshot.record.epic, true);
  assert.equal(snapshot.record.approval, false);
  assert.equal(snapshot.verified, true);

  await page.locator('#admin-backup-generate').evaluate(el => el.click());
  await page.evaluate(() => {
   const backup = document.querySelector('#admin-backup-data').value;
   directoryCommit([]);
   document.querySelector('#admin-backup-data').value = backup;
   const confirm = window.confirm;
   try {
    window.confirm = () => true;
    document.querySelector('#admin-backup-restore').click();
   } finally { window.confirm = confirm; }
  });
  assert.match(await page.locator('#admin-backup-status').textContent(), /restored locally/);
  assert.deepEqual(await page.evaluate(() => directory[0].history.entries), snapshot.entries);
  assert.equal(await page.evaluate(() => historyVerified), false);

  if (completeKnighthood) {
   await page.locator('#directory-select').selectOption('0');
   await page.locator('#directory-load').click();
   const judgments = [deed, epic], credits = [credit, epicCredit];
   let electiveFavor = quest.favor;
   for (const q of [...mandatory.slice(1), ...electives.slice(1)]) {
    if (q.type === 'Elective' && electiveFavor >= 80) break;
    const added = D.reviewDeed(D.petition(path, q.id, 'Synthetic evidence', quests), path, quests,
     {...decision, outcome: 'Verified', reference: 'DEED-' + q.id});
    judgments.push(added);
    credits.push(D.creditFavor(path, added, quests, {...decision, reference: 'CREDIT-' + q.id}, credits));
    if (q.type === 'Elective') electiveFavor += q.favor;
   }
   await input('judgments').fill(JSON.stringify(judgments));
   await input('register').fill(JSON.stringify(credits));
   await input('preview').click();
   await input('ledger').check();
   await input('save').click();
   assert.match(await status(), /Saved .* reconciled credit/);
   await page.locator('summary').filter({hasText:/^Record completed Knighthood$/}).click();
   await page.locator('#record-details > summary').click();
   await page.locator('#record-readiness > summary').click();
   const form = page.locator('#knight-completion-form');
   const formField = name => form.locator('[name="' + name + '"]');
   const decisionDate = await page.locator('#record-form [name="asof"]').inputValue();
   for (const [name, value] of Object.entries({
    knight: 'TestKnight', ref: 'KNIGHT-TEST', ceremonyRef: 'CEREMONY-TEST', date: decisionDate
   })) await formField(name).fill(value);
   await formField('confirmed').check();
   await form.locator('[type="submit"]').click();
   const completion = page.locator('#knight-completion-status');
   assert.match(await completion.textContent(), /Outstanding promotion requirements/);
   for (const name of ['mandatory', 'legacy', 'mentor', 'order', 'conduct', 'approval', 'ceremony']) {
    await page.locator('#record-form [name="' + name + '"]').check();
   }
   page.once('dialog', dialog => dialog.accept());
   await form.locator('[type="submit"]').click();
   assert.match(await completion.textContent(), /Local Knighthood completion recorded/);
   assert.match(await page.locator('#promotion-audit-output').textContent(), /CEREMONY-TEST/);
   assert.match(await page.locator('#knight-directory-output').textContent(), /PathCreditTest/);
   const finalized = await page.evaluate(() => directory[0]);
   assert.equal(finalized.record.mandatoryFavor, 320);
   assert.equal(finalized.record.electiveFavor, electiveFavor);
   assert.equal(finalized.record.epic, true);
   assert.equal(finalized.record.ceremony, true);
   assert.equal(finalized.knighthood.ceremonyRef, 'CEREMONY-TEST');
   assert.equal(finalized.history.entries.length, credits.length + 1);

   await page.locator('#directory-load').click();
   assert.equal(await page.locator('#record-form [name="ceremony"]').isChecked(), true);
   assert.equal(await page.locator('#record-form [name="epic"]').isChecked(), true);
   await page.locator('#record-form [name="refs"]').fill('Unsaved edit after Knighthood');
   await page.locator('#admin-backup-generate').evaluate(el => el.click());
   const archived = JSON.parse(await page.locator('#admin-backup-data').inputValue());
   assert.deepEqual(archived.directory[0], finalized);
   const blocked = await page.evaluate(() => {
    try {
     replaceDirectoryItem(directory[0], {...directory[0], history: {...directory[0].history, entries: []}});
     return false;
    } catch (error) { return /read-only/.test(error.message); }
   });
   assert.equal(blocked, true);
  }
 } finally {
  await page.evaluate(() => localStorage.removeItem('udl-member-directory-v1'));
  await page.close();
 }
}

async function verifyImportedInitiatePromotion(context) {
 const R = require('../editions/ascension-review.js');
 const D = require('../editions/ascension-deeds.js');
 const {quests} = require('../editions/data.json');
 const rank = 'Initiate', character = 'ImportPromotionTest';
 const mandatory = quests.filter(q => q.rank === rank && q.type === 'Mandatory' && !q.pool && !q.finalStep);
 const electives = quests.filter(q => q.rank === rank && q.type === 'Elective');
 const draft = {
  schema: 'udl.ascension-plan', version: 1, draftId: 'browser-initiate-promotion',
  createdAt: new Date().toISOString(), character, rank, status: 'Draft', mentor: null,
  mandatoryQuestIds: mandatory.map(q => q.id), electiveQuestIds: electives.map(q => q.id),
  plannedElectiveFavor: electives.reduce((sum, q) => sum + q.favor, 0), requiredApprovals: ['Inner Council']
 };
 const decision = {role: 'Inner Council', confirmed: true, reviewer: 'TestCouncil',
  reference: 'TEST-PATH', outcome: 'Approved', notes: 'Synthetic review'};
 const path = R.councilReview(draft, quests, null, decision);
 const judgments = [], credits = [];
 let electiveFavor = 0;
 for (const q of [...mandatory, ...electives]) {
  if (q.type === 'Elective' && electiveFavor >= 30) break;
  const deed = D.reviewDeed(D.petition(path, q.id, 'Synthetic evidence', quests), path, quests,
   {...decision, outcome: 'Verified', reference: 'DEED-' + q.id});
  judgments.push(deed);
  credits.push(D.creditFavor(path, deed, quests, {...decision, reference: 'CREDIT-' + q.id}, credits));
  if (q.type === 'Elective') electiveFavor += q.favor;
 }
 const page = await context.newPage();
 try {
  await page.goto(base + '/knights/');
  await page.waitForFunction(() => qs.length > 0);
  await page.evaluate(({character, rank}) => {
   const record = {rank, character, knight: 'TestKnight', entry: '2025-01-01', asof: '2025-02-01',
    mentorName: '', refs: 'TEST', next: '', mandatoryFavor: 0, electiveFavor: 0,
    epic: false, mandatory: false, legacy: false, mentor: false, order: false, conduct: false,
    approval: false, ceremony: false};
   directoryCommit([{record, history: {character, rank, entries: []}}]);
   de('select').value = '0';
   loadDirectoryMember(directory[0]);
  }, {character, rank});
  await page.locator('#promotion-credit > summary').click();
  await page.getByText('Enter Path, judgments and Favor register separately',{exact:true}).click();
  for (const [field, value] of Object.entries({path, judgments, register: credits})) {
   await page.locator('#promotion-credit-' + field).fill(JSON.stringify(value));
  }
  await page.locator('#promotion-credit-preview').click();
  await page.locator('#promotion-credit-ledger').check();
  await page.locator('#promotion-credit-save').click();
  assert.match(await page.locator('#promotion-credit-status').textContent(), /Saved .* reconciled credit/);

  await page.locator('summary').filter({hasText:/^Record a Squire promotion$/}).click();
  await page.locator('#record-details > summary').click();
  await page.locator('#record-readiness > summary').click();
  const transition = page.locator('#promotion-transition-form');
  for (const [name, value] of Object.entries({
   knight: 'TestKnight', mentor: 'TestMentor', officer: 'TestCouncil', officerRef: 'MENTOR-TEST', ref: 'PROMOTE-TEST'
  })) await transition.locator('[name="' + name + '"]').fill(value);
  await transition.locator('[name="confirmed"]').check();
  await transition.locator('[type="submit"]').click();
  assert.match(await page.locator('#promotion-transition-status').textContent(), /Outstanding promotion requirements/);
  for (const name of ['mandatory', 'legacy', 'approval']) {
   await page.locator('#record-form [name="' + name + '"]').check();
  }
  page.once('dialog', dialog => dialog.accept());
  await transition.locator('[type="submit"]').click();
  assert.match(await page.locator('#promotion-transition-status').textContent(), /Local Squire transition recorded/);
  const [prior, current] = await page.evaluate(() => validateAdministrativeBackup(administrativeBackup(), qs).directory);
  assert.equal(prior.record.mandatoryFavor, 150);
  assert.equal(prior.record.electiveFavor, electiveFavor);
  assert.deepEqual(prior.history.entries.map(entry => entry.ref), credits.map(credit => credit.authorization.reference));
  assert.equal(current.record.mandatoryFavor + current.record.electiveFavor, 0);
  assert.deepEqual(current.history.entries, []);
  assert.equal(current.promotion.officerRef, 'MENTOR-TEST');

  await page.locator('#directory-select').selectOption('0');
  await page.locator('#directory-load').click();
  await page.locator('#promotion-credit-preview').click();
  assert.match(await page.locator('#promotion-credit-status').textContent(), /Select a current Initiate or Squire/);
  assert.equal(await page.locator('#record-form [name="approval"]').isChecked(), true);
  await page.locator('#record-form [name="next"]').fill('Unsaved edit after promotion');
  await page.locator('#record-save').click();
  assert.match(await page.locator('#record-save-status').textContent(), /read-only/);
  assert.deepEqual(await page.evaluate(() => directory[0]), prior);
 } finally {
  await page.evaluate(() => localStorage.removeItem('udl-member-directory-v1'));
  await page.close();
 }
}

(async()=>{
 const browser=await chromium.launch({headless:true});
 try{
 for(const viewport of [{width:1280,height:900},{width:800,height:1280},{width:390,height:844}]){
 const context=await browser.newContext({viewport});
 if(viewport.width!==800) await verifyPromotionCreditImport(context, viewport.width===1280);
 if(viewport.width===1280) await verifyImportedInitiatePromotion(context);
 const page=await context.newPage();
 const visual=[];
 const inspect=async()=>{
 await page.locator('.udl-masthead').waitFor();
 await page.waitForSelector('.udl-footer-art',{state:'attached',timeout:30000});
 const footer=await page.locator('.udl-footer-art').evaluate(c=>{
 const {width:w,height:h}=c,p=c.getContext('2d').getImageData(0,0,w,h).data;
 const seen=new Uint8Array(w*h),q=new Int32Array(w*h);let head=0,tail=0,white=0,red=0,innerWhite=0,holes=0,emblemCrimson=false;
 const crimson=i=>p[i*4+3]>16&&p[i*4]>p[i*4+1]+30&&p[i*4]>p[i*4+2]+30;
 const visit=i=>{if(!seen[i]&&!crimson(i)){seen[i]=1;q[tail++]=i}};
 for(let x=0;x<w;x++){visit(x);visit((h-1)*w+x)}
 for(let y=0;y<h;y++){visit(y*w);visit(y*w+w-1)}
 while(head<tail){const i=q[head++],x=i%w;if(x)visit(i-1);if(x<w-1)visit(i+1);if(i>=w)visit(i-w);if(i<w*(h-1))visit(i+w)}
 for(let i=0;i<w*h;i++){const a=p[i*4+3];if(crimson(i)){red++;emblemCrimson ||= a===255&&p[i*4]===107&&p[i*4+1]===3&&p[i*4+2]===1;}else if(a>32&&p[i*4]>240&&p[i*4+1]>240&&p[i*4+2]>240){white++;if(!seen[i])innerWhite++}else if(!seen[i]&&a===0)holes++}
 return {white,red,innerWhite,holes,emblemCrimson,hidden:c.getAttribute('aria-hidden'),label:c.previousElementSibling.textContent,loaded:document.fonts.check('700 24px Cinzel')};
 });
 assert.ok(footer.red>0&&footer.white>0&&footer.holes>0,'Footer must contain crimson, exterior white and enclosed counters');
 assert.equal(footer.emblemCrimson,true,'Footer fill matches the shared emblem crimson');
 assert.equal(footer.innerWhite,0,'No white in enclosed counters');
 assert.equal(footer.hidden,'true');
 assert.equal(footer.label,'BLOOD AND SOULS FOR MYRKUL!');
 assert.ok(footer.loaded);
 await page.waitForFunction(()=>{const i=document.querySelector('.udl-masthead .udl-emblem');return i&&i.complete&&i.naturalWidth>0});
 const emblem=await page.locator('.udl-masthead .udl-emblem').evaluate(i=>({width:i.getBoundingClientRect().width,alt:i.getAttribute('alt'),src:i.getAttribute('src')}));
 assert.ok(emblem.width>=100&&emblem.width<=157,'Responsive emblem size');
 assert.equal(emblem.alt,'');
 assert.ok(emblem.src.endsWith('editions/udl-emblem-shield.svg'));
 const symmetric=await page.locator('.udl-emblem').evaluate(async image=>{
  await image.decode();
  const canvas=document.createElement('canvas');
  const width=canvas.width=image.naturalWidth,height=canvas.height=image.naturalHeight;
  const ctx=canvas.getContext('2d');
  ctx.drawImage(image,0,0);
  const {data}=ctx.getImageData(0,0,width,height);
  for(let y=0;y<height;y++)for(let x=0;x<width/2;x++){
   const left=(y*width+x)*4,right=(y*width+width-1-x)*4;
   for(let channel=0;channel<4;channel++)if(data[left+channel]!==data[right+channel])return false;
  }
  return true;
 });
 assert.equal(symmetric,true,'The shared shield mirrors exactly across its center');
 assert.match(await page.locator('.udl-emblem').evaluate(i=>getComputedStyle(i).filter), /emblem-color\.svg\?v=2#guild-red/);
 await page.addScriptTag({path:require.resolve('axe-core/axe.min.js')});
 const audit=await page.evaluate(async()=>{const r=await axe.run(document,{runOnly:{type:'tag',values:['wcag2a','wcag2aa','wcag21a','wcag21aa']}});return r.violations.map(v=>({id:v.id,impact:v.impact,description:v.description,targets:v.nodes.map(n=>n.target)}))});
 console.log('Accessibility audit',page.url(),JSON.stringify(viewport),JSON.stringify(audit));
 const fs=require('node:fs');
 fs.mkdirSync('test-results',{recursive:true});
 const edition=page.url().endsWith('/mortals/')?'mortals':page.url().endsWith('/knights/')?'knights':'archive';
 const prefix=process.env.UDL_BASE_URL?'pages':'root';
 const stem='test-results/'+prefix+'-'+edition+'-'+viewport.width;
 fs.writeFileSync(stem+'.json',JSON.stringify(audit,null,2));
 await page.screenshot({path:stem+'.png',fullPage:false});
 await page.locator('footer').screenshot({path:stem+'-footer.png'});
 await page.evaluate(()=>scrollTo(0,0));
 assert.deepEqual(audit,[],'No automated WCAG A/AA violations on initial page');
 await page.locator('.udl-editions a').first().focus();
 await page.keyboard.press('Tab');
 assert.equal(await page.locator('.udl-editions a').nth(1).evaluate(a=>a===document.activeElement),true);
 const focus=await page.locator('.udl-editions a').nth(1).evaluate(a=>{const s=getComputedStyle(a);return s.outlineStyle!=='none'&&parseFloat(s.outlineWidth)>=2});
 assert.ok(focus,'Keyboard focus must be visible');
 await page.mouse.move(0,0);
 visual.push(await page.evaluate(()=>{
 const body=getComputedStyle(document.body),title=getComputedStyle(document.querySelector('.udl-masthead h1'));
 const nav=document.querySelector('.udl-editions');
 const links=[...nav.querySelectorAll('a')];
 const luminance=c=>{const rgb=c.match(/[\d.]+/g).slice(0,3).map(Number).map(v=>{v/=255;return v<=.04045?v/12.92:((v+.055)/1.055)**2.4});return .2126*rgb[0]+.7152*rgb[1]+.0722*rgb[2]};
 const contrast=(a,b)=>{const x=luminance(a),y=luminance(b);return (Math.max(x,y)+.05)/(Math.min(x,y)+.05)};
 const accessibility={bodyContrast:contrast(body.color,body.backgroundColor),navContrast:Math.min(...links.map(a=>{const s=getComputedStyle(a);return contrast(s.color,s.backgroundColor)})),label:nav.getAttribute('aria-label'),current:links.filter(a=>a.getAttribute('aria-current')==='page').length,named:links.every(a=>a.textContent.trim()),touch:links.every(a=>a.getBoundingClientRect().height>=44),keyboard:links.every(a=>a.tabIndex===0),lang:document.documentElement.lang};
 const activeFill=getComputedStyle(nav.querySelector('[aria-current="page"]')).backgroundColor;
 const banners=[...document.querySelectorAll('.section-banner')];
 const bannerFills=banners.map(banner=>getComputedStyle(banner).backgroundColor);
 const bannerContrast=banners.every(banner=>[...banner.children].every(child=>{
  return contrast(getComputedStyle(child).color,getComputedStyle(banner).backgroundColor)>=4.5;
 }));
 return {activeFill,bannerFills,bannerContrast,accessibility,background:body.backgroundColor,color:body.color,font:body.fontFamily,title:title.fontFamily,overflow:document.documentElement.scrollWidth>innerWidth+1,links:document.querySelectorAll('.udl-editions a').length};
 }));
 };
 const errors=[];page.on('pageerror',e=>errors.push(e.message));
 await page.goto(base+'/mortals/');
 await inspect();
 await verifyCenteredGrid(page.locator('.workflow-links[data-card-grid]').first());
 await page.getByRole('link',{name:/Build my path/}).press('Enter');
 assert.equal(new URL(page.url()).hash,'#quest-planner');
 await page.getByRole('region',{name:'Build Your Path to Knighthood'}).waitFor();
 await page.locator('#rank').selectOption('Initiate');
 await page.waitForFunction(()=>document.querySelector('#requirements').textContent.includes('150 Favor'));
 const plannerTools = page.locator('#ascension-path .mortal-workflow-panel');
 await plannerTools.locator('summary').filter({hasText:/^Review a Path decision$/}).waitFor();
 assert.equal(await page.getByLabel('Path review JSON',{exact:true}).isVisible(),false);
 const plannerReviewHeadings=await plannerTools.locator('section > h3').allTextContents();
 const pathDecisionIndex=plannerReviewHeadings.indexOf('Your Path decision');
 assert.ok(pathDecisionIndex>plannerReviewHeadings.indexOf('Prepare your Path for Ascension'));
 assert.deepEqual(plannerReviewHeadings.slice(pathDecisionIndex,pathDecisionIndex+3),[
  'Your Path decision','The Black Ledger: Your deed judgments','The Black Ledger: Recorded Favor credits'
 ]);
 const plannerCategories = page.locator('.ascension-categories');
 await plannerCategories.waitFor();
 await verifyUniformQuestCards(plannerCategories);
 await plannerCategories.getByRole('button', {name: /^PvP/}).click();
 const electiveGrid = page.locator('#ascension-category-0 section').filter({hasText: 'Swear your Oaths'}).locator('.ascension-nodes');
 await verifyUniformQuestCards(electiveGrid);
 const code=await page.evaluate(()=>UDLAssignment.encode({v:1,rank:'Initiate',character:'BrowserTest',knight:'TestKnight',assignment:'TEST-BROWSER-1',quest:'UDL-I-0001 The Covenant of Bones',objectives:'Test only',proof:'Witness',deadline:'2026-12-31',favor:10}));
 assert.equal(await page.locator('#report').isVisible(),false);
 await page.locator('#assignment-code').fill(code);
 await page.locator('#report').waitFor();
 assert.equal(await page.locator('#assignment-code').isVisible(),false);
 assert.equal(await page.locator('#report [name=character]').isVisible(),false);
 assert.equal(await page.locator('#report-preview').isVisible(),false);
 await page.locator('#report [name=progress]').fill('Simulated completion');
 await page.locator('#report [name=attest]').check();
 await page.waitForFunction(()=>document.querySelector('#report [name=output]').value.includes('TEST-BROWSER-1'));
 assert.match(await page.locator('#report [name=output]').inputValue(),/Awaiting Knight review/);
 await page.locator('#report-assignment > summary').click();
 await page.locator('#assignment-code').fill('Incomplete code');
 assert.equal(await page.locator('#report [name=progress]').inputValue(),'Simulated completion');
 assert.equal(await page.locator('#report [name=attest]').isChecked(),true);
 await page.locator('.udl-editions a').nth(1).click();
 await page.locator('#assign').waitFor();
 assert.equal(await page.locator('#review-form').isVisible(),false);
 assert.equal(await page.locator('#review-code').isVisible(),true);
 assert.equal(await page.locator('#history-character').isVisible(),false);
 assert.equal(await page.locator('#record-form').isVisible(),false);
 assert.equal(await page.locator('#promotion-transition-form').isVisible(),false);
 assert.equal(await page.locator('#recipient-name').isVisible(),false);
 await inspect();
 const codexTools = page.getByRole('navigation',{name:'Codex tools',exact:true});
 await verifyCenteredGrid(codexTools.locator('.workflow-links[data-card-grid]'));
 const campaignTool = codexTools.getByRole('link',{name:/Lead a Grand Campaign/});
 await campaignTool.press('Enter');
 await page.waitForURL(url=>url.hash==='#campaign-leadership');
 await page.waitForFunction(()=>document.getElementById('campaign-leadership').open);
 const epicTool = codexTools.getByRole('link',{name:/Customize an Epic Quest/});
 await epicTool.press('Enter');
 await page.waitForURL(url=>url.hash==='#epic-customization');
 const epicPanel = page.locator('#epic-customization');
 assert.equal(await epicPanel.locator('#epic-path').isVisible(),false);
 await epicPanel.getByRole('button',{name:'Approved Path',exact:true}).press('Enter');
 await epicPanel.locator('#epic-path').waitFor();

 const adminNav=await page.locator('.admin-jump').evaluate(nav=>[...nav.querySelectorAll('a')].map(a=>({target:!!document.getElementById(a.hash.slice(1)),height:a.getBoundingClientRect().height})));
 assert.equal(adminNav.length,5);
 assert.ok(adminNav.every(a=>a.target&&a.height>=44),'Administrative navigation must have valid targets and accessible touch sizes');
 await page.locator('.admin-jump a').first().focus();
 assert.ok(await page.locator('.admin-jump a').first().evaluate(a=>getComputedStyle(a).outlineStyle!=='none'),'Administrative keyboard focus must be visible');
 await page.evaluate(()=>{const out=document.createElement('div');out.id='test-admin-record';document.querySelector('.admin-module').append(out);renderAdminRecords(out,[{name:'<Simulated Knight>',fields:[['Reference','X'.repeat(250)],['Status','Confirmed current']]}],'Empty');});
 assert.equal(await page.locator('#test-admin-record strong').textContent(),'<Simulated Knight>');
 assert.equal(await page.locator('#test-admin-record dl dt').count(),2);
 assert.ok(await page.locator('#test-admin-record').evaluate(el=>el.scrollWidth<=el.clientWidth+1),'Long references must wrap inside administrative records');
 await page.locator('#test-admin-record').evaluate(el=>el.remove());
 if(viewport.width===1280){
 await page.waitForFunction(()=>qs.length>0);
 const backup=await page.evaluate(()=>{
 const record={rank:'Initiate',character:'BackupTest',knight:'TestKnight',entry:'2026-11-01',asof:'2026-12-01',mentorName:'',refs:'SIMULATED',next:'',mandatoryFavor:10,electiveFavor:0,epic:false,mandatory:false,legacy:false,mentor:false,order:false,conduct:false,approval:false,ceremony:false};
 const item={record,history:{character:record.character,rank:record.rank,entries:[{quest:'UDL-I-0001',id:'TEST-RECOVERY',ref:'SIMULATED'}]},assignments:[]};
 validateDirectory([item],qs);
 return 'UDLD1:'+encodeURIComponent(JSON.stringify([item]));
 });
 page.on('dialog',d=>d.accept());
 const backupOptions = page.locator('#directory').getByText('Back up or restore the directory',{exact:true});
 await backupOptions.click();
 await page.locator('#directory-backup').fill(backup);
 await page.locator('#directory-import').click();
 await page.waitForFunction(()=>document.querySelector('#directory-status').textContent.includes('Backup restored'));
 await page.reload();
 await page.waitForFunction(()=>document.querySelector('#directory-select').textContent.includes('BackupTest'));
 const result=await page.evaluate(()=>({count:directory.length,favor:historyTotals(directory[0].history,qs).m}));
 assert.deepEqual(result,{count:1,favor:10});
 await page.evaluate(()=>{const item=directory[0];const check=(record,history,state,message)=>{const result=favorReconciliation({...item,record,history},qs);if(result.state!==state||!result.message.toLowerCase().includes(message))throw Error(JSON.stringify(result))};check(item.record,item.history,'matched','independent ledger');check({...item.record,electiveFavor:20},item.history,'mismatch','elective +20');check({...item.record,mandatoryFavor:0},item.history,'mismatch','mandatory -10');check(item.record,null,'unavailable','official ledger');});

 await page.evaluate(()=>{
 const original=directory[0],q=qs.find(q=>q.id==='UDL-I-0001');
 const a={v:1,rank:'Initiate',character:'BackupTest',knight:'TestKnight',assignment:'TEST-RECOVERY',quest:q.id+' '+q.name,objectives:'Test only',proof:'Witness',deadline:'',favor:q.favor};
 const make=(status,changes={},history=original.history)=>({...original,history,assignments:[{status,code:UDLAssignment.encode({...a,...changes})}]});
 const reject=(item,expected)=>{let error='';try{validateDirectory([item],qs)}catch(e){error=e.message}if(!error.includes(expected))throw Error('Expected '+expected+'; received '+error)};
 validateDirectory([make('Authorized completion')],qs);
 validateDirectory([original],qs);
 reject(make('Authorized completion',{},null),'lacks matching completion');
 reject(make('Cancelled'),'Cancelled assignment');
 reject(make('Authorized completion',{favor:q.favor+1}),'contradicts completion');
 const other=qs.find(q=>q.id==='UDL-I-0008');
 reject(make('Authorized completion',{quest:other.id+' '+other.name}),'contradicts completion');
 });

 await page.evaluate(()=>{const original=directory[0];const second={...original,record:{...original.record,character:'DuplicateTest'},history:{...original.history,character:'DuplicateTest',entries:original.history.entries.map(e=>({...e,id:'  '+e.id.toLowerCase()+'  '}))},assignments:[]};let rejected=false;try{validateDirectory([original,second],qs)}catch(e){rejected=e.message.includes('belongs to another member or rank')}if(!rejected)throw Error('Cross-member assignment reuse accepted');const distinct={...second,history:{...second.history,entries:second.history.entries.map(e=>({...e,id:'TEST-DISTINCT'}))}};validateDirectory([original,distinct],qs);});

 await page.evaluate(()=>localStorage.removeItem('udl-member-directory-v1-recovery'));
 await backupOptions.click();
 await page.locator('#directory-recover').click();
 assert.match(await page.locator('#directory-status').textContent(),/No previous directory/);
 await page.locator('#directory-backup').fill('UDLD1:%ZZ');
 await page.locator('#directory-import').click();
 assert.equal(await page.evaluate(()=>directory.length),1);
 await page.locator('#directory-backup').fill('UDLD1:'+encodeURIComponent(JSON.stringify([])));
 await page.locator('#directory-import').click();
 assert.equal(await page.evaluate(()=>directory.length),0);
 await page.locator('#directory-recover').click();
 assert.equal(await page.evaluate(()=>UDLExchange.decode('UDLD1',de('backup').value)[0].record.character),'BackupTest');
 assert.equal(await page.evaluate(()=>directory.length),0,'Recovery preview must not replace records');
 await page.locator('#directory-import').click();
 assert.equal(await page.evaluate(()=>directory[0].record.character),'BackupTest');
 assert.match(await page.locator('#directory-status').textContent(),/require ledger verification/);
 await page.evaluate(()=>localStorage.setItem('udl-member-directory-v1-recovery','UDLD1:%ZZ'));
 await page.locator('#directory-recover').click();
 assert.equal(await page.evaluate(()=>directory[0].record.character),'BackupTest');

 await page.evaluate(()=>{const original=directory[0];const second={...original,record:{...original.record,character:'SecondTest',mandatoryFavor:0},history:null,assignments:[]};directoryCommit([original,second]);de('select').value='0';directoryCommit([second,original]);if(selectedMember().record.character!=='BackupTest')throw Error('Selection changed after reorder');directoryCommit([second]);if(de('select').value!=='')throw Error('Removed member selection not cleared');directoryCommit([original]);});
 await page.reload();
 await page.waitForFunction(()=>qs.length>0&&directory.length===1);
 const other=await page.context().newPage();
 await other.goto(base+'/knights/');
 await other.waitForFunction(()=>qs.length>0&&directory.length===1);
 await other.evaluate(()=>directoryCommit(directory.map(x=>({...x,record:{...x.record,next:'Idle refresh test'}}))));
 await page.waitForFunction(()=>directory[0]?.record.next==='Idle refresh test');
 await page.locator('#assign [name=knight]').fill('Unsaved Knight draft');
 await other.evaluate(()=>directoryCommit(directory.map(x=>({...x,record:{...x.record,next:'Other tab update'}}))));
 await page.waitForFunction(()=>document.querySelector('#autosave-status').textContent.includes('Directory changed in another tab'));
 assert.equal(await page.locator('#assign [name=knight]').inputValue(),'Unsaved Knight draft');
 assert.equal(await page.evaluate(()=>directory[0].record.next),'Idle refresh test');
 await page.waitForFunction(()=>document.querySelector('#autosave-status').textContent.includes('Directory changed in another tab'));
 assert.match(await page.locator('#directory-status').textContent(),/External directory change detected/);
 assert.match(await page.locator('#dash-status').textContent(),/Saved snapshot may be outdated/);
 const conflict=await page.evaluate(()=>{try{directoryCommit(directory);return false}catch(e){return e.message.includes('Directory changed elsewhere')}});
 assert.equal(conflict,true,'Stale tab must not overwrite newer records');
 await other.evaluate(()=>localStorage.removeItem('udl-member-directory-v1'));
 const deletedConflict=await page.evaluate(()=>{try{directoryCommit(directory);return false}catch(e){return e.message.includes('Directory changed elsewhere')}});
 assert.equal(deletedConflict,true,'Stale tab must not resurrect deleted directory');
 await other.evaluate(()=>localStorage.setItem('udl-member-directory-v1',JSON.stringify(directory)));
 await other.close();
 await page.reload();
 await page.waitForFunction(()=>qs.length>0&&directory.length===1);
 await page.locator('#assign [name=rank]').selectOption('Initiate');
 await page.locator('#assign [name=quest]').selectOption('UDL-I-0008');
 await page.locator('#recipient-name').selectOption({label:'BackupTest'});
 await page.locator('#assign [name=knight]').fill('TestKnight');
 await page.locator('#mark-issued').click();
 assert.match(await page.locator('#issued-status').textContent(),/Issued assignment recorded locally/);
 const reviewCode=await page.locator('#generated-code').inputValue();
 await page.locator('#review-code').fill(reviewCode);
 await page.locator('#review-form').waitFor();
 assert.equal(await page.locator('#review-code').isVisible(),false);
 assert.equal(await page.locator('#assign [name=title]').isVisible(),false);
 for(const [name,value] of Object.entries({reviewer:'TestReviewer',report:'Simulated completion',evidence:'Simulated witness',reason:'Simulated judgment'}))await page.locator('#review-form [name='+name+']').fill(value);
 await page.locator('#review-form [name=decision]').selectOption('Recommend approval');
 for(const name of ['original','objectives','duplicate'])await page.locator('#review-form [name='+name+']').check();
 await page.locator('#review-authorized > summary').click();
 await page.locator('#review-history-confirm').check();
 await page.locator('#award-ref').fill('SIMULATED-FINAL-2');
 await page.locator('#award-record').click();
 assert.match(await page.locator('#award-status').textContent(),/Confirm final Inner Council authorization/);
 await page.locator('#award-confirm').check();
 await page.locator('#award-record').click();
 assert.match(await page.locator('#award-status').textContent(),/Enter the authorizing Inner Council member/);
 await page.locator('#award-council').fill('TestCouncil');
 assert.equal(await page.locator('#award-confirm').isChecked(),false);
 await page.locator('#award-confirm').check();
 await page.locator('#award-record').click();
 assert.match(await page.locator('#award-status').textContent(),/Recorded locally/);
 assert.equal(await page.evaluate(()=>directory[0].history.entries.at(-1).councilMember),'TestCouncil');
 const completed=await page.evaluate(()=>({favor:directory[0].record.mandatoryFavor,count:directory[0].history.entries.length,status:directory[0].assignments[0].status}));
 assert.deepEqual(completed,{favor:20,count:2,status:'Authorized completion'});
 await page.locator('#review-history-confirm').check();
 await page.locator('#award-confirm').check();
 await page.locator('#award-record').click();
 assert.match(await page.locator('#award-status').textContent(),/Duplicate/);
 const dashboard=await page.evaluate(()=>{const d=dashboardData(directory[0],qs,progressionStages);return {total:d.total,target:d.target,done:d.done,next:d.next?.q.id}});
 assert.deepEqual(dashboard,{total:20,target:180,done:2,next:'UDL-I-0009'});
 await page.locator('#dash-member').selectOption({label:'BackupTest / Initiate'});
 const summary=await page.locator('#dash-summary').innerText();
 assert.match(summary,/20 \/ 180/);
 assert.match(summary,/2 \/ 13/);
 assert.match(summary,/Chronicle of Mortality/);
 await page.locator('#review-form [name=next]').fill('UDL-I-0009 '+await page.evaluate(()=>qs.find(q=>q.id==='UDL-I-0009').name));
 const prepare=page.locator('#prepare-next');
 await prepare.click();
 assert.equal(await page.locator('#assign [name=quest]').inputValue(),'UDL-I-0009');
 const nextCode=await page.locator('#generated-code').inputValue();
 assert.notEqual(nextCode,reviewCode);
 await page.locator('#mark-issued').click();
 assert.match(await page.locator('#issued-status').textContent(),/Issued assignment recorded locally/);
 assert.equal(await page.evaluate(()=>directory[0].assignments.filter(isOpen).length),1);
 assert.match(await page.locator('#dash-summary').innerText(),/Chronicle of Mortality \(Assigned\)/);

 await page.evaluate(()=>{localStorage.setItem('udl-existing-knights-v1',JSON.stringify([{character:'BackupVeteran',recorder:'TestRecorder',ref:'SIMULATED-REGISTRY',date:'2026-12-01'}]));localStorage.setItem('udl-knight-membership-v1',JSON.stringify([{character:'BackupVeteran',recorder:'TestRecorder',ref:'SIMULATED-MEMBERSHIP',date:'2026-12-02',status:'Confirmed current'}]));});
 await page.locator('#admin-backup-generate').evaluate(el=>el.click());
 const unified=await page.locator('#admin-backup-data').inputValue();
 const parsed=JSON.parse(unified);
 assert.equal(parsed.directory[0].record.character,'BackupTest');
 assert.equal(parsed.existingKnights[0].character,'BackupVeteran');
 assert.equal(parsed.membership[0].status,'Confirmed current');
 await page.locator('#admin-backup-data').evaluate(el=>el.value='invalid JSON');
 await page.locator('#admin-backup-restore').evaluate(el=>el.click());
 assert.equal(await page.evaluate(()=>directory[0].record.character),'BackupTest');
 await page.locator('#admin-backup-data').evaluate((el,v)=>el.value=v,unified);
 await page.evaluate(()=>{const original=window.confirm;window.confirm=()=>false;document.querySelector('#admin-backup-restore').click();window.confirm=original;});
 assert.equal(await page.evaluate(()=>directory[0].record.character),'BackupTest');
 await page.evaluate(()=>{localStorage.removeItem('udl-existing-knights-v1');localStorage.removeItem('udl-knight-membership-v1');const original=window.confirm;window.confirm=()=>true;document.querySelector('#admin-backup-restore').click();window.confirm=original;});
 assert.match(await page.locator('#admin-backup-status').textContent(),/restored locally/);
 assert.equal(await page.evaluate(()=>existingKnightRegistry()[0].character),'BackupVeteran');
 assert.equal(await page.evaluate(()=>membershipReviews()[0].status),'Confirmed current');
 assert.equal(await page.evaluate(()=>historyVerified),false);
 const rollback=await page.evaluate(()=>{const keys=['udl-member-directory-v1','udl-existing-knights-v1','udl-knight-membership-v1'];const before=keys.map(k=>localStorage.getItem(k));const field=document.querySelector('#admin-backup-data');const b=JSON.parse(field.value);b.directory[0].record.next='Simulated interrupted restore';field.value=JSON.stringify(b);const set=Storage.prototype.setItem,confirm=window.confirm;let failed=false;try{window.confirm=()=>true;Storage.prototype.setItem=function(k,v){if(k===keys[1]&&!failed){failed=true;throw Error('Simulated storage failure')}return set.call(this,k,v)};document.querySelector('#admin-backup-restore').click();return {failed,unchanged:keys.every((k,i)=>localStorage.getItem(k)===before[i]),status:document.querySelector('#admin-backup-status').textContent};}finally{Storage.prototype.setItem=set;window.confirm=confirm;}});
 assert.equal(rollback.failed,true);assert.equal(rollback.unchanged,true);assert.match(rollback.status,/Simulated storage failure/);
 await page.evaluate(()=>{localStorage.removeItem('udl-existing-knights-v1');localStorage.removeItem('udl-knight-membership-v1');});
 await page.evaluate(()=>{localStorage.removeItem('udl-member-directory-v1')});
 await page.reload();
 await page.waitForFunction(()=>qs.length>0);
 const squire=await context.newPage();
 await squire.goto(base+'/knights/');
 await squire.waitForFunction(()=>qs.length>0);
 await squire.evaluate(()=>{
  const record={rank:'Squire',character:'OrderTest',knight:'TestKnight',entry:'2026-08-01',asof:'2026-12-01',mentorName:'TestMentor',refs:'SIMULATED',next:'',mandatoryFavor:0,electiveFavor:20,epic:true,mandatory:false,legacy:false,mentor:false,order:false,conduct:false,approval:false,ceremony:false};
  const entries=['UDL-E-0001','UDL-SE-0003','UDL-SE-0031'].map((quest,index)=>({quest,id:'ORDER-TEST-'+index,ref:'SIMULATED-'+index}));
  directoryCommit([{record,history:{character:record.character,rank:record.rank,entries},assignments:[]}]);
 });
 await squire.locator('#dash-member').selectOption({label:'OrderTest / Squire'});
 const orderSummary=squire.locator('#dash-summary');
 await orderSummary.getByText('The Eyes of Myrkul',{exact:true}).waitFor();
 await orderSummary.getByText('Completed Order quests',{exact:true}).click();
 await orderSummary.getByText('The Eyes of Myrkul - 2',{exact:true}).waitFor();
 await squire.evaluate(()=>{
  const [item]=directory;
  directoryCommit([{...item,history:{...item.history,entries:item.history.entries.slice(0,2)}}]);
  dashboardRender();
 });
 await orderSummary.getByText('Pending - tied between The Reapers and The Eyes of Myrkul',{exact:true}).waitFor();
 await squire.evaluate(()=>directoryCommit([]));
 await squire.close();
 }
 await page.locator('.udl-editions a').nth(2).click();
 await inspect();
 await verifyCenteredGrid(page.getByRole('navigation',{name:'Archive sections',exact:true}).and(page.locator('[data-card-grid]')));
 await page.locator('.tile[data-jump="ledger"]').click();
 const councilTools = page.getByRole('navigation',{name:'Council tools',exact:true});
 await verifyCenteredGrid(councilTools.and(page.locator('[data-card-grid]')));
 await councilTools.getByRole('link',{name:/Review deed evidence/}).press('Enter');
 assert.equal(await page.locator('#deed-chamber').evaluate(tool=>tool.open),true);
 assert.equal(new URL(page.url()).hash,'#deed-chamber');
 await page.getByRole('link',{name:'view it and add a note'}).click();
 assert.equal(new URL(page.url()).hash,'#ascension-mentor-review');
 await page.getByRole('link',{name:'Inner Council Path Review'}).click();
 const councilReview=page.locator('#council-path-review');
 assert.equal(await councilReview.evaluate(tool=>tool.open),true);
 const deedReview=page.locator('#deed-chamber');
 await page.locator('#content').getByRole('link',{name:'Deed Review',exact:true}).press('Enter');
 const deedSummary=deedReview.locator('summary');
 assert.equal(await deedSummary.evaluate(summary=>summary===document.activeElement),true);
 assert.equal(new URL(page.url()).hash,'#deed-chamber');
 assert.equal(await deedReview.evaluate(tool=>tool.open),true);
 await page.reload();
 assert.equal(await deedReview.evaluate(tool=>tool.open),true);
 await page.locator('#content').getByRole('link',{name:'Favor Credit Register',exact:true}).click();
 assert.equal(await page.locator('#favor-credit-register').evaluate(tool=>tool.open),true);
 await page.locator('#content').getByRole('link',{name:'Codex reconciliation'}).click();
 assert.equal(new URL(page.url()).hash,'#promotion-credit');
 assert.equal(await page.locator('#promotion-credit').evaluate(panel=>panel.open),true);
 await page.locator('.udl-editions a').nth(2).click();
 await page.locator('.tile[data-jump="path"]').click();
 // 148 handbook quests, plus each Sworn Oath approved from the Oath pool.
 const questTotal=require('../editions/data.json').quests.length;
 await page.waitForFunction(n=>document.querySelector('#shared-catalog-summary')?.textContent.includes(n+' quest frameworks'),questTotal);
 await verifyCenteredGrid(page.locator('#handbook-chapters[data-card-grid]'));
 await verifyCenteredGrid(page.locator('#path-06 .handbook-quests[data-card-grid]'));
 assert.match(await page.locator('#shared-catalog-summary').innerText(),/proposal status/);
 for(const [id,title,description] of [
  ['path-01','The Harvest','Slay enemies and dedicate their souls to Myrkul through PvP.'],
  ['path-09','The Reapers','PvP, soul harvesting, offensive operations, combat and PvP Legacy.']
 ]){
  const grid=page.locator('#'+id+' .sacred-grid');
  assert.equal(await grid.locator('summary').count(),7);
  await verifyUniformQuestCards(grid);
  const layout=await grid.evaluate(el=>{
   const bounds=el.getBoundingClientRect();
   const rows=new Map();
   for(const card of el.children){
    const rect=card.getBoundingClientRect();
    const row=rows.get(rect.top);
    if(row){row.right=rect.right;row.count++;}
    else rows.set(rect.top,{left:rect.left,right:rect.right,count:1});
   }
   return {width:bounds.width,rows:[...rows.values()].map(row=>({
    count:row.count,
    centerGap:Math.abs((row.left+row.right-bounds.left-bounds.right)/2)
   }))};
  });
  const expectedRows=layout.width>=946?[7]:layout.width>=538?[4,3]:layout.width>=266?[2,2,2,1]:[1,1,1,1,1,1,1];
  assert.deepEqual(layout.rows.map(row=>row.count),expectedRows);
  assert.ok(layout.rows.every(row=>row.centerGap<1),'Each Sacred grid row is centered');
  const card=grid.locator('details').filter({has:page.getByText(title,{exact:true})});
  const text=card.locator('.sacred-card-description');
  assert.equal(await text.isVisible(),false);
  await card.locator('summary').press('Enter');
  assert.equal(await text.innerText(),description);
  assert.equal(await text.isVisible(),true);
  assert.ok(await card.evaluate(el=>Math.abs(el.getBoundingClientRect().width-el.parentElement.getBoundingClientRect().width)<1));
  await card.locator('summary').press('Enter');
  assert.equal(await text.isVisible(),false);
 }
 // The handbook's own Oaths, plus the pool Oaths the owner approved (handbook/proposals/sworn-oaths-pool.json).
 const approvedOaths=rank=>JSON.parse(require('node:fs').readFileSync('handbook/proposals/sworn-oaths-pool.json','utf8')).oaths.filter(o=>o.status==='Approved'&&o.rank===rank).length;
 // The handbook's own Mandatory quests, plus the approved Mandatory pool quests and the last Initiate step.
 const mpool=JSON.parse(require('node:fs').readFileSync('handbook/proposals/mandatory-pool.json','utf8'));
 const approvedMandatory=rank=>mpool.quests.filter(q=>q.status==='Approved'&&q.rank===rank).length+(mpool.finalStep&&mpool.finalStep.rank===rank&&mpool.finalStep.status==='Approved'?1:0);
 // Pool Mandatory quests removed after they went live stay listed as retired.
 const retiredOaths=rank=>JSON.parse(require('node:fs').readFileSync('editions/data.json','utf8')).quests.filter(q=>q.pool&&q.retired&&q.type==='Elective'&&q.rank===rank).length;
 const retiredMandatory=rank=>JSON.parse(require('node:fs').readFileSync('editions/data.json','utf8')).quests.filter(q=>q.pool&&q.retired&&q.type==='Mandatory'&&q.rank===rank).length;
 const questSections={'path-05':13+approvedMandatory('Initiate')+retiredMandatory('Initiate'),'path-06':27+approvedOaths('Initiate')+retiredOaths('Initiate'),'path-07':15+approvedMandatory('Squire')+retiredMandatory('Squire'),'path-08':35+approvedOaths('Squire')+retiredOaths('Squire'),'path-10':9+JSON.parse(require('node:fs').readFileSync('handbook/proposals/epic-pool.json','utf8')).epics.filter(e=>e.status==='Approved').length,'path-12':49};
 for(const [id,count] of Object.entries(questSections)){
  assert.equal(await page.locator('#'+id+' .handbook-quest').count(),count,id);
 }
 await verifyUniformQuestCards(page.locator('#path-06 .handbook-quests'));
 const chapterLinks = page.getByRole('navigation', {name:'Handbook chapters'}).getByRole('link');
 assert.equal(await chapterLinks.count(), 22);
 await chapterLinks.filter({hasText:'Initiate Elective Quests'}).press('Enter');
 assert.equal(new URL(page.url()).hash, '#path-06');
 assert.equal(await page.locator('#path-06').evaluate(el => el === document.activeElement), true);
 await page.keyboard.press('Tab');
 assert.equal(await page.evaluate(() => document.activeElement.closest('#path-06')?.id), 'path-06');
 const neighbors = page.locator('.handbook-chapter-navigation');
 assert.equal(await neighbors.locator('[rel="prev"]').count(), 21);
 assert.equal(await neighbors.locator('[rel="next"]').count(), 21);
 assert.equal(await neighbors.first().locator('[rel="prev"]').count(), 0);
 assert.equal(await neighbors.last().locator('[rel="next"]').count(), 0);
 await page.locator('#path-06').getByRole('link', {name:/Next chapter/}).press('Enter');
 assert.equal(new URL(page.url()).hash, '#path-07');
 assert.equal(await page.locator('#path-07').evaluate(el => el === document.activeElement), true);
 assert.equal(await page.locator('#path-07').getByRole('link', {name:/Previous chapter/}).getAttribute('href'), '#path-06');
 await page.goBack();
 await page.waitForFunction(() => location.hash === '#path-06');
 assert.equal(await page.getByRole('link', {name:'Back to contents'}).count(), 22);
 await page.locator('#path-06').getByRole('link', {name:'Back to contents'}).press('Enter');
 assert.equal(new URL(page.url()).hash, '#path-contents');
 assert.equal(await page.locator('#path-contents').evaluate(el => el === document.activeElement), true);
 const resumeLink = page.getByRole('link', {name:/Resume reading/});
 assert.equal(await resumeLink.getAttribute('href'), '#path-06');
 await page.keyboard.press('Tab');
 assert.equal(await resumeLink.evaluate(el => el === document.activeElement), true);
 const chapterFilter = page.getByRole('searchbox', {name:'Filter chapters'});
 await page.keyboard.press('Tab');
 assert.equal(await chapterFilter.evaluate(el => el === document.activeElement), true);
 for (const [query, hash] of [['  Final judgment  ', '#path-20'], ['Section vi', '#path-06'], ['chapter 02', '#path-02']]) {
  await chapterFilter.fill(query);
  assert.equal(await chapterLinks.count(), 1, query);
  assert.equal(await chapterLinks.first().getAttribute('href'), hash, query);
 }
 await chapterFilter.fill('no such chapter');
 assert.equal(await chapterLinks.count(), 0);
 assert.equal(await page.locator('#handbook-chapter-result').textContent(), 'No chapters found.');
 await chapterFilter.clear();
 assert.equal(await chapterLinks.count(), 22);
 await page.keyboard.press('Tab');
 assert.equal(await chapterLinks.first().evaluate(el => el === document.activeElement), true);
 await page.goBack();
 await page.waitForFunction(() => location.hash === '#path-06' && document.activeElement.id === 'path-06');
 await page.goBack();
 await page.waitForFunction(() => location.hash === '#path');
 const covenant=page.locator('[data-quest-id="UDL-I-0001"]');
 const covenantButton=covenant.locator('summary');
 const covenantDetails=covenant.locator('.handbook-quest-panel');
 assert.equal(await covenantDetails.isVisible(),false);
 await covenantButton.focus();
 await covenantButton.press('Enter');
 assert.equal(await covenantDetails.isVisible(),true);
 const questDetails=await covenantDetails.innerText();
 assert.match(await covenantButton.innerText(),/The Covenant of Bones.*10 Favor/s);
 assert.match(questDetails,/Attend an in-character meeting with a Knight/);
 assert.match(questDetails,/Evidence and verification/);
 assert.match(questDetails,/Knight examination and witness statement/);
 await page.locator('[data-quest-id="UDL-I-0002"] summary').click();
 assert.equal(await covenantDetails.isVisible(),false,'Opening another quest closes the first');
 await page.locator('#path-12 .handbook-campaign > summary').first().click();
 const campaign=page.locator('[data-quest-id="UDL-C-0001"]');
 await campaign.locator('summary').click();
 assert.match(await campaign.locator('summary').innerText(),/10 potential Favor/);
 assert.match(await campaign.locator('.handbook-quest-panel').innerText(),/Proposed campaign assignment/);
 if(viewport.width===1280){
  const fallback=await context.newPage();
  await fallback.route('**/editions/data.json',route=>route.abort());
  await fallback.goto(base+'/leadership/#path');
  await fallback.locator('#path-05 [data-handbook-quests]').getByText('The quest catalog could not load.',{exact:false}).waitFor();
  assert.equal(await fallback.locator('#path-05 .handbook-reference').getAttribute('open'),'');
  await fallback.close();
 }

 const archiveHeadings=await page.locator('.udl-archive :is(.section>.document,.document .section)>h2').evaluateAll(headings=>
  headings.map(heading=>getComputedStyle(heading).backgroundColor));
 assert.ok(archiveHeadings.length>0,'Archive chapter headings use section styling');
 assert.ok(archiveHeadings.every(fill=>fill==='rgb(107, 3, 1)'));
 const archiveSearch=page.locator('#search');
 await archiveSearch.fill('udl');
 const rankFilter=page.getByRole('combobox',{name:'Rank'});
 const typeFilter=page.getByRole('combobox',{name:'Quest type'});
 const questResults=page.locator('#archive-quest-results a');
 const references=page.locator('#archive-reference-results button');
 await rankFilter.waitFor();
 const referenceCount=await references.count();
 assert.equal(await questResults.count(),70);
 await rankFilter.selectOption('Squire');
 await typeFilter.selectOption('Elective');
 // The handbook's 35 Squire Oaths, the Squire pool Oaths the owner approved and the retired ones, up to the 70 results shown.
 const squireRetired=JSON.parse(require('node:fs').readFileSync('editions/data.json','utf8')).quests.filter(q=>q.pool&&q.retired&&q.type==='Elective'&&q.rank==='Squire').length;
 assert.equal(await questResults.count(),Math.min(70,35+squireRetired+JSON.parse(require('node:fs').readFileSync('handbook/proposals/sworn-oaths-pool.json','utf8')).oaths.filter(o=>o.status==='Approved'&&o.rank==='Squire').length));
 assert.ok((await questResults.allTextContents()).every(text=>text.includes('Squire - Sworn Oath')));
 assert.equal(await references.count(),referenceCount);
 await typeFilter.focus();
 await typeFilter.press('ArrowDown');
 assert.equal(await typeFilter.evaluate(el=>el===document.activeElement),true);
 await rankFilter.selectOption('Initiate');
 await typeFilter.selectOption('Epic');
 assert.equal(await questResults.count(),0);
 await page.getByText('No matching quests.',{exact:true}).waitFor();
 await archiveSearch.clear();
 await rankFilter.waitFor({state:'detached'});
 await archiveSearch.fill('udl-i-0001');
 const questResult=page.locator('.search-results a[href="#quest-UDL-I-0001"]');
 await questResult.waitFor();
 assert.match(await questResult.innerText(),/The Covenant of Bones/);
 await questResult.click();
 assert.equal(new URL(page.url()).hash,'#quest-UDL-I-0001');
 await covenantDetails.waitFor();
 assert.equal(await covenant.evaluate(card=>card.open),true);
 assert.equal(await covenantDetails.getByRole('link',{name:'Copy quest link'}).getAttribute('href'),'#quest-UDL-I-0001');
 const questActions=await page.locator('.handbook-quest-panel .handbook-share').evaluateAll(actions=>actions.map(action=>{
  const card=action.closest('.handbook-quest');
  const [link,...other]=action.querySelectorAll('a,button');
  return link?.hash==='#'+card.id&&other.length===0;
 }));
 assert.equal(questActions.length,require('../editions/data.json').quests.length);
 assert.ok(questActions.every(Boolean));
 await archiveSearch.fill('the covenant of bones');
 await questResult.waitFor();
 assert.match(await questResult.first().innerText(),/10 Favor/);
 await page.goBack({waitUntil:'domcontentloaded'});
 await page.waitForFunction(()=>location.hash==='#path'&&document.querySelector('.handbook-quest'));
 assert.equal(await covenant.evaluate(card=>card.open),false);
 await page.goto(base+'/leadership/#quest-UDL-C-0001');
 await campaign.locator('.handbook-quest-panel').waitFor();
 assert.equal(await campaign.evaluate(card=>card.closest('.handbook-campaign').open),true);
 assert.equal(await campaign.getByRole('link',{name:/Previous quest/}).count(),0);
 const nextQuestLink=campaign.getByRole('link',{name:/Next quest/});
 await nextQuestLink.focus();
 await page.evaluate(()=>new Promise(resolve=>{
  window.dispatchEvent(new HashChangeEvent('hashchange'));
  requestAnimationFrame(resolve);
 }));
 assert.equal(await nextQuestLink.evaluate(link=>document.activeElement===link),true);
 await page.keyboard.press('Enter');
 const nextCampaignQuest=page.locator('#quest-UDL-C-0002');
 await nextCampaignQuest.locator('.handbook-quest-panel').waitFor();
 assert.equal(new URL(page.url()).hash,'#quest-UDL-C-0002');
 assert.equal(await campaign.evaluate(card=>card.open),false);
 assert.equal(await nextCampaignQuest.getByRole('link',{name:/Previous quest/}).getAttribute('href'),'#quest-UDL-C-0001');
 await page.goBack();
 await campaign.locator('.handbook-quest-panel').waitFor();
 assert.equal(new URL(page.url()).hash,'#quest-UDL-C-0001');
 await page.goto(base+'/leadership/#quest-UDL-I-9999');
 await page.locator('#handbook-link-status').getByText('Quest UDL-I-9999 was not found in the handbook.').waitFor();
 if(viewport.width===1280){
  const fresh=await context.newPage();
  await fresh.goto(base+'/leadership/#path-12');
  const chapter=fresh.locator('#path-12');
  await chapter.locator('.handbook-campaign').first().waitFor();
  assert.equal(await chapter.evaluate(el => el === document.activeElement), true);
  const position=await chapter.evaluate(el => el.getBoundingClientRect().top);
  assert.ok(position >= 0 && position < 150,'A direct chapter link opens with the chapter in view');
  await fresh.goto(base+'/leadership/?check=resume#path-contents');
  const resume=fresh.getByRole('link',{name:/Resume reading/});
  assert.equal(await resume.getAttribute('href'),'#path-12');
  await resume.click();
  assert.equal(new URL(fresh.url()).hash,'#path-12');
  assert.equal(await chapter.evaluate(el=>el===document.activeElement),true);
  assert.equal(await fresh.getByRole('button',{name:'Copy chapter link'}).count(),0);
  const chapterShareLinks=fresh.getByRole('link',{name:'Copy chapter link'});
  assert.equal(await chapterShareLinks.count(),22);
  assert.ok(await chapterShareLinks.evaluateAll(links=>links.every(link=>
   link.hash==='#'+link.closest('.section').id&&
   link.parentElement.previousElementSibling?.tagName==='H1'
  )));
  await fresh.evaluate(()=>{
   Object.defineProperty(navigator,'clipboard',{
    configurable:true,value:{writeText:async value=>{window.copiedHandbookLink=value;}}
   });
  });
  await chapter.getByRole('link',{name:'Copy chapter link'}).press('Enter');
  await chapter.getByText('Chapter link copied.').waitFor();
  assert.equal(await fresh.evaluate(()=>window.copiedHandbookLink),base+'/leadership/#path-12');
  await fresh.goto(base+'/leadership/?check=resume#path-10');
  const epic=fresh.locator('[data-quest-id="UDL-E-0001"]');
  await epic.locator('summary').click();
  await epic.locator('.handbook-quest-panel').waitFor();
  assert.match(await epic.locator('summary').innerText(),/100 Favor/);
  const copyQuest=epic.getByRole('link',{name:'Copy quest link'});
  await copyQuest.press('Enter');
  await epic.getByText('Quest link copied.').waitFor();
  assert.equal(new URL(fresh.url()).hash,'#quest-UDL-E-0001');
  assert.equal(await copyQuest.evaluate(el=>el===document.activeElement),true);
  assert.equal(await fresh.evaluate(()=>window.copiedHandbookLink),base+'/leadership/#quest-UDL-E-0001');
  await fresh.evaluate(()=>{
   navigator.clipboard.writeText=async()=>{throw new Error('Clipboard unavailable');};
  });
  await copyQuest.click();
  const questCopyField=epic.getByRole('textbox',{name:'Quest link'});
  assert.equal(await questCopyField.inputValue(),base+'/leadership/#quest-UDL-E-0001');
  assert.ok(await questCopyField.evaluate(field=>field===document.activeElement&&field.selectionEnd===field.value.length));
  const epicChapterCopy=fresh.locator('#path-10').getByRole('link',{name:'Copy chapter link'});
  for(const link of [epicChapterCopy,copyQuest]){
   const decoration=await link.evaluate(el=>getComputedStyle(el).textDecorationLine);
   assert.equal(decoration,'underline');
  }
  await fresh.emulateMedia({media:'print'});
  assert.equal(await epicChapterCopy.isVisible(),false);
  assert.equal(await copyQuest.isVisible(),false);
  assert.equal(await questCopyField.isVisible(),false);
  assert.equal(await epic.locator('.handbook-quest-panel h4').first().isVisible(),true);
  await fresh.close();
 }

 assert.ok(visual.slice(0,2).every(edition=>edition.bannerFills.length>0));
 for(const edition of visual){
  assert.equal(edition.activeFill,'rgb(107, 3, 1)');
  assert.ok(edition.bannerFills.every(fill=>fill==='rgb(107, 3, 1)'));
  assert.equal(edition.bannerContrast,true);
 }
 assert.equal(visual.length,3);
 for(const v of visual){assert.equal(v.links,3);assert.ok(v.accessibility.bodyContrast>=4.5);assert.ok(v.accessibility.navContrast>=4.5);assert.ok(v.accessibility.label);assert.equal(v.accessibility.current,1);assert.ok(v.accessibility.named);assert.ok(v.accessibility.touch);assert.ok(v.accessibility.keyboard);assert.match(v.accessibility.lang,/^en/i);assert.equal(v.background,visual[0].background);assert.equal(v.color,visual[0].color);assert.equal(v.font,visual[0].font);assert.equal(v.title,visual[0].title);assert.equal(v.overflow,false,JSON.stringify({viewport,v}));}
 await page.locator('.udl-editions a').nth(0).click();
 await page.locator('#report-manual').waitFor();
 assert.deepEqual(errors,[],JSON.stringify(viewport));
 for(const route of ['/','/leadership/','/leadership/mechanics.html','/leadership/operations.html',
     '/leadership/release.html','/leadership/workflow.html','/preview/']){
  await page.goto(base+route);
  const logo=page.locator('img.udl-emblem');
  assert.equal(await logo.count(),1,route);
  const mark=await logo.evaluate(async image=>{
   await image.decode();
   return {width:image.getBoundingClientRect().width,src:image.currentSrc,
    filter:getComputedStyle(image).filter,label:image.getAttribute('alt')};
  });
  assert.ok(mark.width>=36&&mark.width<=156,route);
  assert.equal(mark.src,base+'/editions/udl-emblem-shield.svg');
  assert.match(mark.filter,/emblem-color\.svg\?v=2#guild-red/);
  assert.equal(mark.label,'',route);
 }
 await page.goto(base + '/preview/#path/UDL-I-0001');
 const previewQuest = page.locator('#UDL-I-0001');
 await previewQuest.locator('.handbook-quest-panel').waitFor();
 await previewQuest.locator('summary').click();
 const previewLibrary = page.locator('.quest-library').filter({has: previewQuest});
 await verifyUniformQuestCards(previewLibrary.locator('.handbook-quests'));
 await previewLibrary.getByRole('searchbox', {name: 'Find a quest'}).fill('UDL-I-0001');
 assert.equal(await previewLibrary.locator('.handbook-quest:visible').count(), 1);
 await previewQuest.locator('summary').click();
 await previewQuest.locator('.handbook-quest-panel').waitFor();
 await context.close();
 console.log('Passed viewport',viewport);
 }
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
