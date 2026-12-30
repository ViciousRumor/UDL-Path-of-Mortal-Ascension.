'use strict';
// The Black Ledger addon must stay in step with the sites' quest catalog and record formats.
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('fs');
const path=require('path');
const root=path.join(__dirname,'..');
const read=f=>fs.readFileSync(path.join(root,f),'utf8');
const addon='addon/UDLBlackLedger/';

function luaStrings(src){const out=[];const re=/"((?:[^"\\]|\\.)*)"/g;let m;while((m=re.exec(src)))out.push(m[1].replace(/\\(.)/g,'$1'));return out;}
function catalog(){
 const src=read(addon+'Catalog.lua'),rows={};
 const re=/\["(UDL-[A-Z]+-\d+)"\] = \{name="((?:[^"\\]|\\.)*)", rank="(\w+)", category="(\w+)", objectives=\{(.*?)\}, evidence="(?:[^"\\]|\\.)*", favor=(\d+), activity="((?:[^"\\]|\\.)*)"(?:, campaign="(?:[^"\\]|\\.)*")?(?:, after="(UDL-[A-Z]+-\d+)")?((?:, \w+=true)*)\}/g;
 let m;while((m=re.exec(src)))rows[m[1]]={name:m[2].replace(/\\(.)/g,'$1'),rank:m[3],category:m[4],objectives:luaStrings(m[5]),favor:Number(m[6]),activity:m[7],after:m[8],flags:(m[9]||'').match(/\w+(?==true)/g)||[]};
 return rows;
}

