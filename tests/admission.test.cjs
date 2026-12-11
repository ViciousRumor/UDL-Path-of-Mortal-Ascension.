'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const admission=require('../editions/admission.js');
const box=require('../editions/record-box.js');
const now=new Date('2026-12-11T08:00:00.000Z');
const input={character:'Synthetic Recruit',reviewer:'Synthetic Councillor',reference:'BL-ADM-0001',admittedOn:'2026-12-11',notes:'',confirmed:true};

test('Inner Council admits a Recruit as an Initiate with a 30-day service date',()=>{
 const r=admission.prepare(input,now);
 assert.equal(r.schema,'udl.admission');
 assert.deepEqual([r.previousRank,r.rank,r.status,r.review.role],['Recruit','Initiate','Admitted','Inner Council']);
 assert.equal(r.minimumServiceMet,'2027-01-10');
 assert.equal(admission.validate(JSON.parse(JSON.stringify(r))).character,'Synthetic Recruit');
});

test('Admission needs confirmation, names and a real past date',()=>{
 assert.throws(()=>admission.prepare({...input,confirmed:false},now),/Confirm/);
 assert.throws(()=>admission.prepare({...input,reviewer:' '},now),/Inner Council member/);
 assert.throws(()=>admission.prepare({...input,reference:''},now),/reference/);
 assert.throws(()=>admission.prepare({...input,admittedOn:'2026-12-12'},now),/future/);
 assert.throws(()=>admission.prepare({...input,admittedOn:'2026-02-30'},now),/Invalid admission date/);
 assert.equal(admission.prepare({...input,admittedOn:'2026-02-28'},now).minimumServiceMet,'2026-03-30');
});

test('Altered admission records are refused',()=>{
 const r=admission.prepare(input,now);
 assert.throws(()=>admission.validate({...r,minimumServiceMet:'2026-12-12'}),/30-day/);
 assert.throws(()=>admission.validate({...r,review:{...r.review,role:'Knight'}}),/Inner Council/);
 assert.throws(()=>admission.validate({...r,rank:'Squire'}),/admission record/);
 assert.throws(()=>admission.validate({schema:'udl.deed-review'}),/admission record/);
});

test('The Codex member record meets the Codex rules for a new Initiate',()=>{
 const r=admission.prepare(input,now);
 const b=admission.memberRecord(r,'Synthetic Knight');
 assert.equal(b.rank,'Initiate');assert.equal(b.knight,'Synthetic Knight');
 assert.equal(b.entry,'2026-12-11');assert.equal(b.asof,'2026-12-11');
 assert.match(b.refs,/BL-ADM-0001/);
 assert.equal(b.mandatoryFavor,0);assert.equal(b.electiveFavor,0);
 for(const flag of ['epic','mandatory','legacy','mentor','order','conduct','approval','ceremony'])assert.equal(b[flag],false);
 for(const key of ['rank','character','knight','entry','asof','mentorName','refs','next'])assert.equal(typeof b[key],'string');
 assert.throws(()=>admission.memberRecord(r,''),/Knight name/);
});

test('Receive a record routes admissions to the new Initiate and the Knight',()=>{
 const info=box.identify(JSON.stringify(admission.prepare(input,now)));
 assert.equal(info.ok,true);assert.equal(info.home,'mortals');
 assert.deepEqual(Object.keys(info.fields).sort(),['knights','mortals']);
 assert.equal(info.facts.character,'Synthetic Recruit');
});
