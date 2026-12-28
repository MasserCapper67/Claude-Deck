// Touch for xterm.js: tap = keyboard, drag = scroll, hold = select. Positions are "linear": row * columns + column.
const T=document.getElementById('t'),scr=()=>T.querySelector('.xterm-screen'),B=()=>term.buffer.active;
const mk=(c,h)=>{const e=document.createElement('div');e.className=c;e.innerHTML=h||'';e.style.display='none';document.body.appendChild(e);return e};
const hs=mk('hd s','<i></i><b></b>'),he=mk('hd e','<i></i><b></b>'),bar=mk('bar','');
let mode='',timer=0,edge=0,p0=null,last=null,word=null,fixed=0,dy=0,acc=0,held=false,moved=false,barOn=false,mine=false,point=null;
const box=()=>{const r=scr().getBoundingClientRect();return{l:r.left,t:r.top,w:r.width/term.cols,h:r.height/term.rows,b:r.bottom,r:r.right}};
const clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
function at(x,y,round){const b=box();const c=round?clamp(Math.round((x-b.l)/b.w),0,term.cols):clamp(Math.floor((x-b.l)/b.w),0,term.cols-1);return(clamp(Math.floor((y-b.t)/b.h),0,term.rows-1)+B().viewportY)*term.cols+c}
function ch(p){const l=B().getLine(Math.floor(p/term.cols)),c=l&&l.getCell(p%term.cols);if(!c)return' ';return c.getWidth()===0?'\u0001':c.getChars()||' '}
const wraps=y=>{const l=B().getLine(y);return!!l&&l.isWrapped},cuts=' \u00a0\t()[]{}\'"`,;|<>│─╭╮╰╯';
function wordAt(p){
  if(cuts.includes(ch(p)))return ch(p).trim()?[p,p+1]:null;const n=term.cols;let s=p,e=p+1;
  while(s>0&&(s%n||wraps(s/n))&&!cuts.includes(ch(s-1)))s--;while((e%n||wraps(e/n))&&!cuts.includes(ch(e)))e++;return[s,e]}
function range(){const r=term.getSelectionPosition();if(!r||!term.hasSelection())return null;const n=term.cols;return[r.start.y*n+r.start.x,r.end.y*n+r.end.x]}
function set(s,e){if(e<=s)return;mine=true;term.select(s%term.cols,Math.floor(s/term.cols),e-s);mine=false;place()}
function clear(){barOn=false;point=null;mine=true;term.clearSelection();mine=false;place()}
function place(){
  const r=range(),b=box(),n=term.cols,top=B().viewportY,put=(e,p,end)=>{let y=Math.floor(p/n),x=p%n;if(end&&x===0&&y>0){y--;x=n}y-=top;if(y<0||y>=term.rows){e.style.display='none';return null}
    const q={x:b.l+x*b.w,y:b.t+y*b.h};e.style.display='block';e.style.left=q.x-22+'px';e.style.top=(end?q.y:q.y-22)+'px';e.style.height=b.h+22+'px';return q};
  let a=null,z=null;if(r){a=put(hs,r[0]);z=put(he,r[1],true)}else hs.style.display=he.style.display='none';
  if(!barOn||(!r&&!point)||mode==='handle'||mode==='select'||mode==='scroll'){bar.style.display='none';return}
  bar.querySelector('[data-a=copy]').style.display=r?'':'none';bar.style.display='flex';const w=bar.offsetWidth,h=bar.offsetHeight,c=point&&!r?point:null;
  const cx=c?c.x:a&&z&&Math.abs(a.y-z.y)<1?(a.x+z.x)/2:(a||z||{x:b.l+b.w*n/2}).x;let y=c?c.y-h-18:a?a.y-h-26:-1;if(y<4)y=c?c.y+18:z?z.y+b.h+28:b.t+8;
  bar.style.left=clamp(cx-w/2,4,innerWidth-w-4)+'px';bar.style.top=clamp(y,4,innerHeight-h-4)+'px'}
function extend(){
  const b=box();if(mode==='select'){const p=at(last.x,last.y),q=wordAt(p)||[p,p+1];p<word[0]?set(q[0],word[1]):set(word[0],Math.max(word[1],q[1]))}
  else{const p=at(last.x,last.y+dy,true);if(p!==fixed)set(Math.min(p,fixed),Math.max(p,fixed))}
  const v=last.y<b.t+14?-1:last.y>b.b-14?1:0;if(!v){clearInterval(edge);edge=0}else if(!edge)edge=setInterval(()=>{const w=last.y<box().t+14?-1:1;term.scrollLines(w);extend()},60)}
