'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('fs');
const path=require('path');
const preserve=require('../editions/preserve.js');
const box=require('../editions/record-box.js');
const root=path.join(__dirname,'..');
const read=f=>fs.readFileSync(path.join(root,f),'utf8');

class Store{constructor(o={}){this.m=new Map(Object.entries(o));}get length(){return this.m.size;}key(i){return [...this.m.keys()][i]??null;}getItem(k){return this.m.has(k)?this.m.get(k):null;}setItem(k,v){this.m.set(k,String(v));}}
const mixed=()=>new Store({
 'udl-ascension-plan-v1':'{"UDL-IE-0001":true}','udl-admission-v1':'{"schema":"udl.admission"}',
 'udl-member-directory-v1':'[{"record":{"character":"Secret"}}]','udl-deed-reviews-v1':'[1,2,3]','udl-v1-campaign-crimson-0-x':'5','udl-emblem':'x','other-site':'y'});

test('Each site backs up only its own records',()=>{
 const now=new Date('2026-12-11T09:00:00Z');
 assert.deepEqual(Object.keys(preserve.collect('mortals',mixed(),now).records),['udl-admission-v1','udl-ascension-plan-v1']);
 assert.deepEqual(Object.keys(preserve.collect('knights',mixed(),now).records),['udl-member-directory-v1']);
 assert.deepEqual(Object.keys(preserve.collect('leadership',mixed(),now).records),['udl-deed-reviews-v1','udl-v1-campaign-crimson-0-x']);
 assert.equal(preserve.filename(preserve.collect('knights',mixed(),now)),'udl-knights-records-2026-12-11.json');
});

test('A backup restores exactly, and restoring twice changes nothing',()=>{
 const backup=preserve.collect('leadership',mixed());
 const fresh=new Store({'udl-deed-reviews-v1':'[]'});
 const parsed=preserve.parse(JSON.stringify(backup),'leadership');
 const first=preserve.restore(parsed,fresh);
 assert.deepEqual(first.changed.sort(),['udl-deed-reviews-v1','udl-v1-campaign-crimson-0-x']);
 assert.equal(fresh.getItem('udl-deed-reviews-v1'),'[1,2,3]');
 const second=preserve.restore(parsed,fresh);
 assert.deepEqual(second.changed,[]);assert.equal(second.unchanged.length,2);
});

test('Backups are refused on the wrong site or with foreign records',()=>{
 const knights=JSON.stringify(preserve.collect('knights',mixed()));
 assert.throws(()=>preserve.parse(knights,'mortals'),/belongs to The Knight’s Codex/);
 const smuggled=JSON.parse(JSON.stringify(preserve.collect('mortals',mixed())));smuggled.records['udl-member-directory-v1']='[]';
 assert.throws(()=>preserve.parse(JSON.stringify(smuggled),'mortals'),/does not belong/);
 assert.throws(()=>preserve.parse('{"schema":"udl.deed-review"}','mortals'),/not a records backup/);
 assert.throws(()=>preserve.parse('not json','mortals'),/not a records backup/);
 const damaged=JSON.parse(JSON.stringify(preserve.collect('mortals',mixed())));damaged.records['udl-admission-v1']={};
 assert.throws(()=>preserve.parse(JSON.stringify(damaged),'mortals'),/Damaged/);
});

test('Backup contents are described in plain words',()=>{
 assert.deepEqual(preserve.describe('udl-deed-reviews-v1','[1,2,3]'),{key:'udl-deed-reviews-v1',label:'Deed judgments',size:'3 entries'});
 assert.equal(preserve.describe('udl-v1-campaign-crimson-0-x','5').label,'Campaign tracker crimson-0-x');
});

test('Every stored record on each site is backed up or deliberately excluded',()=>{
 // Screen state and handoffs that are safe to lose, plus records a site only reads (another site backs them up).
 const notRecords=new Set(['udl-handbook-last-chapter','udl-record-handoff','udl-campaign-reconciliation-open','udl-credit-handoff','udl-queued-review-open','udl-archive-view','udl-review-grid','udl-review-panel']);
 const readOnly={mortals:['udl-path-decisions-v1','udl-favor-credits-v1','udl-deed-reviews-v1','udl-epic-judgments-v1','udl-campaign-registry-v1'],knights:['udl-path-decisions-v1','udl-campaign-registry-v1','udl-admission-v1'],leadership:['udl-ledger-saved','udl-admission-v1']};
 for(const site of Object.keys(preserve.SITES)){
  const html=read(site+'/index.html');
  const scripts=[...html.matchAll(/<script[^>]*src="\.\.\/editions\/([^"?]+)/g)].map(m=>read('editions/'+m[1]));
  const sources=[html.replace(/window\.UDL_DATA=.*?<\/script>/s,''),...scripts].filter(s=>/(localStorage|sessionStorage)\.setItem/.test(s));
  const keys=new Set(sources.flatMap(s=>[...s.matchAll(/'(udl-[a-z0-9-]*?-v1(?:-recovery)?|udl-issuing-knight|udl-handbook-last-chapter|udl-record-handoff)'/g)].map(m=>m[1])));
  for(const key of keys){
   const ok=preserve.allowed(site,key)||notRecords.has(key)||(readOnly[site]||[]).includes(key);
   assert.ok(ok,site+' uses '+key+' but neither backs it up nor marks it as screen state or read-only');
  }
 }
});

test('Each working site offers Preserve my records',()=>{
 for(const site of Object.keys(preserve.SITES)){
  const html=read(site+'/index.html');
  assert.equal((html.match(/id="preserve-host"/g)||[]).length,1,site);
  assert.match(html,/editions\/preserve\.js/);
 }
});

test('Receive a record explains how to restore a backup',()=>{
 const info=box.identify(JSON.stringify(preserve.collect('knights',mixed())));
 assert.equal(info.ok,true);assert.equal(info.home,'knights');assert.match(info.hint,/Preserve my records/);
});