test('The TOC loads files that exist, for the Forever interface',()=>{
 const toc=read(addon+'UDLBlackLedger.toc');
 assert.match(toc,/^## Interface: 16001(, \d+)*$/m);
 assert.match(toc,/^## Version: \d+\.\d+\.\d+$/m);
 const files=toc.split(/\r?\n/).filter(l=>l.trim()&&!l.startsWith('#'));
 assert.deepEqual(files,['Libs\\LibStub\\LibStub.lua','Libs\\CallbackHandler-1.0\\CallbackHandler-1.0.lua','Libs\\HereBeDragons\\HereBeDragons-2.0.lua','Libs\\HereBeDragons\\HereBeDragons-Pins-2.0.lua','Fonts.xml','Json.lua','Ledger.lua','Catalog.lua','Tree.lua','Records.lua','Courier.lua','Observer.lua','Ranks.lua','Epic.lua','Chronicle.lua','Campaign.lua','Knight.lua','Seal.lua','Practice.lua','Guild.lua','Calendar.lua','Bounty.lua','Map.lua','Hall.lua','Integrity.lua','Community.lua','Handbook.lua','Amendments.lua','Entries.lua','Backup.lua','Social.lua','WarRecord.lua','Strikes.lua', 'Rescue.lua', 'GameTest.lua', 'Group.lua', 'Premade.lua', 'Gather.lua', 'Battle.lua', 'Fillin.lua', 'Unfinished.lua', 'Rise.lua', 'Strike.lua', 'Company.lua', 'Vows.lua', 'Queue.lua', 'Roads.lua', 'Pay.lua', 'Loot.lua', 'Lean.lua', 'Bringme.lua', 'Jobs.lua', 'Calls.lua', 'Cap.lua', 'Left.lua', 'Mercy.lua', 'Tally.lua', 'Ads.lua', 'Talk.lua', 'Play.lua', 'Stay.lua','Runs.lua','Sacrifice.lua','Proof.lua','Stamp.lua','Intel.lua', 'Peril.lua', 'Sight.lua', 'GuildBounty.lua', 'GuildHunt.lua','Recap.lua','Souls.lua','Roster.lua','Warfront.lua','Features.lua','WarRoom.lua','Wars.lua','Grounds.lua','Season.lua', 'CityRaid.lua','Valor.lua','Reviews.lua','Warbands.lua','Duels.lua','Blooding.lua','Words.lua','Hunted.lua','Crown.lua','Bonds.lua','Rites.lua','Myrkul.lua','Scribe.lua','Games.lua', 'Quests.lua','DungeonData.lua','Keys.lua','Muster.lua','Ease.lua', 'Pve.lua','PvPRecruit.lua', 'RaidLoot.lua', 'RaidPlan.lua', 'RaidReady.lua', 'HandsFree.lua', 'OwnTime.lua', 'Missions.lua', 'Medals.lua', 'Phylactery.lua', 'Nights.lua', 'Lands.lua', 'Unlocks.lua', 'Crew.lua', 'Needs.lua', 'People.lua', 'Comfort.lua', 'Reasons.lua', 'Pulls.lua', 'BossBook.lua', 'Balance.lua','Banner.lua','Match.lua','Ghost.lua','Voice.lua','Marks.lua','Inbox.lua','Shape.lua','Search.lua','Undo.lua','Eight.lua','Kept.lua','Skin.lua','Modern.lua','PanelStart.lua','PanelShared.lua','HelperVisual.lua','HelperLabels.lua','HelperFacts.lua','HelperMeasure.lua','PanelPath.lua','PanelGuild.lua','PanelPvP.lua','PanelPvPRecruit.lua','PanelPvE.lua','PanelRaid.lua','PanelItem.lua','PanelHands.lua','PanelOwnTime.lua','PanelMissions.lua','PanelMedals.lua','PanelPhyl.lua','PanelNights.lua','PanelLands.lua','PanelUnlocks.lua','PanelCrew.lua','PanelPeople.lua', 'PanelComfort.lua','PanelReasons.lua','PanelPulls.lua','PanelBoss.lua','PanelOrder.lua','PanelCouncil.lua','PanelFrame.lua','PanelModern.lua','PanelFloat.lua','Panel.lua','Trackers.lua']);
 for(const f of files)assert.ok(fs.existsSync(path.join(root,addon,...f.split('\\'))),f);
});

test('The panel files share one environment and the screen files only define functions',()=>{
 const start=read(addon+'PanelStart.lua');
 assert.match(start,/^ns\.panelEnv = setmetatable\(\{\}, \{__index = getfenv\(1\)\}\)$/m,'PanelStart.lua makes the shared environment');
 const screens=['PanelShared.lua','PanelPath.lua','PanelGuild.lua','PanelPvP.lua','PanelPvPRecruit.lua','PanelPvE.lua','PanelRaid.lua','PanelItem.lua','PanelHands.lua','PanelOwnTime.lua','PanelMissions.lua','PanelMedals.lua','PanelPhyl.lua','PanelNights.lua','PanelLands.lua','PanelUnlocks.lua','PanelCrew.lua','PanelPeople.lua', 'PanelComfort.lua','PanelReasons.lua','PanelPulls.lua','PanelBoss.lua','PanelOrder.lua','PanelCouncil.lua','PanelFrame.lua'];
 const seen=new Map();
 for(const f of [...screens,'Panel.lua']){
  const lines=read(addon+f).split(/\r?\n/);
  assert.equal(lines[0],'local addonName, ns = ...',f+' takes the addon table');
  assert.ok(lines.slice(1,8).includes('setfenv(1, ns.panelEnv)'),f+' enters the shared environment');
  lines.forEach((l,i)=>{if(i>0&&/^local /.test(l))assert.fail(f+':'+(i+1)+' a top-level local is not shared between the panel files');});
  if(f==='Panel.lua')continue;
  lines.forEach((l,i)=>{
   if(i===0||l===''||/^(--|\s|end\b|setfenv\(1, ns\.panelEnv\)$)/.test(l))return;
   const m=/^function ((?:G\.|ns\.)?[A-Za-z_]\w*)\(/.exec(l);
   assert.ok(m,f+':'+(i+1)+' a screen file holds only function definitions: '+l.slice(0,60));
   assert.ok(!seen.has(m[1]),m[1]+' is defined in '+seen.get(m[1])+' and '+f);
   seen.set(m[1],f);
  });
 }
 const panel=read(addon+'Panel.lua');
 for(const name of seen.keys()){
  if(new RegExp('^function '+name.replace('.','\\.')+'\\(','m').test(panel))assert.fail(name+' is defined again in Panel.lua');
 }
 // 0.253.0: a list kept under the name of a function takes the function's place the first time it is filled.
 for(const f of [...screens,'Panel.lua','Trackers.lua'])read(addon+f).split(/\r?\n/).forEach((l,i)=>{
  const m=/\b(G\.[A-Za-z_]\w*)\s*=\s*\1\s+or\s+\{/.exec(l);
  if(m)assert.ok(!seen.has(m[1]),f+':'+(i+1)+' '+m[1]+' is a function in '+seen.get(m[1]));
 });
 assert.ok(seen.size>700,'the screen files hold the panel\'s functions');
});

test('The addon catalog matches the site catalog quest for quest',()=>{
 const rows=catalog();
 const {quests}=JSON.parse(read('editions/data.json'));
 const site=quests.filter(q=>['Mandatory','Elective','Epic','Campaign'].includes(q.type));
 assert.equal(Object.keys(rows).length,site.length);
 for(const q of site){
  const a=rows[q.id];
  assert.ok(a,q.id+' missing from the addon');
  assert.deepEqual([a.name,a.rank,a.category,a.favor,a.activity],[q.name,q.rank,q.type,q.favor,q.activity||''],q.id);
  assert.deepEqual(a.objectives,q.objectives&&q.objectives.length?q.objectives:[q.body],q.id+' objectives');
  // Mandatory pool quests, the last Initiate step and retired quests carry the same flags in game.
  assert.deepEqual(a.flags,['pool','finalStep','retired'].filter(k=>q[k]),q.id+' flags');
  assert.equal(a.after,q.after,q.id+' follows the same Oath in game');
 }
});

test('Petitions and judgments use the site record formats',()=>{
 const ledger=read(addon+'Ledger.lua'),deeds=read('editions/ascension-deeds.js');
 for(const key of ['character','rank','draftId','questId','evidence','status','authority'])
  assert.match(ledger,new RegExp('\\b'+key+'='),'addon petition field '+key);
 assert.match(deeds,/schema:'udl\.deed-petition',version:1,character:d\.character,rank:d\.rank,draftId:d\.draftId,questId,evidence:evidence\.trim\(\),status:'Submitted',authority:'Unverified manual record'/);
 assert.match(ledger,/review\.role == "Inner Council"/,'only Inner Council judgments are accepted');
 assert.match(deeds,/review:\{role:'Inner Council'/);
 assert.match(ledger,/row\.favorAwarded == false/,'the addon never treats a judgment as a Favor award');
});

test('The inbox stub stays empty in the repository',()=>{
 assert.equal(read(addon+'Inbox.lua').trim(),'local _, ns = ...\nns.inbox = {}');
});

test('The addon handbook matches the Sovereign Archive section for section',()=>{
 const page=read('leadership/index.html');
 const start=page.indexOf('window.UDL_DATA=')+'window.UDL_DATA='.length;
 let depth=0,end=start,inStr=false,esc=false;
 for(let i=start;i<page.length;i++){const c=page[i];
  if(inStr){if(esc)esc=false;else if(c==='\\')esc=true;else if(c==='"')inStr=false;continue;}
  if(c==='"')inStr=true;else if(c==='{')depth++;else if(c==='}'){depth--;if(depth===0){end=i+1;break;}}}
 const sections=JSON.parse(page.slice(start,end)).source.sections;
 const lua=read(addon+'Handbook.lua');
 const titles=[...lua.matchAll(/title="((?:[^"\\]|\\.)*)"/g)].map(m=>m[1].replace(/\\(.)/g,'$1'));
 assert.deepEqual(titles,sections.map(s=>s.title),'run python3 tools/build-addon-handbook.py');
 const ids=[...lua.matchAll(/\{id="([^"]+)"/g)].map(m=>m[1]);
 assert.deepEqual(ids,sections.map(s=>s.id));
 // The Archive already includes amendments. Protect its 22 in-game bodies and
 // the 22 historical files independently, exactly as in 8370008, apart from CRLF.
 const digest=lines=>require('node:crypto').createHash('sha256').update(lines.join('\0').replace(/\r\n/g,'\n')).digest('hex');
 const bodies=[...lua.matchAll(/\{id="path-\d+", title="(?:[^"\\]|\\.)*", text=("(?:[^"\\]|\\.)*")\},/g)].map(m=>JSON.parse(m[1]));
 assert.equal(bodies.length,22);
 assert.equal(digest(bodies),'46d798f1169ed2f0e7adae1b667c63e423d7eb848f6c6e6b4af190de4ed76122','the embedded handbook text changed');
 const original=ids.map(id=>read('handbook/original/'+id.replace('path-','path-section-')+'.md'));
 assert.equal(digest(original),'b3f7d7aca92945e4263848b60c9dd0ed21e07138083859779f6a12243c74aaad','the historical handbook text changed');
});

test('The eight tests pass for a new member of every rank',async()=>{
 const {execFile}=require('node:child_process');
 const run=names=>new Promise((ok,no)=>execFile('lua5.1',['tests/addon/eight.lua',...names],{cwd:root,encoding:'utf8'},(e,out)=>e?no(new Error(out+e.message)):ok(out)));
 for(const log of await Promise.all([['Bone','Ash','Vigil'],['Morth','Rumor'],['Grave']].map(run)))assert.match(log,/The eight tests passed, \d+ checks\./);
});

test('Every screen fits, at the smallest and the largest text too',async()=>{
 // 0.165.0 (owner request): no button past an edge or over another, and no words over a button.
 const {execFile}=require('node:child_process');
 const run=who=>new Promise((ok,no)=>execFile('lua5.1',['tests/addon/fit.lua',who],{cwd:root,encoding:'utf8'},(e,out)=>e?no(new Error(out+e.message)):ok(out)));
 for(const log of await Promise.all(['Rumor','Ghoul','Vigil','Morth'].map(run)))assert.match(log,/: 0 problems on \d+ screens/,log);
});

test('Trackers and pop-ups show their words whole, at the usual and the largest text',async()=>{
 const {execFile}=require('node:child_process');
 const run=([who,SIZE])=>new Promise((ok,no)=>execFile('lua5.1',['tests/addon/pieces.lua',who],{cwd:root,encoding:'utf8',env:{...process.env,SIZE}},(e,out)=>e?no(new Error(out+e.message)):ok(out)));
 for(const log of await Promise.all([['Rumor','12'],['Rumor','22'],['Vigil','12']].map(run))){assert.match(log,/: 0 problems/,log);assert.doesNotMatch(log,/^ERR/m,log);}
});

test('No screen, button, tracker or sample hides an error, with any switch off',async()=>{
 // The addon catches its own errors, so the game would show none.
 const {execFile}=require('node:child_process');
 const run=([who,env])=>new Promise((ok,no)=>execFile('lua5.1',['tests/addon/errors.lua',who],{cwd:root,encoding:'utf8',env:{...process.env,...env}},(e,out)=>e?no(new Error(out+e.message)):ok(out)));
 const rounds=[[['Rumor',{PART:'0/3'}],['Rumor',{PART:'1/3'}],['Rumor',{PART:'2/3'}]],[['Rumor',{MODE:'switches',PART:'0/3'}],['Vigil',{PLAIN:'1',PART:'1/3'}],['Morth',{PART:'0/3'}]]];
 for(const jobs of rounds)for(const log of await Promise.all(jobs.map(run)))assert.match(log,/: 0 hidden errors/,log);
});

test('Menus follow displayed labels and preserve custom orders at every rank',()=>{
 const log=require('node:child_process').execFileSync('lua5.1',['tests/addon/menuorder.lua'],{cwd:root,encoding:'utf8'});
 assert.match(log,/Menu order passed/);
});

test('Cached book lookups follow changes',()=>{
 const log=require('node:child_process').execFileSync('lua5.1',['tests/addon/booklookups.lua'],{cwd:root,encoding:'utf8'});
 assert.match(log,/Book lookups passed/);
});

test('Enemy sightings keep weekly ranks, bounty results and alerts',()=>{
 const log=require('node:child_process').execFileSync('lua5.1',['tests/addon/crowd.lua'],{cwd:root,encoding:'utf8'});
 assert.match(log,/Crowd answers passed/);
});

// The client fixture is part of helper-books. The recorded crowd runs in budget.lua.
test('The optional Test Helper checks only synthetic evidence',()=>{
 const scripts=fs.readdirSync(path.join(root,'tests/addon')).filter(name=>
  /^helper-.*[.]lua$/.test(name) && name!=='helper-client.lua' && name!=='helper-budget.lua');
 assert.ok(scripts.includes('helper-books.lua') && scripts.includes('helper-measure.lua'));
 for(const file of scripts) require('node:child_process').execFileSync('lua5.1',['tests/addon/'+file],{cwd:root,encoding:'utf8'});
});

test('The addon stays within its speed and memory budget',()=>{
 const log=require('node:child_process').execFileSync('lua5.1',['tests/addon/budget.lua'],{cwd:root,encoding:'utf8'});
 assert.match(log,/Within budget\./);
});

test('A red or a green with a meaning goes through the palette',()=>{
 // 0.137.0: ns.hue, ns.hueRgb and ns.hueText in Skin.lua. Left out: colors a member picks by name, themes, art, and
 // tables whose values go through the palette where they are used.
 const fine=[/rgb = \{/,/ns\.hue/,/SetTexCoord|coords/,/THEMES|\["Knight's Codex"\]|activeBorder/,/KIND_COLORS|NEWS_COLORS|level60 = |CELL_GREEN|FRAME_COLORS/,/DEED_STATE_COLOR|\["Rejected"\]|witnessed = /,
  /border = \{|crimson = \{|ns\.ACCENTS/,/good = \{/,/s\.faction ==/,/Sworn Oath"|Planning ahead/,/barFill|kosBg|p\.title|badgeBg|f\.rule|m\.fill|stBadgeText/,/ns\.tierName\(tier\)|Blood Pact:/,/miniBar\.count:SetTextColor|b\.badge:SetTextColor/,/added\|r"/,/edge = lit and|local red|local green/,/k == "UDL_CALL"|class == "UDL_CALL"/,/enemies near|c\.edge/];
 const hsv=(r,g,b)=>{const x=Math.max(r,g,b),d=x-Math.min(r,g,b);if(!d)return[0,0,x];const h=x===r?((g-b)/d+6)%6:x===g?(b-r)/d+2:(r-g)/d+4;return[h*60,d/x,x];};
 const loud=(r,g,b)=>{const[h,s,v]=hsv(r,g,b);return s>.4&&v>.4&&(h<18||h>340||(h>80&&h<170));};
 const found=[];
 for(const f of fs.readdirSync(path.join(root,addon)).filter(f=>f.endsWith('.lua')&&!['Catalog.lua','Handbook.lua'].includes(f))){
  read(addon+f).split('\n').forEach((line,i)=>{
   if(fine.some(re=>re.test(line)))return;
   let hit=false;
   for(const m of line.matchAll(/\|cff([0-9a-f]{6})/gi))if(loud(...[0,2,4].map(j=>parseInt(m[1].slice(j,j+2),16)/255)))hit=true;
   for(const m of line.matchAll(/(?<![\w.])(0?\.\d+|1|0)\s*,\s*(0?\.\d+|1|0)\s*,\s*(0?\.\d+|1|0)(?![\w.])/g))if(loud(+m[1],+m[2],+m[3]))hit=true;
   if(hit)found.push(f+':'+(i+1)+' '+line.trim().slice(0,120));
  });
 }
 assert.deepEqual(found,[]);
});
