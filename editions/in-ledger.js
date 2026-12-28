// Each working tool names the Black Ledger screen that does the same job in game, where the record travels by itself.
// Nothing is removed: the tool below the line works as before.
(function(){
 'use strict';
 const SCREENS={
  // The Mortal's Path
  'ascension-path':'Path tab, Plan my Path',
  'campaign-member':'Path tab, Grand Campaign',
  'epic-member':'Path tab, Epic Quest',
  // The Knight's Codex
  'dashboard':'Order tab, Member Record',
  'judgment':'Order tab, Examinations',
  'ascension-mentor-review':'Order tab, Mentor',
  'campaign-witness':'Order tab, Campaign Witness',
  // The Sovereign Archive
  'council-path-review':'Council tab, Inner Council',
  'deed-chamber':'Council tab, Deeds',
  'recruit-admission':'Council tab, Ranks',
  'promotion-readiness':'Council tab, Ranks',
  'epic-council':'Council tab, Epic Trials',
  'epic-judgment':'Council tab, Epic Trials',
  'campaign-command':'Council tab, Campaigns',
  'campaign-judgment':'Council tab, Campaign Deeds'
 };
 function mark(){
  for(const [id,screen] of Object.entries(SCREENS)){
   const tool=document.getElementById(id);
   if(!tool||tool.querySelector(':scope > .in-ledger'))continue;
   const line=document.createElement('p');
   line.className='in-ledger';
   const name=document.createElement('strong');
   name.textContent=screen;
   line.append('Easier in the Black Ledger: ',name,'. The record travels by itself.');
   const after=tool.querySelector(':scope > summary, :scope > h2, :scope > .section-banner + h2');
   if(after)after.after(line);else tool.prepend(line);
  }
 }
 if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',mark);else mark();
 window.addEventListener('load',mark);
})();
