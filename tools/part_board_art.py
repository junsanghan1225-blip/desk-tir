"""조립 화면용 부품 그림 중 PixelLab으로 안 뽑은 것을 기존 그림에서 만든다 (크레딧 0): python tools/part_board_art.py
CPU 12 (뚜껑 · 기판 색) · 팬리스 쿨러 · 로우프로파일 GPU(팬 하나) · 4TB SSD(구리 방열판)"""
from PIL import Image, ImageDraw, ImageOps
R = "resource/pixellab/"


def tint(im, dark, light):   # 밝기는 두고 색만
    a = im.getchannel("A")
    out = ImageOps.colorize(ImageOps.autocontrast(im.convert("L"), mask=a), dark, light).convert("RGBA")
    out.putalpha(a)
    return out


# --- CPU: 가운데 뚜껑과 둘레 기판을 따로 칠함 (쇼핑 아이콘과 같은 색) ---
base = Image.open(R + "inb_cpu.png").convert("RGBA")
GREEN, BLUE, BLACK = ("#06301c", "#2f9a5c"), ("#0c2a48", "#3f86bd"), ("#15151c", "#4a4a58")
SILVER, GREY, GOLD, DARK = ("#6d7480", "#f2f4f7"), ("#5c6068", "#b9bdc4"), ("#7a5310", "#ffd966"), ("#1d1e26", "#6b6e7c")
CPUS = {   # id: 기판, 뚜껑, 표시
    "cpu1": (GREEN, SILVER, ""), "cpu4": (GREEN, SILVER, "#e8772e"), "cpu5": (BLACK, DARK, "stripe"),
    "cpu8": (GREEN, GREY, "leaf"), "cpu9": (GREEN, SILVER, "rainbow"), "cpu10": (("#2c1550", "#8a4fe0"), DARK, ""),
    "cpu6": (BLUE, SILVER, ""), "cpu2": (BLUE, SILVER, "#ffd966"), "cpu3": (BLUE, GOLD, ""),
    "cpu7": (GREEN, GREY, ""), "cpu11": (BLUE, SILVER, "#8a4fe0"), "cpu12": (BLUE, SILVER, "#e04848"),
}
LID = (34, 34, 95, 95)
for k, (sub, lid, mark) in CPUS.items():
    im = tint(base, *sub)
    im.paste(tint(base.crop(LID), *lid), LID[:2])
    d = ImageDraw.Draw(im)
    if mark == "stripe":
        d.rectangle([59, 40, 70, 89], fill="#e8772e")
    elif mark == "leaf":
        d.ellipse([54, 58, 76, 72], fill="#3fa045", outline="#1f5c26")
        d.line([52, 74, 74, 60], fill="#1f5c26", width=2)
    elif mark == "rainbow":
        for i, c in enumerate(["#e04848", "#f0a030", "#f0e050", "#48b858", "#4878e0", "#8a4fe0"]):
            d.rectangle([53 + i * 4, 56, 56 + i * 4, 74], fill=c)
    elif mark:   # 모서리 표시
        d.polygon([(26, 26), (38, 26), (26, 38)], fill=mark)
    im.save(R + "inb_%s.png" % k)

# --- 팬리스 쿨러: 위에서 본 검은 방열판 + 구리 히트파이프 끝 ---
im = Image.new("RGBA", (160, 160))
d = ImageDraw.Draw(im)
d.rectangle([12, 12, 147, 147], fill="#0d0d14")
for y in range(16, 144, 8):
    d.rectangle([15, y, 144, y + 4], fill="#343543")
    d.rectangle([15, y, 144, y], fill="#5d5f70")
for x in (38, 66, 94, 122):
    for y in (44, 116):
        d.ellipse([x - 8, y - 8, x + 8, y + 8], fill="#7a3a16", outline="#0d0d14", width=2)
        d.ellipse([x - 5, y - 5, x + 3, y + 3], fill="#e88a4a")
im.save(R + "inb_cool5.png")

# --- 로우프로파일 GPU: 팬 하나 (쇼핑 그림과 같게) ---
tint(Image.open(R + "inb_gpu4.png").convert("RGBA"), "#101014", "#8f929c").save(R + "inb_gpu7.png")
# --- 4TB SSD: 구리 방열판 ---
im = Image.open("resource/pixellab/inb_ssd3.png").convert("RGBA")
body = (76, 14, 180, 34)
im.paste(Image.new("RGBA", (body[2] - body[0], body[3] - body[1]), "#8a4a22"), body[:2])
d = ImageDraw.Draw(im)
for x in range(body[0] + 2, body[2] - 2, 6):
    d.rectangle([x, body[1] + 2, x + 3, body[3] - 3], fill="#d98a52")
im.save(R + "inb_ssd5.png")

# --- 3차 부품 15개 중 안 뽑은 것 ---
def whiten(src, dst, box, light):   # 금색 방열판 칸만 하얗게
    im = Image.open(R + src).convert("RGBA")
    im.paste(tint(im.crop(box), "#8f93a6", light), box[:2])
    im.save(R + dst)


whiten("ram9.png", "ram8.png", (26, 23, 230, 48), "#ffffff")   # 뽑은 화이트 램은 기판이 투명하게 뚫려서 골드 램 모양을 씀
im = Image.open(R + "inb_ram9.png").convert("RGBA")
gold = im.load()
grey = tint(im, "#8f93a6", "#ffffff").load()
for y in range(im.height):
    for x in range(im.width):
        r, g, b, a = gold[x, y]
        if a and g > b + 25 and r > g and x < im.width * 0.62:
            gold[x, y] = grey[x, y]
im.save(R + "inb_ram8.png")
tint(Image.open(R + "inb_cool3.png").convert("RGBA"), "#6d7488", "#ffffff").save(R + "inb_cool8.png")
tint(Image.open(R + "inb_mb2.png").convert("RGBA"), "#07070b", "#c9ccd6").save(R + "inb_mb10.png")
im = Image.open(R + "inb_mb5.png").convert("RGBA")   # 핑크 보드: 하얀 보드의 방열판 · 램 슬롯 · 칩셋만 분홍
for b in [(0, 0, 157, 36), (0, 36, 24, 104), (182, 18, 202, 174), (228, 18, 248, 174), (270, 186, 325, 234)]:
    im.paste(tint(im.crop(b), "#c95f88", "#ffd3e0"), b[:2])
im.save(R + "inb_mb11.png")
for k, dark, light in [("9", "#8a3a5e", "#ffb3cb"), ("10", "#4d525c", "#c6cbd4"), ("11", "#6a6044", "#d9cfa8")]:   # 케이스 옆모습
    tint(Image.open(R + "side_case2.png").convert("RGBA"), dark, light).save(R + "side_case%s.png" % k)
Image.open(R + "side_case4.png").save(R + "side_case12.png")
