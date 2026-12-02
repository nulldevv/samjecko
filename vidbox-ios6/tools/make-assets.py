from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import plistlib
p=Path(__file__).resolve().parents[1]/'Resources'
N=1024
im=Image.new('RGBA',(N,N));d=ImageDraw.Draw(im)
for y in range(N):
    t=y/N;d.line((0,y,N,y),fill=(int(187-88*t),int(43-29*t),int(45-26*t),255))
mask=Image.new('L',(N,N));ImageDraw.Draw(mask).rounded_rectangle((0,0,1023,1023),radius=183,fill=255);im.putalpha(mask)
d=ImageDraw.Draw(im)
d.rounded_rectangle((32,32,991,991),radius=160,outline=(255,217,204,110),width=5)
# Brushed metal film case with inset black screen, gloss and the play symbol.
d.rounded_rectangle((152,215,872,788),radius=54,fill=(21,20,22,255))
for y in range(230,774):
    t=(y-230)/544;c=int(201-103*t);d.line((167,y,857,y),fill=(c,c+1,c+5,255),width=1)
d.rounded_rectangle((202,267,822,730),radius=28,fill=(27,26,28,255),outline=(12,12,13,255),width=10)
for x in range(223,810,91):
    d.rounded_rectangle((x,284,x+57,315),radius=5,fill=(148,145,146,255));d.rounded_rectangle((x,682,x+57,713),radius=5,fill=(105,103,105,255))
d.rectangle((221,336,804,661),fill=(42,37,40,255))
for y in range(337,660):
    v=int(72-47*(y-337)/323);d.line((222,y,803,y),fill=(v+10,v,v+3,255))
d.polygon([(426,388),(426,614),(631,500)],fill=(230,224,213,255))
d.line((429,391,429,610),fill=(255,255,255,255),width=5)
gloss=Image.new('RGBA',im.size);g=ImageDraw.Draw(gloss);g.ellipse((-300,-590,1400,470),fill=(255,255,255,23));im=Image.alpha_composite(im,gloss);im.putalpha(mask)
icons={'Icon.png':57,'Icon@2x.png':114,'Icon-72.png':72,'Icon-72@2x.png':144,'Icon-Small.png':29,'Icon-Small@2x.png':58,'Icon-Small-50.png':50,'Icon-Small-50@2x.png':100,'iTunesArtwork.png':512}
for name,size in icons.items():im.resize((size,size),Image.Resampling.LANCZOS).save(p/name)
for kind in ['movies','series','search','library','settings']:
    a=Image.new('RGBA',(64,64));c=ImageDraw.Draw(a);white=(255,255,255,255)
    if kind=='movies':
        c.rounded_rectangle((6,12,58,53),radius=3,outline=white,width=5)
        for x in [14,28,42]:c.rectangle((x,17,x+6,22),fill=white);c.rectangle((x,43,x+6,48),fill=white)
        c.polygon([(27,26),(27,40),(39,33)],fill=white)
    elif kind=='series':
        c.rounded_rectangle((5,17,59,52),radius=5,outline=white,width=5);c.line((20,6,32,17,43,6),fill=white,width=4);c.line((23,58,42,58),fill=white,width=4)
    elif kind=='search':c.ellipse((7,6,43,42),outline=white,width=7);c.line((40,40,58,58),fill=white,width=8)
    elif kind=='library':
        for x in [9,26,43]:c.rounded_rectangle((x,8,x+12,56),radius=2,fill=white)
    else:
        c.ellipse((12,12,52,52),outline=white,width=11)
        for xy in [(27,3,37,15),(27,49,37,61),(3,27,15,37),(49,27,61,37),(8,8,19,19),(45,45,56,56),(8,45,19,56),(45,8,56,19)]:c.rectangle(xy,fill=white)
    a.save(p/f'tab-{kind}@2x.png');a.resize((32,32),Image.Resampling.LANCZOS).save(p/f'tab-{kind}.png')
info=plistlib.loads((p/'Info.plist').read_bytes());info.pop('LSApplicationQueriesSchemes',None);info['CFBundleIconFiles']=['Icon','Icon@2x','Icon-72','Icon-72@2x','Icon-Small','Icon-Small@2x'];(p/'Info.plist').write_bytes(plistlib.dumps(info))
