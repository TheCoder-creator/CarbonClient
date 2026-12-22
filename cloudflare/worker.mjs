import {soundPage} from './sounds.mjs';
import {launcher} from './launcher.mjs';
const files={"48d90da18ac52834-0.bin":"5f62f780e22b259daec5024ce79437626fcb7fa0cc94e2062cb7dc53b0225574","48d90da18ac52834-1.bin":"b7a49a4d206273aa5547a6d555825d901c56ab717fb6d9f9f489e1d95c7d042f","48d90da18ac52834-2.bin":"e30a36991fb9f9dfd2c8e59181e026285c1b8e676dbcae52824ff7007d663ef4","48d90da18ac52834-3.bin":"faedb8c2a7463460fbd3cb5a7c828c9c86556b008390b2a8a0c2b5107df7e0de","fb9a13de58bb11d8-0.bin":"1c0b83760a904644f75cdeccd0030846085c57030218f775cac443e60bac42f2","fb9a13de58bb11d8-1.bin":"1522415ed05da11f6710bfcc3febe275079b9f1586c8abca60540ea4e41c97b1","fb9a13de58bb11d8-2.bin":"c2cda50f7ef132a516290761d4e1ab268d433972a3cad2f38d3a4fa09a583253","fb9a13de58bb11d8-3.bin":"bbe4c74fc1a294c1e15988c9505c572dec4f4d70532b16c425c849ef50a7b96e","e1d1c0abcb95e38e-0.bin":"601171efe87213b329f20bf7a54ecff77616d49b0a78b9f4660b0519c245647a","e1d1c0abcb95e38e-1.bin":"ecd2b8988fce77bbe22184bc591618f6490ac062ac18638e1eba05d39fe796f3","e1d1c0abcb95e38e-2.bin":"dd09297d21871a1f5b7910fbd7d11125e9a461f07b439af6a19b45e6bdf58a93","e1d1c0abcb95e38e-3.bin":"ff08b992b670241296af2e272f0960e8331e77c96ca8b379e4ba9e5f47913db9","3c24d5562a0490f0-0.bin":"72e7e09ce8a4f151c5f81385979c0f7a90bdb760e314cc65f1994191c62e2c4d","3c24d5562a0490f0-1.bin":"a3aaaea8b0a770427103aacea7b5455e4874faf686ccb82cb815179925864c53","3c24d5562a0490f0-2.bin":"03314683dce8a76855d44f3e0d61fd33f368dedee2d06d02e37916f775b25db0","3c24d5562a0490f0-3.bin":"e08f8afc5356b7b0c96cbf52380d7d5528d0fcea0211d820f977f112c46cd701"};
const html="<!doctype html>\n<meta charset=\"utf-8\"><title>CarbonClient v3 · 26.2</title>\n<style>\n*{box-sizing:border-box}body{margin:0;color:#e7edf4;font:16px system-ui;background:radial-gradient(ellipse at top,#173532,transparent 60%),#0b1019;display:grid;place-items:center;min-height:100vh}\nmain{width:min(88vw,430px)}h1{font-size:42px;letter-spacing:-2px;margin:18px 0 34px}span,b{color:#63f5c4}\nb{font:600 12px monospace;letter-spacing:2px}progress{display:block;accent-color:#63f5c4;width:100%;height:10px}p{font-size:14px;color:#a9b8ca}kbd{color:#fff;background:#243141;padding:3px 6px;border-radius:4px}\n</style>\n<body><main><b>V3 &nbsp; / &nbsp; 26.2 &nbsp; / &nbsp; WEB EDITION</b>\n<h1>Carbon<span>Client</span></h1>\n<progress id=\"bar\"></progress><p id=\"status\">Loading client…</p>\n<p style=\"margin-top:45px\"><kbd>*</kbd> Settings &nbsp; <kbd>X</kbd> X-ray &nbsp; <kbd>M</kbd> Atlas</p>\n<p>Use only on servers that allow these features.</p></main>\n<script>\n(async()=>{\n const bar=document.querySelector('#bar'),msg=document.querySelector('#status');\n const parts=[\"a0f935bb80bd8bfe-0.bin\",\"a0f935bb80bd8bfe-1.bin\",\"a0f935bb80bd8bfe-2.bin\",\"a0f935bb80bd8bfe-3.bin\"];\n const bytes=new Uint8Array(55396288);\n let offset=0;\n bar.max=parts.length;\n for(const part of parts){\n  const res=await fetch(part);\n  if(!res.ok) throw Error('Missing file '+part);\n  const chunk=new Uint8Array(await res.arrayBuffer());\n  bytes.set(chunk,offset); offset+=chunk.length;\n  msg.textContent='Loaded '+(++bar.value)+' of '+parts.length;\n }\n const digest=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)),b=>b.toString(16).padStart(2,'0')).join('');\n if(offset!==bytes.length||digest!=='a0f935bb80bd8bfe6454c37c5d0ed8e315de4f001d4c3cab9901027e20783d84') throw Error('Download failed verification');\n const html=new TextDecoder().decode(bytes);\n document.open();document.write(html);document.close();\n})().catch(e=>document.querySelector('#status').textContent=e.message+'. Reload to retry.');\n</script>";
const sizes={"ba0fabb5756219d9-0.bin":16777216,"ba0fabb5756219d9-1.bin":16777216,"ba0fabb5756219d9-2.bin":16777216,"ba0fabb5756219d9-3.bin":5033184,"a0f935bb80bd8bfe-0.bin":16777216,"a0f935bb80bd8bfe-1.bin":16777216,"a0f935bb80bd8bfe-2.bin":16777216,"a0f935bb80bd8bfe-3.bin":5064640};
async function assemble(kv,key){
 const size=sizes[key], step=524288;
 const pieces=await Promise.all(Array.from({length:Math.ceil(size/step)},(_,i)=>kv.get(key+'.'+(i*step),{type:'arrayBuffer',cacheTtl:86400})));
 if(pieces.some((p,i)=>!p||p.byteLength!==Math.min(step,size-i*step)))return null;
 return new Blob(pieces);
}
// The current release ID is the only mutable key. A missing release falls back to v3.
async function release(kv,id){
 if(!id||!/^[0-9a-f]{16}$/.test(id))return null;
 return kv.get('carbon:release:'+id,{type:'json',cacheTtl:86400});
}
async function homepage(kv){
 try {
  const id=await kv.get('carbon:current');
  const build=await release(kv,id);
  if(build?.html?.includes(id+'-0.bin'))return build.html;
 }catch{ /* Keep the known-good loader during an incomplete switch. */ }
 return html;
}
async function readFile(kv,key,build){
 const parts=build?.files?.[key];
 if(!parts?.length||parts.length>48)return null;
 const data=await Promise.all(parts.map(([k])=>kv.get(k,{type:'arrayBuffer',cacheTtl:86400})));
 if(data.some((p,i)=>!p||p.byteLength!==parts[i][1]))return null;
 return new Blob(data);
}
export default {async fetch(req,env,ctx){
 if(!['GET','HEAD'].includes(req.method))return new Response(null,{status:405});
 const key=new URL(req.url).pathname.slice(1);
 const headers={"Cross-Origin-Opener-Policy":"same-origin","Cross-Origin-Embedder-Policy":"credentialless","X-Content-Type-Options":"nosniff"};
 if(key==='sounds')return new Response(soundPage,{headers:{...headers,
  "Content-Type":"text/html; charset=utf-8","Cache-Control":"no-cache",
  "Content-Security-Policy":"default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'"
 }});
 if(!key||key==='index.html'||key==='play'||key==='download'||key==='download/'){
  const loader=await homepage(env.GAME);
  return new Response(key==='play'?loader:launcher(loader),{headers:{...headers,"Content-Type":"text/html; charset=utf-8","Cache-Control":"no-cache"}});
 }
 const legacy=Object.hasOwn(files,key)||Object.hasOwn(sizes,key);
 if(!legacy&&!/^[0-9a-f]{16}-[0-9]{1,2}\.bin$/.test(key))return new Response(null,{status:404});
 const cacheKey=new Request(new URL('/'+key,req.url));
 let hit=await caches.default.match(cacheKey);
 if(hit)return hit;
 const build=legacy?null:await release(env.GAME,key.slice(0,16));
 if(!legacy&&!build?.files?.[key])return new Response(null,{status:404});
 const data=!legacy?await readFile(env.GAME,key,build):Object.hasOwn(sizes,key)? await assemble(env.GAME,key):await env.GAME.get(key,"stream");
 if(!data)return new Response('Retry shortly',{status:503});
 const res=new Response(data,{headers:{...headers,"Content-Type":"application/octet-stream","Cache-Control":"public,max-age=31536000,immutable"}});
 ctx.waitUntil(caches.default.put(cacheKey,res.clone()));return res;
}}
