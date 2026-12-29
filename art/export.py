import json
import math
import struct
from io import BytesIO
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
from PIL import Image, ImageDraw, ImageOps

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'runtime' / 'illustrations'
OUTPUT = ROOT / 'mod'
ART = ROOT / 'art'
CLIPS = {'idle_loop': 60,'walk_pre':4,'walk_loop':24,'walk_pst':5,'run_pre':4,'run_loop':18,'run_pst':4,'harvest':18,'axe':22,'pick':23,'attack':16,'hurt':12,'eat':19,'cheer':29,'down':42,'build':24,'talk':28,'wave':32}
VIEWS = {'front':8, 'back':2, 'side':5}
UNIT = 1.73

def pack(fmt, *values):
    return struct.pack('<' + fmt, *values)

def string(value):
    data = value.encode('utf8')
    return pack('I',len(data)) + data

def symbol(value):
    code = 0
    for byte in value.lower().encode('ascii'):
        code = (code * 65599 + byte) & 0xffffffff
    return code

def names(values):
    unique = sorted(set(values))
    return pack('I',len(unique)) + b''.join(pack('I',symbol(value)) + string(value) for value in unique)

def texture(source):
    image = source.convert('RGBa').transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    headers = []
    data = []
    while True:
        width,height = image.size
        stream = BytesIO()
        Image.frombytes('RGBA',image.size,image.tobytes()).save(stream,'DDS',pixel_format='DXT5')
        pixels = stream.getvalue()[128:]
        assert len(pixels) == math.ceil(width/4) * math.ceil(height/4) * 16
        headers.append(pack('HHHI',width,height,math.ceil(width/4)*16,len(pixels)))
        data.append(pixels)
        if width == height == 1:
            break
        image = image.resize((max(1,width//2),max(1,height//2)),Image.Resampling.LANCZOS)
    return b'KTEX' + pack('I',0xfffc0220 | len(data)<<13) + b''.join(headers+data)

def atlas(key, dims, pictures):
    size = 2048
    page = Image.new('RGBA',(size,size))
    placements = {}
    xpos,ypos,row = 4,4,0
    for name,image in sorted(pictures.items(),key=lambda item:-item[1].height):
        if xpos + image.width + 4 > size:
            xpos,ypos,row = 4,ypos+row+8,0
        assert ypos + image.height + 4 <= size
        page.paste(image,(xpos,ypos))
        placements[name] = (xpos,ypos)
        row = max(row, image.height)
        xpos += image.width + 8
    header = b'BILD' + pack('III',6,len(dims),len(dims)) + string('campfire_'+key) + pack('I',1) + string('atlas-0.tex')
    records,points = [],[]
    for name in sorted(dims,key=symbol):
        xmin,ymin,width,height = [value*2 for value in dims[name]]
        left,top = placements[name]
        records.append(pack('IIIIffffII',symbol(name),1,0,1,xmin+width/2,ymin+height/2,width,height,len(points),6))
        for xunit,yunit in ((0,0),(1,0),(0,1),(1,0),(1,1),(0,1)):
            vertex = (xmin+width*xunit,ymin+height*yunit,0,(left+width*xunit)/size,1-(top+height*yunit)/size,0)
            points.append(pack('6f',*vertex))
    binary = header + b''.join(records) + pack('I',len(points)) + b''.join(points) + names(dims)
    return binary,texture(page)

def pose(key, view, clip, frame):
    fraction = frame / CLIPS[clip]
    cycle = fraction * 2 * math.pi
    side,back = view == 'side',view == 'back'
    boy = key == 'lin'
    moving = clip.startswith(('run','walk'))
    sprint = clip.startswith('run')
    advance = 1 if clip.endswith('loop') else fraction if clip.endswith('pre') else 1-fraction
    step = math.sin(cycle)*advance if moving else 0
    lift = abs(math.cos(cycle))*advance if moving else 0
    swing = math.sin(math.pi*fraction)**1.6
    reach = swing if clip in ('harvest','build') else 0
    strike = clip in ('axe','pick','attack')
    pull = math.sin(min(1,fraction*2.35)*math.pi/2) if fraction < .45 else 1-min(1,(fraction-.45)*5)
    impact = math.exp(-((fraction-.65)/.18)**2) if strike else 0
    if not strike: pull=0
    greet = swing if clip in ('cheer','wave') else 0
    hurt = swing if clip == 'hurt' else 0
    eat = swing if clip == 'eat' else 0
    tired = 1 if clip == 'down' else 0
    drift = math.sin(cycle)*.85 if clip in ('idle_loop','down') else math.sin(3*cycle)*1.5 if clip=='talk' else 0
    bounce = drift - lift*(7 if sprint else 4) + reach*12 + impact*5 + tired*24 - greet*6
    lean = (9 if sprint and side else 2 if moving and side else 0) + reach*(25 if side else 5) + impact*(13 if side else 5) - pull*8 - hurt*11
    if back: lean *= -1
    base = (lean*.45 if side else step*2, -94+bounce)
    scale = 1 if boy else .958
    pieces=[]
    def put(name,pos,angle=0,sx=1,sy=1):
        pieces.append((name,pos[0]*scale,pos[1]*scale,angle,sx*scale,sy*scale))
    def offset(pos,dx,dy,angle):
        cosine,sine=math.cos(math.radians(angle)),math.sin(math.radians(angle))
        return (pos[0]+cosine*dx-sine*dy,pos[1]+sine*dx+cosine*dy)
    def leg(sign):
        phase = max(0, math.cos(cycle)*sign)*advance if moving else 0
        regular = 38 if sprint else 25
        angle = sign*step*regular if side else sign*(-5+step*5)
        angle += -48*tired if side else 49*sign*tired
        foot = (sign*(6 if side else 14)+base[0]*.4, -43+bounce*.5 - phase*(5 if sprint else 2))
        put('leg',foot,angle,1 if side else sign,1-phase*.13)
    def arm(sign):
        near = sign == 1
        using = near and strike
        angle = sign*(-12 if side else -10)
        angle += -sign*step*(51 if sprint else 28)
        angle += -reach*(56 if side else sign*27)
        if near: angle += -eat*146+greet*(-129+20*math.sin(cycle*3))
        if not near and clip == 'cheer': angle+=greet*130
        if using: angle += -151*pull-33*impact
        if side and using: angle += -16
        if clip == 'attack' and using: angle += -48*impact
        if clip == 'hurt': angle += -sign*50*hurt
        if tired: angle = -42 if side else -sign*9
        shoulder = offset(base,sign*(8 if side else 30),9,lean)
        if using:
            toolangle = (-86*pull+65*impact+8) if side else (10-38*pull+90*impact)
            hand = offset(shoulder,sign,48,angle)
            if clip=='attack': toolangle=49+42*impact-35*pull
            put('spear' if clip=='attack' else clip,hand,toolangle)
        put('arm',shoulder,angle,sign)
    leg(-1)
    leg(1)
    if side: arm(-1)
    elif back:
        arm(-1)
        arm(1)
    if not boy:
        for sign in (-1,1):
            if side and sign==1: continue
            tailpos=offset(base,sign*(48 if side else 58),-39+reach*8,lean)
            put('tail',tailpos,lean+sign*(-6+math.cos(cycle)*4+lift*13+greet*12)+(25 if side else 0),sign)
    put('ribbon',offset(base,-20,-3,lean),(-24 if not moving else -1)+7*math.sin(cycle),.83 if not side else 1)
    put('body_'+view,base,lean)
    if not side and not back: arm(-1)
    put('collar',offset(base,0,0,lean),lean,.76 if side else 1)
    if not back and not strike and not greet and not eat: arm(1)
    expression='open'
    if not back:
        if tired or hurt>.3: expression='hurt'
        elif (clip=='idle_loop' and frame in (44,45,46)) or (clip=='eat' and 6<=frame<=12): expression='blink'
        elif clip=='talk' and frame%8<4: expression='talk'
    neck=offset(base,0,-50+reach*9+tired*13+drift,lean)
    headangle=lean*.6 + (2.5 if not boy else 1.2)*math.sin(cycle)+greet*7+reach*6+tired*14
    put('head_'+view+'_'+expression,neck,headangle)
    if not back and (strike or greet or eat): arm(1)
    if back:
        put('ribbon',offset(base,12,0,lean),-15+7*math.cos(cycle))
    return pieces

def animation(key):
    clips,labels=[],set()
    framecount,partcount=0,0
    bank='campfire_'+key
    labels.add(bank)
    for clip,total in CLIPS.items():
        for view,mask in VIEWS.items():
            clips.append(string(clip)+pack('BIfI',mask,symbol(bank),30,total))
            for frame in range(total):
                parts=pose(key,view,clip,frame)
                clips.append(pack('ffffII',0,-192,620,565,0,len(parts)))
                for order,(name,xpos,ypos,angle,scalex,scaley) in enumerate(reversed(parts)):
                    cosine,sine=math.cos(math.radians(angle)),math.sin(math.radians(angle))
                    layer='layer_'+name
                    labels.update((name,layer))
                    clips.append(pack('III7f',symbol(name),0,symbol(layer),cosine*scalex*UNIT/2,sine*scalex*UNIT/2,
                        -sine*scaley*UNIT/2,cosine*scaley*UNIT/2,xpos*UNIT,ypos*UNIT,-5+10*order/len(parts)))
                framecount+=1
                partcount+=len(parts)
    return b'ANIM'+pack('IIIII',4,partcount,framecount,0,len(CLIPS)*len(VIEWS))+b''.join(clips)+names(labels)

def draw(key,dims,pictures,view,clip,frame):
    canvas=Image.new('RGBA',(520,550))
    for name,xpos,ypos,angle,scalex,scaley in pose(key,view,clip,frame):
        xmin,ymin,width,height=dims[name]
        cosine,sine=math.cos(math.radians(angle)),math.sin(math.radians(angle))
        centerx=(xmin+width/2)*scalex
        centery=(ymin+height/2)*scaley
        layer=pictures[name]
        if scalex<0: layer=ImageOps.mirror(layer)
        layer=layer.resize((round(2*abs(scalex)*width),round(2*scaley*height)),Image.Resampling.LANCZOS).rotate(-angle,Image.Resampling.BICUBIC,expand=True)
        canvas.alpha_composite(layer,(round(260+2*(xpos+cosine*centerx-sine*centery)-layer.width/2),round(520+2*(ypos+sine*centerx+cosine*centery)-layer.height/2)))
    return canvas

def export():
    (OUTPUT/'anim').mkdir(exist_ok=True)
    (OUTPUT/'images').mkdir(exist_ok=True)
    previews=Image.new('RGB',(1560,1100),'#ead7b1')
    actors={}
    for row,key in enumerate(('lin','man')):
        dims=json.loads((SOURCE/(key+'.json')).read_text())
        pictures={name:Image.open(SOURCE/(key+'_'+name+'.png')).convert('RGBA') for name in dims}
        actors[key]=(dims,pictures)
        build,page=atlas(key,dims,pictures)
        with ZipFile(OUTPUT/'anim'/('campfire_'+key+'.zip'),'w',ZIP_DEFLATED) as archive:
            archive.writestr('build.bin',build)
            archive.writestr('anim.bin',animation(key))
            archive.writestr('atlas-0.tex',page)
        portrait=Image.open(ART/(key+'.png'))
        base=OUTPUT/'images'/('cf_'+key)
        base.with_suffix('.tex').write_bytes(texture(portrait))
        base.with_suffix('.xml').write_text('<Atlas><Texture filename="'+base.name+'.tex"/><Elements><Element name="'+base.name+'.tex" u1="0" u2="1" v1="0" v2="1"/></Elements></Atlas>')
        for column,(view,clip,frame) in enumerate((('front','idle_loop',0),('side','run_loop',5),('back','idle_loop',1))):
            sprite=draw(key,dims,pictures,view,clip,frame)
            previews.paste(sprite,(column*520,row*550),sprite)
    badge=Image.new('RGBA',(256,256),'#1f3837')
    brush=ImageDraw.Draw(badge)
    brush.ellipse((8,8,248,248),fill='#eabe77',outline='#392932',width=7)
    for key,left,top in [('lin',6,22),('man',74,66)]:
        face=Image.open(ART/(key+'.png')).convert('RGBA').resize((174,174),Image.Resampling.LANCZOS)
        badge.alpha_composite(face,(left,top))
    (OUTPUT/'modicon.tex').write_bytes(texture(badge))
    badge.save(ART/'campfire.ico',sizes=[(16,16),(24,24),(32,32),(48,48),(64,64),(128,128),(256,256)])
    (OUTPUT/'modicon.xml').write_text('<Atlas><Texture filename="modicon.tex"/><Elements><Element name="modicon.tex" u1="0" u2="1" v1="0" v2="1"/></Elements></Atlas>')
    previews.resize((936,660),Image.Resampling.LANCZOS).save(ART/'turnaround.png')
    frames=[]
    for frame in range(72):
        canvas=Image.new('RGB',(1040,550),'#ecd9b5')
        brush=ImageDraw.Draw(canvas)
        for index,key in enumerate(('lin','man')):
            clip,view,offset=('idle_loop','front',0) if frame<21 else ('wave','front',21) if frame<53 else ('run_loop','side',53)
            brush.ellipse((112+index*520,494,418+index*520,533),fill='#c9ad86')
            sprite=draw(key,*actors[key],view,clip,(frame-offset+index*4)%CLIPS[clip])
            canvas.paste(sprite,(index*520,0),sprite)
        frames.append(canvas.resize((520,275),Image.Resampling.LANCZOS))
    frames[0].save(ART/'duo.gif',save_all=True,append_images=frames[1:],loop=0,duration=45,optimize=False)

if __name__ == '__main__':
    assert symbol('flint01')==0xc303c9ea
    export()
