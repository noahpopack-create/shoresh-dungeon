"""Makes a spoken clip for every Hebrew string in game/data. Skips clips that already exist.
Needs the open voices (see README). Clip name = md5 of the text (dialogue: md5 of who|text)."""
import json,hashlib,os,sys,numpy as np
sys.path.insert(0,os.environ.get("HEVOICE","/home/claude/hcr"))
import hevoice as h
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import stress
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); D=R+"/game/data/"; O=R+"/game/audio/voice/"
J=lambda n: json.load(open(D+n,encoding="utf-8"))
def forms(v,persons):
    f={"he":v["he"],"she":v["sh"]+"ָה","they":v["sh"]+"וּ","i":v["ps"]+"תִּי","ym":v["ps"]+"תָּ","yf":v["ps"]+"תְּ","we":v["ps"]+"נוּ"}
    f.update(v.get("forms",{}))
    return {p:f[p] for p in v.get("persons",persons)}
jobs={}
def w(t): jobs[t]=("w",t)
def l(t): jobs[t]=("l",t)
ROOTS=J("verbs.json")["roots"]
PACKS=[json.load(open(D+"packs/"+f,encoding="utf-8")) for f in sorted(os.listdir(D+"packs")) if f.endswith(".json")] if os.path.isdir(D+"packs") else []
for p in PACKS: ROOTS+=p.get("roots",[])
for r in ROOTS:
    for v in r["verbs"]:
        F=forms(v,["he","she","i","ym","yf","we","they"])
        if v["b"]=="hifil": stress.HIF|={F[p] for p in("she","they") if p in F}
        for t in F.values(): w(t)
        l(v["s"][1].replace("{v}",F[v["s"][0]]))
    for n in r["nouns"]: w(n[0])
for n in J("patterns.json")["extra"]: w(n[0])
g=J("general.json")
for x in g["words"]: w(x[0])
for x in g["sentences"]: l(x[0])
for x in g["replies"]: jobs["miriam|"+x[0]]=("miriam",x[0]); l(x[2]); [l(t) for t in x[4]]
for it in g["words"]:
    if len(it)>3: l("תֵּן לִי בְּבַקָּשָׁה "+it[0])
for x in J("ui_he.json")["menu"]: w(x[1])
s=J("story.json")
for p in PACKS:
    for x in p.get("words",[]): w(x[0])
    for x in p.get("sentences",[]): l(x[0])
    for x in p.get("replies",[]): jobs["miriam|"+x[0]]=("miriam",x[0]); l(x[2]); [l(t) for t in x[4]]
    for x in p.get("extra",[]): w(x[0])
    s["scenes"].update(p.get("scenes",{}))
for sc in s["scenes"].values():
    for who,t,_ in sc: jobs[who+"|"+t]=(who,t)
for who,ls in s["chat"].items():
    for t,_ in ls: jobs[who+"|"+t]=(who,t)
AD=J("adventure.json")
for r in AD["verbs"].values():
    for v in r.values(): w(v["w"])
for t in AD["nouns"].values(): w(t)
for t in AD["lines"].values(): l(t)
for who,t in AD["talk"].values(): jobs[who+"|"+t]=(who,t)
SP=dict(hero=(1.0,1.12),ezra=(1.25,.90),merchant=(1.1,1.25),serpent=(1.35,.78),shikhcha=(1.45,.72))
def make(k,t):
    t=stress.mark(t)
    if k=="w": return h.mp3(*h.piper(t if ' ' in t else t+'.',1.25))
    if k=="l": return h.mp3(*h.piper(t,1.15,.5,.6))
    if k=="miriam": return h.mp3(*h.israwave(t))
    ln,p=SP[k]; a,sr=h.piper(t,ln*p,.5,.6); n=int(len(a)/p)
    return h.mp3(np.interp(np.arange(n)*p,np.arange(len(a)),a).astype(np.float32),sr)
if "--dry" in sys.argv: json.dump({t:h.ipa(stress.mark(t)) for k,t in jobs.values()},open("/tmp/ipa.json","w"),ensure_ascii=False); sys.exit()
if "--prune" in sys.argv:
    keep={hashlib.md5(k.encode()).hexdigest() for k in jobs}
    for f in os.listdir(O):
        if f.split(".")[0] not in keep: os.remove(O+f)
os.makedirs(O,exist_ok=True); made=0
for key,(k,t) in jobs.items():
    if k=="pilpel": continue
    f=O+hashlib.md5(key.encode()).hexdigest()+".mp3"
    if not os.path.exists(f): open(f,"wb").write(make(k,t)); made+=1
print(len(jobs),"lines,",made,"new clips")
json.dump({t:h.ipa(stress.mark(t)) for k,t in jobs.values()},open("/tmp/ipa.json","w"),ensure_ascii=False,indent=0)
