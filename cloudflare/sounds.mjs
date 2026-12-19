// This function runs entirely in the browser. Only explicitly matched sound data
// is read. Never evaluate scripts from a selected file or insert its HTML.
function scanSounds(){
 const $=id=>document.getElementById(id);
 const td=new TextDecoder(), enc=new TextEncoder(), MiB=1048576;
 const limit=256*MiB;
 const table=Uint32Array.from({length:256},(_,n)=>{
  for(let j=0;j<8;j++)n=(n>>>1)^((n&1)?0xedb88320:0);
  return n;
 });
 function crc(bytes){
  let c=-1;
  for(let j=0;j<bytes.length;j++)c=(c>>>8)^table[(c^bytes[j])&255];
  return (c^-1)>>>0;
 }
 function check(ok,reason='The file is truncated or damaged.'){if(!ok)throw Error(reason)}
 const ascii=(a,i,n)=>td.decode(a.subarray(i,i+n));
 const view=a=>new DataView(a.buffer,a.byteOffset,a.byteLength);
 const read=async b=>new Uint8Array(await b.arrayBuffer());
 const slice=(b,start,n)=>{check(start>=0&&start+n<=b.size);return read(b.slice(start,start+n))};
 async function inflate(blob,format,max=limit){
  const stream=blob.stream().pipeThrough(new DecompressionStream(format)).getReader();
  let size=0;const pieces=[];
  for(;;){
   const {done,value}=await stream.read();if(done)break;
   if((size+=value.length)>max){await stream.cancel();throw Error('The unpacked audio is too large. Choose sounds.epk separately.')}
   pieces.push(value);
  }
  const out=new Uint8Array(size);let p=0;
  for(const a of pieces){out.set(a,p);p+=a.length}
  return out;
 }
 // Read the directory from the end, leaving unrelated ZIP entries on disk.
 async function zip(file){
  const tail=await read(file.slice(-65577)),end=view(tail);
  let i=tail.length-22;
  for(;i>=0;i--)if(end.getUint32(i,true)===0x06054b50&&i+22+end.getUint16(i+20,true)===tail.length)break;
  check(i>=0,'The selected file has no complete ZIP directory.');
  let n=end.getUint16(i+10,true),size=end.getUint32(i+12,true),pos=end.getUint32(i+16,true);
  if(n===65535||pos===0xffffffff||size===0xffffffff){
   check(i>=20&&end.getUint32(i-20,true)===0x07064b50,'Unsupported ZIP directory.');
   const h=view(await slice(file,Number(end.getBigUint64(i-12,true)),56));
   check(h.getUint32(0,true)===0x06064b50);
   [n,size,pos]=[32,40,48].map(p=>Number(h.getBigUint64(p,true)));
  }
  check(n<=250000&&size<=64*MiB,'This archive has too many entries.');
  const dir=await slice(file,pos,size),d=view(dir);
  const rows=[];
  for(let p=0,j=0;j<n;j++){
   check(d.getUint32(p,true)===0x02014b50);
   const u=k=>d.getUint16(p+k,true),l=k=>d.getUint32(p+k,true);
   const name=ascii(dir,p+46,u(28)).replaceAll('\\','/');
   if(!name.includes('__MACOSX/')&&!name.includes('/._')&&/\.(epk|html?|ogg|zip)$|(?:^|\/)sounds\.json$/i.test(name)){
    const offset=l(42),compressed=l(20),length=l(24),method=u(10),flags=u(8),sum=l(16);
    rows.push({name,length,load:async()=>{
     check(!(flags&1),'Password-protected ZIP files cannot be read here.');
     check(method===0||method===8,'Choose a ZIP with standard compression.');
     check(length<=limit&&compressed<=limit,'This entry is too large for the browser tool.');
     const h=view(await slice(file,offset,30));check(h.getUint32(0,true)===0x04034b50);
     const start=offset+30+h.getUint16(26,true)+h.getUint16(28,true);
     const body=file.slice(start,start+compressed);
     const bytes=method===0?await read(body):await inflate(body,'deflate-raw',length);
     check(bytes.length===length&&crc(bytes)===sum,'A ZIP entry failed its checksum.');
     return bytes;
    }});
   }
   p+=46+u(28)+u(30)+u(32);
  }
  return rows;
 }
 // Eagler EPK v2 uses big-endian lengths and a CRC for each FILE.
 async function epk(a,accept){
  let p=8,d=view(a);
  function take(n){check(n>=0&&p+n<=a.length);p+=n;return a.subarray(p-n,p)}
  function int(n){const at=p;take(n);return n===1?d.getUint8(at):n===2?d.getUint16(at):d.getUint32(at)}
  const str=n=>td.decode(take(n));
  check(ascii(a,0,8)==='EAGPKG$$'&&ascii(a,a.length-8,8)===':::YEE:>','This is not a complete EPK v2 file.');
  check(str(int(1)).startsWith('ver2.'),'Unsupported EPK version.');
  take(int(1));take(int(2));take(8);
  const count=int(4),kind=str(1);
  check(count<=250000&&['0','Z','G'].includes(kind),'Unsupported EPK compression or file count.');
  a=a.subarray(p,a.length-8);
  if(kind!=='0')a=await inflate(new Blob([a]),kind==='Z'?'deflate':'gzip');
  d=view(a);p=0;
  for(let i=0;i<count;i++){
   const type=str(4),name=str(int(1)),length=int(4);
   if(type==='FILE'){
    const sum=int(4),bytes=take(length-5);
    check(int(1)===58&&crc(bytes)===sum,'An EPK entry failed its checksum.');
    accept(name,bytes);
   }else take(length);
   check(int(1)===62);
  }
  check(str(4)==='END$');
 }
 // Store OGG files without recompression so the browser resource-pack reader can stream them.
 function pack(files){
  const content=[],directory=[];let pos=0,len=0;
  for(const [name,data] of files){
   const path=enc.encode(name),local=new Uint8Array(30),central=new Uint8Array(46),l=view(local),c=view(central);
   l.setUint32(0,0x04034b50,true);l.setUint16(4,20,true);l.setUint16(12,33,true);
   l.setUint32(14,crc(data),true);l.setUint32(18,data.length,true);l.setUint32(22,data.length,true);l.setUint16(26,path.length,true);
   c.setUint32(0,0x02014b50,true);c.setUint16(4,20,true);central.set(local.subarray(4),6);c.setUint32(42,pos,true);
   content.push(local,path,data);directory.push(central,path);pos+=30+path.length+data.length;len+=46+path.length;
  }
  const end=new Uint8Array(22),e=view(end);
  e.setUint32(0,0x06054b50,true);e.setUint16(8,files.length,true);e.setUint16(10,files.length,true);
  e.setUint32(12,len,true);e.setUint32(16,pos,true);
  return new Blob([...content,...directory,end],{type:'application/zip'});
 }
 const urls=[];
 function link(blob,name,label){
  const a=document.createElement('a');a.href=URL.createObjectURL(blob);urls.push(a.href);
  a.download=name;a.textContent=label+' · '+(blob.size/MiB).toFixed(2)+' MiB';$('links').append(a);
 }
 function offer(blob,name){
  link(blob,name,'Save '+name);if(blob.size<=31*MiB)return;
  for(let i=0;i<blob.size;i+=30*MiB){
   const part=name+'.part'+String(1+i/(30*MiB)).padStart(2,'0');
   link(blob.slice(i,i+30*MiB),part,'Save '+part);
  }
 }
 async function scan(files){
  const clips=new Map(),maps=[],seen=new Set();
  let raw=null,total=0,inspected=0;
  function accept(name,bytes){
   const path=name.toLowerCase().replaceAll('\\','/');
   if(path.split('/').includes('..'))return;
   if(/(?:^|\/)sounds\.json$/.test(path)&&bytes.length<=4*MiB){
    try{const json=JSON.parse(td.decode(bytes));if(json&&typeof json==='object'&&!Array.isArray(json))maps.push(json)}catch{}
    return;
   }
   const m=path.match(/(?:^|\/)sounds\/([a-z0-9._/-]+)\.ogg$/);
   if(!m||!bytes.length||ascii(bytes,0,4)!=='OggS'||m[1].startsWith('/')||m[1].includes('..'))return;
   check((total+=bytes.length)<240*MiB&&clips.size<30000,'Select a smaller audio pack without music.');
   clips.set(m[1],bytes.slice());
  }
  async function archive(name,bytes){
   if(seen.has(name))return;
   seen.add(name);
   if(name==='sounds')raw=new Blob([bytes]);
   await epk(bytes,accept);
  }
  async function ingest(name,bytes,depth){
   if(/\.zip$/i.test(name))return walk(new Blob([bytes]),depth+1);
   if(/\.epk$/i.test(name))return archive(name.split('/').pop().toLowerCase().slice(0,-4),bytes);
   if(/\.html?$/i.test(name)){
    const html=td.decode(bytes);
    for(const m of html.matchAll(/<script\b[^>]{0,800}\bid=["']eag-inline-(sounds|assets)["'][^>]*>\s*([a-zA-Z0-9+/=\s]+)<\/script>/gi)){
     const kind=m[1].toLowerCase();if(seen.has(kind))continue;
     const b64=m[2].replace(/\s/g,'');
     const decoded=Uint8Array.fromBase64?Uint8Array.fromBase64(b64):Uint8Array.from(atob(b64),c=>c.charCodeAt(0));
     await archive(kind,decoded);
    }
   }else accept(name,bytes);
  }
  async function walk(file,depth){
   const entries=await zip(file);
   const selected=entries.filter(({name})=>/(?:^|\/)(?:assets\.epk|sounds\.epk|sounds\.json|sounds\/.*\.ogg)$/i.test(name));
   const html=entries.filter(e=>/\.html?$/i.test(e.name)&&e.length>100000).sort((a,b)=>b.length-a.length);
   const nested=entries.filter(e=>/\.zip$/i.test(e.name)&&e.length>100000&&depth<1).sort((a,b)=>b.length-a.length);
   for(const item of [...selected,...html.slice(0,4),...nested.slice(0,2)]){
    if((/\.html?$|\.zip$/i.test(item.name))&&clips.size&&maps.length)break;
    check((inspected+=item.length)<=640*MiB,'Choose just the client or its sounds.epk file.');
    await ingest(item.name,await item.load(),depth);
   }
  }
  for(const file of files){
   $('status').textContent='Checking '+file.name+'…';
   if(/\.zip$/i.test(file.name))await walk(file,0);
   else{check(file.size<=limit,'Choose a smaller file.');await ingest(file.name,await read(file),0)}
  }
  const events=Object.create(null),used=new Set();
  for(const map of maps)for(const [event,def] of Object.entries(map)){
   if(!/^[a-z0-9._-]+$/.test(event)||!Array.isArray(def?.sounds))continue;
   const sounds=[];
   for(const entry of def.sounds){
    const value=typeof entry==='string'?entry:entry?.name;
    if(typeof value!=='string'||entry?.type==='event')continue;
    const name=value.replace(/^minecraft:/,'');
    if(!clips.has(name))continue;
    used.add(name);
    const sound={name};
    for(const key of ['volume','pitch','weight','attenuation_distance'])if(Number.isFinite(entry[key])&&entry[key]>0&&entry[key]<=256)sound[key]=entry[key];
    if(entry.stream===true)sound.stream=true;
    sounds.push(sound);
   }
   if(sounds.length)events[event]={replace:true,sounds};
  }
  if(used.size){
   const json=x=>enc.encode(JSON.stringify(x));
   const out=pack([['pack.mcmeta',json({pack:{description:'Local audio for CarbonClient 26.2',min_format:88,max_format:88}})],
    ['assets/minecraft/sounds.json',json(events)],...Array.from(used,k=>['assets/minecraft/sounds/'+k+'.ogg',clips.get(k)])]);
   check(out.size<=250*MiB,'The generated pack is larger than 250 MiB.');
   link(out,'Carbon-Sounds-26.2.zip','Download sound pack');
   const count=Object.keys(events).length;
   $('status').textContent=used.size+(used.size===1?' recording matched ':' recordings matched ')+count+(count===1?' game event.':' game events.');
   $('how').hidden=false;
  }else if(!clips.size){
   $('status').textContent='No compatible recordings found.'+(maps.length?' There is a sound list but no matching audio.':'')+' Try a playable offline 26.2 HTML file with working sounds, or a sound resource pack.';
  }else{
   $('status').textContent=clips.size+(clips.size===1?' recording':' recordings')+' found. Select the matching assets.epk or sounds.json together with this file to connect them to game events.';
  }
  if(raw){offer(raw,'sounds.epk');$('tip').hidden=false}
 }
 $('files').onchange=async function(){
  if(!this.files.length)return;
  this.disabled=true;$('links').replaceChildren();urls.splice(0).forEach(x=>URL.revokeObjectURL(x));
  $('tip').hidden=$('how').hidden=true;
  try{await scan(Array.from(this.files))}catch(e){$('status').textContent='Could not read this file. '+e.message}
  finally{this.value='';this.disabled=false}
 };
}

export const soundPage=`<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>CarbonClient · Sound packs</title>
<style>
*{box-sizing:border-box}body{margin:0;background:radial-gradient(ellipse at 65% 0%,#123935,transparent 55%),#090f19;color:#f0f7f6;font:16px/1.55 system-ui,sans-serif}
main{width:min(89vw,590px);margin:clamp(26px,9vh,100px) auto}
header{display:flex;align-items:center;justify-content:space-between;margin-bottom:38px}
header a{color:white;text-decoration:none;font-size:21px;letter-spacing:-1px;font-weight:740}
header span,strong,a{color:#72f3cb}
small{font:600 11px ui-monospace,monospace;letter-spacing:1px;color:#9ddac8}
h1{margin:0 0 8px;font-size:clamp(36px,7vw,52px);letter-spacing:-.055em;line-height:1.1}
p,li{color:#b5c9cf}p{margin:14px 0 20px}
section{background:#101e28;border:1px solid #2a424b;padding:24px;border-radius:15px}
label{cursor:pointer;display:inline-block;background:#68f2c7;color:#092422;font-weight:680;border-radius:7px;padding:12px 22px}
input{opacity:0;position:absolute;width:1px;height:1px}input:focus-visible+label{outline:3px solid white;outline-offset:4px}
input:disabled+label{opacity:.5;cursor:wait}
#links a{display:block;padding:10px 0;overflow-wrap:anywhere}
#status{margin:15px 0 0;overflow-wrap:anywhere}#tip{font-size:14px}
h2{font-size:19px;margin-bottom:6px}ol{padding-left:22px}li{margin-bottom:10px}
</style></head>
<body><main><header><a href="/">Carbon<span>Client</span></a><small>26.2 / AUDIO</small></header>
<h1>Build a sound pack</h1>
<p>Select your Eaglercraft ZIP or offline HTML. This page checks it for audio and builds a pack on your device. Your files stay in your browser.</p>
<section>
<input type="file" id="files" multiple accept=".zip,.epk,.html,.htm,.json"><label for="files">Choose files</label>
<p id="status" role="status">You can also select sounds.epk and assets.epk together.</p>
<div id="links"></div>
<p hidden id="tip">The optional EPK download is a backup of the original sound archive. Only the sound pack ZIP can be imported in the game.</p>
</section>
<div id="how" hidden><h2>Use the pack</h2>
<ol><li>Download the sound pack ZIP. Leave it zipped.</li>
<li>Open <a href="/play" target="_blank" rel="noopener">CarbonClient</a> in this browser.</li>
<li>Choose <strong>Options → Resource Packs → Import Pack</strong> and select the downloaded ZIP.</li>
<li>Click the pack icon under <strong>Available</strong> to move it to <strong>Selected</strong>, then press <strong>Done</strong>.</li></ol></div>
<p><a href="/">Back to launcher</a></p>
</main><script>(${scanSounds.toString()})();</script></body></html>`;
