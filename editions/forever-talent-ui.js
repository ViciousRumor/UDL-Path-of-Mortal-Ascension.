'use strict';
(async()=>{
const root=document.getElementById('native-class-talents');if(!root)return;
const el=(tag,text)=>{const n=document.createElement(tag);if(text!==undefined)n.textContent=text;return n;};
const status=el('p','Loading Forever talent data…');status.setAttribute('aria-live','polite');root.append(status);
try{
const d=await ForeverTalentEngine.load();let build={},selected=null;
const cls=el('select'),level=el('input');level.type='number';level.min=1;level.max=60;level.value=60;
for(const c of d.classes){const o=el('option',c.name);o.value=c.token;cls.append(o);}
const label=(name,input)=>{const l=el('label',name);l.append(input);root.append(l);};
label('Class',cls);label('Character level',level);
const grid=el('div');grid.className='legacy-grid';root.append(grid);
const detail=el('div');detail.className='legacy-detail';root.append(detail);
const reset=el('button','Reset class build');reset.type='button';root.append(reset);
const current=()=>d.classes.find(c=>c.token===cls.value);
const cap=()=>ForeverTalentEngine.points(d,Math.max(1,Math.min(60,Number(level.value)||1)));
function change(t,delta){const next={...build,[t.id]:(build[t.id]||0)+delta};if(ForeverTalentEngine.valid(current(),next,cap())){build=next;render();}}
function inspect(t){selected=t;detail.replaceChildren();const n=build[t.id]||0;detail.append(el('h3',t.name+' — '+n+'/'+t.maxRank));if(n)detail.append(el('p','Current: '+t.ranks[n-1]));if(n<t.maxRank)detail.append(el('p','Next: '+t.ranks[n]));detail.append(el('p','Requires '+t.pointsInTreeRequired+' earlier-tier points'));for(const delta of [-1,1]){const b=el('button',delta===1?'Allocate point':'Remove point');b.type='button';b.disabled=!ForeverTalentEngine.valid(current(),{...build,[t.id]:n+delta},cap());b.onclick=()=>change(t,delta);detail.append(b);}}
function render(){const c=current();status.textContent=Object.values(build).reduce((a,b)=>a+b,0)+' / '+cap()+' points allocated';grid.replaceChildren();
for(const tree of c.trees){const panel=el('section');panel.append(el('h3',tree.name));const nodes=el('div');nodes.className='class-talent-grid';panel.append(nodes);grid.append(panel);
for(const t of c.talents.filter(t=>t.tree===tree.index)){const n=build[t.id]||0;const b=el('button');b.type='button';b.className='legacy-node'+(n?' allocated':'')+(!n&&!ForeverTalentEngine.valid(c,{...build,[t.id]:1},cap())?' locked':'');b.style.gridColumn=t.column;b.style.gridRow=t.row;b.setAttribute('aria-label',t.name+' '+n+' of '+t.maxRank);b.title=t.name;const img=el('img');img.alt='';img.src='https://render.worldofwarcraft.com/us/icons/56/'+t.icon+'.jpg';img.onerror=()=>{img.remove();b.prepend(el('span',t.name.slice(0,2)));};b.append(img,el('small',n+'/'+t.maxRank));b.onclick=()=>{inspect(t);};b.oncontextmenu=e=>{e.preventDefault();selected=t;change(t,-1);};nodes.append(b);}
const ns='http://www.w3.org/2000/svg';const svg=document.createElementNS(ns,'svg');svg.setAttribute('viewBox','0 0 400 406');svg.setAttribute('preserveAspectRatio','none');svg.setAttribute('aria-hidden','true');svg.classList.add('talent-arrows');for(const a of c.arrows){const from=c.talents.find(t=>t.id===a.from),to=c.talents.find(t=>t.id===a.to);if(!from||!to||from.tree!==tree.index||to.tree!==tree.index)continue;const x1=(from.column-.5)*100,y1=(from.row-.5)*58,x2=(to.column-.5)*100,y2=(to.row-.5)*58;const path=document.createElementNS(ns,'path');path.setAttribute('d',`M ${x1} ${y1} V ${(y1+y2)/2} H ${x2} V ${y2}`);path.setAttribute('fill','none');path.setAttribute('stroke',((build[from.id]||0)===from.maxRank)?'#d5b45d':'#776d59');path.setAttribute('stroke-width','3');svg.append(path);}nodes.prepend(svg);
}if(selected)inspect(selected);else detail.textContent='Select a talent to inspect its ranks and allocate points.';}
cls.onchange=()=>{build={};selected=null;render();};level.onchange=()=>{if(!ForeverTalentEngine.valid(current(),build,cap())){build={};selected=null;}render();};reset.onclick=()=>{if(confirm('Reset class build?')){build={};render();}};render();
}catch(e){status.textContent='Native calculator data unavailable. Use the external calculator above.';}
})();
