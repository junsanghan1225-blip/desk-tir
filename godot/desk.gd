extends Mode
## 책상 꾸미기: 창고 재고에서 끌어다 놓는다. 정면 뷰(벽 · 책상 위) ⇄ 탑뷰(책상을 위에서 크게, 앞뒤까지).
## 누르기 = 선택(색 바꾸기), 두 번 누르기(우클릭) = 창고로.

const SHOP_W := 270
const ROW_H := 31
const ROW_TOP := 600
const ROOM := [270, 0, 1280, 650]
const PC_RECT := [1166, 210, 1256, 394]   # 책상 오른쪽 PC (앞면이 보임. 옆모습은 조립 탭의 "완성 모습")
const LED_AT := {"case9": 0.16, "case10": 0.36, "case11": 0.69}   # 전원 버튼 자리 (케이스 그림 위에서부터의 비율, 나머지는 맨 위 0.06)
const CASE_BODY := {"case1": Color8(42, 35, 80), "case2": Color8(232, 230, 242), "case3": Color8(20, 16, 42), "case4": Color8(232, 230, 242), "case5": Color8(42, 35, 80), "case9": Color8(240, 160, 188), "case10": Color8(176, 182, 192), "case11": Color8(203, 192, 150), "case12": Color8(232, 230, 242)}
## 모니터 그림 속 화면 위치 [x1, y1, x2, y2, 그림 너비, 그림 높이] (위에서부터, 원래 그림 기준)
const SCREEN := {"monitor_22": [6, 6, 184, 110, 190, 172], "monitor_144": [6, 6, 202, 120, 208, 182], "monitor_240": [6, 6, 210, 124, 216, 190], "monitor_qhd165": [6, 6, 228, 134, 234, 196], "monitor_4k": [6, 6, 270, 156, 276, 222], "monitor_oled": [6, 6, 228, 134, 234, 212], "monitor_pivot": [6, 6, 104, 196, 110, 258], "monitor_portable": [6, 6, 134, 84, 140, 114], "monitor": [6, 6, 202, 116, 208, 176], "monitor_27": [6, 6, 202, 116, 208, 176], "monitor_white": [6, 6, 202, 116, 208, 176], "monitor_curve": [10, 16, 308, 112, 318, 176]}
const BTN_DONE := [1100, 10, 1270, 50]
const BTN_VIEW := [920, 10, 1090, 50]
const BTN_PHOTO := [800, 10, 910, 50]
const PER := 16
const BTN_PREV := [14, 66, 64, 96]
const BTN_NEXT := [206, 66, 256, 96]
# 탑뷰: 책상 x 300~1150 · 앞뒤 0~DESK_DEPTH 를 K배로 크게
const K := 1.1
const TOP_BACK := 590.0   # 책상 뒤쪽(벽) 가장자리 화면 높이

var top_view := false
var capturing := false   # 사진 찍는 프레임: 선택 표시 · 버튼 없이 방만
var held := ""       # 끌고 있는 소품 id
var moving = null    # 책상에서 집어 든 소품 (실패하면 제자리 그대로)
var origin := Vector2.ZERO
var selected = null
var toast := ""
var page := 0
var fail_t := -100000   # 전원이 안 켜졌을 때 LED 깜빡임
# 소품 기믹: 놓인 소품을 누르면 반응. 조명은 껐다 켜기(p["off"], 저장됨), 나머지는 잠깐 효과
const LIGHTS := ["lamp_warm", "lamp_cool", "monitor_bar", "mood_lamp", "moon_lamp", "salt_lamp", "candle", "rgb_cube",
	"jellyfish", "lantern", "lava_lamp", "mushroom_lamp", "paper_lamp",
	"wall_light", "neon_sign", "neon_heart", "neon_gg", "rgb_bar", "hex_light"]
const GLOW := {"lamp_warm": Color8(255, 200, 120), "lamp_cool": Color8(190, 225, 255), "moon_lamp": Color8(255, 236, 180),
	"salt_lamp": Color8(255, 150, 90), "candle": Color8(255, 180, 90), "mood_lamp": Color8(200, 140, 255),
	"jellyfish": Color8(120, 190, 255), "lantern": Color8(255, 190, 100), "lava_lamp": Color8(220, 110, 240), "mushroom_lamp": Color8(255, 225, 170), "paper_lamp": Color8(255, 226, 180)}   # 켜진 탁상 조명 주변 빛
const FX := {
	"speaker": "notes", "speaker_bt": "notes", "soundbar": "notes", "turntable": "notes", "headphones": "notes", "headset": "notes",
	"mug": "steam", "tumbler": "steam", "humidifier": "steam", "diffuser": "steam",
	"lucky_cat": "coin", "globe": "wobble", "rubik": "wobble", "figure": "wobble", "block_ship": "wobble",
	"desk_fan": "wobble", "gamepad": "wobble", "desk_clock": "time", "wall_clock": "time", "calendar": "date",
	"radio": "notes", "synth": "notes", "musicbox": "notes", "ramen": "steam", "moka": "steam", "coffee_dripper": "steam", "teapot": "steam",
	"newton": "wobble", "metronome": "wobble", "hourglass": "wobble", "snowglobe": "wobble", "duck": "wobble", "dino": "wobble", "train": "wobble",
	"toy_robot": "wobble", "toy_car": "wobble", "umbrella_fan": "wobble", "bear_plush": "wobble", "cat_plush": "wobble", "capybara": "wobble", "astronaut": "wobble"}
const FX_SEC := 1.4
var back := false       # PC 뒷면 (책상 기기 선 꽂기 · 파워 스위치 · 수리 모니터 선)
var bheld := []         # 뒷면에서 잡은 것: ["dev", 기기] · ["switch", y] · ["monitor", y]
var warned := -1        # 안 꽂힌 선 경고를 한 주문 (같은 주문엔 한 번만)
var poked = null        # 마지막으로 누른 소품 (효과 하나만)
var poke_t := -100000


func enter() -> void:
	if not Game.pc.has("CASE"):   # 노트북은 뒷면이 없어서 알아서 연결 (본체 선은 뒷면에서 손으로)
		Game.cables = Rules.auto_plug(Game.cables, Game.placed, Game.computer())
	back = false
	bheld = []
	held = ""
	moving = null
	selected = null
	toast = ""


func art(p: Dictionary) -> String:
	return p["id"] + ("__c%d" % p["color"] if p.get("color", 0) else "")


## 위에서 본 그림 (top_<id>). 아직 없으면 ""
func top_art(name: String) -> String:
	return "top_" + name if DB._has("top_" + name) or DB._has("pixellab/top_" + name) else ""


func all_ids() -> Array:
	return DB.ITEMS.keys().filter(func(i): return Game.stock.get(i, 0) > 0 or (i == held and moving == null))


func rows() -> Array:
	return all_ids().slice(page * PER, (page + 1) * PER)


func row_rect(i: int) -> Array:
	var y := ROW_TOP - i * ROW_H
	return [10, y - ROW_H + 4, SHOP_W - 10, y]


# ---------- 탑뷰 좌표 ----------
func top_rect(id: String, x: float, z: float) -> Array:
	var f := Rules.foot_x(id, x)
	var sx: float = Rules.AREA_X1 + (f.x - Rules.AREA_X1) * K
	return [sx, TOP_BACK - (z + Rules.depth_of(id)) * K, sx + (f.y - f.x) * K, TOP_BACK - z * K]


func desk_rect() -> Array:
	return [Rules.AREA_X1 - 8, TOP_BACK - Rules.DESK_DEPTH * K - 8, Rules.AREA_X1 + (Rules.AREA_X2 - Rules.AREA_X1) * K + 8, TOP_BACK + 8]


## 지금 뷰에서 소품이 차지하는 화면 영역 (탑뷰에선 벽 장식이 안 보여서 [])
func shown_rect(p: Dictionary) -> Array:
	if not top_view:
		return Rules.rect_of(p)
	return top_rect(p["id"], p["x"], p.get("z", 0)) if p["layer"] == "desk" else []


## 그리는 순서 · 누르는 순서: 뒤(z 작은 것) → 앞, 같은 깊이면 모니터에 붙은 소품이 위
func depth_key(p: Dictionary) -> float:
	return p.get("z", 0) + (0.5 if Rules.is_mounted(p) else 0.0)


## 겹치면 위에 그려진 것 (벽 장식 < 책상 뒤 < 앞 < 모니터에 붙은 것)
func hit(x: float, y: float):
	var best = null
	for p in Game.placed:
		var r := shown_rect(p)
		if not r.is_empty() and inside(x, y, r) and (best == null or hit_key(p) >= hit_key(best)):
			best = p
	return best


func hit_key(p: Dictionary) -> float:
	return -1.0 if p["layer"] == "wall" else depth_key(p)


