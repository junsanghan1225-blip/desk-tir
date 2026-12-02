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
def lamp(front, out):
    im=Image.open(front).convert('RGBA'); dark,light=body_color(im)
    img=Image.new('RGBA',(120,150),(0,0,0,0)); d=ImageDraw.Draw(img)
    d.ellipse([28,104,92,146],fill=dark+(255,),outline=shade(dark,0.5)+(255,))     # 둥근 받침 (앞쪽)
    d.ellipse([36,110,84,124],fill=shade(light,0.9)+(255,))
    d.line([60,118,52,70],fill=shade(dark,0.8)+(255,),width=5)                     # 팔 (위에서 보면 짧게 겹침)
    d.line([52,70,64,40],fill=shade(dark,0.8)+(255,),width=5)
    d.ellipse([50,62,58,74],fill=shade(light,1.0)+(255,))
    d.ellipse([34,8,94,56],fill=dark+(255,),outline=shade(dark,0.5)+(255,))         # 갓 윗면 (원뿔을 위에서)
    d.ellipse([46,18,82,46],fill=shade(dark,1.4)+(255,))
    d.ellipse([58,26,70,38],fill=shade(light,1.2)+(255,))                           # 꼭지
    d.ellipse([40,14,88,50],outline=(255,206,110,255),width=2)                    # 갓 안쪽 따뜻한 빛 테두리
    img.save(out)
if __name__=='__main__':
    kind,front,out=sys.argv[1:4]
    (monitor if kind=='monitor' else lamp)(front,out,*( [float(sys.argv[4])] if len(sys.argv)>4 else []))
