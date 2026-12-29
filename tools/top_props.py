# 소품을 '바로 위에서 본' 단순한 모양으로 그림 (정면 그림 색 + items.json 실제 크기 foot[cm])
# 쓰는 법: python tools/top_props.py [id ...]   (없으면 전부) → resource/pixellab/top_<id>.png (+ 색 변형 __c1~3)
import sys, os, json, math
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(__file__))
from top_draw import body_color, shade
from pixellab_gen import hue

P = 4.6 * 1.1  # 1cm = 탑뷰 화면 픽셀 (Rules.UNIT * desk.gd K) → 게임에서 1:1로 그려져 선명
PX = 'resource/pixellab/'
FOOT = {x['id']: x['foot'] for x in json.load(open('data/items.json')) if 'foot' in x}
A = lambda c, a=255: tuple(c) + (a,)
WOOD, PAPER, WHITE, BLACK, STEEL = (150, 100, 60), (236, 230, 214), (238, 236, 230), (34, 32, 40), (170, 175, 182)


class C:  # cm 단위로 그리는 캔버스
    def __init__(s, w, h):
        s.img = Image.new('RGBA', (round(w * P), round(h * P)), (0, 0, 0, 0)); s.d = ImageDraw.Draw(s.img)
    def b(s, box): return [round(v * P) for v in box[:2]] + [round(v * P) - 1 for v in box[2:]]
    def e(s, box, c, line=0.6): s.d.ellipse(s.b(box), fill=A(c), outline=A(shade(c, line)), width=1 if line else 0)
    def r(s, box, c, rad=0.6, line=0.6): s.d.rounded_rectangle(s.b(box), radius=round(rad * P), fill=A(c), outline=A(shade(c, line)) if line else None, width=1)
    def l(s, pts, c, w=0.4): s.d.line([round(v * P) for xy in pts for v in xy], fill=A(c), width=max(1, round(w * P)))
    def poly(s, pts, c): s.d.polygon([round(v * P) for xy in pts for v in xy], fill=A(c), outline=A(shade(c, 0.6)))
    def save(s, out):
        w, h = s.img.size
        for xy in [(0, 0), (w - 1, h - 1)]:   # ponytail: 게임이 투명 여백을 잘라내므로(db.gd used_rect) 모서리 점으로 실제 크기 유지
            if s.img.getpixel(xy)[3] == 0: s.img.putpixel(xy, (0, 0, 0, 1))
        s.img.save(out)


def headphones(c, x0, y0, w, h, col, cup):   # 헤드폰 위에서: 단순한 네모 + 양쪽 이어컵 자리 표시
    c.r([x0, y0 + h * 0.3, x0 + w, y0 + h], col, 1.2)
    for x in (x0 + 1, x0 + w - 4): c.r([x, y0 + h * 0.45, x + 3, y0 + h - 1], cup, 0.8, 0)


def laptop(c, W, D, dark, light):   # 펼친 노트북 위: 뒤쪽 화면 윗면(얇은 막대) + 본체 · 키보드 · 터치패드
    c.r([0.5, 0.5, W - 0.5, 2.2], dark, 0.4)
    c.r([0.5, 2.6, W - 0.5, D - 0.5], light, 0.8)
    c.r([2, 4, W - 2, 4 + (D - 7) * 0.55], shade(dark, 0.8), 0.3, 0)
    for i in range(1, 6):
        y = 4 + (D - 7) * 0.55 * i / 6; c.l([(2.4, y), (W - 2.4, y)], shade(light, 0.75), 0.15)
    tw = W * 0.3; c.r([W / 2 - tw / 2, D - 6.5, W / 2 + tw / 2, D - 1.5], shade(light, 0.9), 0.4)


def ring(*cols):   # 위에서 보면 동그란 물건: 바깥 → 안쪽 동심원 [(비율, 색)]
    def f(c, W, D, m):
        r = min(W, D) / 2 - 0.3
        for k, col in cols: c.e([m[0] - r * k, m[1] - r * k, m[0] + r * k, m[1] + r * k], col, 0.6 if k > 0.5 else 0)
    return f


def plush(col, ear, extra=None):   # 앉은 동물: 몸통 + 다리 + 머리(앞쪽) + 귀
    def f(c, W, D, m):
        for sx in (-1, 1): c.e([m[0] + sx * W * 0.3 - 2.2, D - 5.5, m[0] + sx * W * 0.3 + 2.2, D - 0.4], shade(col, 0.95))
        c.e([W * 0.14, 0.5, W * 0.86, D * 0.85], shade(col, 0.9))
        for sx in (-1, 1): c.e([m[0] + sx * W * 0.24 - 1.8, D * 0.18, m[0] + sx * W * 0.24 + 1.8, D * 0.18 + 3.6], ear)
        c.e([W * 0.22, D * 0.2, W * 0.78, D * 0.88], col)
        c.e([m[0] - 1.6, D * 0.72, m[0] + 1.6, D * 0.86], shade(col, 1.3), 0)
        if extra: extra(c, W, D, m)
    return f


