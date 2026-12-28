'use strict';
// The Undead Lords Companion's gathering module: the simulated guild (tests/companion/simulate.lua)
// and the whole addon, window included, against a simulated WoW interface (tests/companion/panel.lua).
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const {execFileSync}=require('node:child_process');
const root=path.join(__dirname,'..');
const dir=path.join(root,'addon','UDLCompanion');

test('The gathering module works in a simulated guild',()=>{
 const log=execFileSync('lua5.1',['tests/companion/simulate.lua'],{cwd:root,encoding:'utf8'});
 assert.match(log,/companion simulation: \d+ checks passed/);
});

test('The whole addon runs against a simulated game interface',()=>{
 const log=execFileSync('lua5.1',['tests/companion/panel.lua'],{cwd:root,encoding:'utf8'});
 assert.match(log,/companion panel: \d+ checks passed/);
});

test('The TOC loads every Lua file, for the WoW: Forever client',()=>{
 const toc=fs.readFileSync(path.join(dir,'UDLCompanion.toc'),'utf8');
 assert.match(toc,/^## Interface: 16001(, \d+)*$/m);
 assert.match(toc,/^## X-License: All Rights Reserved$/m);
 assert.ok(fs.existsSync(path.join(dir,'LICENSE.txt')),'the license file ships with the addon');
 assert.match(toc,/^## OptionalDeps: GatherMate2, GatherMate2_Data, TomTom$/m);
 const listed=toc.split(/\r?\n/).filter(l=>l.endsWith('.lua'));
 const files=fs.readdirSync(dir).filter(f=>f.endsWith('.lua')).sort();
 assert.deepEqual([...listed].sort(),files);
 assert.ok(listed.indexOf('Panel.lua')>listed.indexOf('Macros.lua'),'Panel.lua loads after the code it uses');
 for(const ui of ['GearUI.lua','ProfessionsUI.lua','MacrosUI.lua','IntegrationsUI.lua']) assert.ok(listed.indexOf(ui)>listed.indexOf('Panel.lua'),ui+' loads after Panel.lua');
});

test('No Wowhead or GatherMate2 node data is bundled in the addon',()=>{
 for(const f of fs.readdirSync(dir).filter(f=>f.endsWith('.lua'))){
  const src=fs.readFileSync(path.join(dir,f),'utf8');
  assert.doesNotMatch(src,/GatherMateData2\w+DB\s*=\s*\{/,f);
  assert.ok(!/\[\d{10}\]\s*=\s*\d+/.test(src),f+' holds encoded node coordinates');
 }
});
