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
<meta charset="utf-8"><title>CarbonClient v3.1 · 26.2</title>
<style>
*{box-sizing:border-box}body{margin:0;color:#e7edf4;font:16px system-ui;background:radial-gradient(ellipse at top,#173532,transparent 60%),#0b1019;display:grid;place-items:center;min-height:100vh}
main{width:min(88vw,430px)}h1{font-size:42px;letter-spacing:-2px;margin:18px 0 34px}span,b{color:#63f5c4}
b{font:600 12px monospace;letter-spacing:2px}progress{display:block;accent-color:#63f5c4;width:100%;height:10px}p{font-size:14px;color:#a9b8ca}kbd{color:#fff;background:#243141;padding:3px 6px;border-radius:4px}
</style>
<body><main><b>V3.1 &nbsp; / &nbsp; 26.2 &nbsp; / &nbsp; WEB EDITION</b>
<h1>Carbon<span>Client</span></h1>
<progress id="bar"></progress><p id="status">Loading client…</p>
<p style="margin-top:45px"><kbd>*</kbd> Settings &nbsp; <kbd>X</kbd> X-ray &nbsp; <kbd>M</kbd> Atlas</p>
<p>Use only on servers that allow these features.</p></main>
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