def book_row(c, W, D, m):
    c.r([0.5, 1, W - 0.5, D - 1], BLACK, 0.4)
    for i, col in enumerate([(56, 110, 180), (110, 150, 60), (170, 50, 60)]): c.r([2.5 + i * 6.4, 2, 8.4 + i * 6.4, D - 2], col, 0.3); c.r([3.1 + i * 6.4, 2.6, 7.8 + i * 6.4, D - 3.4], PAPER, 0.1, 0)


def newton(c, W, D, m):
    c.r([0.5, 0.5, W - 0.5, D - 0.5], BLACK, 0.6)
    for y in (2, D - 2): c.l([(1.5, y), (W - 1.5, y)], STEEL, 0.6)
    for i in range(5): c.e([3.2 + i * 2.4, m[1] - 1.2, 5.5 + i * 2.4, m[1] + 1.2], (215, 218, 226))


def telescope(c, W, D, m):
    for a in (90, 210, 330): c.l([m, (m[0] + 8.5 * math.cos(math.radians(a)), m[1] + 8.5 * math.sin(math.radians(a)))], WOOD, 1.0)
    c.r([1, m[1] - 1.6, 15, m[1] + 1.6], (190, 150, 60), 0.5); c.r([14, m[1] - 2.4, W - 0.5, m[1] + 2.4], (215, 175, 75), 0.5)
    c.r([W - 2, m[1] - 2.4, W - 0.5, m[1] + 2.4], BLACK, 0.3)


def typewriter(c, W, D, m):
    teal = (60, 150, 150); c.r([1, 4, W - 1, D - 0.5], teal, 2); c.r([0.3, 1.5, W - 0.3, 6], BLACK, 1); c.r([7, 0.3, W - 7, 4], PAPER, 0.2)
    c.r([8, 8, W - 8, 12], shade(teal, 0.6), 1)
    for r in range(4):
        for i in range(10): x = 4.4 + i * 2.6 + (r % 2) * 0.8; c.e([x, 15 + r * 3, x + 1.7, 16.7 + r * 3], WHITE, 0.5)
    c.r([10, D - 3, W - 10, D - 1.6], WHITE, 0.5)


