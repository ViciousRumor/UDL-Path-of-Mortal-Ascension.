'use strict';
// Every tool or button the guides name must exist on the site it names.
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('fs');
const path=require('path');
const root=path.join(__dirname,'..');
const read=f=>fs.readFileSync(path.join(root,f),'utf8');
const plain=s=>s.replace(/<[^>]+>/g,' ').replace(/&nbsp;/g,' ').replace(/\s+/g,' ');
function siteText(site){
 const html=read(site+'/index.html');
 const scripts=[...html.matchAll(/<script[^>]*src="\.\.\/editions\/([^"?]+)/g)].map(m=>read('editions/'+m[1]));
 return plain(html)+' '+scripts.join(' ');
}
test('The guides only name tools that exist',()=>{
 const guide=read('guides/index.html');
 const named=[...guide.matchAll(/<strong data-ui="([^"]+)">([^<]+)<\/strong>/g)];
 assert.ok(named.length>40);
 const sites={};
 for(const [,where,label] of named){
  const text=label.replace(/&amp;/g,'&');
  for(const site of where.split(' ')){
   sites[site]??=siteText(site);
   assert.ok(sites[site].includes(text),site+' has no "'+text+'"');
  }
 }
});
test('Every working site links to its guide',()=>{
 for(const [site,anchor] of [['mortals','#mortals'],['knights','#knights'],['leadership','#council']])
  assert.match(read(site+'/index.html'),new RegExp('href="\\.\\./guides/'+anchor+'"'),site);
 assert.match(read('index.html'),/href="\.\/guides\/"/);
});
