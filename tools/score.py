"""The soundtrack: one theme ("The Lamp") arranged for each place. Written as notes, played by FluidSynth with the FluidR3 sound set (MIT licence).
Needs: apt install fluidsynth fluid-soundfont-gm ffmpeg; pip install mido. Run from the project folder: python3 tools/score.py [name ...]"""
import mido,random,subprocess,sys,os,re
SF="/usr/share/sounds/sf2/FluidR3_GM.sf2"; O=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+"/game/audio/"; TPB=480
STEP=dict(C=0,D=2,E=4,F=5,G=7,A=9,B=11)
def n(s): m=re.match(r"([A-G])([#b]?)(\d)",s); return 12*(int(m[3])+1)+STEP[m[1]]+{"#":1,"b":-1,"":0}[m[2]]
def mel(t,tr=0):
    """'D4:1.5 E4:.5 r:1' -> [(note,beats)]"""
    o=[]
    for w in t.replace("|"," ").split(): a,d=w.split(":"); o.append((None if a=="r" else n(a)+tr,float(d)))
    return o
GTR,DUL,FLU,SHA,CLA,VLN,VLC,BAS,TRE,PIZ,HRP,STR,CHO,OOH,OBO,BRS,TIM,MBX,VIB,HRN=24,15,73,77,71,40,42,43,44,45,46,48,52,53,68,61,47,10,11,60
CH=dict(Dm="D3 A3 D4 F4",Gm="G2 D3 G3 Bb3",A="A2 E3 A3 C#4",Bb="Bb2 F3 Bb3 D4",F="F2 C3 F3 A3",C="C3 G3 C4 E4",Eb="Eb3 G3 Bb3 Eb4",D="D3 A3 D4 F#4",Cm="C3 G3 C4 Eb4",Am="A2 E3 A3 C4",Bbm="Bb2 F3 Bb3 Db4")
class Song:
    def __init__(s,bpm,bars,sig=4): s.bpm,s.bars,s.sig=bpm,bars,sig; s.ev=[]; s.ch={}; s.r=random.Random(bpm*bars)
    def inst(s,prog,vol=90,pan=64,rev=60):
        c=len(s.ch); c+= c>=9; s.ch[c]=(prog,vol,pan,rev); return c
    def note(s,c,m,at,d,v=80,hum=.012):
        at=max(0,at+s.r.gauss(0,hum)); s.ev.append((at,c,int(m),max(.05,d),max(8,min(125,int(v+s.r.gauss(0,4))))))
    def play(s,c,m,bar,v=80,leg=.96,tr=0,grace=0.,trem=0):
        at=bar*s.sig
        for k,(p,d) in enumerate(m):
            if p is not None:
                g=s.r.random()<grace and d>=1
                if g: s.note(c,p+tr+(1 if (p+tr)%12 in(9,4,2) else 2),at,.10,v*.7,0); s.note(c,p+tr,at+.11,d*leg-.11,v)
                elif trem and d>=1.5:
                    i=0.
                    while i<d*leg: s.note(c,p+tr,at+i,.16,v*(.62+.38*(i/d)),.004); i+=trem
                else: s.note(c,p+tr,at,d*leg,v*(1.08 if at%s.sig<.01 else 1))
            at+=d
        return at
    def chords(s,c,prog,bar,style="arp",v=58,up=0):
        for i,nm in enumerate(prog):
            q=[n(x)+up for x in CH[nm].split()]; b=(bar+i)*s.sig
            if style=="arp":
                pat=[0,1,2,3,2,1,2,1] if s.sig==4 else [0,2,3,2,3,2]
                for k,j in enumerate(pat): s.note(c,q[j],b+k*.5,1.4,v*(1.12 if k==0 else .9))
            elif style=="pad": [s.note(c,x,b,s.sig*1.02,v,.02) for x in q[1:]]
            elif style=="strum":
                for a,w in((0,1),(1.5,.8),(2,.7),(3,.85),(3.5,.6)): [s.note(c,x,b+a+z*.018,.45,v*w,.004) for z,x in enumerate(q)]
            elif style=="bass": s.note(c,q[0]-12*(q[0]>50),b,1.4,v); s.note(c,q[1]-12*(q[1]>50),b+(2 if s.sig==4 else 1.5),1.2,v*.8)
            elif style=="ost":
                for k in range(8): s.note(c,q[[0,2,1,2,3,2,1,2][k]],b+k*.5,.42,v*(1.2 if k%4==0 else .9),.005)
            elif style=="drive":
                for k in range(8): s.note(c,q[0]-12*(q[0]>50)+(12 if k in(3,6) else 0),b+k*.5,.40,v*(1.2 if k in(0,3,6) else .85),.005)
            elif style=="hold": s.note(c,q[0]-12*(q[0]>48),b,s.sig*1.02,v,.02)
    def drums(s,bar,bars,pat,v=1.0,fill=True):
        """D doum, T tek, t soft tek, r tambourine, B big drum, s shaker, one char per eighth (or 16ths if 16 long)"""
        K=dict(D=(64,96),T=(62,88),t=(60,48),r=(54,46),s=(70,44),d=(64,62),c=(39,60))
        for b in range(bars):
            for row in pat:
                st=s.sig/len(row)
                for k,x in enumerate(row):
                    if x in K: s.ev.append(((bar+b)*s.sig+k*st+abs(s.r.gauss(0,.006)),9,K[x][0],.2,int(K[x][1]*v*s.r.uniform(.88,1.06))))
            if fill and b%8==7: [s.ev.append(((bar+b)*s.sig+s.sig-1+k*.25,9,62 if k%2 else 60,.1,int((56+k*9)*v))) for k in range(4)]
    def save(s,name,gain=.55,q=5):
        """played twice; the second time round is kept, so the loop joins with its own echo"""
        T=s.bars*s.sig; mf=mido.MidiFile(ticks_per_beat=TPB); tr=mido.MidiTrack(); mf.tracks.append(tr); L=[(0,-1,mido.MetaMessage("set_tempo",tempo=mido.bpm2tempo(s.bpm)))]
        for c,(p,v,pan,rev) in s.ch.items(): L+=[(0,0,mido.Message("program_change",channel=c,program=p)),(0,0,mido.Message("control_change",channel=c,control=7,value=v)),(0,0,mido.Message("control_change",channel=c,control=10,value=pan)),(0,0,mido.Message("control_change",channel=c,control=91,value=rev))]
        L.append((0,0,mido.Message("control_change",channel=9,control=91,value=48)))
        for lap in range(3):
            for at,c,m,d,v in s.ev:
                if lap==2 and at>8: continue
                a=int((at+lap*T)*TPB); L.append((a,2,mido.Message("note_on",channel=c,note=m,velocity=v))); L.append((a+int(d*TPB),1,mido.Message("note_off",channel=c,note=m)))
        L.sort(key=lambda x:(x[0],x[1])); now=0
        for a,_,m in L: tr.append(m.copy(time=a-now)); now=a
        mf.save("/tmp/%s.mid"%name); subprocess.run(["fluidsynth","-ni","-g",str(gain),"-r","44100","-o","synth.reverb.room-size=0.72","-o","synth.reverb.damp=0.35","-o","synth.reverb.width=0.9","-o","synth.reverb.level=0.75","-o","synth.chorus.active=0","-F","/tmp/%s.wav"%name,SF,"/tmp/%s.mid"%name],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        sec=T*60/s.bpm; subprocess.run(["ffmpeg","-y","-loglevel","error","-i","/tmp/%s.wav"%name,"-af","atrim=start=%f:end=%f,asetpts=PTS-STARTPTS,highpass=f=32,volume=-1dB"%(sec,2*sec),"/tmp/%s_l.wav"%name],check=True)
        import numpy as np; from scipy.io import wavfile
        sr,a=wavfile.read("/tmp/%s_l.wav"%name); a=a.astype(float); rms=np.sqrt((a**2).mean()); a*=3000/rms; pk=np.abs(a).max(); a=np.tanh(a/26000)*26000 if pk>26000 else a; wavfile.write("/tmp/%s_n.wav"%name,sr,a.astype(np.int16))
        subprocess.run(["ffmpeg","-y","-loglevel","error","-i","/tmp/%s_n.wav"%name,"-c:a","libvorbis","-q:a",str(q),O+"m_%s.ogg"%name],check=True); print(name,round(sec,1),"s")
# ---------------------------------------------------------------- the theme
A1="D4:1.5 E4:.5 F4:1 A4:1 | Bb4:1.5 A4:.5 G4:1 F4:1 | G4:1.5 F4:.5 E4:1 C#4:1 | D4:3 r:1"
A2="D4:1.5 E4:.5 F4:1 A4:1 | C5:1.5 Bb4:.5 A4:1 G4:1 | F4:1 E4:.5 F4:.5 E4:1 C#4:1 | D4:3 r:1"
B1="A4:1 D5:1.5 C5:.5 Bb4:1 | A4:3 r:1 | G4:1 C5:1.5 Bb4:.5 A4:1 | F4:3 r:1"
B2="Bb4:1 A4:.5 G4:.5 A4:1 F4:1 | G4:1 F4:.5 E4:.5 F4:1 D4:1 | E4:1.5 F4:.5 E4:1 C#4:1 | D4:3 r:1"
cA1="Dm Gm A Dm".split(); cA2="Dm F A Dm".split(); cB1="Bb F C F".split(); cB2="Bb Gm A Dm".split()
def title():
    s=Song(72,32); g=s.inst(GTR,96,50); h=s.inst(HRP,70,80); f=s.inst(FLU,84,72,80); st=s.inst(STR,62,64,80); c=s.inst(VLC,86,44,70); o=s.inst(OOH,52,64,90); b=s.inst(BAS,70,60)
    P=cA1+cA2+cB1+cB2+cA1+cA2+cB1+cB2
    s.chords(g,P[:16],0,"arp",56); s.chords(h,P[16:],16,"arp",54,12); s.chords(g,P[16:],16,"bass",60); s.chords(st,P[4:],4,"pad",44); s.chords(b,P[8:],8,"hold",56); s.chords(o,P[16:],16,"pad",42)
    s.play(f,mel(A1),0,74,grace=.3); s.play(f,mel(A2),4,78,grace=.3); s.play(c,mel(B1),8,84,tr=-12); s.play(c,mel(B2),12,84,tr=-12); s.play(f,mel(A1),16,82,tr=12); s.play(c,mel(A2),20,82,tr=-12); s.play(f,mel(A2),20,74,tr=0); s.play(f,mel(B1),24,86); s.play(c,mel(B1),24,70,tr=-12); s.play(f,mel(B2),28,78)
    s.save("title")
def camp():   # the street at night: warm, unhurried
    s=Song(80,40); g=s.inst(GTR,98,54); d=s.inst(DUL,66,82,70); cl=s.inst(CLA,80,46,70); f=s.inst(SHA,66,78,85); b=s.inst(PIZ,82,60); st=s.inst(STR,50,64,80)
    P=cA1+cA2+cB1+cB2+cA1+cA2+cB1+cB2+["Dm","Gm","Dm","A","Dm","Gm","A","Dm"]
    s.chords(g,P,0,"arp",54); s.chords(b,P[4:32],4,"bass",66); s.chords(st,P[8:],8,"pad",40)
    s.drums(8,24,["D..tT.d.","s.s.s.s."],.52); s.play(g,mel(A1),0,86,grace=.4,tr=0); s.play(g,mel(A2),4,88,grace=.4); s.play(cl,mel(B1),8,76,grace=.3); s.play(cl,mel(B2),12,76,grace=.3)
    s.play(d,mel(A1),16,72,tr=12,trem=.25); s.play(d,mel(A2),20,72,tr=12,trem=.25); s.play(cl,mel(B1),24,80,grace=.3); s.play(f,mel(B2),28,74,tr=12)
    s.play(f,mel("A5:3 G5:1 | F5:2 E5:1 D5:1 | F5:3 E5:1 | C#5:4 | D5:2 F5:2 | G5:1.5 F5:.5 E5:1 D5:1 | E5:2 C#5:2 | D5:4"),32,66); s.save("camp")
def market():   # a dance in Hijaz
    s=Song(108,40); g=s.inst(GTR,92,50); cl=s.inst(CLA,92,70); d=s.inst(DUL,78,84); v=s.inst(VLN,74,40); b=s.inst(PIZ,96,60)
    X="A4:.5 Bb4:.5 A4:.5 G4:.5 F#4:1 A4:1 | G4:.5 A4:.5 G4:.5 F#4:.5 Eb4:1 G4:1 | F#4:.5 G4:.5 F#4:.5 Eb4:.5 D4:.5 Eb4:.5 F#4:.5 G4:.5 | A4:2 r:2"
    Y="A4:.5 Bb4:.5 A4:.5 G4:.5 F#4:1 A4:1 | G4:.5 A4:.5 G4:.5 F#4:.5 Eb4:1 G4:1 | F#4:.5 Eb4:.5 F#4:.5 G4:.5 F#4:.5 Eb4:.5 D4:.5 C4:.5 | D4:2 r:2"
    Z="D5:1.5 C5:.5 Bb4:1 A4:1 | Bb4:.5 C5:.5 Bb4:.5 A4:.5 G4:2 | C5:1.5 Bb4:.5 A4:1 G4:1 | A4:.5 Bb4:.5 A4:.5 G4:.5 F#4:2"
    W="G4:.5 A4:.5 Bb4:.5 C5:.5 D5:1 Bb4:1 | A4:.5 Bb4:.5 A4:.5 G4:.5 F#4:1 D4:1 | Eb4:.5 F#4:.5 G4:.5 F#4:.5 Eb4:.5 F#4:.5 Eb4:.5 C4:.5 | D4:3 r:1"
    P=["D","Cm","D","D","D","Cm","Cm","D"]; Q=["Gm","Gm","Cm","D","Gm","D","Cm","D"]
    for k,bar in enumerate((0,8,16,24,32)):
        pr=Q if k in(2,) else P; s.chords(g,pr,bar,"strum",58); s.chords(b,pr,bar,"bass",84); s.drums(bar,8,["DT.TD.T.","r.rrr.rr"] if k else ["D..TD.T."],.8)
    s.play(g,mel(X),0,96,grace=.3); s.play(g,mel(Y),4,96); s.play(cl,mel(X),8,88,grace=.5); s.play(cl,mel(Y),12,88,grace=.5); s.play(cl,mel(Z),16,92,grace=.4); s.play(cl,mel(W),20,92); s.play(v,mel(Z),16,58,tr=-12); s.play(v,mel(W),20,58,tr=-12)
    s.play(d,mel(X),24,84,tr=12); s.play(d,mel(Y),28,84,tr=12); s.play(v,mel(X),32,84); s.play(cl,mel(X),32,80,tr=12); s.play(v,mel(Y),36,84); s.play(cl,mel(Y),36,80,tr=12); s.save("market")
def shop():
    s=Song(96,32,3); g=s.inst(GTR,90,50); d=s.inst(DUL,80,80); cl=s.inst(CLA,76,44); b=s.inst(PIZ,80,62)
    P="Dm Dm Gm A Dm Gm A Dm F C Bb A Dm Gm A Dm".split()*2; s.chords(g,P,0,"arp",52); s.chords(b,P,0,"bass",64); s.drums(8,24,["D.tTt.","s.s.s."],.45)
    T="A4:1 D5:1.5 C5:.5 | Bb4:1 A4:1 F4:1 | G4:1 Bb4:1.5 A4:.5 | E4:3 | F4:1 A4:1.5 G4:.5 | F4:1 E4:1 D4:1 | E4:1 F4:.5 E4:.5 C#4:1 | D4:3 | A4:1 C5:1.5 A4:.5 | G4:1 E4:2 | F4:1 Bb4:1.5 A4:.5 | A4:3 | D5:1 A4:1.5 F4:.5 | G4:1 Bb4:1 D5:1 | C#5:1 E4:.5 F4:.5 E4:1 | D4:3"
    s.play(d,mel(T),0,82,grace=.3); s.play(cl,mel(T),16,82,grace=.4); s.play(d,mel(T),16,50,tr=12); s.save("shop")
def tunnel():
    s=Song(66,32); h=s.inst(HRP,76,44,95); f=s.inst(SHA,78,80,100); o=s.inst(OOH,60,64,100); c=s.inst(VLC,82,54,85); m=s.inst(VIB,50,90,100); b=s.inst(BAS,78,60,80)
    P="Dm Dm Bb Bb Gm Gm A A Dm Dm Eb Eb Gm A Dm Dm".split()*2; s.chords(b,P,0,"hold",60); s.chords(o,P[8:],8,"pad",42)
    for i,ch in enumerate(P):
        q=[n(x) for x in CH[ch].split()]
        for k,j in ((0,0),(1,2),(2.5,3),(3,1)): s.note(h,q[j]+12,i*4+k,2.5,50)
        if i%2: s.note(m,q[(i//2)%4]+24,i*4+1.5,3,34); 
    s.play(f,mel("A4:3 Bb4:.5 A4:.5 | F4:4 | G4:2 F4:1 D4:1 | F4:4"),4,70); s.play(c,mel(A1),8,82,tr=-12); s.play(f,mel(A2),16,72); s.play(c,mel(B1),20,80,tr=-12); s.play(f,mel(B2),24,74); s.drums(16,16,["D.......","....t..."],.5,False); s.save("tunnel")
def gate():   # something is watching: the theme, slowed and bent
    s=Song(60,32); o=s.inst(CHO,66,64,105); t=s.inst(TRE,58,40,90); c=s.inst(VLC,92,56,90); f=s.inst(SHA,70,84,110); b=s.inst(BAS,90,60,80); v=s.inst(VIB,46,30,110); ti=s.inst(TIM,84,64,90)
    P="Dm Dm Eb Dm Dm Eb A Dm Gm Gm Eb D Bbm A Dm Dm".split()*2; s.chords(b,P,0,"hold",66); s.chords(o,P[4:],4,"pad",44); s.chords(t,P[12:],12,"pad",38)
    s.play(c,mel("D4:3 Eb4:1 | F4:2 Eb4:2 | G4:3 F4:1 | D4:4 | D4:2 F4:1 A4:1 | Bb4:2 G4:2 | A4:1.5 G4:.5 E4:1 C#4:1 | D4:4"),4,82,tr=-12); s.play(f,mel("D5:3 C5:1 | Bb4:4 | A4:1 Bb4:1 G4:2 | F#4:4"),12,62); s.play(c,mel("F4:2 Db4:2 | E4:2 C#4:2 | D4:4"),16,76,tr=-12)
    s.play(f,mel(A1),20,60,tr=12); s.play(c,mel("D4:3 Eb4:1 | F4:2 Eb4:2 | G4:2 E4:1 C#4:1 | D4:4"),24,82,tr=-12)
    for i in range(0,32,2): s.note(ti,38,i*4,2,52); s.note(ti,38,i*4+.5,2,36)
    for i in range(1,32,4): s.note(v,[86,87,81,82][i//4%4],i*4+2,4,40)
    s.save("gate")
def battle():
    s=Song(132,48); g=s.inst(GTR,92,46); st=s.inst(STR,84,64,55); v=s.inst(VLN,88,44); cl=s.inst(CLA,92,82); b=s.inst(PIZ,104,60); c=s.inst(VLC,88,58); br=s.inst(BRS,64,72); d=s.inst(DUL,72,90)
    P=cA1+cA2; Q=cB1+cB2; F=P+P+Q+P+Q+["Dm","Eb","Dm","Eb","Gm","Eb","A","A"]; s.chords(g,F,0,"ost",74); s.chords(b,F,0,"drive",88); s.chords(c,F[8:],8,"drive",58)
    s.drums(0,48,["DT.TD.T.","r.rrr.rr"],1.0); s.drums(16,32,["B.......","tttttttt"],.7,False); s.chords(st,F[16:],16,"pad",58)
    s.play(cl,mel(A1),8,96,grace=.3); s.play(cl,mel(A2),12,96,grace=.3); s.play(v,mel(B1),16,94); s.play(v,mel(B2),20,94); s.play(cl,mel(B1),16,64,tr=-12); s.play(cl,mel(B2),20,64,tr=-12)
    s.play(v,mel(A1),24,96,tr=12); s.play(cl,mel(A1),24,90); s.play(v,mel(A2),28,96,tr=12); s.play(cl,mel(A2),28,90); s.play(br,mel(B1),32,84); s.play(v,mel(B1),32,90,tr=12); s.play(br,mel(B2),36,84); s.play(v,mel(B2),36,90,tr=12)
    r="D4:.5 D4:.5 F4:.5 D4:.5 A4:.5 D4:.5 F4:.5 D4:.5 | Eb4:.5 Eb4:.5 G4:.5 Eb4:.5 Bb4:.5 Eb4:.5 G4:.5 Eb4:.5"; s.play(v,mel(r),40,92,leg=.7,tr=12); s.play(v,mel(r),42,96,leg=.7,tr=12); s.play(d,mel(r),40,84,tr=12); s.play(d,mel(r),42,84,tr=12); s.play(br,mel("G4:4 | G4:4 | A4:4 | C#5:4"),44,92); s.save("battle",.5)
def boss():
    s=Song(120,48); st=s.inst(STR,96,56,60); c=s.inst(VLC,104,50); b=s.inst(BAS,110,62); o=s.inst(CHO,86,64,85); br=s.inst(BRS,92,74,60); h=s.inst(HRN,84,40,70); ti=s.inst(TIM,110,64,60); v=s.inst(VLN,88,44); tk=s.inst(116,110,64,60)
    P="Dm Dm Eb Dm Gm Eb A A".split(); Q="Bb F C Dm Bb Gm A A".split(); F=P+P+Q+P+Q+P; s.chords(c,F,0,"drive",92); s.chords(b,F,0,"drive",84); s.chords(o,F[8:],8,"pad",72); s.chords(st,F[8:],8,"ost",70,12)
    for i in range(48):
        for a,w in((0,112),(1.5,84),(3,98),(3.5,80)): s.note(tk,[45,45,50,47][int(a)],i*4+a,1,w)
        if i%4==3: [s.note(ti,38,i*4+2+k*.25,.4,60+k*7) for k in range(8)]
        else: s.note(ti,38,i*4,1.5,100)
    s.drums(8,40,["D..TD.TT","r.r.r.r."],.8)
    m1="D4:2 Eb4:1 F4:1 | A4:3 G4:1 | Bb4:2 G4:1 Eb4:1 | D4:4 | G4:2 A4:1 Bb4:1 | G4:2 Eb4:2 | E4:2 G4:1 C#5:1 | A4:4"
    s.play(br,mel(m1),8,96); s.play(h,mel(m1),8,84,tr=-12); s.play(br,mel(B1),16,98); s.play(v,mel(B1),16,92,tr=12); s.play(br,mel(B2),20,98); s.play(v,mel(B2),20,92,tr=12); s.play(h,mel(m1),24,100,tr=-12); s.play(v,mel(m1),24,94,tr=12); s.play(br,mel(B1),32,104); s.play(v,mel(B1),32,96,tr=12); s.play(h,mel(B1),32,90,tr=-12); s.play(br,mel(B2),36,104); s.play(v,mel(B2),36,96,tr=12)
    s.save("boss",.45)
if __name__=="__main__":
    for k in(sys.argv[1:] or "title camp market shop tunnel gate battle boss".split()): globals()[k]()
