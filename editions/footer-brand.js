/* Decorative canvas overlay; original accessible text remains in the DOM. */
(()=> {
 const render=async()=>{
  const el=document.querySelector('.udl-archive footer strong,body:not(.udl-archive) footer');
  if(!el||el.querySelector('canvas'))return;
  await document.fonts.load('700 24px Cinzel');
  await document.fonts.ready;
  if(!document.fonts.check('700 24px Cinzel'))return;
  const style=getComputedStyle(el), phrase=el.textContent.trim();
  const crimson=style.getPropertyValue('--udl-crimson').trim();
  if(!crimson)return;
  const canvas=document.createElement('canvas'), ctx=canvas.getContext('2d',{willReadFrequently:true});
  if(!ctx)return;
  const font='700 24px Cinzel', scale=8;
  ctx.font=font;
  const width=Math.ceil(ctx.measureText(phrase).width)+8,height=40;
  canvas.width=width*scale;canvas.height=height*scale;
  ctx.scale(scale,scale);ctx.font=font;ctx.textBaseline='middle';ctx.textAlign='center';
  ctx.fillStyle=crimson;ctx.fillText(phrase,width/2,height/2);
  const w=canvas.width,h=canvas.height,im=ctx.getImageData(0,0,w,h),p=im.data;
  const outside=new Uint8Array(w*h),queue=new Int32Array(w*h);let head=0,tail=0;
  const visit=i=>{if(!outside[i]&&p[i*4+3]<16){outside[i]=1;queue[tail++]=i}};
  for(let x=0;x<w;x++){visit(x);visit((h-1)*w+x)}
  for(let y=0;y<h;y++){visit(y*w);visit(y*w+w-1)}
  while(head<tail){const i=queue[head++],x=i%w;if(x)visit(i-1);if(x<w-1)visit(i+1);if(i>=w)visit(i-w);if(i<w*(h-1))visit(i+w)}
  const original=new Uint8ClampedArray(p);
  const radius=.15*scale;
  for(let y=2;y<h-2;y++)for(let x=2;x<w-2;x++){const i=y*w+x;if(!outside[i])continue;let alpha=0;for(let dy=-2;dy<=2;dy++)for(let dx=-2;dx<=2;dx++){const d=Math.hypot(dx,dy);if(d>radius+.5)continue;const a=original[((y+dy)*w+x+dx)*4+3];alpha=Math.max(alpha,Math.round(a*Math.max(0,Math.min(1,radius+.5-d))))}if(alpha){p[i*4]=255;p[i*4+1]=255;p[i*4+2]=255;p[i*4+3]=alpha}}
  ctx.putImageData(im,0,0);
  canvas.setAttribute('aria-hidden','true');canvas.className='udl-footer-art';canvas.style.width=width+'px';canvas.style.maxWidth='100%';canvas.style.height='auto';
  const label=document.createElement('span');label.className='udl-footer-label';label.textContent=phrase;
  el.replaceChildren(label,canvas);el.classList.add('udl-footer-rendered');
 };
 if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',()=>render().catch(error=>console.warn('UDL footer rendering unavailable',error)));else render().catch(error=>console.warn('UDL footer rendering unavailable',error));
})();