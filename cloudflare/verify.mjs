// node cloudflare/verify.mjs <unpacked github artifact> <prepared release> <v3 backup>
import worker from './worker.mjs';
import {launcher} from './launcher.mjs';
import fs from 'node:fs';
import assert from 'node:assert/strict';
const [build,release,backup]=process.argv.slice(2);
const read=(dir,k)=>fs.readFileSync(dir+'/'+k);
const raw=read(release,'release.json');
const manifest=JSON.parse(raw);
const prefix=Object.keys(manifest.files)[0].slice(0,16);
let active=null,omit=null;
const env={GAME:{get:async(k,opt)=>{
 if(k==='carbon:current')return active;
 if(k==='carbon:release:'+prefix)return opt.type==='json'?JSON.parse(raw):raw.toString();
 if(k.startsWith('carbon:release:')||k===omit)return null;
 if(k.startsWith('a0f935bb80bd8bfe-')){
   const [file,off]=k.split(/\.(?=\d+$)/);
   return read(backup,file).subarray(+off,+off+524288);
 }
 return read(release,k);
}}};
globalThis.caches={default:{match:async()=>null,put:async()=>{}}};
const request=(name,method='GET')=>worker.fetch(new Request('https://example.org/'+name,{method}),env,{waitUntil(){}});
async function same(name,dir){
 const res=await request(name);
 assert.equal(res.status,200);
 if(!name||name==='index.html'){
  const actual=await res.text();
  assert.equal(actual,launcher(read(dir,'index.html').toString()));
  assert.ok(actual.includes("window.open('about:blank'"));
  assert.ok(!actual.includes('<iframe'));
  return;
 }
 assert.deepEqual(Buffer.from(await res.arrayBuffer()),read(dir,name==='play'?'index.html':name));
}
const soundTool=await request('sounds');
assert.equal(soundTool.status,200);
assert.match(soundTool.headers.get('Content-Security-Policy'),/default-src 'none'/);
assert.match(await soundTool.text(),/Build a sound pack/);
assert.equal((await request('sounds','POST')).status,405);
await same('',backup);
await same('a0f935bb80bd8bfe-0.bin',backup);
active='ffffffffffffffff';await same('',backup);
for(const name of Object.keys(manifest.files))await same(name,build);
active=prefix;await same('',build);await same('index.html',build);await same('play',build);
assert.equal((await request('missing')).status,404);
assert.equal((await request('','PUT')).status,405);
const [first]=Object.keys(manifest.files);
omit=manifest.files[first][0][0];
assert.equal((await request(first)).status,503);
active=null; await same('',backup);await same('play',backup);
console.log('Fallback, files, activation, method limits, missing piece and rollback passed');
