# PixelLab으로 게임 그림 뽑기. 키는 파일에 안 적고 환경 변수로만 받음.
#   Windows:  set PIXELLAB_API_KEY=내키
#             python tools\pixellab_gen.py            (목록 전부, 이미 있는 건 건너뜀)
#             python tools\pixellab_gen.py gpu_mid    (하나만)
# 목록: tools/pixellab_list.json  →  결과: resource/pixellab/<id>.png
# ponytail: 표준 라이브러리만 (pip 설치 없이 바로 실행)
import base64, io, json, os, sys, time, urllib.request, urllib.error

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIST = os.path.join(ROOT, "tools", "pixellab_list.json")
OUT = os.path.join(ROOT, "resource", "pixellab")
URL = "https://api.pixellab.ai/v1/generate-image-pixflux"
SIZE = 256   # 기본 크기 (2026-12-01 결정)
STYLE = "pixel art, game item icon, centered, single object, clean product only, no glow, no light rays, no shadow"
LOOK = {   # kind별 공통 문구 (없으면 아이콘)
    "char": "pixel art character portrait, centered, plain background",
    "scene": "pixel art game background, wide room view, no people",
}
DESK_VIEW = "front view from slightly above, standing alone, no table, no desk surface"   # 책상 소품: 쇼핑·책상 같은 그림 (2026-12-01 결정)
PX_PER_CM = 5.5   # 게임 책상 축척 (db.gd size_of)
ICON_VIEW = "three-quarter view from slightly above"   # 아이콘 시점 (각도별 그림은 view로 따로)   # 모든 그림 공통 화풍


def b64(path, size=None):
    from PIL import Image
    im = Image.open(path).convert("RGBA")
    if size:
        im = im.resize(size, Image.NEAREST)
    buf = io.BytesIO()
    im.save(buf, "PNG")
    return {"type": "base64", "base64": base64.b64encode(buf.getvalue()).decode()}


def fit(path, cap=400):
    """예전 그림 비율 그대로, 긴 쪽을 cap에 맞춘 크기 (게임 속 자리와 딱 맞게)."""
    from PIL import Image
    w, h = Image.open(path).size
    k = cap / max(w, h)
    return max(16, round(w * k / 4) * 4), max(16, round(h * k / 4) * 4)   # PixelLab은 4의 배수만 받음


def old_sprite(name):
    for d in ("real", ""):
        p = os.path.join(ROOT, "resource", d, name + ".png")
        if os.path.exists(p):
            return p


def gen(item, key, items):
    # 각도별 그림: 기준 그림(base)과 같은 설명·같은 색 팔레트, 예전 그림(init)의 모양·크기를 밑그림으로
    extra = {}
    if "base" in item:
        base = next(i for i in items if i["id"] == item["base"])
        init = os.path.join(OUT, base["id"] + ".png") if item["init"] == "@base" else old_sprite(item["init"])
        item = {**item, "prompt": f"{base['prompt']}, {item['view']}"}
        item["w"], item["h"] = (base["w"], base["h"]) if item["init"] == "@base" else fit(init)
        extra = {"init_image": b64(init, (item["w"], item["h"])), "init_image_strength": item.get("strength", 30),   # 낮을수록 모양은 새로, 크기·자리만 예전 그림 (2026-12-01 결정)
                 "color_image": b64(os.path.join(OUT, base["id"] + ".png"))}
        if not extra["init_image_strength"]:   # 0이면 밑그림 없이 크기만 맞춤 (밑그림이 모양을 망칠 때)
            del extra["init_image"], extra["init_image_strength"]
    w, h = item.get("w", SIZE), item.get("h", SIZE)
    scene = item.get("kind") == "scene"
    clear = not scene   # PixelLab 투명 배경 (256 이상도 됨, 2026-12-01 확인) → 둘레 번짐 없음
    bg = ""
    style = LOOK.get(item.get("kind"), ("" if extra else (DESK_VIEW if item.get("desk") else ICON_VIEW) + ", ") + STYLE)
    body = {"description": f"{item['prompt']}, {style}{bg}",
            "image_size": {"width": w, "height": h},
            "no_background": clear,
            "outline": "selective outline", "shading": "detailed shading", "detail": "highly detailed", **extra}   # 화풍 (2026-12-01 결정)
    if "seed" in item:
        body["seed"] = item["seed"]
    req = urllib.request.Request(URL, json.dumps(body).encode(), {"Content-Type": "application/json", **({"Authorization": "Bearer " + key} if key else {})})
    with urllib.request.urlopen(req, timeout=120) as r:
        res = json.load(r)
    data = res["image"]["base64"].split(",", 1)[-1]   # "data:image/png;base64," 앞부분 제거
    with open(os.path.join(OUT, item["id"] + ".png"), "wb") as f:
        f.write(base64.b64decode(data))
    path = os.path.join(OUT, item["id"] + ".png")
    if item.get("desk"):
        desk_post(item["id"])
    if "face" in item:   # 다른 화면의 얼굴 아이콘은 같은 그림의 머리 부분을 잘라서 (똑같은 사람)
        crop_face(path, os.path.join(OUT, item["face"] + ".png"))
    return res.get("usage", {})


