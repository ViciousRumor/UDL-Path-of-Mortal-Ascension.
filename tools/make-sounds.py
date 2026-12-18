import numpy as np, wave, subprocess, os
SR=44100
def env(n, a=0.005, d=0.2):
    t=np.arange(n)/SR
    e=np.minimum(1,t/a)*np.exp(-t/d)
    return e
def tone(f, dur, decay, harm=((1,1),), a=0.005):
    n=int(SR*dur); t=np.arange(n)/SR
    f=np.broadcast_to(f,(n,)) if np.ndim(f) else np.full(n,f)
    ph=2*np.pi*np.cumsum(f)/SR
    s=sum(w*np.sin(k*ph) for k,w in harm)
    return s*env(n,a,decay)
def place(buf, sig, at):
    i=int(at*SR); buf[i:i+len(sig)]+=sig[:len(buf)-i]
def save(name, x, peak):
    x=x/np.max(np.abs(x))*peak
    w=wave.open(name+'.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((x*32767).astype(np.int16).tobytes()); w.close()
    subprocess.run(['ffmpeg','-y','-loglevel','error','-i',name+'.wav','-c:a','libvorbis','-q:a','4',name+'.ogg'],check=True)
    os.remove(name+'.wav')
rng=np.random.default_rng(7)
# Heartbeat: lub dub
def beat():
    n=int(SR*0.5); b=np.zeros(n)
    def thump(f0,dur):
        m=int(SR*dur); t=np.arange(m)/SR
        f=f0*(1+0.6*np.exp(-t/0.02))
        return tone(f,dur,0.06,((1,1),(2,.25)),a=0.004)
    place(b,thump(55,0.22),0.0); place(b,0.7*thump(48,0.2),0.17)
    return b
for nm,pk in (('heartbeat-soft',.30),('heartbeat',.60),('heartbeat-loud',.95)): save(nm,beat(),pk)
# Revenant: deep dissonant toll with a rising breath
n=int(SR*1.8); r=np.zeros(n)
place(r,tone(55,1.8,0.9,((1,1),(2.01,.5),(3.03,.3),(4.2,.2)),a=0.01),0)
place(r,tone(58.3,1.8,0.8,((1,.7),(2.02,.3)),a=0.01),0)
nz=rng.standard_normal(n)*np.linspace(0,1,n)**2*np.exp(-np.linspace(0,3,n))*0.15
r+=np.convolve(nz,np.ones(40)/40,'same')
save('revenant',r,.9)
# Legendary: rising chime arpeggio
n=int(SR*1.4); l=np.zeros(n)
for i,f in enumerate((523.25,659.25,783.99,1046.5)):
    place(l,tone(f,1.4-i*0.1,0.45,((1,1),(2,.35),(3,.12)),a=0.003),i*0.09)
save('legendary',l,.8)
# Rush: war drum hit
m=int(SR*0.45); t=np.arange(m)/SR
d=tone(150*np.exp(-t/0.05)+55,0.45,0.12,((1,1),(1.5,.3)),a=0.002)
d+=rng.standard_normal(m)*np.exp(-t/0.02)*0.4
save('rush',d,.9)
# Cheated death: a sharp gasp of bells
n=int(SR*1.0); c=np.zeros(n)
place(c,tone(1318.5,1.0,0.35,((1,1),(2.7,.3)),a=0.002),0)
place(c,tone(987.8,0.9,0.4,((1,1),(2.7,.3)),a=0.002),0.06)
save('cheated',c,.75)
# Hunger: a great gong
n=int(SR*2.2); gsig=tone(82.4,2.2,0.9,((1,1),(1.48,.6),(2.31,.5),(3.12,.35),(4.6,.2)),a=0.003)
save('hunger',gsig,.85)
# War horn (0.83.0): a low brass call that swells and falls
n=int(SR*2.4); t=np.arange(n)/SR
f=110*(1+0.03*np.minimum(1,t/0.4))-6*np.maximum(0,t-1.8)
h=tone(f,2.4,3.0,((1,1),(2,.7),(3,.5),(4,.3),(5,.18),(6,.1)),a=0.25)
h*=np.minimum(1,(2.4-t)/0.5)
save('horn',h,.85)
# Executioner (0.83.0): two heavy tolls for a Black List kill
n=int(SR*1.6); x=np.zeros(n)
place(x,tone(73.4,1.0,0.5,((1,1),(2.02,.5),(2.9,.35),(4.1,.2)),a=0.003),0)
place(x,tone(65.4,1.0,0.6,((1,1),(2.02,.5),(2.9,.35),(4.1,.2)),a=0.003),0.55)
save('executioner',x,.9)
