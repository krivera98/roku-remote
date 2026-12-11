# Draws the app icon. Needs Pillow (pip install pillow).
# Usage: python3 tools/make_icon.py App/Assets.xcassets/AppIcon.appiconset/AppIcon.png
import sys
from PIL import Image, ImageDraw, ImageFilter
K=4; S=1024*K
def s(v): return int(v*K)

# Background: diagonal purple gradient
bg=Image.new("RGB",(S,S))
px=bg.load()
c1,c2=(122,64,220),(30,10,82)
big=Image.linear_gradient("L").resize((int(S*1.5),int(S*1.5))).rotate(-45, expand=False, resample=Image.BICUBIC)
o=(big.width-S)//2
grad=big.crop((o,o,o+S,o+S))
bg=Image.composite(Image.new("RGB",(S,S),c2),Image.new("RGB",(S,S),c1),grad)
# soft glow behind remote
glow=Image.new("L",(S,S),0); ImageDraw.Draw(glow).ellipse([s(212),s(160),s(812),s(900)],fill=150)
glow=glow.filter(ImageFilter.GaussianBlur(s(110)))
bg=Image.composite(Image.new("RGB",(S,S),(190,140,255)),bg,glow)

# Remote layer
layer=Image.new("RGBA",(S,S),(0,0,0,0))
d=ImageDraw.Draw(layer)
body=[s(332),s(110),s(692),s(914)]
# shadow
sh=Image.new("L",(S,S),0); ImageDraw.Draw(sh).rounded_rectangle([body[0]+s(10),body[1]+s(34),body[2]+s(10),body[3]+s(34)],radius=s(180),fill=170)
sh=sh.filter(ImageFilter.GaussianBlur(s(36)))
bg.paste((14,4,40),(0,0),sh)
d.rounded_rectangle(body,radius=s(180),fill=(250,248,255,255))
# subtle top highlight band
# small power dot near the top
d.ellipse([s(512-22),s(180-22),s(512+22),s(180+22)],fill=(236,72,90,255))

# D-pad
cx,cy=512,365
d.ellipse([s(cx-128),s(cy-128),s(cx+128),s(cy+128)],fill=(108,52,204,255))
d.ellipse([s(cx-54),s(cy-54),s(cx+54),s(cy+54)],fill=(250,248,255,255))
def chev(x,y,dx,dy):
    w=s(16); L=s(22)
    # chevron pointing direction (dx,dy)
    X,Y=s(x),s(y)
    if dx==0:
        tip=(X,Y+dy*L); a=(X-s(26),Y-dy*s(4)); b=(X+s(26),Y-dy*s(4))
    else:
        tip=(X+dx*L,Y); a=(X-dx*s(4),Y-s(26)); b=(X-dx*s(4),Y+s(26))
    d.line([a,tip,b],fill=(250,248,255,255),width=w,joint="curve")
    for p in (a,tip,b): d.ellipse([p[0]-w//2,p[1]-w//2,p[0]+w//2,p[1]+w//2],fill=(250,248,255,255))
chev(cx,cy-92,0,-1); chev(cx,cy+92,0,1); chev(cx-92,cy,-1,0); chev(cx+92,cy,1,0)

# small round buttons (back / home)
for x in (436,588):
    d.ellipse([s(x-30),s(560-30),s(x+30),s(560+30)],fill=(214,204,238,255))

# four colorful app buttons (the custom app shortcuts)
cols=[(229,57,70),(46,140,255),(32,200,140),(255,184,40)]
pos=[(376,650),(524,650),(376,758),(524,758)]
for (x,y),c in zip(pos,cols):
    d.rounded_rectangle([s(x),s(y),s(x+124),s(y+86)],radius=s(26),fill=c+(255,))
    # glossy top
    d.rounded_rectangle([s(x+10),s(y+8),s(x+114),s(y+34)],radius=s(14),fill=tuple(min(255,v+40) for v in c)+(255,))

bg=bg.convert("RGBA"); bg.alpha_composite(layer)
out=bg.convert("RGB").resize((1024,1024),Image.LANCZOS)
out.save(sys.argv[1])
