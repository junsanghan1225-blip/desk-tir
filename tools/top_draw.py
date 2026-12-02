# 정면 그림에서 색 · 폭을 따서 '바로 위에서 본' 모니터 · 스탠드를 픽셀로 그림 (AI는 진짜 위 시점을 못 그려서)
# 쓰는 법: python tools/top_draw.py monitor resource/pixellab/<id>.png resource/pixellab/top_<id>.png [폭 배율]  ·  lamp <정면> <출력>
import sys
from PIL import Image, ImageDraw
def body_color(im):
    px=[p for p in im.convert('RGBA').getdata() if p[3]>200]
    px.sort(key=lambda p:p[0]+p[1]+p[2]); return px[len(px)//3][:3], px[len(px)*3//4][:3]
def shade(c,k): return tuple(max(0,min(255,int(v*k))) for v in c)
def monitor(front, out, scale=1.0):
    im=Image.open(front).convert('RGBA'); b=im.getbbox(); w=b[2]-b[0]
    dark,light=body_color(im)
    W=int(220*scale); H=int(110); img=Image.new('RGBA',(W+8,H),(0,0,0,0)); d=ImageDraw.Draw(img)
    x0=4; # 화면 윗면 (얇은 막대, 뒤쪽)
    d.rounded_rectangle([x0,8,x0+W-1,8+12],radius=3,fill=dark+(255,),outline=shade(dark,0.5)+(255,))
    d.line([x0+3,10,x0+W-4,10],fill=shade(light,1.1)+(255,))      # 윗면 빛
    cx=x0+W//2
    d.rectangle([cx-6,20,cx+6,44],fill=shade(dark,0.9)+(255,),outline=shade(dark,0.5)+(255,))   # 목
    bw=int(W*0.32); d.rounded_rectangle([cx-bw//2,40,cx+bw//2,76],radius=6,fill=dark+(255,),outline=shade(dark,0.5)+(255,))  # 받침
    d.line([cx-bw//2+4,43,cx+bw//2-4,43],fill=shade(light,1.0)+(255,))
    img.save(out)
def lamp(front, out):   # 위에서 본 스탠드: 동그란 갓 하나 + 빛 테두리
    im=Image.open(front).convert('RGBA'); dark,light=body_color(im)
    img=Image.new('RGBA',(150,150),(0,0,0,0)); d=ImageDraw.Draw(img)   # 칸(팔 길이 포함)보다 갓이 작게: 둘레 여백
    d.ellipse([29,29,121,121],fill=(255,226,140,110))                                         # 빛 테두리
    d.ellipse([35,35,115,115],fill=light+(255,),outline=shade(light,0.5)+(255,),width=2)     # 갓
    for xy in [(0,0),(149,149)]: img.putpixel(xy,(0,0,0,1))   # ponytail: 게임이 투명 여백을 잘라내므로(db.gd used_rect) 모서리 점으로 여백 유지
    img.save(out)
def mug(front, out, white=0):   # 위에서 본 컵: 바깥 원(컵) + 안 원(커피) + 작은 손잡이
    im=Image.open(front).convert('RGBA'); dark,light=body_color(im)
    c=(240,236,228) if white else light
    img=Image.new('RGBA',(72,60),(0,0,0,0)); d=ImageDraw.Draw(img)
    d.rounded_rectangle([52,24,68,36],radius=5,fill=c+(255,),outline=shade(c,0.6)+(255,))  # 손잡이
    d.ellipse([2,2,58,58],fill=c+(255,),outline=shade(c,0.6)+(255,),width=2)                # 컵
    d.ellipse([11,11,49,49],fill=(96,58,36,255))                                            # 커피
    img.save(out)
if __name__=='__main__':
    kind,front,out=sys.argv[1:4]
    {'monitor':monitor,'lamp':lamp,'mug':mug}[kind](front,out,*( [float(sys.argv[4])] if len(sys.argv)>4 else []))
