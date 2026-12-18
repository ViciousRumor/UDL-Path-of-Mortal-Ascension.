// Inner Council: paste a deed's evidence and the uploaded screenshot names, and see which capture each matches.
(function(){
 'use strict';
 const box=document.getElementById('proof-match');if(!box||!window.UDLProofMatch)return;
 const ev=document.getElementById('pm-evidence'),files=document.getElementById('pm-files'),out=document.getElementById('pm-result');
 document.getElementById('pm-run').addEventListener('click',()=>{
  const r=UDLProofMatch.match(ev.value,files.value.split(/\r?\n/));
  out.replaceChildren();
  const add=t=>{const p=document.createElement('p');p.textContent=t;out.append(p);};
  if(!UDLProofMatch.records(ev.value).length){add('No Black Ledger proof lines found in the evidence.');return;}
  for(const x of r.results)add(x.record?x.file+': matches the capture by '+x.record.character+', '+x.record.rank+'.':x.file+': no matching capture.');
  for(const m of r.missing)add(m.file+': captured, but not uploaded.');
  add('A match is not verification. Review the image itself.');
 });
})();
