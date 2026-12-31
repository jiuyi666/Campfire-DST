"""Render the repository header from our own character parts and drawn scenery.
Build the parts first with art/characters.cjs. Requires Pillow and a Chinese
typeface. Set CAMPFIRE_FONT to a suitable bold face on other systems.
"""
import json, os, math, random
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from export import draw as actor, SOURCE, ART
rnd=random.Random(1420)
W,H=1600,530
im=Image.new('RGB',(W,H))
g=ImageDraw.Draw(im)
def mix(a,b,r):return tuple(round(k+(v-k)*r) for k,v in zip(a,b))
for y in range(H):
    g.line((0,y,W,y),mix((17,40,48),(35,80,68),y/H))
for _ in range(180):
    x,y=rnd.randrange(W),rnd.randrange(300)
    if x<680 and y>40:continue
    n=rnd.choice([.8,.8,1,1.4,1.6,2])
    color=rnd.choice(['#aec3a1','#498078','#5c8e82','#709b8e'])
    g.ellipse((x-n,y-n,x+n,y+n),color)
for x,y,r in [(890,75,9),(1060,98,5),(1502,180,6),(123,41,5),(1295,42,6),(733,185,6),(1560,62,8)]:
    g.polygon([(x,y-r),(x+r*.24,y-r*.27),(x+r*.75,y),(x+r*.22,y+r*.22),(x,y+r),(x-r*.21,y+r*.25),(x-r*.84,y),(x-r*.24,y-r*.21)],'#ffe2a9')
g.ellipse((1381,43,1495,157),'#ffdea5')
g.ellipse((1350,23,1475,142),'#142d33')
def ridge(base,amp,color,phase):
    pts=[(x,base+int(amp*(math.cos(x/100+phase)+.36*math.sin(x/55+phase)))) for x in range(-10,1611,10)]
    g.polygon([(0,H)]+pts+[(W,H)],color)
def pine(x,y,h,c):
    g.line((x,y-h*.8,x,y),c,max(2,round(h*.04)))
    for i in range(4):
        t=y-h+int(i*h*.163)
        w=h*(.088+i*.029)
        g.polygon([(x,t),(x+w*.37,t+h*.15),(x+w,t+h*.345),(x+w*.36,t+h*.312),(x+w*.52,t+h*.365),(x-w,t+h*.34),(x-w*.61,t+h*.27)], c)
ridge(297,40,'#316052',1)
for x in range(610,W+20,19):
    pine(x,rnd.randint(316,365),rnd.randint(65,173),'#27534b')
ridge(358,41,'#1c443f',1.4)
for x in range(590,W+20,27):pine(x,rnd.randint(384,472),rnd.randint(100,211),'#183a39')
for x,y,s in [(760,430,242),(837,439,165),(1587,437,357),(1501,445,204),(722,428,147),(679,459,111),(1568,439,227)]:
    pine(x,y,s,'#102f30')
ridge(428,15,'#142e2d',.3)
ridge(477,13,'#0f2727',.7)
# Leave a quiet text area to the left.
veil=Image.new('RGBA',im.size,(0,0,0,0));v=ImageDraw.Draw(veil)
for x in range(850):v.line((x,0,x,H),fill=(15,42,43,round(220*min(1,(850-x)/335))))
im=Image.alpha_composite(im.convert('RGBA'),veil)
glow=Image.new('RGBA',im.size,(0,0,0,0));gl=ImageDraw.Draw(glow)
gl.ellipse((914,280,1440,486),(240,156,51,66))
gl.ellipse((1060,275,1280,505),(254,139,35,125))
im=Image.alpha_composite(im,glow.filter(ImageFilter.GaussianBlur(58)))
g=ImageDraw.Draw(im)
def person(key,mid,foot,height,clip,num):
    dims=json.loads((SOURCE/(key+'.json')).read_text())
    parts={k:Image.open(SOURCE/(key+'_'+k+'.png')).convert('RGBA') for k in dims}
    sprite=actor(key,dims,parts,'front',clip,num)
    sprite=sprite.crop(sprite.getbbox())
    sprite=sprite.resize((round(sprite.width*height/sprite.height),height),Image.Resampling.LANCZOS)
    g.ellipse((mid-106,foot-14,mid+106,foot+21),'#122826')
    im.alpha_composite(sprite,(mid-sprite.width//2,foot-height))
person('lin',965,452,350,'idle_loop',10)
person('man',1353,462,346,'wave',12)
g.ellipse((1056,449,1274,483),'#112624')
for x1,y1,x2,y2 in [(1099,429,1230,471),(1228,430,1095,470)]:
    g.line((x1,y1,x2,y2),'#301e1c',34);g.line((x1,y1,x2,y2),'#8b4728',23)
    g.ellipse((x2-15,y2-16,x2+15,y2+15),'#e4a259','#392623',width=5)
    g.ellipse((x2-4,y2-6,x2+4,y2+6),'#9d5634')
def flame(cx,bottom,height,width,c):
    pts=[(-.7,0),(-1,.18),(-.98,.34),(-.67,.53),(-.6,.72),(-.34,.56),(-.11,.8),(-.12,1),(.17,.91),(.48,.64),(.42,.49),(.75,.64),(.74,.45),(1,.22),(.87,.08),(.6,0),(0,-.04)]
    g.polygon([(cx+a*width,bottom-b*height) for a,b in pts],c)
flame(1165,442,143,60,'#582a1e')
flame(1165,439,130,55,'#ee712e')
flame(1165,440,95,42,'#ffbd3e')
flame(1166,440,59,26,'#fff0a3')
for _ in range(20):
    x,y=rnd.gauss(1164,26),rnd.randint(174,323)
    g.line((x,y,x+2,y-rnd.randint(2,7)),rnd.choice(['#ffdc98','#f59937']),rnd.randint(2,4))
for x in [655,759,837,1008,1455,1529,88,261,520,389]:
    y=rnd.randint(482,526)
    for i in range(4):
        g.polygon([(x-5,y),(x+rnd.randint(-30,30),y-rnd.randint(9,27)),(x+4,y)],'#294d3e')
typeface=os.getenv('CAMPFIRE_FONT',r'C:\Windows\Fonts\msyhbd.ttc')
def letters(x,y,words,px,color):
    g.text((x,y),words,font=ImageFont.truetype(typeface,px),fill=color,anchor='lt')
letters(84,92,'C A M P F I R E     /     D S T',26,'#ffc675')
letters(80,156,'篝火计划',118,'#fff1d4')
letters(87,321,'小满、林野，今晚在哪儿扎营？',39,'#e3ebd9')
g.line((90,412,148,412),'#ffc675',4)
letters(172,397,'双人协作    ·    自主生存    ·    语音陪玩',26,'#acd6c7')
im.convert('RGB').save(ART/'campfire.png',optimize=True)