def desk_post(pid):
    """책상 소품: 같은 그림을 실제 폭(cm)에 맞춰 top_<id>로, 색 있는 소품은 색상만 돌려 __c1~3."""
    from PIL import Image
    w_cm = next(i["w_cm"] for i in json.load(open(os.path.join(ROOT, "data", "items.json"), encoding="utf-8")) if i["id"] == pid)
    im = Image.open(os.path.join(OUT, pid + ".png")).convert("RGBA")
    im = im.crop(im.getbbox())
    w = round(w_cm * PX_PER_CM)
    top = im.resize((w, max(1, round(im.height * w / im.width))), Image.NEAREST if w >= im.width else Image.BOX)
    top.save(os.path.join(OUT, "top_" + pid + ".png"))
    if os.path.exists(os.path.join(ROOT, "resource", "top_" + pid + "__c1.png")):
        for k in (1, 2, 3):   # ponytail: 색 바꾸기는 색상 회전 90·180·270도, 정해진 색이 필요하면 kind별 표로
            for src, name in ((im, pid), (top, "top_" + pid)):
                hue(src, k * 64).save(os.path.join(OUT, f"{name}__c{k}.png"))


def hue(im, shift):
    from PIL import Image
    h, s, v = im.convert("RGB").convert("HSV").split()
    h = h.point(lambda x: (x + shift) % 256)
    out = Image.merge("HSV", (h, s, v)).convert("RGB").convert("RGBA")
    out.putalpha(im.getchannel("A"))
    return out


def crop_face(src, dst):
    from PIL import Image
    im = Image.open(src)
    w, h = im.size
    s = int(w * 0.62)   # ponytail: 머리 위치는 고정 비율로 어림, 어긋나면 kind별 값으로
    x = (w - s) // 2
    im.crop((x, int(h * 0.04), x + s, int(h * 0.04) + s)).save(dst)


def main():
    key = os.environ.get("PIXELLAB_API_KEY", "").strip()   # 클라우드는 네트워크 비밀값이 헤더를 붙여 줘서 비어도 됨
    os.makedirs(OUT, exist_ok=True)
    items = json.load(open(LIST, encoding="utf-8"))
    items.sort(key=lambda i: "base" in i)   # 기준 그림 먼저
    only = sys.argv[1:]
    if only[:1] == ["--post"]:   # 뽑지 않고 책상용 그림만 다시 만들기
        for pid in only[1:]:
            desk_post(pid)
        return
    for it in items:
        path = os.path.join(OUT, it["id"] + ".png")
        if only and it["id"] not in only:
            continue
        if os.path.exists(path) and not only:   # 이미 뽑은 건 건너뜀 (다시 뽑으려면 id를 직접 지정)
            continue
        try:
            usage = gen(it, key, items)
            print("완료", it["id"], usage)
        except urllib.error.HTTPError as e:
            msg = {401: "키가 틀렸어요", 402: "크레딧이 모자라요", 422: "요청 형식 오류", 429: "너무 빨라요(잠시 후 다시)"}.get(e.code, "")
            print("실패", it["id"], e.code, msg, e.read()[:200])
            if e.code in (401, 402):
                break
        time.sleep(1)   # 속도 제한 피하기


if __name__ == "__main__":
    main()