## 놓일 자리 {layer, x, y, z, ok}. 근처가 아니면 {}.
## 놓일 자리 {id, layer, x, y, z, ok, why?, host?, slot?}. 근처가 아니면 {}.
## 책상 위 소품은 자석처럼 제자리(짝 소품 옆 · 앞뒤 구역)로 끌려간다. 붙는 소품은 붙을 곳에만.
func target(id: String, x: float, y: float) -> Dictionary:
	var layer: String = DB.ITEMS[id]["layer"]
	if Rules.is_mounted({"id": id}):
		return mount_target(id, x, y)
	var keep: int = moving.get("z", 0) if moving != null else -1
	var s := DB.size_of(id)
	var bx: int
	var z := -1
	if top_view:
		if layer != "desk" or not inside(x, y, grow(desk_rect(), 40)):
			return {}
		var d := Rules.depth_of(id)
		var w: float = max(s.x, Rules.foot_of(id).x)
		bx = int(clamp(Rules.AREA_X1 + (x - Rules.AREA_X1) / K, Rules.AREA_X1 + w / 2.0, Rules.AREA_X2 - w / 2.0) - s.x / 2.0)
		z = int(clamp(snappedf((TOP_BACK - y) / K - d / 2.0, Rules.Z_STEP), 0, Rules.DESK_DEPTH - d))
	else:
		var t = Rules.drop_target(id, x, y)
		if t == null:
			return {}
		if layer == "wall":
			return {"id": id, "layer": layer, "x": t[1], "y": t[2], "z": 0, "ok": Rules.fits_at(Game.placed, id, layer, t[1], t[2], moving)}
		bx = t[1]
	for c in Rules.magnet(Game.placed, id, bx, z, moving):
		if Rules.fits_at(Game.placed, id, "desk", c[0], Rules.DESK_Y, moving, c[1]):
			return {"id": id, "layer": layer, "x": c[0], "y": Rules.DESK_Y, "z": c[1], "ok": true}
	if not top_view:   # 정면: 그 x에서 비어 있는 앞뒤 자리
		var fz := Rules.free_z(Game.placed, id, bx, moving, keep)
		if fz >= 0:
			return {"id": id, "layer": layer, "x": bx, "y": Rules.DESK_Y, "z": fz, "ok": true}
	var zone: String = DB.ITEMS[id].get("zone", "")
	for strict in [true, false]:   # 그 자리가 꽉 찼으면 가장 가까운 빈자리: 먼저 제 구역(뒤 · 앞) 안에서, 없으면 아무 데나
		for dx in range(10, 800, 10):
			for nx in [bx - dx, bx + dx]:
				var nz := Rules.free_z(Game.placed, id, nx, moving, z if z >= 0 else keep)
				var in_zone: bool = zone == "" or (nz + Rules.depth_of(id) / 2.0 < Rules.DESK_DEPTH / 2.0) == (zone == "back")
				if nz >= 0 and (in_zone or not strict) and Rules.fits_at(Game.placed, id, "desk", nx, Rules.DESK_Y, moving, nz):
					return {"id": id, "layer": layer, "x": nx, "y": Rules.DESK_Y, "z": nz, "ok": true}
	return {"id": id, "layer": layer, "x": bx, "y": Rules.DESK_Y, "z": max(z, 0), "ok": false,
		"why": "책상에 %s을(를) 놓을 자리가 없어요. 다른 소품을 치우거나 옮겨 주세요" % DB.ITEMS[id]["name"]}


## 붙는 소품: 모니터 윗면 / 책상 앞 가장자리 걸이 / 책상 뒤 가장자리 집게
func mount_target(id: String, x: float, y: float) -> Dictionary:
	var s := DB.size_of(id)
	var t := {"id": id, "layer": "desk", "x": int(x - s.x / 2.0), "y": Rules.DESK_Y, "z": 0, "ok": false}
	if Rules.mount_of(id) in ["monitor", "arm"]:
		var best = null
		var bd := 260.0
		for h in Game.placed:
			if Rules.is_monitor(h["id"]) and not shown_rect(h).is_empty():
				var dist := Vector2(x, y).distance_to(center(shown_rect(h)))
				if dist < bd:
					best = h
					bd = dist
		if best == null:
			t["why"] = "%s은(는) 모니터 위에 끼워요. 모니터 근처에 놓아 주세요" % DB.ITEMS[id]["name"]
			return t
		if Rules.mount_of(id) == "arm":   # 모니터 암: 한 모니터에 하나, 무게(인치) 한계
			if Rules.mounts_on(Game.placed, best).any(func(q): return Rules.mount_of(q["id"]) == "arm" and not is_same(q, moving)):
				t["why"] = "이 모니터엔 이미 모니터 암이 있어요"
				return t
			if DB.ITEMS[best["id"]].get("inch", 24) > DB.ITEMS[id]["max_inch"]:
				t["why"] = "%d인치는 이 암이 못 버텨요 (%d인치까지)" % [DB.ITEMS[best["id"]]["inch"], DB.ITEMS[id]["max_inch"]]
				return t
			t["host"] = best
			t.erase("x")
			Rules.mount_pos(t)
			t["ok"] = true
			return t
		var slot := Rules.free_slot(Game.placed, best, moving)
		if slot < 0:
			t["why"] = "이 모니터 위엔 더 끼울 자리가 없어요"
			return t
		t["host"] = best
		t["slot"] = slot
		Rules.mount_pos(t)
		t["ok"] = true
		return t
	var near: bool = inside(x, y, grow(desk_rect(), 60)) if top_view else (y > 40 and y < Rules.DESK_Y + 260)
	if not near:
		return {}
	t["x"] = int(clamp(Rules.AREA_X1 + (x - Rules.AREA_X1) / K - s.x / 2.0 if top_view else x - s.x / 2.0, Rules.AREA_X1, Rules.AREA_X2 - s.x))
	Rules.mount_pos(t)
	t["ok"] = Rules.edge_fits(Game.placed, id, t["x"], moving)
	if not t["ok"]:
		t["why"] = "그 자리엔 이미 걸이 · 집게가 있어요"
	return t


func preview_rect(id: String, t: Dictionary) -> Array:
	if top_view:
		return top_rect(id, t["x"], t["z"])
	var s := DB.size_of(id)
	return [t["x"], t["y"], t["x"] + s.x, t["y"] + s.y]


func chip_rect(p: Dictionary, k: int) -> Array:
	var r := shown_rect(p)
	var x0: float = clampf((r[0] + r[2]) / 2.0 - Rules.COLORS * 20, SHOP_W + 6, 1274 - Rules.COLORS * 40)   # 화면 · 창고 칸 밖으로 안 나가게
	var x: float = x0 + k * 40
	var y: float = min(r[3] + 8, 610)
	return [x, y, x + 36, y + 36]


# ---------- 입력 ----------
func down(x: float, y: float, right: bool) -> void:
	if back:
		back_down(x, y)
		return
	if zoom != null:
		zoom_down(x, y)
		return
	if inside(x, y, BTN_PREV) or inside(x, y, BTN_NEXT):
		var last: int = max(0, (all_ids().size() - 1) / PER)
		page = max(0, page - 1) if inside(x, y, BTN_PREV) else min(last, page + 1)
		return
	if tabs(x, y):
		return
	if inside(x, y, BTN_DONE):
		m.done()
		return
	if inside(x, y, BTN_PHOTO):
		take_photo()
		return
	if not top_view and inside(x, y, grow(btn_power(), 10)) and Game.pc.has("CASE"):
		press_power()
		return
	if inside(x, y, BTN_VIEW):
		top_view = not top_view
		selected = null
		toast = ""
		return
	if selected != null and DB.ITEMS[selected["id"]].get("tint", false) and not right and not shown_rect(selected).is_empty():
		for k in Rules.COLORS:
			if inside(x, y, chip_rect(selected, k)):
				selected["color"] = k
				sfx("click")
				return
	var p = hit(x, y)
	if right:
		if p != null and p.get("own", false):
			toast = "손님이 쓰던 물건이라 창고엔 못 넣어요 (옮기기만)"
			sfx("error")
			return
		if p != null:
			for q in Rules.mounts_on(Game.placed, p) + [p]:   # 모니터를 빼면 위에 끼운 것도 같이 창고로
				Game.placed.erase(q)
				Game.give_back(q["id"])
			selected = null
		return
	var ids := rows()
	for i in ids.size():
		if inside(x, y, row_rect(i)):
			sfx("pick")
			held = ids[i]
			moving = null
			selected = null
			toast = Game.OVER if DB.ITEMS[ids[i]]["price"] > Game.money_left() else ""
			return
	if p != null:
		held = p["id"]
		moving = p
		origin = Vector2(x, y)
		press_t = Time.get_ticks_msec()   # 무선 기기 페어링: 3초 꾹
	else:
		selected = null
		if not top_view and inside(x, y, PC_RECT):
			if Game.pc.has("CASE"):   # 다 만든 PC는 뒤로 돌려 선 꽂기 (조립은 조립 탭)
				back = true
				bheld = []
				toast = ""
				sfx("click")
			else:
				m.go("build")


## 케이스 전원 버튼: 부팅되면 켜지고(연결된 모니터가 켜짐), 안 되면 LED가 빨갛게 깜빡이며 이유를 알려 줌
func press_power() -> void:
	if Game.power:
		Game.power = false
		sfx("click")
		toast = "PC를 껐어요"
		return
	if not Game.pc.boots():
		fail_t = Time.get_ticks_msec()
		sfx("boot_fail")
		toast = "전원이 안 켜져요: " + Game.pc.post()[1]
		return
	Game.power = true
	Game.power_t = Time.get_ticks_msec()
	sfx("boot_ok")
	var shown := Game.placed.filter(func(q): return SCREEN.has(q["id"]) and dp_linked(q))
	toast = "" if not shown.is_empty() else "PC는 켜졌는데 모니터 선이 안 꽂혔어요 (PC를 눌러 뒷면에서)"
	var silent := Rules.mute(Game.cables)
	if toast == "" and not silent.is_empty():   # 잭 색이 틀리면 켜 봐야 앎
		toast = "%s에서 소리가 안 나요…" % DB.ITEMS[silent[0]["dev"]["id"]]["name"]
	var lone := Game.placed.filter(func(q): return q.get("paired", true) == false)
	if toast == "" and not lone.is_empty():
		toast = "%s이(가) 반응이 없어요 (페어링 안 됨)" % DB.ITEMS[lone[0]["id"]]["name"]


