"""Synthesize original mono effects for the browser asset bundle."""
import array,json,math,pathlib,random,subprocess
root=pathlib.Path('game/src/main/resources/assets/minecraft')
out=root/'sounds'/'oreview'
out.mkdir(exist_ok=True,parents=True)
rate=24000
rng=random.Random(481)
def write(name,samples):
    pcm=array.array('h',(int(30000*max(-1,min(1,x))) for x in samples))
    subprocess.run(['ffmpeg','-loglevel','error','-y','-f','s16le','-ar',str(rate),'-ac','1','-i','pipe:0','-c:a','libvorbis','-q:a','4',str(out/(name+'.ogg'))],input=pcm.tobytes(),check=True)

def effect(duration,freq,noise,cut,slide,bursts):
    low=phase=0
    for i in range(int(duration*rate)):
        t=i/rate
        u=t/duration
        phase+=math.tau*freq*(1+slide*u)/rate
        low+=cut*(rng.uniform(-1,1)-low)
        env=min(1,t*800)*math.exp(-4*(u*bursts%1))*(1-u)**0.6
        yield env*((1-noise)*(.64*math.sin(phase)+.22*math.sin(phase*2.01))+noise*low*1.8)
for name,params in {
 'click':(.08,850,.16,.5,-.65,1),'foot':(.16,108,.87,.17,-.5,2),
 'stone':(.12,300,.62,.65,-.7,1),'crack':(.32,172,.91,.52,-.3,4),
 'wood':(.18,202,.32,.24,-.35,1),'rustle':(.25,85,.98,.29,-.2,3),
 'pickup':(.29,665,.01,.1,.8,2),'bell':(.85,988,.01,.1,.01,1),
 'glass':(.48,1860,.34,.75,-.45,5),'hurt':(.33,190,.36,.25,-.72,2),
 'thump':(.36,87,.34,.19,-.64,1),'boom':(1.6,65,.86,.12,-.67,2),
 'bubble':(.32,220,.11,.14,1.8,3),'splash':(.6,250,.94,.36,.6,2),
 'flame':(.77,210,.98,.39,-.4,8),'door':(.42,136,.42,.13,.65,2),
 'chirp':(.36,480,.09,.25,.68,2),'growl':(.65,79,.3,.06,-.37,4),
 'swish':(.2,140,.97,.11,.25,1),'eat':(.28,158,.85,.58,-.1,3),
 'wind':(3,78,.92,.032,.1,1)
}.items():write(name,effect(*params))

# A short original arpeggio over sustained open fifths.
song=[0.]*(rate*26)
for bar,base in enumerate([146.83,110,130.81,98,146.83,164.81,110,146.83]):
    for offset,mult,amp in [(0,1,.12),(.12,1.5,.09),(.62,3,.08),(1.38,2.25,.07),(2.1,2,.09)]:
        start=int((bar*3+offset)*rate)
        for i in range(min(rate*3,len(song)-start)):
            t=i/rate
            song[start+i]+=amp*min(1,t*10)*math.exp(-1.5*t)*math.sin(math.tau*base*mult*t)*min(1,(len(song)-start-i)/rate)
write('theme',song)
mapping=[
 ('music','theme'),('ui.','click'),('levelup','bell'),('experience_orb pickup','pickup'),
 ('glass crystal amethyst','glass'),('explode explosion thunder','boom'),('lava bubble','bubble'),
 ('water swim splash rain','splash'),('fire campfire','flame'),('door gate chest','door'),
 ('eat drink','eat'),('hurt damage death','hurt'),('attack shoot throw','swish'),
 ('step walk','foot'),('grass sand gravel leaves wool snow','rustle'),('wood bamboo','wood'),
 ('break destroy','crack'),('place hit stone deepslate netherrack','stone'),('fall land','thump'),
 ('ambient weather','wind'),('bird parrot chicken cat bat','chirp'),('entity.','growl')]
path=root/'sounds.json'
events=json.loads(path.read_text())
for event,entry in events.items():
    if not entry.get('sounds'):continue
    name=next((n for keys,n in mapping if any(k in event for k in keys.split())),'click')
    entry['sounds']=[dict(name='oreview/'+name,stream=name=='theme',volume=.65)]
path.write_text(json.dumps(events,separators=(',',':')))
