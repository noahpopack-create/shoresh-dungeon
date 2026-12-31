"""Adds stress marks (U+05AB) so the voice says LEchem, kaTAVti, hilBIsha. Default is the last syllable."""
import re,unicodedata
S='\u05ab'; V='ְֱֲֳִֵֶַָׇֹֻ'; N=re.compile('[\u0591-\u05c7]')
SAY={"כָּל":"כֹּל","קָרְבָּן":"קוֹרְבָּן","הַשִּׁכְחָה":"הַשִּׁכֶחָה","הַמַּטְבְּעוֹת":"הַמַּטְבֵּעוֹת"}                               # spelled one way, said another
LAST={"מֵעַל","אַחַר"}
PENULT={"בָּאתָ","בָּאתִי","כָּכָה","לָמָּה","כַּמָּה","אֵיפֹה","הֵנָּה","הָאֵלֶּה","מוּזִיקָה","לַיְלָה","הַלַּיְלָה","יָמִינָה","קָדִימָה","אֲנַחְנוּ","מֵאֵיפֹה","הַבַּיְתָה"}
HIF=set()                                                  # she/they hif'il forms, filled by voice.py
def letters(w): return re.findall('[א-ת][\u0591-\u05c7]*',w)
def nuclei(L):
    out=[]
    for i,l in enumerate(L):
        v=[c for c in l if c in 'ֱֲֳִֵֶַָֹֻ']
        if l[0]=='ו' and 'ּ' in l and not v and i: out.append(i-1 if not any(c in 'ְֱֲֳִֵֶַָֹֻ' for c in L[i-1]) else i); continue   # shuruk
        if l[0]=='ו' and 'ֹ' in l and i and not any(c in 'ִֵֶַָֹֻ' for c in L[i-1]): out.append(i-1); continue   # holam male
        if v: out.append(i)
    return out
def penult(w):
    if w in PENULT or w in HIF: return True
    if w in LAST: return False
    L=letters(w); n=nuclei(L)
    if len(n)<2: return False
    last=L[-1]
    if last[0] in 'חעה' and 'ַ' in last: return True                                   # mafTEach, shaVUa
    sh=lambda i: len(L)>=-i and 'ְ' in L[i]
    if L[-1]=='י' and L[-2][0]=='ת' and 'ִ' in L[-2] and len(L)>3 and sh(-3): return True   # kaTAVti
    if L[-1][0]=='ת' and 'ָ' in L[-1] and len(L)>2 and sh(-2): return True                  # kaTAVta
    if L[-1][0]=='ו' and 'ּ' in L[-1] and L[-2][0]=='נ' and len(L)>3 and sh(-3) and len(n)>2: return True   # kaTAVnu
    if re.search('ָאתִי$|ָאתָ$',w) or re.search('ַנּוּ$',w): return True                          # BAti
    if n[-1]==len(L)-2 and not any(c in V for c in (last if last[0]!='ך' else '')):                              # closed last syllable
        a,b=L[n[-2]],L[n[-1]]
        if 'ֶ' in b and any(c in a for c in 'ֵֶֹ'): return True                                   # LEchem, SEfer, Ochel
        if 'ֶ' in b and L[-1][0]=='ת' and 'ַ' in a: return True
        if 'ַ' in b and n[-1]-n[-2]==1 and ('ַ' in a or 'ֶ' in a or 'ֵ' in a) and (b[0] in 'חעה' or last[0] in 'חע') and not w.startswith(('הִ','הֶ')) : return True  # NAchal, SHAar, MElach
        if 'ִ' in b and b[0]=='י' and 'ַ' in a: return True                               # MAyim, yerushaLAyim
    return False
def mark(text):
    def f(m):
        w=m.group(0)
        if w in SAY: return SAY[w]
        if S in w or not penult(w): return w
        L=letters(w); n=nuclei(L); i=n[-2]
        if L[-1][0] in 'חעה' and 'ַ' in L[-1] and nuclei(L)[-1]==len(L)-1: i=n[-2]
        L[i]+=S; return ''.join(L)
    return re.sub('[א-ת\u0591-\u05bd\u05bf-\u05c7]+',f,text)
