'use strict';
// The Gate: the public front page. Old archive links forward to the Sovereign Archive.
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const base=process.env.UDL_BASE_URL||'http://127.0.0.1:8765';

(async()=>{
 const browser=await chromium.launch({headless:true});
 try{
  for(const viewport of [{width:1280,height:900},{width:390,height:844}]){
   const page=await browser.newPage({viewport});
   const errors=[];page.on('pageerror',e=>errors.push(e.message));
   await page.goto(base+'/');
   assert.equal(new URL(page.url()).pathname.replace(/\/$/,''),new URL(base).pathname.replace(/\/$/,''),'The Gate stays on the front page');
   await page.getByRole('heading',{name:'Five Ranks, One Path',exact:true}).waitFor();
   const ranks=page.locator('.gate-ranks a');
   assert.deepEqual(await ranks.locator('strong').allTextContents(),['Recruit','Initiate','Squire','Knight','Inner Council']);
   const homes=await ranks.evaluateAll(links=>links.map(a=>new URL(a.href).pathname.split('/').filter(Boolean).pop()||''));
   assert.deepEqual(homes.slice(1),['mortals','mortals','knights','leadership']);
   assert.equal(await page.locator('.udl-editions a[aria-current="page"]').count(),1);
   assert.equal(await page.locator('.udl-editions a').count(),4);
   await page.addScriptTag({path:require.resolve('axe-core/axe.min.js')});
   const audit=await page.evaluate(async()=>{const r=await axe.run(document,{runOnly:{type:'tag',values:['wcag2a','wcag2aa','wcag21a','wcag21aa']}});return r.violations.map(v=>({id:v.id,targets:v.nodes.map(n=>n.target)}));});
   assert.deepEqual(audit,[],'No automated WCAG A/AA violations on the Gate');
   await page.locator('#codex-nav a[href="#section-3"]').click();
   assert.equal(new URL(page.url()).hash,'#section-3','Gate anchors stay on the Gate');
   for(const [from,to] of [['/#path','/leadership/#path'],['/#council-path-review','/leadership/#council-path-review'],['/?check=resume#path-10','/leadership/?check=resume#path-10']]){
    await page.goto(base+from);
    await page.waitForURL(url=>url.pathname.endsWith('/leadership/'));
    const url=new URL(page.url());
    assert.equal(url.pathname+url.search+url.hash,new URL(base).pathname.replace(/\/$/,'')+to,from);
   }
   await page.locator('#content').waitFor();
   await page.goto(base+'/guides/');
   await page.getByRole('heading',{name:'Inner Council: The Sovereign Archive',exact:true}).waitFor();
   await page.addScriptTag({path:require.resolve('axe-core/axe.min.js')});
   const guideAudit=await page.evaluate(async()=>{const r=await axe.run(document,{runOnly:{type:'tag',values:['wcag2a','wcag2aa','wcag21a','wcag21aa']}});return r.violations.map(v=>({id:v.id,targets:v.nodes.map(n=>n.target)}));});
   assert.deepEqual(guideAudit,[],'No automated WCAG A/AA violations on the guides');
   await page.goto(base+'/streamlined/');
   await page.waitForURL(url=>url.pathname.endsWith('/mortals/'));
   await page.locator('#ascension-path').waitFor();
   assert.deepEqual(errors,[],JSON.stringify(viewport));
   await page.close();
   console.log('Gate passed',viewport);
  }
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exit(1);});
