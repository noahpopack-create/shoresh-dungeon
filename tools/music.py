"""Composes the original soundtrack and sound effects (numpy only). Free to use: made for this game."""
import numpy as np,os,subprocess
from scipy.signal import lfilter,butter,sosfilt
SR=44100; R=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); O=R+"/game/audio/"
rng=np.random.default_rng(7)
f=lambda m:440*2**((m-69)/12)
def oud(m,d,v=1):
    n=int(SR*d); N=int(SR/f(m)); x=np.zeros(n); b=rng.uniform(-1,1,N); b=np.convolve(b,np.ones(5)/5,"same"); x[:min(N,n)]=b[:n]
    a=np.zeros(N+2); a[0]=1; a[N]=-.4975; a[N+1]=-.4975
    y=lfilter([1],a,x); t=np.arange(n)/SR
    y+=.25*np.sin(2*np.pi*f(m)*t)*np.exp(-t*5); return v*y*np.minimum(1,(n-np.arange(n))/800)
def ney(m,d,v=1):
    n=int(SR*d); t=np.arange(n)/SR; vib=.006*np.sin(2*np.pi*5.2*t)*np.clip(t*2-.4,0,1); ph=2*np.pi*np.cumsum(f(m)*(1+vib-.02*np.exp(-t*18)))/SR
    y=np.sin(ph)+.35*np.sin(2*ph)+.12*np.sin(3*ph); air=sosfilt(butter(2,[f(m)*.9,min(f(m)*3,18000)],"band",fs=SR,output="sos"),rng.normal(0,1,n))
    e=np.clip(t/.09,0,1)*np.clip((d-t)/.15,0,1); return v*(y*.5+air*.22)*e
def drone(m,d,v=1):
    t=np.arange(int(SR*d))/SR; y=sum(np.sin(2*np.pi*f(m)*k*t*(1+dt)+k)/k**1.5 for k in range(1,6) for dt in(-.0013,.0011)); return v*y*(.75+.25*np.sin(2*np.pi*t/d*2))*.3
def doum(v=1): t=np.arange(int(SR*.32))/SR; return v*np.sin(2*np.pi*(72*t+9*(1-np.exp(-t*30))))*np.exp(-t*12)*1.3
def tek(v=1):
    n=int(SR*.09); t=np.arange(n)/SR; return v*sosfilt(butter(2,[1800,7000],"band",fs=SR,output="sos"),rng.normal(0,1,n))*np.exp(-t*60)*1.6
def riq(v=1):
    n=int(SR*.13); t=np.arange(n)/SR; return v*sosfilt(butter(2,7000,"high",fs=SR,output="sos"),rng.normal(0,1,n))*np.exp(-t*32)*.6
def add(L,x,at,pan=0):
    i=int(at*SR)%L.shape[0]; idx=(i+np.arange(len(x)))%L.shape[0]   # wraps, so loops are seamless
    np.add.at(L[:,0],idx,x*(1-max(0,pan))); np.add.at(L[:,1],idx,x*(1+min(0,pan)))
def echo(L,d=.33,g=.33,k=4):
    o=L.copy()
    for j in range(1,k+1): o+=np.roll(L[:,::-1] if j%2 else L,int(d*j*SR),0)*g**j
    for d2,g2 in((.031,.25),(.047,.2),(.071,.17),(.113,.12)): o+=np.roll(L[:,::-1],int(d2*SR),0)*g2
    return o
def save(L,n,q=4):
    L=L/np.abs(L).max()*.82; L=np.tanh(L*1.15)/np.tanh(1.15)
    p=subprocess.Popen(["ffmpeg","-y","-loglevel","error","-f","s16le","-ar",str(SR),"-ac","2","-i","-","-c:a","libvorbis","-q:a",str(q),O+n+".ogg"],stdin=subprocess.PIPE); p.communicate((np.clip(L,-1,1)*32767).astype(np.int16).tobytes()); print(n,round(len(L)/SR,1),"s")
