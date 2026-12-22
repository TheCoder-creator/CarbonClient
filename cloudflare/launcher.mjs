// Run the loader in the child's own JS context. It owns the fetches and the game,
// so closing this page after launch won't interrupt a download.
export function launcher(loader) {
 const parts=loader.match(/const parts=(\[.*?\]);/)?.[1];
 const size=Number(loader.match(/const bytes=new Uint8Array\((\d+)\)/)?.[1]);
 const digest=loader.match(/digest!=='([a-f0-9]{64})'/)?.[1];
 const source=JSON.stringify(loader).replaceAll('<','\\u003c');
 return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>CarbonClient · Launcher</title>
<style>
*{box-sizing:border-box}
body{margin:0;background:#080f16;color:#f4f8f9;font:16px system-ui,sans-serif;min-height:100svh;display:grid;grid-template-rows:auto 1fr auto;isolation:isolate}
canvas{position:fixed;inset:0;width:100%;height:100%;z-index:-1;image-rendering:pixelated}
header,footer{display:flex;align-items:center;justify-content:space-between;padding:clamp(18px,4vw,42px);gap:18px}
header,footer,kbd{font:600 12px ui-monospace,monospace;letter-spacing:1.4px}
header{color:#b5ccc9}
.logo{display:flex;align-items:center;gap:12px;color:#effffb}
main{text-align:center;padding:42px 16px 64px;align-self:center}
h1{font-weight:780;font-size:clamp(38px,10vw,94px);line-height:1;letter-spacing:-.067em;margin:0 0 22px}
span{color:#64f5c5}
p{margin:0 auto 30px;line-height:1.5;color:#c4d5da;max-width:30em;text-wrap:balance}
button{background:#64f5c5;color:#07251e;border:0;border-radius:9px;box-shadow:0 4px 0 #268771;display:inline-flex;justify-content:center;align-items:center;gap:22px;padding:16px 26px;min-width:220px;font:700 16px system-ui;cursor:pointer}
button:hover{background:#92ffdc}button:active{transform:translateY(2px)}
a{display:block;width:max-content;margin:24px auto 0;font-size:14px;color:#d0e0e2;text-underline-offset:4px}
a:hover{color:#64f5c5}
footer{color:#acc0c7;letter-spacing:.4px;justify-content:center;gap:clamp(14px,3.5vw,44px);flex-wrap:wrap}
kbd{color:white;border:1px solid #3a5154;border-radius:4px;display:inline-block;text-align:center;width:24px;line-height:22px;background:#16242d;margin-right:7px}
@media(max-width:460px){header,footer{font-size:10px}p{font-size:14px}kbd{margin-right:3px}}
#download{display:flex;margin:16px auto 0;background:#132b2c;color:#80f6d2;border:1px solid #408879;box-shadow:none;font-size:15px;padding:13px 22px}
#download:hover{background:#204543}
#download:disabled{cursor:progress}
#notice{display:block;font-size:13px;color:#bfd6da;margin-top:10px}
</style>
</head>
<body>
<canvas id="scene" width="480" height="270" aria-hidden="true"></canvas>
<header><div class="logo"><svg width="29" height="32" viewBox="0 0 28 32" aria-hidden="true"><path d="M1 8L14 1l13 7-13 7z" fill="#92ffda"/><path d="M1 10l12 6.5V31L1 24z" fill="#49d9aa"/><path d="M27 10l-12 6.5V31l12-7z" fill="#21957d"/></svg>CARBONCLIENT</div>WEB EDITION</header>
<main><h1>Carbon<span>Client</span></h1>
<p id="status" role="status">Opening your game…</p>
<button type="button" id="launch"><strong>Launch game</strong><svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><path d="M3 15L15 3M3 3h12v12"/></svg></button>
<button type="button" id="download">↓ Download HTML</button>
<small id="notice" role="status">One offline file · ${(size/1048576).toFixed(1)} MiB</small>
<a href="/play">Play in this tab</a>
</main>
<footer><div><kbd>*</kbd>Settings</div><div><kbd>X</kbd>X-ray</div><div><kbd>M</kbd>Atlas</div></footer>
<script>
const launch=document.querySelector('#launch'), statusLine=document.querySelector('#status');
const download=document.getElementById('download'),notice=document.getElementById('notice');
download.onclick=async()=>{
 download.disabled=true;
 try{
  const parts=${parts}, bytes=new Uint8Array(${size});
  let offset=0;
  for(const part of parts){
   notice.textContent='Downloading file '+(parts.indexOf(part)+1)+' of '+parts.length+'…';
   const res=await fetch('/'+part);
   if(!res.ok)throw Error();
   const chunk=new Uint8Array(await res.arrayBuffer());
   bytes.set(chunk,offset);
   offset+=chunk.length;
  }
  notice.textContent='Verifying download…';
  const hash=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)),b=>b.toString(16).padStart(2,'0')).join('');
  if(offset!==bytes.length||hash!=='${digest}')throw Error();
  const a=document.createElement('a');
  const url=URL.createObjectURL(new Blob([bytes],{type:'text/html;charset=utf-8'}));
  a.href=url;
  a.download='CarbonClient-26.2.html';
  document.body.append(a);
  a.click();
  a.remove();
  setTimeout(()=>URL.revokeObjectURL(url),60000);
  notice.textContent='File verified. Check your browser downloads.';
 }catch{
  notice.textContent='Download failed. Please try again.';
 }finally{download.disabled=false}
};
let game;
function state(message,label){
 statusLine.textContent=message;
 launch.querySelector('strong').textContent=label;
}
function start(){
 if(game&&!game.closed){game.focus();return}
 game=window.open('about:blank','_blank');
 if(!game||game.closed){
  state('Your browser blocked the new tab. Click Launch game to try again.','Launch game');
  return;
 }
 try{
  const doc=game.document;
  game.opener=null;
  const html=${source};
  const base=document.createElement('base');
  base.href=new URL('/',location.href).href;
  const page=html.replace('<meta charset="utf-8">','<meta charset="utf-8">'+base.outerHTML);
  const script=doc.createElement('script');
  script.textContent='document.open();document.write('+JSON.stringify(page)+');document.close();';
  doc.head.append(script);
  state('Your game opened in a new tab. You can close this page.','Return to game');
 }catch(err){
  if(!game.closed)game.close();
  game=null;
  state('The game could not open in a new tab. Try playing in this tab.','Try again');
 }
}
launch.addEventListener('click',start);
function checkTab(){
 if(game&&game.closed){game=null;state('Ready to play again?','Launch game')}
}
window.addEventListener('focus',checkTab);
document.addEventListener('visibilitychange',checkTab);
if(location.pathname==='/download'||location.pathname==='/download/'){statusLine.textContent='Offline edition · One HTML file';download.click()}else if(window.top===window.self)start();
else state('Open CarbonClient in a new tab.','Launch game');
</script>
<script>
const scene=document.querySelector('#scene'),g=scene.getContext('2d');
let seed=225;
function rand(){seed=seed*16807%2147483647;return seed/2147483647}
function rect(x,y,w,h,c){g.fillStyle=c;g.fillRect(x,y,w,h)}
const sky=g.createLinearGradient(0,0,0,270);
sky.addColorStop(0,'#080e19');sky.addColorStop(.58,'#0b242c');sky.addColorStop(.85,'#19504b');sky.addColorStop(1,'#0a151f');
rect(0,0,480,270,sky);
for(let i=0;i<190;i++){
 const x=Math.floor(rand()*480),y=Math.floor(rand()*190);
 if(x>125&&x<355&&y>56)continue;
 rect(x,y,1,1,i%7?'#315252':'#88d1bf');
}
for(let layer=0;layer<3;layer++){
 const step=4+layer*2;
 for(let x=0;x<480;x+=step){
  const edge=Math.abs(x-240)/240;
  const y=step*Math.floor((212+layer*17-Math.pow(edge,3)*(76-layer*5)+8*Math.sin(x*.062+layer*3)+8*Math.cos(x*.12)+rand()*9)/step);
  const color=['#113637','#0e242c','#08121c'][layer];
  rect(x,y,step,270-y,color);
  rect(x,y,step,1,['#22524e','#193e3e','#11252c'][layer]);
  if(layer===1&&rand()>.6){
   const h=12+Math.floor(rand()*20);
   rect(x+2,y-h,2,h,color);
   for(let t=1;t<5;t++)rect(x+2-t,y-h+t*4,t*2+2,3,color);
  }
 }
}
const fade=g.createLinearGradient(0,218,0,270);
fade.addColorStop(0,'#070e1600');fade.addColorStop(1,'#070e16');
rect(0,218,480,52,fade);
</script>
</body></html>`;
}
