"""Builds the Steam and launcher cover art from the game's own pixel art. Run from the project folder."""
from PIL import Image, ImageDraw, ImageFont, ImageChops
import math, random
A='game/art/'; S=4
INK=(26,20,32); GOLD=(255,200,79); CREAM=(255,244,214)
BAY=[[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]]
def art(n): return Image.open(A+n+'.png').convert('RGBA')
def frame(n,i,c): im=art(n); w=im.width//c; return im.crop((i*w,0,(i+1)*w,im.height))
def shade(im,fn):
    """fn(x,y) -> brightness, applied in dithered steps so it still looks hand-placed"""
    px=im.load()
    for y in range(im.height):
        for x in range(im.width):
            v=fn(x,y)*6; k=(math.floor(v)+(1 if (v%1)*16>BAY[y%4][x%4] else 0))/6
            r,g,b,a=px[x,y]; px[x,y]=(min(255,int(r*k)),min(255,int(g*k)),min(255,int(b*(k*.85+.15))),a)
def glow(im,cx,cy,rad,c=(255,150,50),amt=.5):
    px=im.load()
    for y in range(max(0,cy-rad),min(im.height,cy+rad)):
        for x in range(max(0,cx-rad),min(im.width,cx+rad)):
            d=1-math.hypot(x-cx,y-cy)/rad
            if d<=0: continue
            v=d*4; k=(math.floor(v)+(1 if (v%1)*16>BAY[y%4][x%4] else 0))/4*amt
            p=px[x,y]; px[x,y]=tuple(min(255,int(p[i]+c[i]*k*.6)) for i in range(3))+(p[3],)
def rim(sp,c):
    q=Image.new('RGBA',(sp.width+4,sp.height+4),(0,0,0,0)); q.paste(sp,(2,2)); sp=q; a=sp.getchannel('A').point(lambda v:255 if v>90 else 0); o=Image.new('L',sp.size,0)
    for d in ((1,0),(-1,0),(0,1),(0,-1)): o=ImageChops.lighter(o,ImageChops.offset(a,*d))
    r=Image.new('RGBA',sp.size,c+(0,)); r.putalpha(o); r.alpha_composite(sp); return r
def text(t,size,font,fill,w=700,hi=None):
    f=ImageFont.truetype('game/fonts/%s.ttf'%font,size)
    try: f.set_variation_by_axes([w])
    except Exception: pass
    m=Image.new('1',(600,120),0); d=ImageDraw.Draw(m); d.fontmode='1'; d.text((20,20),t,font=f,fill=1)
    m=m.convert('L'); m=m.crop(m.getbbox()); W,H=m.size; o=Image.new('RGBA',(W+6,H+8),(0,0,0,0)); k=Image.new('RGBA',m.size,INK+(255,))
    for dy in range(0,6):
        for dx in range(-2,3):
            if abs(dx)+abs(dy-2)<6: o.paste(k,(3+dx,1+dy),m)
    g=Image.new('RGBA',m.size)
    for y in range(H): g.paste((hi if hi and y<H*.45 else fill)+(255,),(0,y,W,y+1))
    o.paste(g,(3,3),m); return o
from PIL import features
def heb(t): return t if features.check('raqm') else t[::-1]
def title(two=True):
    T=lambda s,z:text(s,z,'PixelifySans',GOLD,700,(255,236,160))
    a,b=T('Shoresh',TZ),T('Dungeon',TZ); h=text(heb('מסע השורשים'),HZ,'NotoSansHebrew',CREAM,800)
    if two: W=max(a.width,b.width,h.width); o=Image.new('RGBA',(W,a.height+b.height+h.height-6)); parts=[a,b,h]
    else:
        ab=T('Shoresh Dungeon',TZ); W=max(ab.width,h.width); o=Image.new('RGBA',(W,ab.height+h.height)); parts=[ab,h]
    y=0
    for p in parts: o.alpha_composite(p,((W-p.width)//2,y)); y+=p.height-(3 if two else 0)
    return o
def sparks(im,cx,cy,n,spread,seed=5):
    random.seed(seed)
    for _ in range(n):
        x=int(random.gauss(cx,spread)); y=int(cy-abs(random.gauss(0,spread*1.2)))
        if 0<=x<im.width and 0<=y<im.height: im.putpixel((x,y),random.choice([GOLD,(238,143,44),CREAM])+(255,))
def big(im,name,size=None):
    o=im.resize((im.width*S,im.height*S),0)
    if size: x=(o.width-size[0])//2; y=(o.height-size[1])//2; o=o.crop((x,y,x+size[0],y+size[1]))
    o.save(name); return o
hero=rim(frame('hero',7,12),(255,190,90)); HW=hero.width
B={n:frame('boss_'+n,0,12) for n in('market','tunnel','gate')}

# tall cover 600x900
TZ,HZ=34,17
g=art('bg_gate'); im=Image.new('RGBA',(150,225),(20,18,38,255)); im.paste(g.crop((85,0,235,200)),(0,30)); im.paste(g.crop((85,0,235,30)).transpose(Image.FLIP_TOP_BOTTOM),(0,0))
shade(im,lambda x,y:max(.16,min(1.0,1.12-math.hypot((x-75)/95,(y-150)/120)))); 
boss=rim(B['gate'],(150,80,190)); glow(im,92,120,70,(120,50,170),.6); im.alpha_composite(boss,(44,82)); 
lx,ly=8+HW-6,168; glow(im,lx-2,ly,46,(255,140,40),.7); im.alpha_composite(hero,(6,153)); sparks(im,lx,ly-6,26,14)
t=title(); im.alpha_composite(t,((150-t.width)//2,5))
big(im,'game/steam/tall.png',(600,900))

# wide cover 920x430
TZ,HZ=26,14
im=Image.new('RGBA',(230,108)); im.paste(g.crop((45,58,275,166)),(0,0)); shade(im,lambda x,y:max(.18,.95-math.hypot((x-115)/150,(y-75)/90)))
glow(im,176,70,64,(120,50,170),.6); im.alpha_composite(rim(B['gate'],(150,80,190)),(124,26)); glow(im,8+HW-6,58,44,(255,140,40),.7); im.alpha_composite(hero,(4,44)); sparks(im,HW,52,18,12)
ab=text('Shoresh Dungeon',TZ,'PixelifySans',GOLD,700,(255,236,160)); im.alpha_composite(ab,((230-ab.width)//2,1)); h=text(heb('מסע השורשים'),HZ,'NotoSansHebrew',CREAM,800); im.alpha_composite(h,(max(4,92-h.width//2),25))
big(im,'game/steam/wide.png',(920,430))

# banner 1920x620 (Steam puts the logo on its left side)
c=art('bg_title'); pan=Image.new('RGBA',(480,200)); pan.paste(c.crop((0,0,160,200)).transpose(Image.FLIP_LEFT_RIGHT),(0,0)); pan.paste(c,(160,0)); im=pan.crop((0,8,480,163))
shade(im,lambda x,y:.55+.35*min(1,x/300))
for n,x in (('gate',372),('tunnel',300)): im.alpha_composite(rim(B[n],INK),(x,49))
glow(im,245,95,60,(255,140,40),.6); im.alpha_composite(hero,(196,88)); sparks(im,246,96,24,14)
big(im,'game/steam/banner.png')
bk=Image.new('RGBA',(480,200),im.getpixel((100,2))); bk.paste(im,(0,45)); bk.crop((160,0,480,200)).save('launcher/back.png')
# logo with clear background
TZ,HZ=34,17; big(title(),'game/steam/logo.png')