def synth(c, W, D, m):
    c.r([0.3, 0.3, W - 0.3, D - 0.3], (200, 80, 50), 0.6); c.r([1.6, 0.6, W - 1.6, D - 0.6], (48, 46, 56), 0.3)
    for i in range(16): x = 3 + (i % 8) * 3.2; y = 1.6 + (i // 8) * 2.6; c.e([x, y, x + 1.5, y + 1.5], [(220, 70, 70), (240, 190, 60), (80, 170, 220), (120, 200, 110)][i % 4])
    for i in range(10): c.r([2.2 + i * 2.56, 7.6, 4.6 + i * 2.56, D - 1.2], WHITE, 0.2)
    for i in (0, 1, 3, 4, 5, 7, 8): c.r([4.0 + i * 2.56, 7.6, 5.4 + i * 2.56, 11.6], BLACK, 0.1, 0)


def train(c, W, D, m):
    c.r([0.5, 1, 7, D - 1], shade(WOOD, 0.7), 0.4); c.r([6.5, 1.8, 17.5, D - 1.8], WOOD, 1.2); c.poly([(17, 1.2), (W - 0.4, m[1]), (17, D - 1.2)], shade(WOOD, 0.8))
    c.e([13, m[1] - 1.5, 16, m[1] + 1.5], shade(WOOD, 0.6)); c.e([9, m[1] - 1, 11, m[1] + 1], (200, 160, 70))


def toy_car(c, W, D, m):
    red = (190, 50, 45)
    for x in (2, 9.4):
        for y in (0.3, D - 2): c.r([x, y, x + 2.6, y + 1.7], BLACK, 0.4)
    c.r([0.4, 1.2, W - 0.4, D - 1.2], red, 0.8); c.r([4, 1.8, 7.6, D - 1.8], shade(red, 0.8), 0.4); c.r([3.2, 2.2, 4.2, D - 2.2], (120, 160, 190), 0.2, 0); c.r([8.4, 2, W - 1, D - 2], (60, 36, 40), 0.2)


def robot(body, lid, eye):
    def f(c, W, D, m):
        for x in (0.4, W - 2.8): c.r([x, m[1] - 1.4, x + 2.4, m[1] + 2.6], shade(body, 0.85), 0.8)
        c.r([2.2, m[1] - 2.6, W - 2.2, m[1] + 2.6], body, 1); c.e([m[0] - 2.5, m[1] - 2.2, m[0] + 2.5, m[1] + 2.6], lid)
        c.r([m[0] - 1.6, m[1] + 1, m[0] + 1.6, m[1] + 2], eye, 0.4, 0)
    return f


def dino(c, W, D, m):
    g = (60, 140, 60); c.poly([(0.4, m[1]), (7, m[1] - 2), (7, m[1] + 2)], shade(g, 0.85)); c.e([4.5, m[1] - 3, 12, m[1] + 3], g)
    c.e([10, m[1] - 1.9, W - 0.4, m[1] + 1.9], shade(g, 1.15))
    for x in (6, 8, 10): c.e([x, m[1] - 0.5, x + 1, m[1] + 0.5], shade(g, 0.6), 0)


def camera(body, top):
    def f(c, W, D, m):
        c.r([0.4, 0.5, W - 0.4, D - 2.4], body, 0.8); c.r([0.8, 0.8, W - 0.8, 2], top, 0.3, 0); c.r([m[0] - 2.2, D - 3.2, m[0] + 2.2, D - 0.3], shade(body, 0.6), 0.5)
        c.e([1.2, 1, 3, 2.8], STEEL); c.e([W - 3, 1, W - 1.4, 2.6], STEEL)
    return f


def stand(base, bar):   # 받침 위에 얇게 선 것 (메달 · 칠판 · 카세트)
    def f(c, W, D, m):
        c.r([0.4, 0.4, W - 0.4, D - 0.4], base, 0.6); c.r([1, m[1] - 0.8, W - 1, m[1] + 0.8], bar, 0.3)
    return f


def spout(col, lid, knob):   # 주전자: 몸통 + 주둥이(왼쪽) + 손잡이(오른쪽)
    def f(c, W, D, m):
        r = D / 2 - 0.4; c.poly([(0.4, m[1]), (m[0] - r + 1.5, m[1] - 1.6), (m[0] - r + 1.5, m[1] + 1.6)], col); c.r([m[0] + r - 1, m[1] - 0.8, W - 0.4, m[1] + 0.8], shade(knob, 0.9), 0.6)
        c.e([m[0] - r, m[1] - r, m[0] + r, m[1] + r], col); c.e([m[0] - r * 0.6, m[1] - r * 0.6, m[0] + r * 0.6, m[1] + r * 0.6], lid); c.e([m[0] - 0.9, m[1] - 0.9, m[0] + 0.9, m[1] + 0.9], knob)
    return f


def box(col, inner, trim=None):   # 네모난 물건
    def f(c, W, D, m):
        c.r([0.4, 0.4, W - 0.4, D - 0.4], col, 1); c.r([1.6, 1.4, W - 1.6, D - 2], inner, 0.6)
        if trim: c.r([1.2, D - 1.6, W - 1.2, D - 0.9], trim, 0.2, 0)
    return f


def also(f, g):
    def h(c, W, D, m): f(c, W, D, m); g(c, W, D, m)
    return h


BRASS, GLASS, GOLD = (180, 140, 60), (150, 195, 220), (235, 190, 60)
NEW = {   # 2026-12 추가 소품 40개
    'astronaut': robot(WHITE, WHITE, BLACK), 'toy_robot': robot((60, 140, 145), (80, 165, 165), (250, 190, 60)),
    'bear_plush': plush((150, 95, 50), (120, 72, 38)), 'cat_plush': plush((130, 130, 138), (225, 150, 150), lambda c, W, D, m: [c.l([(m[0] - 2, y), (m[0] + 2, y)], (70, 70, 78), 0.5) for y in (5, 6.4)]),
    'capybara': plush((185, 125, 75), (140, 90, 55), lambda c, W, D, m: c.e([m[0] - 1.5, m[1] - 1.5, m[0] + 1.5, m[1] + 1.5], (240, 140, 40))),
    'chess': also(ring((1, WOOD), (0.7, shade(WOOD, 1.25))), lambda c, W, D, m: c.r([m[0] - 0.8, 1.6, m[0] + 0.8, D - 1.2], shade(WOOD, 0.75), 0.6)),
    'crt_tv': also(box((225, 105, 40), (190, 85, 30), (120, 140, 125)), lambda c, W, D, m: [c.l([(m[0], 5), (m[0] + s * 4, 1.5)], STEEL, 0.3) for s in (-1, 1)]),
    'dino': dino, 'duck': also(ring((1, (250, 210, 50)), (0.6, (255, 226, 90))), lambda c, W, D, m: c.r([m[0] - 1.2, D - 1.8, m[0] + 1.2, D - 0.3], (235, 110, 40), 0.5)),
    'film_camera': camera((44, 42, 48), STEEL), 'instant_cam': camera((190, 160, 215), (215, 190, 235)),
    'medal': stand((90, 90, 120), GOLD), 'cassette': stand((60, 58, 66), (130, 130, 136)), 'letterboard': stand(WOOD, (70, 72, 76)),
    'microscope': lambda c, W, D, m: (c.r([2, 2, W - 2, D - 0.5], WHITE, 1), c.r([3.5, 9, W - 3.5, 15], BLACK, 0.3), c.r([m[0] - 1.6, 0.5, m[0] + 1.6, 11], (220, 222, 228), 1), c.e([m[0] - 1.2, 1, m[0] + 1.2, 3.4], BLACK)),
    'musicbox': ring((1, (235, 140, 175)), (0.82, (90, 80, 90)), (0.7, (215, 180, 90)), (0.45, (255, 200, 220)), (0.18, (110, 60, 40))),
    'newton': newton, 'snowglobe': ring((1, (110, 66, 40)), (0.88, GLASS), (0.7, WHITE), (0.3, (180, 60, 60))), 'telescope': telescope,
    'toy_car': toy_car, 'train': train,
    'trophy': lambda c, W, D, m: (c.r([m[0] - 4.5, 1, m[0] + 4.5, D - 1], BLACK, 0.4), c.r([0.5, m[1] - 0.6, W - 0.5, m[1] + 0.6], GOLD, 0.5), c.e([m[0] - 4, m[1] - 4, m[0] + 4, m[1] + 4], GOLD), c.e([m[0] - 3, m[1] - 3, m[0] + 3, m[1] + 3], shade(GOLD, 0.6), 0)),
    'bookend': book_row, 'coffee_dripper': also(lambda c, W, D, m: c.r([0.3, 0.3, W - 0.3, D - 0.3], WOOD, 0.6), ring((0.9, GLASS), (0.72, PAPER), (0.5, (80, 48, 30)))),
    'cookie_jar': ring((1, GLASS), (0.86, (190, 130, 70)), (0.6, (170, 112, 58)), (0.2, (120, 76, 40))),
    'fishbowl': also(ring((1, GLASS), (0.78, (70, 140, 200))), lambda c, W, D, m: (c.e([7, 8, 11.5, 10.5], (245, 130, 40), 0), c.poly([(11, 9.2), (13, 7.8), (13, 10.6)], (245, 130, 40)))),
    'hourglass': ring((1, WOOD), (0.78, shade(WOOD, 1.25)), (0.25, shade(WOOD, 0.6))),
    'metronome': also(box(WOOD, shade(WOOD, 1.2)), lambda c, W, D, m: (c.r([m[0] - 2, m[1] - 2, m[0] + 2, m[1] + 2], shade(WOOD, 0.8), 0.3), c.l([(m[0], m[1] + 2), (m[0], D - 1)], STEEL, 0.4))),
    'moka': spout(STEEL, shade(STEEL, 1.15), BLACK), 'teapot': spout(WHITE, (190, 210, 235), (70, 120, 200)),
    'ramen': also(ring((0.95, (200, 45, 40)), (0.82, (235, 190, 110)), (0.3, (250, 235, 200))), lambda c, W, D, m: [c.l([(m[0], 5 + i), (W - 0.4, 0.8 + i)], (90, 50, 30), 0.4) for i in (0, 1)]),
    'typewriter': typewriter, 'umbrella_fan': lambda c, W, D, m: (c.e([5, 3, 15, 13], BRASS), c.r([0.5, 6, W - 0.5, 9.5], shade(BRASS, 0.8), 1.2), c.e([m[0] - 1.4, 8, m[0] + 1.4, 10.8], shade(BRASS, 1.25))),
    'jellyfish': ring((1, (44, 46, 54)), (0.72, (60, 64, 74)), (0.3, (90, 170, 230))), 'lantern': ring((1, BRASS), (0.74, (255, 205, 110)), (0.5, shade(BRASS, 0.8)), (0.2, shade(BRASS, 1.3))),
    'lava_lamp': ring((1, STEEL), (0.72, (190, 60, 200)), (0.4, (235, 130, 240))), 'mushroom_lamp': ring((1, (235, 220, 175)), (0.7, (250, 238, 200)), (0.35, (255, 248, 222))),
    'paper_lamp': also(ring((1, (240, 236, 226)), (0.55, (255, 240, 200)), (0.2, STEEL)), lambda c, W, D, m: [c.l([(m[0] + 5.8 * math.cos(math.radians(a)), m[1] + 5.8 * math.sin(math.radians(a))), (m[0] + 9.2 * math.cos(math.radians(a)), m[1] + 9.2 * math.sin(math.radians(a)))], (205, 200, 190), 0.2) for a in range(0, 360, 20)]),
    'radio': also(box((120, 205, 170), (140, 220, 188), WHITE), lambda c, W, D, m: c.l([(3, 2), (W - 4, 2)], STEEL, 0.4)), 'synth': synth,
}


def draw(id, dark, light):
    W, D = FOOT[id.split('__')[0]]; c = C(W, D); m = (W / 2, D / 2)
    if id == 'block_ship':
        body, hi, lo = (88, 88, 104), (138, 138, 158), (44, 44, 56)   # 위에서 본 블록 우주선 (기수 왼쪽)
        for sgn in (-1, 1):   # 뒤로 꺾인 날개 + 날개 끝 포
            y0, y1 = m[1] + sgn * 1.8, m[1] + sgn * 6.4
            c.poly([(11, y0), (19, y1), (23, y1), (21, y0)], body); c.l([(12.5, y0 + sgn * 0.6), (19.5, y1 - sgn * 0.6)], hi, 0.25)
            c.l([(9, y1 - sgn * 0.3), (19.5, y1 - sgn * 0.3)], lo, 0.5)
        c.poly([(0.8, m[1]), (6, m[1] - 2.2), (22.5, m[1] - 2.2), (22.5, m[1] + 2.2), (6, m[1] + 2.2)], body)   # 몸통
        c.l([(6, m[1] - 1.7), (22, m[1] - 1.7)], hi, 0.3)
        c.poly([(5.5, m[1]), (8, m[1] - 1.1), (11.5, m[1] - 1.1), (11.5, m[1] + 1.1), (8, m[1] + 1.1)], lo)   # 조종석 유리
        c.l([(8.5, m[1] - 0.6), (10.8, m[1] - 0.6)], (120, 170, 220), 0.3)
        c.r([14, m[1] - 1, 18, m[1] + 1], hi, 0.2, 0)   # 등 위 패널
        c.r([16.5, m[1] - 0.4, 22, m[1] + 0.4], lo, 0, 0)   # 꼬리 날개(위에서 보면 얇은 선)
        for y in (m[1] - 1.4, m[1] + 1.4):   # 엔진 두 개 + 불꽃
            c.r([22, y - 1, 24.2, y + 1], lo, 0.3); c.e([24, y - 0.7, 25.6, y + 0.7], (255, 170, 80), 0)
    elif id == 'book':
        c.r([0.5, 0.5, W - 0.5, D - 0.5], WOOD, 0.5)
        x = 2
        for i, col in enumerate([(170, 50, 50), (50, 90, 160), (60, 130, 80), (200, 160, 60), (120, 60, 130), (40, 110, 140), (180, 90, 50)]):
            bw = 2.4 + (i % 3) * 0.6; c.r([x, 3, x + bw, D - 3], col, 0.2); x += bw + 0.3
    elif id == 'book_stack':
        c.r([1.6, 1.2, W - 0.4, D - 0.4], (120, 70, 50), 0.4); c.r([0.6, 0.6, W - 1.4, D - 1.2], (60, 80, 120), 0.4)
        c.r([0.6, 0.6, W - 1.4, D - 1.2], (60, 80, 120), 0.4); c.l([(W - 2.2, 1.2), (W - 2.2, D - 1.8)], PAPER, 0.5)
    elif id == 'calendar':
        c.r([0.5, 1, W - 0.5, D - 1], PAPER, 0.3); c.l([(1, m[1]), (W - 1, m[1])], shade(PAPER, 0.6), 0.4)
        c.r([1, 1, W - 1, 2.2], (190, 60, 60), 0.3, 0)
    elif id == 'candle':
        c.e([0.3, 0.3, W - 0.3, D - 0.3], (210, 150, 70)); c.e([1.2, 1.2, W - 1.2, D - 1.2], (245, 225, 170), 0)
        c.e([m[0] - 0.4, m[1] - 0.4, m[0] + 0.4, m[1] + 0.4], (255, 200, 60), 0)
    elif id == 'desk_clock':
        c.r([0.5, 1, W - 0.5, D - 1], dark, 0.6); c.r([1.2, D - 2.2, W - 1.2, D - 1.4], (230, 120, 60), 0.2, 0)
    elif id == 'desk_fan':
        c.r([4, 1, W - 4, 7], light, 1); c.r([1, 6.5, W - 1, 10.5], shade(light, 0.95), 1.5)
        for x in range(3, W - 2, 2): c.l([(x, 7), (x, 10)], shade(light, 0.7), 0.15)
    elif id == 'diffuser':
        c.e([1, 1, W - 1, D - 1], (200, 215, 190)); c.e([3.5, 3.5, W - 3.5, D - 3.5], (220, 200, 150))
        for a in range(0, 360, 60):
            c.l([m, (m[0] + 4.2 * math.cos(math.radians(a)), m[1] + 4.2 * math.sin(math.radians(a)))], (110, 80, 50), 0.3)
    elif id == 'figure':
        c.e([1, 1.5, W - 1, D - 0.5], STEEL); c.e([2.5, 1, W - 2.5, D - 1], WHITE); c.e([3.5, 2.5, W - 3.5, 5.5], BLACK, 0)
    elif id == 'gamepad':   # 위에서 본 패드: 몸통 + 양쪽 손잡이를 한 덩어리로 (테두리 → 안쪽 채움)
        g = shade(light, 1.05); o = shade(g, 0.55)
        for col, k in ((o, 0), (g, 0.25)):
            c.e([1 + k, 3 + k, 7 - k, 10.5 - k], col, 0); c.e([9 + k, 3 + k, 15 - k, 10.5 - k], col, 0); c.r([3.5 + k, 1.5 + k, 12.5 - k, 7.5 - k], col, 1.5, 0)
        c.r([3.2, 4.2, 5.4, 4.8], dark, 0, 0); c.r([4.0, 3.4, 4.6, 5.6], dark, 0, 0)
        for x, y, col in [(11.6, 3.4, (220, 80, 80)), (12.5, 4.3, (80, 160, 220)), (10.7, 4.3, (230, 200, 70)), (11.6, 5.2, (90, 190, 110))]:
            c.e([x - 0.45, y - 0.45, x + 0.45, y + 0.45], col, 0)
        c.e([5.4, 6.0, 7.2, 7.8], dark); c.e([8.8, 6.0, 10.6, 7.8], dark)
    elif id == 'globe':
        c.e([3, 3, W - 3, D - 3], BLACK); c.e([4, 4, W - 4, D - 4], (60, 120, 200))
        for box in ([7, 7, 12, 12], [13, 10, 17, 16], [8, 14, 11, 17]): c.e(box, (90, 170, 90), 0)
        c.l([(m[0], 3.5), (m[0], D - 3.5)], (190, 170, 90), 0.4)
    elif id == 'headphone_stand':
        c.r([2, 2, W - 2, D - 2], shade(dark, 1.6), 1); c.r([1, 6.2, W - 1, 7.8], STEEL, 0.6)   # 받침 위 막대에 머리띠가 걸쳐짐
        for x in (0.5, W - 2.5): c.r([x, 3.5, x + 2, 10.5], shade(STEEL, 0.6), 0.8)   # 양쪽 이어컵(옆면)
    elif id == 'headphones':
        headphones(c, 0.5, 1, W - 1, D - 1, light, shade(light, 0.85))
    elif id == 'headset':
        c.r([m[0] - 2, 0.3, m[0] + 2, 2], STEEL, 0.3); headphones(c, 0.5, 1.5, W - 1, D - 2, shade(dark, 1.8), shade(dark, 1.4))
    elif id.startswith('laptop'):   # 정면 그림은 화면(검정)이 대부분이라 본체 색은 직접 지정
        body = (60, 58, 72) if 'gaming' in id else (196, 198, 204)
        laptop(c, W, D, shade(body, 0.75), body)
    elif id == 'humidifier':
        c.e([0.5, 0.5, W - 0.5, D - 0.5], WHITE); c.e([4.5, 4.5, W - 4.5, D - 4.5], shade(WHITE, 0.75)); c.e([5.8, 5.8, W - 5.8, D - 5.8], BLACK, 0)
    elif id == 'lucky_cat':
        c.r([0.5, 0.5, W - 0.5, D - 0.5], (190, 50, 50), 0.8); c.e([2, 3.5, 8, 9.5], WHITE); c.e([2.5, 1, 7.5, 6], WHITE)
        c.poly([(2.8, 1.8), (3.6, 0.3), (4.6, 1.3)], WHITE); c.poly([(5.4, 1.3), (6.4, 0.3), (7.2, 1.8)], WHITE); c.e([7.2, 2.5, 9.2, 4.5], WHITE)
    elif id == 'mic':
        c.r([0.5, 0.5, 4.5, 4], STEEL, 0.3); c.l([(2.5, 2.5), (14, 9)], BLACK, 0.8); c.l([(14, 9), (13, 15)], BLACK, 0.8)
        c.r([10.5, 14, 16, 22], dark, 2.5); c.r([11.5, 15, 15, 21], shade(dark, 1.5), 1.6, 0)
    elif id == 'mic_desk':
        for a in (90, 210, 330):
            c.l([m, (m[0] + 5.5 * math.cos(math.radians(a)), m[1] + 5.5 * math.sin(math.radians(a)))], BLACK, 0.6)
        c.e([3, 3, W - 3, D - 3], STEEL); c.e([4.2, 4.2, W - 4.2, D - 4.2], shade(STEEL, 0.7), 0)
    elif id == 'mood_lamp':
        c.e([0.5, 0.5, W - 0.5, D - 0.5], shade(dark, 0.8)); c.e([2, 2, W - 2, D - 2], light); c.e([4.5, 4.5, W - 4.5, D - 4.5], shade(light, 1.25), 0)
    elif id == 'moon_lamp':
        c.r([0.5, 0.5, W - 0.5, D - 0.5], WOOD, 0.8); c.e([1.5, 1.5, W - 1.5, D - 1.5], (250, 235, 180))
        for box in ([4, 4, 7, 7], [9, 8, 11, 10], [5, 10, 7, 12]): c.e(box, (215, 195, 140), 0)
    elif id == 'pen_holder':
        c.e([0.3, 0.3, W - 0.3, D - 0.3], dark); c.e([1.2, 1.2, W - 1.2, D - 1.2], shade(dark, 0.6), 0)
        for x, y, col in [(3, 3, (220, 70, 70)), (5.5, 3.2, (60, 120, 210)), (3.5, 5.5, (240, 200, 60)), (5.8, 5.6, BLACK), (4.5, 4.4, (80, 180, 90))]:
            c.e([x - 0.6, y - 0.6, x + 0.6, y + 0.6], col, 0)
    elif id == 'photo':
        c.l([(m[0], 2.5), (m[0], 6.5)], shade(WOOD, 0.7), 0.5); c.r([0.5, 1.5, W - 0.5, 3], WOOD, 0.3)
    elif id == 'rgb_cube':
        c.r([0.5, 0.5, W - 0.5, D - 0.5], shade(dark, 0.9), 0.4); c.r([1.5, 1.5, W - 1.5, D - 1.5], light, 0.3); c.r([3.5, 3.5, W - 3.5, D - 3.5], shade(light, 1.3), 0.3, 0)
    elif id == 'rubik':
        cols = [(220, 60, 60), (240, 200, 50), (60, 160, 90), (60, 110, 210), (240, 140, 50), WHITE]
        c.r([0.2, 0.2, W - 0.2, D - 0.2], BLACK, 0.3, 0)
        for i in range(9):
            x, y = 0.5 + (i % 3) * 1.7, 0.5 + (i // 3) * 1.7; c.r([x, y, x + 1.5, y + 1.5], cols[(i * 5) % 6], 0.2, 0)
    elif id == 'salt_lamp':
        c.r([0.5, 0.5, W - 0.5, D - 0.5], WOOD, 0.6); c.poly([(3, 2.5), (8, 1.8), (11, 5), (10, 10.5), (5, 11), (2, 7.5)], (245, 150, 70))
        c.poly([(5, 4), (8, 4), (9, 7), (6, 8.5)], (255, 190, 110))
    elif id == 'soundbar':
        c.r([0.5, 1.5, W - 0.5, D - 1.5], shade(dark, 1.6), 2)
        for x in range(3, W - 2, 2): c.l([(x, 3), (x, D - 3)], shade(dark, 1.3), 0.15)
    elif id == 'speaker':
        c.r([0.5, 0.5, W - 0.5, D - 0.5], WOOD, 0.4); c.r([0.5, D - 2, W - 0.5, D - 0.5], BLACK, 0.3, 0)
    elif id == 'speaker_bt':
        c.e([0.3, 0.3, W - 0.3, D - 0.3], light); c.e([1.3, 1.3, W - 1.3, D - 1.3], shade(dark, 0.7), 0)
        for i in range(-2, 3):
            for j in range(-2, 3):
                if i * i + j * j <= 5: c.e([m[0] + i * 1.4 - 0.3, m[1] + j * 1.4 - 0.3, m[0] + i * 1.4 + 0.3, m[1] + j * 1.4 + 0.3], shade(dark, 1.4), 0)
    elif id == 'stream_deck':
        c.r([0.3, 0.8, W - 0.3, D - 0.3], dark, 0.8)
        for i in range(15):
            x, y = 1.2 + (i % 5) * 2, 2 + (i // 5) * 2.2; c.r([x, y, x + 1.6, y + 1.7], [(200, 90, 220), (90, 160, 230), (240, 240, 250)][i % 3], 0.3, 0)
    elif id == 'tissue':
        c.r([0.5, 1, W - 0.5, D - 1], WHITE, 0.5); c.r([5, m[1] - 0.6, W - 5, m[1] + 0.6], shade(WHITE, 0.7), 0.3, 0)
        c.poly([(9, m[1]), (11, 3.5), (13, m[1] - 0.8), (15.5, 4), (15, m[1] + 1.5), (11, 8)], (250, 250, 250))
    elif id == 'tumbler':
        c.e([0.3, 0.3, W - 0.3, D - 0.3], STEEL); c.e([1.4, 1.4, W - 1.4, D - 1.4], BLACK, 0); c.e([2.4, 2.4, W - 2.4, D - 2.4], (70, 70, 78), 0)
        c.r([m[0] - 1, 2.2, m[0] + 1, 3.2], STEEL, 0.3, 0)
    elif id == 'turntable':
        c.r([0.5, 0.5, W - 0.5, D - 0.5], WOOD, 1); c.e([3, 3, 31, 31], BLACK); c.e([13.5, 13.5, 20.5, 20.5], (220, 180, 70), 0)
        c.e([16.5, 16.5, 17.5, 17.5], BLACK, 0); c.e([34, 3, 39, 8], STEEL); c.l([(36.5, 5.5), (37, 22), (30, 27)], STEEL, 0.6)
    elif id == 'webcam':
        c.r([0.5, 1, W - 0.5, 4], dark, 1.2); c.r([3.5, 3.6, W - 3.5, 5.5], BLACK, 0.3); c.e([m[0] - 0.6, 3.6, m[0] + 0.6, 4.8], (90, 140, 210), 0)
    elif id.startswith('mug'):   # 바깥 원(컵) + 안 원(커피) + 작은 손잡이
        w = (240, 236, 228) if '__' not in id else light
        c.r([8, 3.6, 11.6, 5.4], w, 0.8); c.e([0.4, 0.4, 8.6, 8.6], w); c.e([1.8, 1.8, 7.2, 7.2], (96, 58, 36), 0)
    elif id.startswith('lamp_'):   # 동그란 갓 하나 + 빛 테두리 (갓 지름 16cm, 칸은 팔 길이 포함)
        cx, cy = W / 2, D / 2; c.e([cx - 9, cy - 9, cx + 9, cy + 9], (255, 226, 140), 0); c.img.putalpha(c.img.getchannel('A').point(lambda a: min(a, 110)))
        c.e([cx - 8, cy - 8, cx + 8, cy + 8], light)
    elif id.startswith('monitor') and id not in ('monitor_arm', 'monitor_arm_gas', 'monitor_bar'):   # 화면 윗면 막대 + 목 + 받침
        sw = W - 1; c.r([0.5, 0.5, 0.5 + sw, 2.6], dark, 0.5); c.l([(1.2, 1.0), (sw - 0.2, 1.0)], shade(light, 1.1), 0.2)
        c.r([W / 2 - 1.3, 2.6, W / 2 + 1.3, 7], shade(dark, 0.9), 0); bw = min(W * 0.34, 22); c.r([W / 2 - bw / 2, 6.5, W / 2 + bw / 2, D - 0.5], dark, 1.2)
    elif id in NEW:
        NEW[id](c, W, D, m)
    else:
        return None
    return c


if __name__ == '__main__':
    ids = sys.argv[1:] or list(FOOT)
    for id in ids:
        if not os.path.exists(PX + id + '.png'): continue
        dark, light = body_color(Image.open(PX + id + '.png'))
        c = draw(id, dark, light)
        if not c: continue
        c.save(PX + 'top_%s.png' % id)
        for k in (1, 2, 3):
            v = '%s__c%d' % (id, k)
            if not os.path.exists(PX + 'top_%s.png' % v): continue
            if id == 'mug': draw(v, *body_color(Image.open(PX + v + '.png'))).save(PX + 'top_%s.png' % v)   # 흰 컵은 색을 돌려도 흰색이라 색 컵 정면에서 직접
            else: hue(c.img, k * 64).save(PX + 'top_%s.png' % v)
        print('ok', id)
    for id in ('keyboard', 'gaming_kb', 'kb_mini', 'kb_white', 'mouse_gaming', 'mouse_vertical', 'tablet'):   # 원래 위에서 본 AI 그림: 화면 크기로 미리 줄여 1:1로 (게임 안 확대·축소로 뭉개짐 방지)
        for f in [f for f in os.listdir(PX) if f.startswith('top_' + id) and f.endswith('.png') and f[4:-4].split('__')[0] == id]:
            im = Image.open(PX + f).convert('RGBA'); im = im.crop(im.getbbox()); w = round(FOOT[id][0] * P)
            if im.width != w: im.resize((w, round(im.height * w / im.width)), Image.LANCZOS).save(PX + f)
