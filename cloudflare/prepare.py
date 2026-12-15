"""Prepare an immutable CarbonClient release from the split GitHub build."""
from pathlib import Path
from hashlib import sha256
import sys, json, re

def prepare(build, out, v3=None):
    page=(build/'index.html').read_text()
    files=json.loads(re.search(r'const parts=(\[.*?\]);',page)[1])
    data={f:(build/f).read_bytes() for f in files}
    digest=sha256(b''.join(data.values())).hexdigest()
    ident=digest[:16]
    if digest not in page or files!=[f'{ident}-{i}.bin' for i in range(len(files))]:
        raise ValueError('Build does not match the loader')
    out.mkdir(exist_ok=False)
    reuse={}
    if v3:
        # Only reference whole, byte-identical pieces already in the production v3 namespace.
        for f in sorted(v3.glob('a0f935bb80bd8bfe-*.bin')):
            source=f.read_bytes()
            for pos in range(0,len(source),524288):
                reuse[f'{f.name}.{pos}']=source[pos:pos+524288]
    manifest={'html':page,'files':{}}
    n=saved=0
    for file,body in data.items():
        pieces=manifest['files'][file]=[]
        start=0
        matches=sorted((body.find(block),key,len(block)) for key,block in reuse.items())
        for offset,key,length in matches+[(len(body),'',0)]:
            if offset<start:continue
            while start<offset:
                block=body[start:min(offset,start+720896)]
                name=f'{file}.{start}'
                (out/name).write_bytes(block)
                pieces.append([name,len(block)])
                start+=len(block)
                n+=1
            if length:
                pieces.append([key,length])
                start+=length
                saved+=length
        if len(pieces)>48:raise ValueError('Too many pieces')
        if body!=b''.join(reuse[k] if k in reuse else (out/k).read_bytes() for k,l in pieces):
            raise ValueError('Piece assembly failed')
    (out/'release.json').write_text(json.dumps(manifest,separators=(',',':')))
    print(json.dumps(dict(id=ident,sha256=digest,uploads=n,reused_bytes=saved)))
if __name__=='__main__':prepare(*map(Path,sys.argv[1:]))
