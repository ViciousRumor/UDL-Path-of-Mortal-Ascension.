'use strict';
(()=>{const root=document.getElementById('favor-credit-register');if(!root)return;const $=id=>document.getElementById('credit-'+id);const key='udl-favor-credits-v1';let prepared=null;
function clearPacket() {
 $('packet').value = '';
 $('packet-panel').hidden = true;
}
$('copy-packet').onclick = async () => {
 const packet = $('packet').value;
 if (!packet) return;
 try {
  await navigator.clipboard.writeText(packet);
  if ($('packet').value === packet) $('status').textContent = 'Codex packet copied. Share it privately with the recording Knight.';
 } catch {
  if ($('packet').value !== packet) return;
  $('packet').focus();
  $('packet').select();
  $('status').textContent = 'Copy the selected packet manually and share it with the recording Knight.';
 }
};
const read=()=>{const rows=JSON.parse(localStorage.getItem(key)||'[]');if(!Array.isArray(rows)||rows.length>2000)throw Error('Invalid stored credit history');return rows;};const display=()=>{$('history').textContent=read().map(x=>[x.character,x.rank,x.questId,x.category,x.favor,x.authorization.reference,x.authorization.recordedAt].join(' · ')).join('\n')||'No local credits recorded.';};fetch('./editions/data.json').then(r=>{if(!r.ok)throw Error('Catalog unavailable');return r.json()}).then(data=>{function prepare(){const path=JSON.parse($('path').value),deed=JSON.parse($('deed').value);if(deed.schema==='udl.campaign-judgment')return UDLCampaign.credit(path,data.quests,deed,{role:'Inner Council',reviewer:$('reviewer').value,reference:$('reference').value,confirmed:$('confirm').checked},read());UDLPathReview.councilReview(path.draft,data.quests,path.mentorReview,{...path.review,confirmed:true});return (deed.schema==='udl.epic-judgment'?UDLEpic.credit:UDLDeeds.creditFavor)(path,deed,data.quests,{role:'Inner Council',reviewer:$('reviewer').value,reference:$('reference').value,confirmed:$('confirm').checked},read());}function run(fn){try{fn()}catch(e){$('status').textContent=e.message;}}$('prepare').onclick=()=>run(()=>{clearPacket();prepared=prepare();$('output').value=JSON.stringify(prepared,null,2);$('status').textContent='Prepared manual credit. Not yet saved.';});$('save').onclick=()=>run(()=>{if(!prepared)throw Error('Prepare a new credit first');const old=JSON.parse($('output').value),fresh=prepare();if(JSON.stringify(old)!==JSON.stringify(prepared))throw Error('Prepared credit was edited. Prepare again');fresh.authorization.recordedAt=prepared.authorization.recordedAt;if(JSON.stringify(old)!==JSON.stringify(fresh))throw Error('Prepare the current credit again');const rows=read();if(rows.length>=2000)throw Error('Credit register capacity reached');localStorage.setItem(key,JSON.stringify([...rows,fresh]));prepared=null;$('confirm').checked=false;$('output').value='';display();
clearPacket();
if (['Mandatory','Elective','Epic'].includes(fresh.category)) {
 $('packet').value = JSON.stringify({
  schema:'udl.path-credit-transfer',
  version:1,
  path:JSON.parse($('path').value),
  judgment:JSON.parse($('deed').value),
  credit:fresh
 },null,2);
 $('packet-panel').hidden = false;
 $('status').textContent = 'Credit saved locally. Copy the Codex packet for reconciliation against the official Black Ledger.';
} else {
 $('status').textContent = 'Campaign credit saved locally. Reconcile it with the official campaign ledger.';
}});$('export').onclick=()=>run(()=>{clearPacket();prepared=null;$('output').value=JSON.stringify(read(),null,2);$('status').textContent='Copy the local register export.';});for(const id of ['path','deed','reviewer','reference','confirm'])$(id).addEventListener('input',()=>{clearPacket();prepared=null;$('output').value='';if(id!=='confirm')$('confirm').checked=false;});display();$('status').textContent='Ready for manual credit reconciliation.';}).catch(e=>{$('status').textContent=e.message;});})();