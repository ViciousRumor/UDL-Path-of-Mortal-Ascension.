// Words and names: read from the Black Ledger's own list (addon/UDLBlackLedger/Words.lua), so the site and the addon never differ.
(function(){
 'use strict';
 const list=document.getElementById('words-list'),find=document.getElementById('words-find');
 if(!list||!window.fetch)return;
 const parse=lua=>{
  const start=lua.indexOf('ns.WORDS = {'),end=lua.indexOf('ns.WORD_BY');
  const block=start<0?'':lua.slice(start,end<0?undefined:end);
  return [...block.matchAll(/\{"((?:[^"\\]|\\.)*)", "((?:[^"\\]|\\.)*)", "((?:[^"\\]|\\.)*)"\}/g)].map(m=>({term:m[1],line:m[2],where:m[3]}));
 };
 const draw=(words,q)=>{
  q=(q||'').trim().toLowerCase();
  list.textContent='';
  for(const w of words){
   if(q&&!(w.term+' '+w.line).toLowerCase().includes(q))continue;
   const li=document.createElement('li'),b=document.createElement('strong');
   b.textContent=w.term;
   li.append(b,document.createTextNode(': '+w.line+'. In the addon: '+w.where+'.'));
   list.append(li);
  }
  if(!list.children.length){const li=document.createElement('li');li.textContent='No word matches.';list.append(li);}
 };
 fetch('../addon/UDLBlackLedger/Words.lua').then(r=>r.ok?r.text():'').then(lua=>{
  const words=parse(lua);
  if(!words.length)return;
  draw(words,'');
  if(find)find.addEventListener('input',()=>draw(words,find.value));
 }).catch(()=>{});
})();
