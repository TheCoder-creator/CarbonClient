import fs from 'node:fs';
import {createHash} from 'node:crypto';
const file=fs.readFileSync(process.argv[2]);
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
<meta charset="utf-8"><title>Ancient Debris · 26.2</title>
<body style="background:#170f1e;color:#fff;font:18px system-ui;text-align:center;padding-top:25vh">
<h1>Ancient Debris</h1><p>Press X in the Nether on servers that allow it or in single-player to toggle markers.</p>
<progress id="bar"></progress><p id="status">Loading 26.2…</p>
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