function stop(){clearTimeout(timer);clearInterval(edge);timer=edge=0}
const pt=e=>{const t=e.changedTouches[0];return{x:t.clientX,y:t.clientY}};
function start(e){
  if(bar.contains(e.target))return;e.stopPropagation();stop();if(e.touches.length>1){mode='';place();return}
  p0=last=pt(e);acc=0;moved=false;const h=hs.contains(e.target)?hs:he.contains(e.target)?he:null,r=range();
  if(h&&r){e.preventDefault();mode='handle';fixed=h===hs?r[1]:r[0];const q=h.getBoundingClientRect(),b=box();dy=(h===hs?q.top+22:q.top)+b.h/2-last.y;place();return}
  mode='wait';timer=setTimeout(()=>{timer=0;held=true;post({tick:1});word=wordAt(at(p0.x,p0.y));if(word){mode='select';point=null;set(word[0],word[1])}else{clear();mode='blank';point=p0}},400)}
function move(e){
  if(bar.contains(e.target))return;e.stopPropagation();if(e.cancelable)e.preventDefault();if(!mode)return;const p=pt(e);
  if(mode==='wait'&&Math.hypot(p.x-p0.x,p.y-p0.y)>8){stop();mode='scroll';last=p0;place()}
  if(mode==='scroll'){acc+=last.y-p.y;const h=box().h,l=Math.trunc(acc/h);if(l){acc-=l*h;term.scrollLines(l)}}
  last=p;if(Math.hypot(p.x-p0.x,p.y-p0.y)>3)moved=true;if(mode==='select'||(mode==='handle'&&moved))extend()}
function end(e){
  if(bar.contains(e.target))return;e.stopPropagation();stop();const m=mode;mode='';if(m==='select'||m==='handle'||m==='blank'){if(e.cancelable)e.preventDefault();barOn=e.type!=='touchcancel'&&!(m==='handle'&&!moved&&barOn);place();return}
  if(m==='scroll'){if(e.cancelable)e.preventDefault();place();return}if(m!=='wait'||e.type==='touchcancel')return;
  const r=range();if(r){if(e.cancelable)e.preventDefault();const p=at(p0.x,p0.y);if(p>=r[0]&&p<r[1]){barOn=!barOn;place()}else clear();return}
  if(barOn){if(e.cancelable)e.preventDefault();clear();return}term.focus()}
const o={capture:true,passive:false};for(const x of[T,hs,he]){x.addEventListener('touchstart',start,o);x.addEventListener('touchmove',move,o);x.addEventListener('touchend',end,o);x.addEventListener('touchcancel',end,o)}
function copySel(){const s=term.getSelection().replace(/\s+$/,'');if(s)post({copy:s});clear()}
const acts={copy:copySel,paste(){clear();post({paste:1})},all(){point=null;barOn=true;term.selectAll();place()}};
for(const[a,n]of[['copy','copy'],['paste','paste'],['all','select all']]){const k=document.createElement('span');k.dataset.a=a;k.textContent=n;bar.appendChild(k);
  k.addEventListener('touchend',e=>{e.preventDefault();e.stopPropagation();acts[a]()});k.addEventListener('mousedown',e=>e.preventDefault());k.addEventListener('click',()=>acts[a]())}
term.onSelectionChange(()=>{if(mine)return;if(!term.hasSelection()){if(!point)barOn=false}else barOn=true;place()});   // a mouse or trackpad selects through xterm itself
term.onRender(()=>{if(range()||barOn)place()});term.onScroll(()=>{if(range()||barOn)place()});term.onResize(()=>{if(range()||barOn)place()});
document.addEventListener('contextmenu',e=>e.preventDefault());
// No escape codes, and no final line break: nothing runs before the user presses return.
function paste(b){const s=new TextDecoder().decode(bytes(b)).replace(/\r\n?/g,'\n').replace(/[\x00-\x08\x0b-\x1f\x7f]/g,'').replace(/\n+$/,'');if(s)term.paste(s)}
// Waits for a prompt: shells switch bracketed paste on there, and off while a program runs.
function insert(b,ms){const t=Date.now(),go=()=>{if(term.modes.bracketedPasteMode){term.scrollToBottom();paste(b)}else if(Date.now()-t>ms)post({busy:1});else setTimeout(go,50)};go()}
// last, because the app starts using the page as soon as it knows the size
new ResizeObserver(()=>fit()).observe(T);fit();