HIJ=[0,1,4,5,7,8,10]; NAH=[0,2,3,5,7,8,11]; HUS=[0,1,3,5,7,8,10]
def deg(sc,root,d): return root+12*(d//7)+sc[d%7]
def phrase(n,lo=0,hi=9,start=4,end=0):
    d=[start]
    for i in range(n-2): d.append(int(np.clip(d[-1]+rng.choice([-2,-1,-1,1,1,2,0]),lo,hi)))
    return d+[end]
MAQ=[(0,'D'),(1,'T'),(1.5,'r'),(2.5,'T'),(3,'D'),(3.5,'r')]; MAL=[(0,'D'),(.5,'D'),(1,'r'),(1.5,'T'),(2,'D'),(2.5,'r'),(3,'T'),(3.5,'T')]; SAI=[(0,'D'),(.75,'T'),(1,'r'),(1.5,'T'),(2,'D'),(2.5,'D'),(3,'T'),(3.5,'r')]
def track(name,bpm,root,sc,bars,rhythm,dv,lead,bass=True,busy=.5,dr=.5,sw=0):
    b=60/bpm; T=bars*4*b; L=np.zeros((int(T*SR),2)); add(L,drone(root-24,T,dr),0); add(L,drone(root-17,T,dr*.35),0)
    A=[phrase(8,0,8,rng.integers(2,6),e) for e in(1,0)]; B=[phrase(8,3,11,7,e) for e in(4,0)]; prog=[0,0,3,0,0,5,1,0]
    for bar in range(bars):
        s=bar*4*b; sec=(bar//8)%4; ph=(A if sec in(0,1,3) else B)[bar%2]
        if dv and not(sec==0 and bar%8<4 and bars>16):
            for t,k in rhythm: add(L,{'D':doum,'T':tek,'r':riq}[k](dv*rng.uniform(.8,1.05)),s+t*b,{'D':0,'T':.25,'r':-.35}[k])
            if bar%8==7: [add(L,tek(dv*.7),s+(3+i/4)*b,.2) for i in range(4)]
        if bass:
            r=deg(sc,root-24,prog[bar%8])
            for t in(0,1.5,3) if busy>.4 else(0,2): add(L,oud(r+(12 if t==3 else 0),1.3,.75),s+t*b)
        if lead=="oud" or (lead=="both" and sec%2==0):
            for i,d in enumerate(ph):
                if i and rng.random()>busy+.25: continue
                m=deg(sc,root-12 if sec!=3 else root,d); add(L,oud(m,1.8,.6),s+i*b/2+(sw*b if i%2 else 0),-.25)
                if rng.random()<busy*.35: add(L,oud(m,.6,.35),s+(i+.5)*b/2,-.1)
        if (lead in("ney",) or (lead=="both" and sec%2==1)) and bar%2==0:
            pos=0
            for d,l in zip((ph[0],ph[2],ph[4],ph[-1]),(1.5,1,1.5,3)): add(L,ney(deg(sc,root,d),l*b,.42),s+pos*b,.2); pos+=l
    save(echo(L,b*.75),name)
if __name__=="__main__":
    os.makedirs(O,exist_ok=True)
    track("m_title",66,62,HIJ,32,MAQ,.25,"ney",busy=.3,dr=.7)
    track("m_camp",76,57,NAH,32,MAQ,.3,"both",busy=.45,sw=.05)
    track("m_market",104,62,HIJ,32,MAQ,.6,"both",busy=.6)
    track("m_tunnel",72,55,HUS,32,SAI,.3,"both",busy=.3,dr=.8)
    track("m_gate",84,52,HIJ,32,SAI,.55,"both",busy=.45,dr=.9)
    track("m_battle",132,62,HIJ,32,MAL,.85,"oud",busy=.75,dr=.4)
    track("m_boss",148,57,HIJ,32,MAL,1.0,"both",busy=.85,dr=.8)
    track("m_shop",96,60,NAH,16,SAI,.45,"oud",busy=.65,dr=.2,sw=.08)
    def fx(n,*parts,T=1.0):
        L=np.zeros((int(T*SR),2)); [add(L,x[:max(0,len(L)-int(a*SR))],a) for a,x in parts]; L[-2000:]*=np.linspace(1,0,2000)[:,None]; save(L,"s_"+n,3)
    t=lambda d:np.arange(int(SR*d))/SR
    def sweep(a,b,d,v=1,sq=False): x=t(d); y=np.sin(2*np.pi*(a*x+(b-a)*x*x/(2*d))); return v*(np.sign(y)*.5 if sq else y)*np.exp(-x*3/d)
    def noise(d,lo,hi,v=1): x=t(d); return v*sosfilt(butter(2,[lo,hi],"band",fs=SR,output="sos"),rng.normal(0,1,len(x)))*np.exp(-x*5/d)
    fx("good",(0,oud(74,.5)),(.08,oud(78,.8)),T=.8); fx("crit",(0,oud(74,.5)),(.06,oud(78,.5)),(.12,oud(81,.6)),(.18,oud(86,.9)),(.18,riq(1)),T=1.1)
    fx("bad",(0,oud(50,.5)),(.1,oud(49,.8)),(0,doum(.7)),T=.8); fx("hit",(0,doum(1)),(0,noise(.18,300,4000,1.3)),T=.35)
    fx("hurt",(0,sweep(300,90,.3)),(0,noise(.25,200,1500,1.5)),T=.4); fx("shield",(0,sweep(500,900,.35,.7)),(.05,oud(69,.6)),T=.6)
    fx("fire",(0,noise(.7,300,3000,1.5)),(.05,noise(.5,900,6000,.8)),T=.8); fx("move",(0,tek(.6)),T=.12); fx("ok",(0,oud(69,.3)),(.05,tek(.5)),T=.35)
    fx("coin",(0,sweep(1500,1520,.12,.6)),(.07,sweep(2000,2020,.35,.6)),T=.45); fx("door",(0,noise(1.0,60,500,3)),(.7,doum(1.2)),T=1.3)
    fx("heal",*[(i*.09,ney(m,.5,.5)) for i,m in enumerate((69,73,76,81))],T=1.0); fx("page",(0,noise(.25,2000,9000,1)),T=.28)
    fx("win",*[(i*.14,oud(m,1.4)) for i,m in enumerate((62,66,69,74,78,81))],(.84,doum(1.2)),(.84,riq(1)),T=2.4)
    fx("lose",*[(i*.3,ney(m,.7,.6)) for i,m in enumerate((69,67,63,62))],T=2.0); fx("meow",(0,sweep(520,820,.18,.6)),(.17,sweep(820,430,.38,.8)),T=.6)