func dp_linked(p: Dictionary) -> bool:
	return Game.cables.any(func(c): return is_same(c["dev"], p) and c["type"] in ["DP", "HDMI", "USB"])   # 영상 선 (휴대용 모니터는 USB-C)


func take_photo() -> void:
	await m.photo(Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_").insert(0, "free_"))
	m.sfx("photo")
	toast = "사진을 찍었어요 (타이틀 → 앨범)"


func up(x: float, y: float) -> void:
	if back:
		back_up(x, y)
		return
	if zoom != null:
		zoom_up()
		return
	if held == "":
		return
	var id := held
	var mv = moving
	var t := target(id, x, y)
	held = ""
	moving = null
	if mv != null and abs(x - origin.x) + abs(y - origin.y) < 6:   # 움직이지 않은 누름 = 선택
		var arm = mv if Rules.mount_of(mv["id"]) == "arm" else arm_of(mv) if armed(mv) and Rules.vesa_loose(arm_of(mv)) > 0 else null
		if arm != null:   # 모니터 암 · 나사 덜 조인 모니터 → VESA 나사 다시 조이기
			open_vesa(arm)
			return
		if Game.mine and Game.power and SCREEN.has(mv["id"]) and dp_linked(mv) and Time.get_ticks_msec() - Game.power_t > 1600:   # 켜진 내 PC 화면 → 미니게임 바탕화면
			sfx("click")
			m.push("arcade")
			return
		selected = null if is_same(selected, mv) else mv
		poke(mv)
		return
	var ok: bool = not t.is_empty() and t["ok"]
	sfx("place" if ok else "error")
	if mv != null:
		if ok:
			for k in ["x", "y", "z", "host", "slot"]:
				if t.has(k):
					mv[k] = t[k]
			toast = ""
		else:
			toast = t.get("why", "그 자리엔 못 놓아서 원래 자리에 뒀어요")
	elif ok and Game.take(id):
		selected = {}
		for k in ["id", "layer", "x", "y", "z", "host", "slot"]:
			if t.has(k):
				selected[k] = t[k]
		Game.placed.append(selected)
		if Rules.mount_of(id) == "arm":   # 모니터 뒷면 확대: 받침대 나사 풀고 → 암 판 대고 나사 조이기
			open_vesa(selected)
			return
		var req := Game.request()   # 짐작 확인: 손님이 찾던 거면 바로 알려 줌
		if id in req.get("forbidden", []):
			toast = "앗, 손님이 이건 싫어할 것 같아요…"
			sfx("error")
		elif req.get("required", []).any(func(r): return id in r["any"] or ("monitor" in r["any"] and Rules.is_monitor(id))):
			toast = "✓ 손님이 찾던 거예요! (%s)" % DB.ITEMS[id]["name"]
			sfx("star")
		else:
			toast = ""
	elif t.has("why"):
		toast = t["why"]
	elif top_view and DB.ITEMS[id]["layer"] == "wall":
		toast = "벽 장식은 정면 뷰에서 걸어 주세요"
	elif not t.is_empty() or inside(x, y, ROOM):
		toast = "%s은(는) '%s'의 빈 곳에 놓아 주세요" % [DB.ITEMS[id]["name"], Rules.LAYER_NAMES[DB.ITEMS[id]["layer"]]]


## 놓인 소품 누르기: 조명 껐다 켜기 · 물 주기 · 음표 · 김 · 금화 · 흔들 · 시각
func poke(p: Dictionary) -> void:
	poked = p
	poke_t = Time.get_ticks_msec()
	var id: String = p["id"]
	if id in LIGHTS:
		if p.has("off"):
			p.erase("off")
		else:
			p["off"] = true
		sfx("click")
		toast = "%s을(를) %s" % [DB.ITEMS[id]["name"], "껐어요" if p.has("off") else "켰어요"]
		return
	var kind: String = FX.get(id, "")
	sfx("star" if kind == "coin" else "pick" if kind != "" else "click")
	toast = {"drops": "물을 줬어요. 잎이 반짝여요", "coin": "냥! 복이 들어와요"}.get(kind, "")


func poke_age(p: Dictionary) -> float:
	return (Time.get_ticks_msec() - poke_t) / 1000.0 if is_same(p, poked) else 99.0


## 흔들리는 소품 (누른 직후 좌우로 흔들)
func shake(p: Dictionary, r: Array) -> Array:
	var a := poke_age(p)
	if a >= 0.8 or not FX.get(p["id"], "") in ["wobble", "coin"]:
		return r
	var dx := sin(a * 30.0) * 5.0 * (1.0 - a / 0.8)
	return [r[0] + dx, r[1], r[2] + dx, r[3]]


func tint_of(p: Dictionary) -> Color:
	return Color(0.42, 0.4, 0.55) if p.has("off") else Color.WHITE


## 켜진 탁상 조명: 주변으로 번지는 은은한 빛 (소품보다 먼저 그려 뒤에 깔림)
func draw_glow(p: Dictionary, r: Array) -> void:
	if p.has("off") or not GLOW.has(p["id"]):
		return
	var c: Color = GLOW[p["id"]]
	var w: float = r[2] - r[0]
	var flick := 1.0 + (0.08 * sin(Time.get_ticks_msec() / 90.0) if p["id"] == "candle" else 0.0)
	var cx: float = (r[0] + r[2]) / 2.0
	var g := soft()   # 실제 조명처럼: 전구 둘레는 은은하게, 빛은 아래 책상 위에 웅덩이로 (동그란 띠 없이 부드럽게 퍼짐)
	m.draw_texture_rect(g, _rect([cx - w * 0.7, r[3] - w * 0.9, cx + w * 0.7, r[3] + w * 0.3]), false, Color(c, 0.22 * flick))
	m.draw_texture_rect(g, _rect([cx - w * 1.6, r[1] - 18, cx + w * 1.6, r[1] + 26]), false, Color(c, 0.45 * flick))


static var _soft: GradientTexture2D
func soft() -> GradientTexture2D:   # 가운데 1 → 가장자리 0 으로 부드럽게 빠지는 원
	if _soft == null:
		_soft = GradientTexture2D.new()
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
		_soft.width = 128
		_soft.height = 128
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		gr.add_point(0.4, Color(1, 1, 1, 0.45))
		_soft.gradient = gr
	return _soft


## 누른 소품 위로 뜨는 효과 (물방울 · 음표 · 김 · 금화 · 시각)
func draw_fx() -> void:
	if poked == null or not Game.placed.has(poked) or shown_rect(poked).is_empty():
		return
	var a := poke_age(poked)
	var kind: String = FX.get(poked["id"], "")
	if a > FX_SEC or kind == "":
		return
	var r := shown_rect(poked)
	var cx: float = (r[0] + r[2]) / 2.0
	var w: float = r[2] - r[0]
	var fade := 1.0 - a / FX_SEC
	match kind:
		"drops":   # 위에서 떨어지는 물방울
			for i in 5:
				var y: float = r[3] + 50 - fmod(a * 160.0 + i * 23.0, 70.0)
				circle(cx - w * 0.3 + i * w * 0.15, y, 4, Color(0.45, 0.8, 1.0, fade))
		"notes":   # 올라가는 음표 (머리 + 기둥)
			for i in 3:
				var t2: float = a - i * 0.25
				if t2 > 0:
					var c: Color = Color([CYAN, PINK, GOLD][i], fade)
					var p2 := Vector2(cx - 20 + i * 20 + sin(t2 * 6.0) * 6, r[3] + 10 + t2 * 70)
					circle(p2.x, p2.y, 5, c)
					line(p2 + Vector2(4, 0), p2 + Vector2(4, 18), c, 2)
		"steam":   # 모락모락 김
			for i in 4:
				var t3: float = fmod(a + i * 0.3, FX_SEC)
				circle(cx + sin(t3 * 5.0 + i) * 6, r[3] + 4 + t3 * 50, 5 + t3 * 6, Color(1, 1, 1, 0.35 * (1.0 - t3 / FX_SEC) * fade))
		"coin":   # 튀어 오르는 금화
			var y2: float = r[3] + 10 + sin(min(a, 1.0) * PI) * 50
			circle(cx, y2, 10, Color(GOLD, fade))
			circle(cx, y2, 6, Color(Color8(255, 240, 160), fade))
		"time", "date":   # 지금 시각 · 오늘 날짜 딱지
			var s: String = Time.get_time_string_from_system().left(5) if kind == "time" else "의뢰 %d일째" % Game.day
			var cw := text_w(s, 22) + 24
			chip(clampf(cx - cw / 2.0, ROOM[0] + 4, ROOM[2] - cw - 4), minf(r[3] + 26, BAR - 24), s, CYAN)


# ---------- 그리기 ----------
## 들고 있는 소품 (모니터를 들면 위에 끼운 것도 같이 들림)
func lifted(p: Dictionary) -> bool:
	return moving != null and (is_same(p, moving) or is_same(p.get("host"), moving))


func by_depth() -> Array:
	var desk := Game.placed.filter(func(p): return p["layer"] == "desk")
	desk.sort_custom(func(a, b): return depth_key(a) < depth_key(b))   # 벽쪽(뒤) 먼저, 앞이 위에
	return desk


## 손님 얼굴 → 방 (resource/pixellab/room_*.png, 책상 위 벽만). 소품이 묻히지 않게 밤처럼 어둡게 맞춰 둔 그림
const ROOMS := {
	"student": "studio", "senior": "studio", "office": "homeoffice", "grad": "plant", "dev": "devcave", "writer": "library",
	"grandma": "hanok", "grandduo": "hanok", "streamer": "streaming", "prostar": "streaming", "progamer": "esports", "prodebut": "esports",
	"designer": "designer", "webtoon": "designer", "dorm": "dorm", "cafe": "cafe", "sales": "corp", "professor": "cottage",
	"granddaughter": "plant", "tax": "taxoffice", "asmr": "asmr", "couple": "nursery", "ceo": "startup", "space_kid": "space",
	"cafe2": "cafe2", "video4k": "photostudio", "landlord": "penthouse",
}
const ROOM_WALL := [270, 216, 1280, 650]   # room_bg_clean에서 책상 위쪽


func draw_front() -> void:
	if Game.mine:
		draw_my_room()
	else:
		spr("room_bg_clean", 775, 325)   # 창밖 도시는 소품과 겹쳐 어수선해서 뺌 (2026-12-01)
		var room: String = ROOMS.get(Game.request()["face"], "") if Game.order_index < Game.todays_requests().size() else ""
		if room != "":
			m.draw_texture_rect(DB.tex("pixellab/room_" + room), _rect(ROOM_WALL), false)
	for p in Game.placed.filter(func(p): return p["layer"] == "wall") + by_depth():
		if not lifted(p):
			if Rules.mount_of(p["id"]) == "arm":
				draw_arm(p, arm_target(p["host"]))
				continue
			var tilt := 0.03 * Rules.vesa_loose(arm_of(p)) if armed(p) else 0.0   # 나사 덜 조인 만큼 기울어짐
			if tilt > 0:
				var pv := arm_target(p)
				pv.y = H - pv.y
				var z := zoom_xf()
				m.draw_set_transform(z[0] + (pv - pv.rotated(tilt)) * z[1], tilt, Vector2(z[1], z[1]))
			if armed(p):   # 암에 달린 모니터는 받침대를 떼어 냄
				draw_without_stand(p)
			else:
				draw_glow(p, Rules.rect_of(p))
				put(art(p), shake(p, Rules.rect_of(p)), tint_of(p))
			if SCREEN.has(p["id"]):
				draw_screen(p)   # 앞에 놓인 소품이 화면을 가리도록 모니터 바로 다음에
			if tilt > 0:
				m.draw_set_transform(zoom_xf()[0], 0, Vector2(zoom_xf()[1], zoom_xf()[1]))
	for p in Game.placed:   # 페어링 불은 꾹 누르는 동안에도 보이게 맨 위에
		draw_pair(p, Rules.rect_of(p))
	draw_pc()


## 꾹 눌러 확대: 책상 그 자리로 카메라가 다가감 → 확대한 진짜 물건 위에서 손조작 ----------
const HOLD_MS := 500
const BTN_ZOOM_OUT := [1060, 14, 1270, 70]
var zoom = null      # 확대 중인 물건
var zoom_k := 1.0
var zoom_c := Vector2.ZERO   # 확대 중심 (게임 좌표)
var pair_down := false


func open_zoom(p: Dictionary) -> void:
	held = ""
	moving = null
	selected = null
	var r := Rules.rect_of(p)
	if Rules.mount_of(p["id"]) == "arm" or armed(p):   # 모니터 암: 모니터 뒷면 나사
		open_vesa(p if Rules.mount_of(p["id"]) == "arm" else arm_of(p))
		return
	zoom = p
	zoom_k = clampf(minf(520.0 / maxf(1.0, r[2] - r[0]), 380.0 / maxf(1.0, r[3] - r[1])), 2.0, 6.0)
	zoom_c = center(r)
	sfx("click")
	toast = ""


## [화면 이동, 배율]: 게임 점 zoom_c가 화면 (640, 360)에 오게
func zoom_xf() -> Array:
	if zoom == null:
		return [Vector2.ZERO, 1.0]
	var cs := Vector2(zoom_c.x, H - zoom_c.y)
	return [Vector2(640, 360) - cs * zoom_k, zoom_k]


## 확대 화면에서 누른 곳 → 책상 위 실제 점 (게임 좌표)
func zoom_world(x: float, y: float) -> Vector2:
	var z := zoom_xf()
	var w: Vector2 = (Vector2(x, H - y) - z[0]) / z[1]
	return Vector2(w.x, H - w.y)


## 무선 기기 페어링 버튼 자리 (그림 안 비율: 마우스는 패드가 아니라 마우스 몸통 아래쪽)
const PAIR_AT := {"mouse_gaming": Vector2(0.5, 0.36)}


func pair_button(p: Dictionary) -> Vector2:
	var r := Rules.rect_of(p)
	var f: Vector2 = PAIR_AT.get(p["id"], Vector2(0.5, 0.5))
	return Vector2(r[0] + (r[2] - r[0]) * f.x, r[1] + (r[3] - r[1]) * f.y)


func zoom_down(x: float, y: float) -> void:
	if inside(x, y, BTN_ZOOM_OUT):
		zoom = null
		sfx("click")
		return
	if DB.ITEMS[zoom["id"]].get("dongle", false) and zoom_world(x, y).distance_to(pair_button(zoom)) * zoom_k < 40:
		press_t = Time.get_ticks_msec()
		pair_down = true


func zoom_up() -> void:
	if not pair_down:
		return
	pair_down = false
	var p: Dictionary = zoom
	if cable_of(p) == null:
		toast = "동글부터 PC 뒷면 USB에 꽂아요 (PC를 눌러 뒷면)"
		sfx("error")
	elif Time.get_ticks_msec() - press_t >= PAIR_MS:
		p["paired"] = true
		toast = "삐빅! %s 연결 완료" % DB.ITEMS[p["id"]]["name"]
		sfx("plug")
		m.shake(2.0)
	else:
		toast = "불이 파랗게 될 때까지 꾹 (3초)"
		sfx("click")


func draw_zoom() -> void:
	var z := zoom_xf()
	m.draw_set_transform(z[0], 0, Vector2(z[1], z[1]))
	draw_front()
	var p: Dictionary = zoom
	if DB.ITEMS[p["id"]].get("dongle", false):   # 밑면 페어링 버튼 + 불
		var b := pair_button(p)
		var s := 1.0 / zoom_k
		circle(b.x, b.y, 9 * s, Color8(30, 30, 40))
		circle(b.x, b.y, 6 * s, Color8(200, 200, 214))
		var t := Time.get_ticks_msec()
		var led := b + Vector2(-18 * s, 0)
		if p.get("paired", true) == true and cable_of(p) != null:
			circle(led.x, led.y, 4 * s, Color8(120, 255, 160))
		elif pair_down:
			if t / 120 % 2:
				circle(led.x, led.y, 4 * s, CYAN)
		elif t / 500 % 2:
			circle(led.x, led.y, 4 * s, Color8(255, 80, 80))
	m.draw_set_transform(Vector2.ZERO)
	if pair_down:   # 진행 고리는 화면 크기로
		var b := pair_button(p)
		var sp: Vector2 = z[0] + Vector2(b.x, H - b.y) * z[1]
		var f := minf(1.0, (Time.get_ticks_msec() - press_t) / float(PAIR_MS))
		m.draw_arc(sp, 30, -PI / 2, -PI / 2 + f * TAU, 32, CYAN if f >= 1.0 else GOLD, 5)
	box([0, 0, 1280, 84], Color(0.05, 0.04, 0.1, 0.85))
	var nm: String = DB.ITEMS[p["id"]]["name"]
	var hint := ""
	if DB.ITEMS[p["id"]].get("dongle", false):
		hint = "밑면 버튼을 불이 파래질 때까지 3초 꾹" if p.get("paired", true) == false or cable_of(p) == null else "연결됨"
	text(20, 58, nm, 26, PINK)
	text(20, 24, toast if toast != "" else hint, 22, INK)
	button(BTN_ZOOM_OUT, "◀ 돌아가기", VIOLET)


## 무선 기기 페어링 ----------
const PAIR_MS := 3000
var press_t := 0


## 동글은 꽂았는데 아직 페어링 안 한 기기 위에 깜빡이는 빨간 불
func draw_pair(p: Dictionary, r: Array) -> void:
	if p.get("paired", true) != false or top_view or zoom != null:
		return
	if Time.get_ticks_msec() / 500 % 2:   # 꾹 눌러 확대 → 밑면 버튼 꾹
		circle(r[2] - 6, r[3] + 10, 6, Color8(255, 80, 80))


## 모니터 암 ----------
func open_vesa(arm: Dictionary) -> void:
	m.modes["vesa"].arm = arm
	m.push("vesa")


func arm_of(h: Dictionary):
	for q in Game.placed:
		if Rules.mount_of(q["id"]) == "arm" and is_same(q.get("host"), h):
			return q
	return null


func armed(h: Dictionary) -> bool:
	return SCREEN.has(h["id"]) and arm_of(h) != null


## 받침대를 뺀 모니터 (그림 윗부분 = 화면 + 테두리만)
func draw_without_stand(p: Dictionary, r = null) -> void:
	if r == null:
		r = Rules.rect_of(p)
	var f: Array = SCREEN[p["id"]]
	var k: float = (f[3] + 8.0) / f[5]
	var t := DB.tex(DB.skin(art(p)))
	m.draw_texture_rect_region(t, _rect([r[0], r[3] - (r[3] - r[1]) * k, r[2], r[3]]), Rect2(0, 0, t.get_width(), t.get_height() * k))


## 팔이 모니터 뒤 가운데를 잡는 점
func arm_target(h: Dictionary) -> Vector2:
	var r := Rules.rect_of(h)
	var f: Array = SCREEN.get(h["id"], [0, 0, 1, 1, 1, 1])
	return Vector2((r[0] + r[2]) / 2.0, r[3] - (r[3] - r[1]) * (f[3] * 0.5 / f[5]))


## 집게 → 기둥 → 관절 두 개 → 모니터. 모니터를 끌면 관절이 접혔다 펴지며 따라감
func draw_arm(a: Dictionary, target: Vector2) -> void:
	var gas: bool = a["id"] == "monitor_arm_gas"
	var c := Color8(154, 160, 180) if gas else Color8(42, 36, 64)
	var hi := Color8(232, 230, 242) if gas else Color8(90, 79, 160)
	var cx: float = a["x"]
	var base := Vector2(cx, Rules.DESK_Y)
	var top := Vector2(cx, Rules.DESK_Y + 64)
	box([cx - 16, Rules.DESK_Y - 16, cx + 16, Rules.DESK_Y + 6], c)   # 상판 뒤를 무는 집게
	box([cx - 10, Rules.DESK_Y - 24, cx - 4, Rules.DESK_Y - 16], c)
	line(base, top, c, 9)
	line(base + Vector2(-3, 0), top + Vector2(-3, 0), hi, 2)
	var reach := top.distance_to(target)
	var seg: float = maxf(reach / 2.0 + 4, 70.0)   # 팔 두 마디 길이 (모자라면 쭉 펴짐)
	var mid := (top + target) / 2.0
	var lift := sqrt(maxf(0.0, seg * seg - reach * reach / 4.0))
	var elbow := mid + Vector2(0, lift)
	line(top, elbow, c, 8)
	line(elbow, target, c, 7)
	if gas:
		line(top + Vector2(0, 10), elbow + Vector2(0, -6), hi, 2)   # 가스 스프링
	circle(top.x, top.y, 7, hi)
	circle(elbow.x, elbow.y, 6, hi)
	box([target.x - 12, target.y - 12, target.x + 12, target.y + 12], c)   # 모니터 뒤 VESA 판


## 책상 위 PC의 전원 버튼: 케이스마다 그림 키가 달라서 그려진 그림에 맞춤
func btn_power() -> Array:
	var r := PC_RECT
	var cid: String = Game.pc.parts.get("CASE", "case1")
	var t := DB.tex(DB.skin("front_" + cid)).get_size()
	var h: float = t.y * minf((r[2] - r[0]) / t.x, (r[3] - r[1]) / t.y)
	var y: float = r[1] + h * (1.0 - LED_AT.get(cid, 0.06))
	return [1199, y - 12, 1223, y + 12]


## 조립한 PC: 유리 옆판 안에 조립 화면의 부품 배치를 그대로 줄여서 + 앞쪽 전원 버튼
func draw_pc() -> void:
	var pc := Game.pc
	var r := PC_RECT
	if not pc.has("CASE"):
		put("case_empty", [r[0] - 30, r[1], r[2], r[3] + 50])
		var label := "노트북 사용 중" if Game.computer() != pc else "PC 조립 필요"
		text(minf((r[0] + r[2] - 30) / 2.0 - text_w(label, 16) / 2.0, 1272 - text_w(label, 16)), r[3] + 66, label, 16, CYAN)   # 화면 오른쪽 끝을 넘지 않게
		return
	var cid: String = pc.parts["CASE"]
	var t := Time.get_ticks_msec() / 1000.0
	var on: bool = Game.power
	put("front_" + cid if DB._has("pixellab/front_" + cid) else "front_case1", r)
	if on and cid in ["case3", "case4", "case7"]:   # 앞판 너머로 비치는 RGB 팬
		for i in 3:
			var c := Vector2((r[0] + r[2]) / 2.0, r[3] - 70 - i * 45)
			m.draw_arc(Vector2(c.x, H - c.y), 24, 0, TAU, 32, Color.from_hsv(fmod(t * 0.15 + i * 0.12, 1.0), 0.75, 1.0, 0.75 if cid == "case4" else 0.4), 4)
	if on and cid == "case3":
		box([r[0] + 10, r[1] + 54, r[2] - 10, r[3] - 44], Color.from_hsv(fmod(t * 0.08, 1.0), 0.7, 1.0, 0.08))
	var failing: bool = Time.get_ticks_msec() - fail_t < 1500
	var c2 := center(btn_power())
	var led: Color = CYAN if on else (PINK if failing and int(t * 6) % 2 else (Color(GOLD, 0.5 + 0.5 * sin(t * 4)) if pc.boots() else Color8(70, 64, 96)))
	m.draw_arc(Vector2(c2.x, H - c2.y), 6, 0, TAU, 16, led, 2)
	if on:
		box([c2.x + 14, c2.y - 2, c2.x + 30, c2.y + 1], CYAN if fmod(t * 7, 2.0) < 1 else Color8(30, 60, 70))   # HDD 불빛


## 옆모습 (조립 탭 "완성 모습"): 케이스 그림의 유리창 너머로 실제 조립한 부품 + 파워 덮개 + 앞 팬. r = 196:210 비율
func draw_side(r: Array, on: bool) -> void:
	var pc := Game.pc
	var cid: String = pc.parts["CASE"]
	var t := Time.get_ticks_msec() / 1000.0
	var sc: float = (r[2] - r[0]) / 196.0
	var g := [r[0] + 10 * sc, r[3] - 196 * sc, r[0] + 154 * sc, r[3] - 12 * sc]   # 유리창 (그림 x 10~154, y 12~196)
	var sh: float = 50 * sc
	box(g, Color8(8, 6, 18))
	var b = m.modes["build"]
	var ca: Array = b.CASE_AREA
	var k: float = (g[3] - g[1] - sh) / (ca[3] - 200.0)   # 파워 칸을 뺀 부분을 덮개 위 공간에 꽉
	m.draw_set_transform(Vector2(g[0] - ca[0] * k, (H - g[3]) - (H - ca[3]) * k), 0.0, Vector2(k, k))
	if pc.has("MB"):
		b.draw_board()
		b.draw_inside()
	m.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if cid in ["case3", "case4", "case7", "case12"]:
		for i in 3:   # 앞쪽 흡기 팬
			var c := Vector2(g[2] - 12 * sc, g[3] - 34 * sc - i * 40 * sc)
			circle(c.x, c.y, 15 * sc, Color8(20, 16, 34))
			m.draw_arc(Vector2(c.x, H - c.y), 13 * sc, 0, TAU, 32, Color.from_hsv(fmod(t * 0.15 + i * 0.12, 1.0), 0.75, 1.0) if on else Color8(70, 64, 96), 3 * sc)
			if on:
				for q in 4:
					var a2 := t * 12.0 + q * TAU / 4
					line(c, c + Vector2(cos(a2), sin(a2)) * 10 * sc, Color(0.6, 0.6, 0.75, 0.6), 3 * sc)
	var shroud := [g[0], g[1], g[2], g[1] + sh]   # 파워 덮개
	box(shroud, Color8(214, 212, 228) if cid in ["case2", "case4", "case9", "case12"] else Color8(26, 22, 44))
	box([shroud[0], shroud[3] - 3 * sc, shroud[2], shroud[3]], Color.from_hsv(fmod(t * 0.1, 1.0), 0.7, 1.0, 0.9) if on and cid in ["case3", "case7"] else Color8(60, 54, 90))
	if on:
		box(g, Color.from_hsv(fmod(t * 0.08, 1.0), 0.6, 1.0, 0.08))
	if pc.has("LCD"):   # 옆판 유리 안쪽에 크게 붙은 미니 LCD (덮개 위 가운데)
		var lw: float = (g[2] - g[0]) * 0.72
		var lx: float = (g[0] + g[2]) / 2.0 - lw / 2.0
		var lr := [lx - 3 * sc, g[1] + sh + 6 * sc, lx + lw + 3 * sc, g[1] + sh + 6 * sc + lw * 9 / 16.0 + 6 * sc]
		box(lr, Color8(20, 18, 26))
		b.lcd_face([lr[0] + 3 * sc, lr[1] + 3 * sc, lr[2] - 3 * sc, lr[3] - 3 * sc], on)
	put("side_" + cid if DB._has("pixellab/side_" + cid) else "side_case1", r)
	poly([Vector2(g[0] + 8 * sc, g[3] - 6 * sc), Vector2(g[0] + 30 * sc, g[3] - 6 * sc), Vector2(g[0] + 80 * sc, g[1] + 6 * sc), Vector2(g[0] + 58 * sc, g[1] + 6 * sc)], Color(1, 1, 1, 0.06))   # 유리 반사
	var pb := Vector2(r[0] + 175 * sc, r[3] - 23 * sc)
	m.draw_arc(Vector2(pb.x, H - pb.y), 6 * sc, 0, TAU, 16, CYAN if on else Color8(70, 64, 96), 2 * sc)


## 모니터 화면: 꺼짐 = 검정 / 켜짐 + DP 연결 = 부팅 로고 → 바탕화면 · 작업표시줄 · 창 / 켜졌는데 선 없음 = 신호 없음
func draw_screen(p: Dictionary) -> void:
	var f: Array = SCREEN[p["id"]]
	var r := Rules.rect_of(p)
	var w: float = r[2] - r[0]
	var h: float = r[3] - r[1]
	var fw := float(f[4])   # 정수끼리 나누면 0이 되므로 실수로
	var fh := float(f[5])
	var s := [r[0] + f[0] / fw * w, r[3] - f[3] / fh * h, r[0] + f[2] / fw * w, r[3] - f[1] / fh * h]
	var sw: float = s[2] - s[0]
	var sh: float = s[3] - s[1]
	box(s, Color8(6, 5, 12))
	if not Game.power and Game.computer() == Game.pc:   # 노트북에 연결된 모니터는 늘 켜짐
		line(Vector2(s[0] + sw * 0.55, s[3] - 2), Vector2(s[0] + sw * 0.75, s[1] + 2), Color(1, 1, 1, 0.05), sw * 0.08)   # 꺼진 화면 반사
		box([s[2] - 8, s[1] - 7, s[2] - 4, s[1] - 4], Color8(255, 150, 60))   # 대기 LED
		return
	if not dp_linked(p) or Game.pc.faults.has("monitor_mb"):
		box([s[0] + sw * 0.3, s[1] + sh * 0.4, s[0] + sw * 0.7, s[1] + sh * 0.6], Color8(30, 30, 60))
		text(s[0] + sw * 0.3 + 8, s[1] + sh * 0.5, "신호 없음", 16, QUIET)
		return
	var t := (Time.get_ticks_msec() - Game.power_t) / 1000.0
	var cx: float = s[0] + sw / 2.0
	var cy: float = s[1] + sh / 2.0
	if t < 1.6:   # 부팅 로고 + 돌아가는 점
		for q in 4:
			box([cx - 13 + (q % 2) * 14, cy + 4 - (q / 2) * 14, cx - 1 + (q % 2) * 14, cy + 16 - (q / 2) * 14], CYAN)
		for d in 6:
			var a := t * 6.0 + d * TAU / 6.0
			circle(cx + cos(a) * 9, cy - 24 + sin(a) * 9, 2.0 if d else 3.0, Color(1, 1, 1, 0.3 + d * 0.12))
		return
	m.draw_texture_rect(DB.tex("title_bg"), _rect(s), false)   # 바탕화면
	var th: float = max(10.0, sh * 0.1)
	box([s[0], s[1], s[2], s[1] + th], Color(0.05, 0.03, 0.12, 0.92))   # 작업표시줄
	var ic: float = th * 0.55
	var icons := [CYAN, PINK, GOLD, VIOLET]
	for i in icons.size():
		var x0: float = cx - icons.size() * ic * 0.75 + i * ic * 1.5
		box([x0, s[1] + (th - ic) / 2.0, x0 + ic, s[1] + (th + ic) / 2.0], icons[i])
	if th >= 16:
		text(s[2] - 54, s[1] + th / 2.0, Time.get_time_string_from_system().left(5), 16)
	for i in 3:   # 바탕화면 아이콘
		box([s[0] + 6, s[3] - 8 - (i + 1) * ic * 1.6, s[0] + 6 + ic, s[3] - 8 - (i + 1) * ic * 1.6 + ic], [CYAN, GOLD, PINK][i])
	var win := [s[0] + sw * 0.24, s[1] + th + sh * 0.12, s[0] + sw * 0.84, s[3] - sh * 0.1]   # 열린 창 = 손님 용도 앱 (게임은 실제 FPS로)
	draw_app(win, Bench.run(Bench.parts_of(Game.pc), Game.request().get("use", {"kind": "office"})), t, false)

## 내 방 테마: 손님 가게(차가운 네온)와 달리 밤 풍경 + 따뜻한 조명 · 꼬마전구
func draw_my_room() -> void:
	spr("room_bg_night", 775, 325)
	box([270, 0, 1280, 650], Color(1.0, 0.55, 0.25, 0.12))   # 따뜻한 조명
	# 원목 책상은 room_bg_night 그림에 들어 있음 (2026-12-02)
	var t := Time.get_ticks_msec() / 1000.0
	line(Vector2(290, 622), Vector2(1260, 622), Color8(60, 50, 40), 2)
	for i in 25:
		var x := 300.0 + i * 40
		var y := 616.0 - 6 * absf(sin(i * 0.9))
		circle(x, y, 5, Color([Color8(255, 200, 120), Color8(255, 150, 170), Color8(170, 230, 255)][i % 3], 0.6 + 0.4 * sin(t * 2 + i)))


func draw_top() -> void:
	box(ROOM, Color8(14, 9, 30))
	var d := desk_rect()
	box([d[0], d[3], d[2], 640], Color8(70, 44, 40) if Game.mine else Color8(40, 28, 74))   # 벽 (내 방은 따뜻한 색)
	text(d[0] + 12, 618, "벽 (벽 장식은 정면 뷰에서)", 16, DIM)
	frame("ui_panel", d)                               # 책상 상판
	for i in range(1, 4):                              # 상판 나뭇결 대신 네온 격자
		var gy: float = TOP_BACK - Rules.DESK_DEPTH * K * i / 4.0
		line(Vector2(d[0] + 12, gy), Vector2(d[2] - 12, gy), Color8(60, 46, 110), 1)
	box([d[0], d[1] - 4, d[2], d[1]], PINK)            # 앞쪽 가장자리 네온
	text(d[0] + 12, d[1] - 20, "앞 (내 자리)" if Game.mine else "앞 (손님 자리)", 16, DIM)
	for p in by_depth():
		if lifted(p):
			continue
		var r := shown_rect(p)
		if top_art(art(p)) != "":
			var ts := DB.tex(DB.skin(top_art(art(p)))).get_size()   # put()과 같은 크기 계산: 벽 쪽 물건이 책상 뒤 가장자리를 넘으면 그만큼 앞으로 내려 그림
			var hh: float = ts.y * minf((r[2] - r[0]) / ts.x, 1.8 * (r[3] - r[1]) / ts.y)
			if r[1] + hh > d[3] - 4:
				var dy: float = r[1] + hh - (d[3] - 4)
				r = [r[0], r[1] - dy, r[2], r[3] - dy]
			put(top_art(art(p)), r, tint_of(p))
		else:   # ponytail: 위에서 본 그림이 아직 없는 소품은 정면 그림을 칸에 넣어 임시로
			frame("ui_slot", r)
			fit(art(p), (r[0] + r[2]) / 2.0, (r[1] + r[3]) / 2.0, r[2] - r[0] - 6, r[3] - r[1] - 6)


func draw_room() -> void:
	if top_view:
		draw_top()
	else:
		draw_front()
	if held != "":   # 놓일 자리 미리 보기
		var t := target(held, m.mouse.x, m.mouse.y)
		if not t.is_empty():
			outline(preview_rect(held, t), CYAN if t["ok"] else PINK, 2)
	draw_fx()
	if capturing:
		return
	if selected != null and Game.placed.has(selected) and not shown_rect(selected).is_empty():
		outline(shown_rect(selected), GOLD, 2)
		if DB.ITEMS[selected["id"]].get("tint", false):
			for k in Rules.COLORS:
				var r := chip_rect(selected, k)
				frame("ui_button", r, GOLD if selected.get("color", 0) == k else Color8(80, 66, 140))
				fit(selected["id"] + ("__c%d" % k if k else ""), (r[0] + r[2]) / 2.0, (r[1] + r[3]) / 2.0 + 2, 26, 26)
	if Time.get_ticks_msec() / 333 % 2:   # 케이블이 안 꽂힌 기기 위에 깜빡이는 점
		for p in Game.placed:
			if Rules.needs_cable(p) and not lifted(p) and not shown_rect(p).is_empty() and not Game.cables.any(func(c): return is_same(c["dev"], p)):
				var r := shown_rect(p)
				circle((r[0] + r[2]) / 2.0, r[1] + 8, 6, PINK)


func draw_stock() -> void:
	panel([-12, -12, SHOP_W, 650])
	text(14, ROW_TOP + 20, clip("창고 재고 (끌어서 배치)", SHOP_W - 24), 18)
	var ids := rows()
	if ids.is_empty():
		text(14, ROW_TOP - 20, clip("소품 재고가 없어요", SHOP_W - 24), 15, QUIET)
		text(14, ROW_TOP - 50, clip("쇼핑 탭에서 사 오세요", SHOP_W - 24), 13, DIM)
	var total := all_ids().size()
	if total > PER:
		button(BTN_PREV, "▲", VIOLET)
		button(BTN_NEXT, "▼", VIOLET)
		text(92, 81, "%d/%d" % [page + 1, (total - 1) / PER + 1], 13, QUIET)
	var left := Game.money_left()
	for i in ids.size():
		var it: Dictionary = DB.ITEMS[ids[i]]
		var r := row_rect(i)
		var cy: float = (r[1] + r[3]) / 2.0
		var dim_row: bool = it["price"] > left or (top_view and it["layer"] == "wall")
		fit(ids[i], r[0] + 14, cy, 28, 25)
		var cnt := "x%d" % Game.stock.get(ids[i], 0)
		text(r[0] + 34, cy, clip(it["name"], r[2] - r[0] - 46 - text_w(cnt, 22)), 15, DIM if dim_row else INK)
		text(r[2] - 4 - text_w(cnt, 22), cy, cnt, 16, CYAN)
		if inside(m.mouse.x, m.mouse.y, r) and held == "" and clip(it["name"], r[2] - r[0] - 46 - text_w(cnt, 22)) != it["name"]:
			hover_tip(SHOP_W + 8, cy, it["name"])


func draw() -> void:
	Rules.sync_mounts(Game.placed)   # 옮긴 모니터를 따라 위에 끼운 것도 이동
	Game.cables = Rules.prune(Game.cables, Game.placed, Game.computer())   # 치운 기기 · 사라진 포트의 선은 자동으로 뽑힘
	if back and not capturing:
		draw_back()
		return
	if zoom != null and not capturing:
		draw_zoom()
		return
	if moving != null and held != "" and m.held_down and not top_view and m.mouse.distance_to(origin) < 6 and Time.get_ticks_msec() - press_t > HOLD_MS:
		open_zoom(moving)   # 꾹 = 그 물건으로 다가가 확대
		return
	draw_room()
	if capturing:
		return
	draw_stock()
	top_bar("desk")
	button(BTN_PHOTO, "사진", VIOLET)
	button(BTN_VIEW, "정면 뷰" if top_view else "탑뷰", VIOLET)
	button(BTN_DONE, "창고로" if Game.mine else "납품하기", PINK)
	var room: float = BTN_PHOTO[0] - SHOP_W - 24   # 아래 버튼 앞까지 한 줄
	if toast != "":   # 알림이 있으면 안내 줄 자리에
		strip_note(SHOP_W + 10, 30, toast, room)
	else:
		text(SHOP_W + 10, 30, clip("탑뷰: 앞뒤로도 배치 · 두 번 누르기: 창고로" if top_view else "누르기: 선택 · 색   두 번 누르기: 창고로", room), 14, QUIET)
	if held != "":
		var a: String = art(moving) if moving != null else held
		if top_view:
			var w: float = Rules.foot_of(held).x * K
			var dd: float = Rules.depth_of(held) * K
			if top_art(a) != "":
				put(top_art(a), [m.mouse.x - w / 2, m.mouse.y - dd / 2, m.mouse.x + w / 2, m.mouse.y + dd / 2])
			else:
				fit(a, m.mouse.x, m.mouse.y, w, dd)
		elif moving != null and armed(moving):   # 암에 달린 모니터를 끌면 팔이 따라 늘어남
			var sz := DB.size_of(a)
			var rr := [m.mouse.x - sz.x / 2.0, m.mouse.y - sz.y / 2.0, m.mouse.x + sz.x / 2.0, m.mouse.y + sz.y / 2.0]
			var f: Array = SCREEN[moving["id"]]
			draw_arm(arm_of(moving), Vector2(m.mouse.x, rr[3] - sz.y * (f[3] * 0.5 / f[5])))
			draw_without_stand(moving, rr)
		else:
			spr(a, m.mouse.x, m.mouse.y)


# ---------- PC 뒷면: 책상 기기 선을 손으로 끌어 단자에 꽂기 (+ 파워 스위치 · 수리 모니터 선) ----------
# 단자 자리는 뒷면 그림(diag_back)에 그려진 단자 위 (아래가 0인 좌표)
const GPU_PORTS := [Vector2(437, 297), Vector2(480, 297), Vector2(521, 297)]   # 그래픽카드 영상 단자 3칸
const MB_VIDEO := [["HDMI", Vector2(270, 452)], ["DP", Vector2(270, 421)]]     # 그래픽카드가 없을 때만 (내장 그래픽)
const USB_PORTS := [Vector2(260, 555), Vector2(310, 555), Vector2(260, 527), Vector2(310, 527), Vector2(260, 389), Vector2(310, 389)]
const AUDIO_PORTS := [Vector2(251, 358), Vector2(285, 358), Vector2(319, 358)]   # 초록 = 스피커 · 분홍 = 마이크 · 파랑 = 라인 입력 (Rules.jack_of)
const TAIL_X := 860.0     # 안 꽂은 선 끝이 놓이는 자리 (오른쪽, 책상 쪽에서 늘어짐)
const TAIL_TOP := 400.0
const TAIL_GAP := 46.0
const BTN_FRONT := [920, 10, 1090, 50]   # 탑뷰 버튼 자리 = '◀ 책상'


## 지금 쓸 수 있는 단자: [종류, 번호, 위치]
func back_ports() -> Array:
	var pc := Game.pc
	var out := []
	if pc.has("GPU"):
		var dp := Rules.port_count("DP", pc)
		var n: int = mini(GPU_PORTS.size(), dp + Rules.port_count("HDMI", pc))
		for i in n:
			out.append(["DP", i, GPU_PORTS[i]] if i < dp else ["HDMI", i - dp, GPU_PORTS[i]])
	elif pc.igpu():
		for v in MB_VIDEO:
			out.append([v[0], 0, v[1]])
	for i in mini(USB_PORTS.size(), Rules.port_count("USB", pc)):
		out.append(["USB", i, USB_PORTS[i]])
	for i in AUDIO_PORTS.size():
		out.append(["AUDIO", i, AUDIO_PORTS[i]])
	if Game.placed.any(func(p): return p["id"] == "usb_hub"):
		for i in Rules.HUB_PORTS:
			out.append(["HUB", i, hub_port(i)])
	return out


## 책상 위 USB 허브 몸통: 선 목록에서 허브 줄에 실제 허브가 놓여 있고, 허브 짧은 선 끝을 끌어 PC USB에
func hub_rect() -> Array:
	var i := back_devices().find_custom(func(p): return p["id"] == "usb_hub")
	var c := dev_cell(maxi(i, 0))
	return [c.x - 70, c.y - 20, c.x + 70, c.y + 20]   # 그림 56x16 → 2.5배


func hub_port(i: int) -> Vector2:   # 그림 속 USB 칸 자리
	var r := hub_rect()
	return Vector2(r[0] + 22.5 + i * 30, r[3] - 24)


func draw_hub() -> void:
	if not Game.placed.any(func(p): return p["id"] == "usb_hub"):
		return
	var r := hub_rect()
	put("usb_hub", r)
	var live := Rules.hub_live(Game.cables)
	circle(r[0] + 131, r[3] - 33, 3, Color8(120, 255, 160) if live else Color8(60, 60, 70))   # 허브 전원 불


func port_xy(c: Dictionary) -> Vector2:
	for q in back_ports():
		if q[0] == c["type"] and q[1] == c["port"]:
			return q[2]
	return Vector2(-100, -100)


func back_devices() -> Array:   # 책상 왼쪽 → 오른쪽 순서
	var devs := Game.placed.filter(Rules.needs_cable)
	devs.sort_custom(func(a, b): return Rules.center_x(a) < Rules.center_x(b))
	return devs


## 오른쪽 책상 쪽에 진짜 기기 그림을 3칸씩 놓고, 각 기기에서 선이 나옴 (이름표 목록 없음)
func dev_cell(i: int) -> Vector2:
	return Vector2(860 + (i % 3) * 150, 460 - (i / 3) * 140)


func tail_pos(i: int) -> Vector2:   # 안 꽂은 선 끝: 기기 바로 아래에 늘어짐
	return dev_cell(i) + Vector2(-20, -66)


func dev_out(i: int) -> Vector2:   # 선이 기기에서 나오는 점
	return dev_cell(i) + Vector2(-30, -26)


func cable_of(p: Dictionary):
	for c in Game.cables:
		if is_same(c["dev"], p):
			return c
	return null


func unplugged() -> int:
	return back_devices().filter(func(p): return cable_of(p) == null).size()


func back_down(x: float, y: float) -> void:
	if tabs(x, y):
		return
	if inside(x, y, BTN_DONE):
		m.done()
		return
	if inside(x, y, BTN_FRONT):
		back = false
		bheld = []
		sfx("click")
		return
	var dg = m.modes["diag"]
	if inside(x, y, grow(dg.PSU_SWITCH, 16)):
		bheld = ["switch", y]
		return
	if Game.repairing() and inside(x, y, grow(dg.MB_HDMI if Game.pc.faults.has("monitor_mb") else dg.GPU_DP, 24)):
		bheld = ["monitor", y]
		return
	var devs := back_devices()
	for i in devs.size():   # 꽂힌 선 머리를 잡으면 뽑힘 · 늘어진 선 끝을 잡으면 들기
		var c = cable_of(devs[i])
		var at: Vector2 = port_xy(c) if c != null else tail_pos(i)
		if abs(x - at.x) <= 28 and abs(y - at.y) <= 22:
			if c != null:
				Game.cables.erase(c)
				sfx("pick")
			bheld = ["dev", devs[i]]
			toast = ""
			return


func back_up(x: float, y: float) -> void:
	var h := bheld
	bheld = []
	if h.is_empty():
		return
	var pc := Game.pc
	var dg = m.modes["diag"]
	if h[0] == "switch":
		var on := pc.live and not pc.faults.has("psu_switch")
		if y - h[1] <= -20 and on:   # 아래로 내리면 O (꺼짐)
			pc.live = false
			Game.power = false
			toast = "딸깍! 파워 스위치 O (꺼짐). 이제 안전하게 만져요"
			sfx("snap")
		elif y - h[1] >= 20 and not on:   # 위로 밀어 올리면 I
			pc.faults.erase("psu_switch")
			pc.live = true
			toast = "딸깍! 파워 스위치 I (켜짐)" + (". 켠 채로 부품을 만지면 위험해요" if Game.repairing() else "")
			sfx("snap")
			m.shake(3.0)
		else:
			toast = "스위치를 아래(O)로 내려 끄기" if on else "스위치를 위(I)로 밀어 올려 켜기"
		return
	if h[0] == "monitor":
		if not pc.faults.has("monitor_mb"):
			toast = "모니터 선은 그래픽카드 단자에 잘 꽂혀 있어요"
		elif inside(x, y, grow(dg.GPU_DP, 24)):
			pc.faults.erase("monitor_mb")
			toast = "모니터 선을 그래픽카드 단자로 옮겨 꽂았어요"
			sfx("plug")
			m.shake(3.0)
		else:
			toast = "선을 그래픽카드 단자(가로로 긴 쪽)까지 끌어요"
		return
	var p: Dictionary = h[1]
	var need: String = DB.ITEMS[p["id"]]["port"]
	var video := ["HDMI", "DP"]
	var near = null
	for q in back_ports():
		if abs(x - q[2].x) <= 26 and abs(y - q[2].y) <= 20:
			near = q
	if near == null:
		var mb := inside(x, y, [230, 400, 310, 470])   # 그래픽카드가 있는데 보드 영상 단자에 대 봄
		if mb and need in video and pc.has("GPU"):
			toast = "보드 단자는 막혀 있어요. 모니터는 그래픽카드 단자에"
			sfx("error")
		return   # 빈 곳에 놓으면 선은 다시 늘어짐
	if p["id"] == "usb_hub" and near[0] == "HUB":
		toast = "허브 선은 PC 뒷면 USB에"
		sfx("error")
		return
	if need == "USB" and near[0] == "HUB":   # USB 기기는 허브 칸에도
		pass
	elif near[0] != need and not (need in video and near[0] in video):
		toast = {"HDMI": "모니터 선은 그래픽카드 단자에", "DP": "모니터 선은 그래픽카드 단자에", "USB": "USB 선은 USB 단자(파란 칸)에", "AUDIO": "오디오 선은 동그란 단자에"}[need]
		sfx("error")
		return
	if Game.cables.any(func(c): return c["type"] == near[0] and c["port"] == near[1]):
		toast = "이미 다른 선이 꽂혀 있어요"
		sfx("error")
		return
	Game.cables.append({"dev": p, "type": near[0], "port": near[1]})
	toast = "딸깍! %s 연결" % DB.ITEMS[p["id"]]["name"]
	if DB.ITEMS[p["id"]].get("dongle", false):   # 무선: 동글만 꽂아선 안 됨 → 책상에서 기기 버튼 꾹
		p["paired"] = false
		toast = "동글 꽂음 → 책상에서 %s을(를) 꾹 눌러 확대 → 밑면 버튼 3초" % DB.ITEMS[p["id"]]["name"]
	sfx("plug")
	m.shake(2.0)


## 처지는 선: a → b
## 진짜 케이블처럼: 단자에서 똑바로 조금 나온 뒤 무게로 아래로 처졌다가 기기로 (검은 피복 + 윤기, 색은 플러그 쪽 띠만)
const CABLE := Color8(22, 22, 28)
const CABLE_HI := Color8(74, 74, 88)


func sag(a: Vector2, b: Vector2, c: Color) -> void:
	var p1 := b + Vector2(34, 0)   # 단자에서 수평으로 빠져나옴
	var drop := clampf(a.distance_to(p1) * 0.3, 40.0, 150.0)
	var low: float = minf(a.y, p1.y) - drop
	var pts := [b]
	for i in 25:
		pts.append(p1.bezier_interpolate(Vector2(p1.x + 50, low), Vector2(a.x - 40, low + drop * 0.35), a, i / 24.0))
	polyline(pts, CABLE, 7)
	polyline(pts.map(func(q): return q + Vector2(0, 2)), CABLE_HI, 2)
	line(b, b + Vector2(12, 0), c, 9)   # 플러그 쪽 색 띠 (어느 단자용인지)


func hang(a: Vector2, b: Vector2) -> void:   # 안 꽂은 선: 기기에서 끝까지 축 늘어짐
	var pts := []
	for i in 13:
		pts.append(a.bezier_interpolate(a + Vector2(-4, -20), b + Vector2(10, -16), b + Vector2(6, 0), i / 12.0))
	polyline(pts, CABLE, 7)
	polyline(pts.map(func(q): return q + Vector2(0, 2)), CABLE_HI, 2)


func plug_at(p: Dictionary, at: Vector2, col: Color) -> void:   # 선 머리: 단자 위에 가운데 맞춰
	if DB.ITEMS[p["id"]].get("dongle", false):   # 무선 동글: 선 없이 작은 USB
		box([at.x - 15, at.y - 7, at.x + 15, at.y + 7], Color8(200, 200, 215))
		box([at.x - 6, at.y - 3, at.x + 6, at.y + 3], CYAN)
		return
	box([at.x - 20, at.y - 10, at.x + 20, at.y + 10], Color8(36, 34, 44))
	outline([at.x - 20, at.y - 10, at.x + 20, at.y + 10], Color8(201, 204, 214), 2)
	box([at.x - 12, at.y - 3, at.x + 12, at.y + 3], col)


func draw_back() -> void:
	box([0, 0, 1280, H], BG)
	grid()
	var dg = m.modes["diag"]
	dg.lifted = not bheld.is_empty() and bheld[0] == "monitor"
	dg.draw_back()
	dg.lifted = false
	box([770, 60, 1280, 640], BG)   # 진단용 설명 자리 → 선 끝 자리
	text(790, 610, "PC 뒷면", 24, PINK)
	text(790, 576, "기기 선 끝을 끌어 맞는 단자에", 22, INK)
	var devs := back_devices()
	if Game.repairing():
		text(790, 490, "손님 모니터 선: 끌어서 옮겨 꽂기", 22, INK)
		text(790, 456, "파워 스위치: 위 I 켜기 · 아래 O 끄기", 22, INK)
	elif devs.is_empty():
		text(790, 470, "책상에 선 있는 기기가 없어요", 22, QUIET)
	for i in devs.size():
		var p: Dictionary = devs[i]
		var t := tail_pos(i)
		var it: Dictionary = DB.ITEMS[p["id"]]
		var col: Color = Rules.PORT_COLOR[it["port"]]
		var c = cable_of(p)
		var lifted_now: bool = not bheld.is_empty() and bheld[0] == "dev" and is_same(bheld[1], p)
		var dongle: bool = it.get("dongle", false)
		var end: Vector2 = m.mouse if lifted_now else (port_xy(c) if c != null else t)
		if not dongle:   # 선은 그 기기에서 나옴
			var from: Vector2 = Vector2(hub_rect()[0] + 4, dev_cell(i).y) if p["id"] == "usb_hub" else dev_out(i)
			if c == null and not lifted_now:   # 안 꽂은 선은 기기 밑으로 축 늘어짐
				hang(from, end)
			else:
				sag(from, end + Vector2(20, 0), col)
		if c == null and not lifted_now:
			plug_at(p, t, col)
			if Time.get_ticks_msec() / 333 % 2 and not dongle:
				circle(t.x - 24, t.y, 5, PINK)
		elif c != null and not lifted_now:
			plug_at(p, end, col)
	for i in devs.size():   # 진짜 기기 그림 (선 위에)
		if devs[i]["id"] != "usb_hub":
			fit(art(devs[i]), dev_cell(i).x, dev_cell(i).y, 120, 64)
	draw_hub()
	for i in devs.size():   # 꽂힌 기기엔 작은 ✓
		if cable_of(devs[i]) != null:
			text(dev_cell(i).x + 50, dev_cell(i).y + 30, "✓", 22, GREEN)
	if not bheld.is_empty() and bheld[0] == "dev":
		plug_at(bheld[1], m.mouse, Rules.PORT_COLOR[DB.ITEMS[bheld[1]["id"]]["port"]])
	if not bheld.is_empty() and bheld[0] == "monitor":   # 수리: 손님 모니터 선 머리
		var q := m.mouse
		polyline([Vector2(1270, 400), Vector2(800, 400), q], Color8(30, 30, 40), 10)
		box([q.x - 12, q.y - 10, q.x + 24, q.y + 10], Color8(90, 90, 104))
	top_bar("desk")
	var n := unplugged()
	if not devs.is_empty():
		text(790, 80, "안 꽂은 선 %d개" % n if n else "선을 다 꽂았어요", 22, GOLD if n else GREEN)
	button(BTN_FRONT, "◀ 책상", VIOLET)
	button(BTN_DONE, "창고로" if Game.mine else "납품하기", PINK)
	if toast != "":
		strip_note(20, 30, toast, BTN_FRONT[0] - 40)
