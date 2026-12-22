import fs from 'node:fs';
import {createHash} from 'node:crypto';
const style=`#carbon-splash{position:fixed;inset:0;z-index:2147483647;display:grid;place-items:center;pointer-events:none;background:radial-gradient(ellipse at 50% 45%,#103844 0%,#0b1a23 43%,#060b13 90%);color:#f3fafc;font:700 clamp(36px,8vw,92px)/1 system-ui;letter-spacing:-.055em}
#carbon-splash:before{content:"";position:absolute;inset:0;background:linear-gradient(90deg,#68ffd80a 1px,transparent 1px),linear-gradient(#68ffd80a 1px,transparent 1px);background-size:48px 48px;mask-image:linear-gradient(transparent,#000)}
#carbon-splash strong{position:relative;font-weight:800}
#carbon-splash span{color:#64f6c5}
#carbon-splash small{position:absolute;left:clamp(16px,3vw,40px);bottom:clamp(16px,4vh,36px);font:500 clamp(12px,1.4vw,17px) system-ui;color:#d5e9ed;letter-spacing:.02em}
#carbon-splash strong:after{content:"";position:absolute;left:15%;top:135%;width:70%;height:3px;background:linear-gradient(90deg,transparent,#36e3ed,transparent);background-size:200% 100%;animation:carbon-flow 2s linear infinite}
@keyframes carbon-flow{to{background-position:200% 0}}
@media(prefers-reduced-motion:reduce){#carbon-splash strong:after{animation:none}}`;
const splash=`<div id="carbon-splash"><strong>Carbon<span>Client</span><i style="display:block;font:600 12px system-ui;letter-spacing:.45em;text-align:center;margin-top:14px">ECLIPSE / V6</i></strong><small>Powered by Horizensearch</small></div>`;
const source=fs.readFileSync(process.argv[2]);
const start=source.lastIndexOf(Buffer.from('<body '));
if(start<0)throw Error('Missing game body');
const pos=source.indexOf(62,start)+1;
const file=Buffer.concat([source.subarray(0,pos),Buffer.from(`<style>${style}</style>${splash}<script>setTimeout(()=>document.getElementById('carbon-splash')?.remove(),3000)</script>`),source.subarray(pos)]);
if (!file.length) throw Error('Empty build');
const hash=createHash('sha256').update(file).digest('hex');
const dir='dist/';
fs.mkdirSync(dir);
const parts=[];
const size=16*1024*1024;
for(let start=0;start<file.length;start+=size){
  const name=hash.slice(0,16)+'-'+parts.length+'.bin';
  fs.writeFileSync(dir+name,file.subarray(start,start+size));
  parts.push(name);
}
fs.writeFileSync(dir+'_headers','/*\n  Cross-Origin-Opener-Policy: same-origin\n  Cross-Origin-Embedder-Policy: credentialless\n  X-Content-Type-Options: nosniff\n');
fs.writeFileSync(dir+'index.html',`<!doctype html>
<meta charset="utf-8"><title>CarbonClient v6 · 26.2</title>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>${style}
body{margin:0;background:#060b13}#status{position:absolute;top:68%;font:14px system-ui;color:#bad3da;letter-spacing:.02em;text-align:center}progress{display:none}</style>
<body>${splash.replace('</div>','<progress id="bar"></progress><p id="status">Loading client…</p></div>')}
<script>
(async()=>{
 const bar=document.querySelector('#bar'),msg=document.querySelector('#status');
 const parts=${JSON.stringify(parts)};
 const bytes=new Uint8Array(${file.length});
 let offset=0;
 bar.max=parts.length;
 for(const part of parts){
  const res=await fetch(part);
  if(!res.ok) throw Error('Missing file '+part);
  const chunk=new Uint8Array(await res.arrayBuffer());
  bytes.set(chunk,offset); offset+=chunk.length;
  msg.textContent='Loaded '+(++bar.value)+' of '+parts.length;
 }
 const digest=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)),b=>b.toString(16).padStart(2,'0')).join('');
 if(offset!==bytes.length||digest!=='${hash}') throw Error('Download failed verification');
 const html=new TextDecoder().decode(bytes);
 document.open();document.write(html);document.close();
})().catch(e=>document.querySelector('#status').textContent=e.message+'. Reload to retry.');
</script>`);
