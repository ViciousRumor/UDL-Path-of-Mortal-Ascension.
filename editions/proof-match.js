// Proof Capture (December 17, 2026): match uploaded screenshot files to the Black Ledger's proof records.
// The evidence carries [BL-PROOF] lines with the file name the game gave each capture. A file matches by name,
// or by a name a second or two off. A match is not verification: Inner Council still reviews the image.
(function(root){
 'use strict';
 const SECONDS=2;
 function stamp(name){
  const m=String(name||'').match(/WoWScrnShot_(\d\d)(\d\d)(\d\d)_(\d\d)(\d\d)(\d\d)/i);
  if(!m)return null;
  const [mo,d,y,h,mi,s]=m.slice(1).map(Number);
  return Date.UTC(2000+y,mo-1,d,h,mi,s)/1000;
 }
 function records(evidence){
  const out=[];
  for(const line of String(evidence||'').split(/\r?\n/)){
   const m=line.match(/\[BL-PROOF\].*? - (WoWScrnShot_\d{6}_\d{6}\.\w+),\s*([^,]+),\s*(.+)$/i);
   if(m)out.push({file:m[1],character:m[2].trim(),rank:m[3].trim()});
  }
  return out;
 }
 function match(evidence,files){
  const recs=records(evidence),used=new Set();
  const results=(files||[]).map(f=>String(f).trim()).filter(Boolean).map(file=>{
   const base=file.split(/[\\/]/).pop();
   let hit=recs.find(r=>r.file.toLowerCase()===base.toLowerCase());
   if(!hit){const t=stamp(base);if(t!==null)hit=recs.find(r=>{const rt=stamp(r.file);return rt!==null&&Math.abs(rt-t)<=SECONDS&&!used.has(r.file);});}
   if(hit)used.add(hit.file);
   return {file:base,record:hit||null};
  });
  const missing=recs.filter(r=>!used.has(r.file));
  return {results,missing};
 }
 const api={records,match,stamp};
 if(typeof module!=='undefined'&&module.exports)module.exports=api;
 else root.UDLProofMatch=api;
})(typeof window!=='undefined'?window:globalThis);
