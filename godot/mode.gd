class_name Mode
## 화면 하나의 바탕. 그리기 도우미는 pico2d 버전과 같은 좌표(1280x720, y가 위로 커짐)를 받아 그릴 때만 뒤집는다.
## 사각형은 [x1, y1, x2, y2].

const H := 720
const MIN_TEXT := 22   # 폰에서 읽히는 최소 크기 (갈무리 글꼴은 11의 배수에서 가장 또렷함)
const BAR := 640      # 위쪽 바 아래 경계: 화면 작업 영역은 0 ~ BAR
const OUTLINE := Color8(5, 3, 12)
const INK := Color8(232, 226, 255)
const QUIET := Color8(170, 160, 220)
const DIM := Color8(90, 78, 130)
const CYAN := Color8(46, 230, 214)
const PINK := Color8(255, 77, 141)
const GOLD := Color8(255, 214, 92)
const GREEN := Color8(120, 255, 170)
const VIOLET := Color8(124, 92, 255)
const PANEL := Color8(34, 24, 70)
const BG := Color8(18, 12, 38)
const DARK := Color8(24, 16, 52)
const TABS := [["shop", "쇼핑"], ["desk", "책상"], ["build", "조립"], ["storage", "창고"]]   # 앞 3개는 작업 순서, 창고는 따로 (위에 겹쳐 열림). 책상 선은 자동으로 꽂힘
const STORAGE := 3

var m: Main          # main.gd (그리기 대상 · 화면 전환)
var overlay := false    # true면 아래 화면 위에 겹쳐 그린다


func enter() -> void:
	pass


## ---------- 가게 카운터 (의뢰 받기 · 건네주기 공통, 그림은 임시) ----------
const COUNTER_Y := 270.0   # 카운터 윗면 높이
const DOOR := [70, 190, 270, 600]
const STAND_X := 640.0     # 손님이 서는 자리 (가운데)
const ON_COUNTER := [110, 270, 230, 430]   # 카운터 위에 올린 PC 자리 (손님 왼쪽)


## 가짜 3D: 한 점(VP)으로 모이는 원근 방 + 매달린 전등 하나 + 어두운 가장자리
const VP := Vector2(640, 430)
const WALL := [250, 232, 1030, 640]   # 뒷벽


func draw_shop(sign := true) -> void:
	if DB._has("pixellab/shop_bg"):   # PixelLab 가게 배경이 있으면 그걸로
		put("shop_bg", [0, 0, 1280, H])
		return
	box([0, 0, 1280, H], Color8(10, 7, 22))
	poly([Vector2(0, H), Vector2(WALL[0], WALL[3]), Vector2(WALL[2], WALL[3]), Vector2(1280, H)], Color8(16, 11, 34))   # 천장
	poly([Vector2(0, 0), Vector2(WALL[0], WALL[1]), Vector2(WALL[0], WALL[3]), Vector2(0, H)], Color8(30, 20, 60))     # 왼벽
	poly([Vector2(1280, 0), Vector2(WALL[2], WALL[1]), Vector2(WALL[2], WALL[3]), Vector2(1280, H)], Color8(26, 18, 54))  # 오른벽
	box(WALL, Color8(36, 25, 72))   # 뒷벽
	box([WALL[0], WALL[3] - 8, WALL[2], WALL[3] - 4], Color(PINK, 0.8))   # 천장 네온 줄
	box([WALL[0], WALL[3] - 22, WALL[2], WALL[3] - 8], Color(PINK, 0.12))
	text(800, 610, "DESK·TIR", 22, Color(PINK, 0.9))   # 가게 네온 간판
	poly([Vector2(0, 0), Vector2(1280, 0), Vector2(WALL[2], WALL[1]), Vector2(WALL[0], WALL[1])], Color8(14, 10, 28))   # 바닥
	for i in 2:   # 뒷벽 선반 + 부품 상자 (위쪽이 살짝 보이게)
		var y := 420.0 + i * 100
		box([620, y - 6, 1010, y + 6], Color8(60, 48, 110))
		for k in 5:
			var c: Color = [CYAN, PINK, GOLD, VIOLET, GREEN][(k + i * 2) % 5]
			var bx := 636.0 + k * 74
			var hgt := 44.0 + (k % 2) * 14
			box([bx, y + 6, bx + 56, y + 6 + hgt], Color(c.darkened(0.55), 1.0))
			box([bx, y + 6 + hgt, bx + 56, y + 12 + hgt], Color(c.darkened(0.3), 1.0))
	var d := [Vector2(80, 120), Vector2(212, 196), Vector2(212, 566), Vector2(80, 612)]   # 왼벽의 문 (원근으로 기울어짐)
	poly(d, Color8(16, 12, 26))
	polyline(d + [d[0]], Color8(124, 92, 255, 160), 4)
	poly([d[0].lerp(d[3], 0.45) + Vector2(22, 0), d[1].lerp(d[2], 0.48) - Vector2(18, 0), d[1].lerp(d[2], 0.92) - Vector2(18, 0), d[0].lerp(d[3], 0.93) + Vector2(22, 0)], Color8(60, 76, 110))
	circle(196, 370, 6, GOLD)
	if sign:   # 문 위 벽에 붙은 네온 간판 (벽 원근을 따라 기울어짐)
		var q := [Vector2(92, 624), Vector2(204, 582), Vector2(204, 624), Vector2(92, 668)]
		poly(q, Color8(18, 30, 26))
		polyline(q + [q[0]], Color(GREEN, 0.9), 3)
		poly([q[0] + Vector2(-6, -6), q[1] + Vector2(6, -6), q[2] + Vector2(6, 6), q[3] + Vector2(-6, 6)], Color(GREEN, 0.08))   # 번진 빛
		text(110, 622, "OPEN", 22, GREEN)


func draw_counter(register := true) -> void:   # 내 앞 카운터 윗면 (원근으로 멀수록 좁아짐) · 계산대
	if DB._has("pixellab/counter_front"):   # 화면 아래를 가로지르는 넓은 카운터 그림 (손님은 그 건너편)
		m.draw_texture_rect(DB.tex(DB.skin("counter_front")), _rect([0, 0, 1280, COUNTER_Y]), false)   # 화면 아래 전체가 카운터 (좋은 피자처럼 넓게)
		if register:
			draw_register()
		return
	var far_l := Vector2(110, COUNTER_Y)
	var far_r := Vector2(1170, COUNTER_Y)
	poly([Vector2(-200, 0), Vector2(1480, 0), far_r, far_l], Color8(28, 20, 52))
	for k in 9:   # 나뭇결: 소실점 쪽으로 모임
		var bx := -200.0 + k * 210.0
		line(Vector2(bx, 0), Vector2(bx, 0).lerp(VP, COUNTER_Y / VP.y), Color8(46, 34, 86), 2)
	box([far_l.x, COUNTER_Y - 10, far_r.x, COUNTER_Y], CYAN)   # 먼 쪽 모서리
	if register:
		draw_register()


## 계산대 (카운터 오른쪽 위, 정면): 작은 화면에 날짜 · 시각 · 이번 손님 예산
const REG := [960, 276, 1220, 450]
func draw_register() -> void:
	var r := REG
	draw_ellipse(Vector2((r[0] + r[2]) / 2.0, r[1] + 2), 150, 14, Color(0, 0, 0, 0.45))   # 그림자
	box([r[0] + 20, r[1], r[2] - 20, r[1] + 26], Color8(40, 34, 64))   # 받침
	box([r[0] + 96, r[1] + 26, r[2] - 96, r[1] + 40], Color8(30, 24, 50))   # 목
	var sc := [r[0], r[1] + 40, r[2], r[3]]
	box(sc, Color8(24, 20, 40))   # 베젤
	outline(sc, Color(CYAN, 0.7), 3)
	var inn := [sc[0] + 10, sc[1] + 10, sc[2] - 10, sc[3] - 10]
	box(inn, Color8(12, 9, 28))
	for k in int((inn[3] - inn[1]) / 6):   # 화면 줄무늬 (CRT 느낌)
		box([inn[0], inn[1] + k * 6, inn[2], inn[1] + k * 6 + 2], Color(1, 1, 1, 0.025))
	var mins := 10 * 60 + Game.order_index * 80   # 가게 시각: 10시 개점, 손님마다 1시간 20분쯤
	var colon := ":" if int(Time.get_ticks_msec() / 500) % 2 == 0 else " "
	var wd: String = ["월", "화", "수", "목", "금", "토", "일"][(Game.day - 1) % 7]
	text_c([inn[0], inn[3] - 36, inn[2], inn[3] - 6], "%d일차 · %s요일" % [Game.day, wd], 22, CYAN)
	text_c([inn[0], inn[3] - 84, inn[2], inn[3] - 38], "%02d%s%02d" % [mins / 60 % 24, colon, mins % 60], 33, GOLD)
	var req := Game.request()
	var bud := "공임 %d만+부품" % Game.repair_fee(req) if req.has("repair") else "예산 %d만" % req.get("budget", 0)
	text_c([inn[0], inn[1] + 4, inn[2], inn[1] + 34], bud, 22, GREEN)


## 조명: 매달린 전등 빛 원뿔 + 카운터에 떨어진 빛 + 가장자리 어둠 (마지막에 덮어 그림)
func draw_light() -> void:
	line(Vector2(640, H), Vector2(640, 668), Color8(20, 20, 24), 3)
	poly([Vector2(600, 640), Vector2(680, 640), Vector2(664, 668), Vector2(616, 668)], Color8(40, 30, 70))
	poly([Vector2(600, 640), Vector2(680, 640), Vector2(980, COUNTER_Y), Vector2(300, COUNTER_Y)], Color(0.18, 0.9, 0.84, 0.05))
	for i in 6:   # 카운터 위 빛 웅덩이 (겹칠수록 가운데가 밝음)
		var r := 380.0 - i * 55
		draw_ellipse(Vector2(640, 110), r, r * 0.28, Color(0.18, 0.9, 0.84, 0.035))
	for i in 14:   # 가장자리 어둠 (비네트)
		var t := 6.0 + i * 10.0
		var c := Color(0, 0, 0, 0.07)
		box([0, 0, t, H], c)
		box([1280 - t, 0, 1280, H], c)
		box([0, H - t * 0.7, 1280, H], c)
		box([0, 0, 1280, t * 0.5], c)


func draw_ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := []
	for k in 28:
		var a := TAU * k / 28.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	poly(pts, col)


func draw_shadow(r: Array) -> void:   # 카운터 위 물건 그림자 (빛이 위에서 → 아래 · 앞으로 번짐)
	draw_ellipse(Vector2((r[0] + r[2]) / 2.0, r[1] - 4), (r[2] - r[0]) * 0.75, 18, Color(0, 0, 0, 0.45))


## 카운터 뒤에 선 손님: 초상화에서 얼굴만 동그랗게 오려 머리로, 아래엔 옷 색으로 그린 몸통 (임시. 전신 그림이 오면 교체)
static var _tone := {}
func tones(face: String) -> Array:   # [옷 색, 피부 색] 초상화에서 뽑아 둠
	if not _tone.has(face):
		var img: Image = DB.tex(DB.skin(face)).get_image()
		if img.is_compressed():
			img.decompress()
		var w := img.get_width()
		var h := img.get_height()
		_tone[face] = [img.get_pixel(int(w * 0.5), int(h * 0.93)), img.get_pixel(int(w * 0.5), int(h * 0.7))]
	return _tone[face]


## 손님 움직임: 가끔 눈 깜빡 · 말할 땐 입 뻐끔 (평소 표정만 그림이 있음). ms = 지금 시각
static func guest_frame(g: String, ms: int, talking: bool) -> String:
	if not g.ends_with("_neutral"):
		return g
	var c := ms % 6100   # 6.1초마다 두 번, 간격을 다르게 해서 기계 같지 않게
	if c < 130 or (c > 3700 and c < 3830):
		return g.replace("_neutral", "_blink")
	return g.replace("_neutral", "_talk") if talking and ms % 260 < 130 else g


func draw_guest(face: String, x: float, bob := 0.0, alpha := 1.0, talking := false) -> void:
	var g := face.replace("face_", "guest_")   # PixelLab 상반신 그림이 있으면 그걸로 (얼굴 아이콘도 같은 그림에서 잘라 씀)
	if DB._has("pixellab/" + g):
		var ms := Time.get_ticks_msec()
		var f := guest_frame(g, ms, talking)
		if DB._has("pixellab/" + f):
			g = f
		bob += roundf(sin(ms / 3600.0 * TAU) * 2.0)   # 숨쉬기: 3.6초에 한 번 살짝 오르내림 (아래쪽은 카운터에 가려짐)
		put(g, [x - 170, COUNTER_Y - 40 + bob, x + 170, COUNTER_Y + 380 + bob], Color(1, 1, 1, alpha))
		return
	var tn := tones(face)
	var y0 := COUNTER_Y - 40 + bob
	var sh := y0 + 200   # 어깨 높이
	var body := [Vector2(x - 170, y0), Vector2(x + 170, y0), Vector2(x + 160, sh - 40)]
	for k in 9:   # 둥근 어깨
		var a := PI * k / 8.0
		body.append(Vector2(x + cos(a) * 160, sh - 40 + sin(a) * 50))
	body.append(Vector2(x - 160, sh - 40))
	poly(body, Color(tn[0].darkened(0.15), alpha))
	box([x - 34, sh - 10, x + 34, sh + 40], Color(tn[1].darkened(0.2), alpha))   # 목
	var hc := Vector2(x, sh + 120)   # 머리: 초상화 얼굴 부분을 동그랗게
	var r := 118.0
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for k in 40:
		var a := TAU * k / 40.0
		pts.append(Vector2(hc.x + cos(a) * r, H - (hc.y + sin(a) * r)))
		uvs.append(Vector2(0.5 + cos(a) * 0.33, 0.42 - sin(a) * 0.33))
	draw_circle_rim(hc, r + 4, Color(0, 0, 0, 0.35 * alpha))
	m.draw_colored_polygon(pts, Color(1, 1, 1, alpha), uvs, DB.tex(DB.skin(face)))


func draw_circle_rim(c: Vector2, r: float, col: Color) -> void:
	circle(c.x, c.y, r, col)


## 말하는 시간: 글자 수만큼, 길어도 2.5초 (since = 대사가 뜬 시각 ms)
static func is_talking(line: String, since: int) -> bool:
	return Time.get_ticks_msec() - since < mini(300 + line.length() * 70, 2500)


## 아래 대화창: 이름표 + 대사 (비주얼 노벨식, 손님 가운데를 가리지 않게)
const DIALOG := [30, 16, 1250, 196]
func dialog(name: String, lines: Array, hint := "", rr: Array = DIALOG) -> void:
	var DIALOG := rr
	panel(DIALOG, true)
	var tag := [DIALOG[0] + 24, DIALOG[3] - 18, DIALOG[0] + 48 + text_w(name, 22), DIALOG[3] + 26]
	frame("ui_button", tag, Color8(80, 66, 140))
	text(tag[0] + 12, (tag[1] + tag[3]) / 2.0, name, 22, Color.WHITE)
	var y: float = DIALOG[3] - 56
	for ln in lines:
		for w in wrap_text(ln, DIALOG[2] - DIALOG[0] - 80, 26):
			text(DIALOG[0] + 40, y, w, 26)
			y -= 38
	if hint != "":
		text(DIALOG[2] - 30 - text_w(hint, 22), DIALOG[1] + 26, hint, 22, QUIET)


## 손님 옆 말풍선 (카운터 화면: 아래는 넓은 카운터라 대화는 손님 머리 옆에)
const BUBBLE_R := [830, 462, 1260, 642]
const BUBBLE_L := [20, 462, 450, 642]
func talk(name: String, lines: Array, hint := "", _rr: Array = BUBBLE_R) -> void:   # 대화창은 화면 아래 카운터 자리에 (사용자 결정)
	dialog(name, lines, hint, [60, 14, 1220, 180])


func draw_tower(r: Array, lit := false, cid := "") -> void:   # 본체: 케이스 그림이 있으면 그 그림 (조립한 그 케이스), 없으면 임시 상자
	if cid != "" and DB._has("pixellab/front_" + cid):   # 정면 그림 (카운터 너머로 보는 시점과 맞음)
		var cx: float = (r[0] + r[2]) / 2.0
		draw_ellipse(Vector2(cx, r[1] + 2), 70, 9, Color(0, 0, 0, 0.6))   # 상판에 닿는 그림자 (떠 보이지 않게)
		put("front_" + cid, [cx - 60, r[1], cx + 60, r[1] + 250], Color(0.82, 0.78, 0.92))   # 가게 조명 톤에 맞게 살짝 어둡게
		if lit:
			circle(cx + 40, r[1] + 230, 5, GREEN)
		return
	poly([Vector2(r[2], r[1]), Vector2(r[2] + 22, r[1] + 14), Vector2(r[2] + 22, r[3] + 10), Vector2(r[2], r[3])], Color8(20, 18, 28))
	poly([Vector2(r[0], r[3]), Vector2(r[2], r[3]), Vector2(r[2] + 22, r[3] + 10), Vector2(r[0] + 22, r[3] + 10)], Color8(60, 58, 74))
	box(r, Color8(30, 28, 40))
	outline(r, Color8(120, 116, 140), 3)
	box([r[0] + 12, r[3] - 40, r[2] - 12, r[3] - 30], Color8(70, 68, 84))
	circle(r[2] - 22, r[3] - 60, 7, GREEN if lit else Color8(80, 80, 90))
	for k in 3:
		box([r[0] + 12, r[1] + 20 + k * 16, r[2] - 12, r[1] + 26 + k * 16], Color8(50, 48, 62))


func bubble(r: Array, lines: Array, hint := "") -> void:   # 손님 말풍선 (위쪽 고정, 내용만큼 높이)
	var n := 0
	for ln in lines:
		n += wrap_text(ln, r[2] - r[0] - 60, 24).size()
	r = [r[0], maxf(r[1], r[3] - 70 - n * 42 - (50 if hint != "" else 0)), r[2], r[3]]
	panel(r, true)
	poly([Vector2(r[0], r[1] + 60), Vector2(r[0] - 30, r[1] + 30), Vector2(r[0], r[1] + 90)], PANEL)
	var y: float = r[3] - 44
	for ln in lines:
		for w in wrap_text(ln, r[2] - r[0] - 60, 24):
			text(r[0] + 30, y, w, 24)
			y -= 34
		y -= 8
	if hint != "":
		text(r[2] - 30 - text_w(hint, 22), r[1] + 30, hint, 22, QUIET)


func sfx(n: String) -> void:
	m.sfx(n)


func draw() -> void:
	pass


## right = 우클릭 또는 더블탭 (터치에서는 더블탭이 '빼기')
func down(_x: float, _y: float, _right: bool) -> void:
	pass


func up(_x: float, _y: float) -> void:
	pass


func inside(x: float, y: float, r: Array) -> bool:
	return Rules.inside(x, y, r)


func grow(r: Array, k: float) -> Array:
	return [r[0] - k, r[1] - k, r[2] + k, r[3] + k]


func center(r: Array) -> Vector2:
	return Vector2((r[0] + r[2]) / 2.0, (r[1] + r[3]) / 2.0)


func _rect(r: Array) -> Rect2:
	return Rect2(r[0], H - r[3], r[2] - r[0], r[3] - r[1])


func box(r: Array, c: Color) -> void:
	m.draw_rect(_rect(r), c)


func outline(r: Array, c := VIOLET, w := 1.0) -> void:
	m.draw_rect(_rect(r), c, false, w)


## (x, y) = 글자 왼쪽 · 세로 가운데. 폰에서 읽히도록 MIN_TEXT보다 작게는 안 그린다.
## 글자 넘침 검사 (UI_AUDIT=1 로 smoke.gd 실행 → 스크린샷마다 겹치거나 틀을 넘는 글자를 출력)
static var AUDIT := OS.get_environment("UI_AUDIT") != ""
static var texts := []
static var frames := []

func text(x: float, y: float, s, size := 18, c := INK) -> void:
	s = I18n.t(str(s))
	size = max(size, MIN_TEXT)
	if x + text_w(str(s), size) > 1272 and x < 1180:   # 화면 오른쪽 끝을 넘으면 잘리지 않게 아래로 줄바꿈
		var lines := wrap_text(str(s), 1272 - x, size)
		if lines.size() > 1:
			for i in lines.size():
				text(x, y - i * size * 1.3, lines[i], size, c)
			return
	if AUDIT:
		texts.append([x, y - size * 0.45, x + text_w(str(s), size), y + size * 0.45, str(s), texts.size() + frames.size()])
	var pos := Vector2(x, H - y + (m.font.get_ascent(size) - m.font.get_descent(size)) / 2.0)   # 글자 세로 가운데
	m.draw_string_outline(m.font, pos, str(s), HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, OUTLINE)   # 픽셀 게임식 검은 외곽선
	m.draw_string(m.font, pos, str(s), HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


## 가운데 (cx, cy)에 원래 크기로
func spr(name: String, cx: float, cy: float) -> void:
	var t := DB.tex(name)
	m.draw_texture(t, Vector2(cx, H - cy) - t.get_size() / 2.0)


## 사각형에 꽉 맞춰
## 소품은 DB.skin으로 새 화풍 그림. 비율이 조금 다른 PixelLab 그림은 비율을 지켜 바닥 가운데에 맞춤
func put(name: String, r: Array, tint := Color.WHITE) -> void:
	var s := DB.skin(name)
	if s.begins_with("pixellab/") and not (name.begins_with("inb_ram") or name.begins_with("inb_ssd")):   # 램 · SSD는 슬롯에 꼭 맞게 늘림 (비율 유지하면 슬롯보다 짧아 보임)
		var t := DB.tex(s).get_size()
		var k: float = min((r[2] - r[0]) / t.x, (r[3] - r[1]) / t.y)
		if name.begins_with("top_") or name.begins_with("inb_gpu"):   # 위에서 본 소품 · 팬이 보이는 그래픽카드는 비스듬한 그림이라 위로 솟게 (자리 높이의 1.8배까지)
			k = min((r[2] - r[0]) / t.x, 1.8 * (r[3] - r[1]) / t.y)
		var cx: float = (r[0] + r[2]) / 2.0
		r = [cx - t.x * k / 2, r[1], cx + t.x * k / 2, r[1] + t.y * k]   # y는 아래가 작음 → r[1]이 바닥
	m.draw_texture_rect(DB.tex(s), _rect(r), false, tint)


## 비율을 유지한 채 상자 안에 맞춰 (썸네일 · 아이콘)
func fit(name: String, cx: float, cy: float, mw: float, mh: float) -> void:
	var s := DB.tex(DB.skin(name)).get_size()
	var k: float = min(mw / s.x, mh / s.y)
	if s.y * k < mh * 0.5 and DB._has("pixellab/top_" + name):
		name = "top_" + name   # 가로로 긴 정면 그림(키보드 · 마우스)은 작은 칸에서 실선이 됨 → 위에서 본 그림
		s = DB.tex(DB.skin(name)).get_size()
		k = min(mw / s.x, mh / s.y)
	put(name, [cx - s.x * k / 2, cy - s.y * k / 2, cx + s.x * k / 2, cy + s.y * k / 2])


static var _styles := {}


## 픽셀 테두리 판 (resource/ui_*.png, 9-slice). tint를 곱해서 색을 입힌다.
func frame(name: String, r: Array, tint := Color.WHITE) -> void:
	var key := name + tint.to_html()
	if not _styles.has(key):
		var sb := StyleBoxTexture.new()
		sb.texture = DB.tex(name)
		sb.set_texture_margin_all(12)
		sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		sb.modulate_color = tint
		_styles[key] = sb
	m.draw_style_box(_styles[key], _rect(r))
	if AUDIT:
		frames.append([r[0], r[1], r[2], r[3], name, texts.size() + frames.size()])


func panel(r: Array, hot := false) -> void:
	frame("ui_panel_pink" if hot else "ui_panel", r)


## 두께 있는 버튼: 글자는 윗면 가운데
func button(r: Array, label: String, c := CYAN, size := 22) -> void:
	var q := press_frame(r, c)
	text_c(q, clip(label, r[2] - r[0] - 16, size), size, Color.WHITE)   # 버튼 폭 안에서만 (영어는 길어서)


## 버튼 몸통: 아래 그림자 · 위 하이라이트(입체), 마우스를 올리면 밝게, 누르는 동안 그림자 쪽으로 쑥 들어감. 눌린 자리(글자 위치)를 돌려줌
func press_frame(r: Array, c: Color) -> Array:
	var hot := inside(m.mouse.x, m.mouse.y, r)
	var down: bool = hot and m.held_down
	var d := -3.0 if down else 0.0
	if not down:
		box([r[0] + 3, r[1] - 4, r[2] + 3, r[3] - 4], Color(0, 0, 0, 0.45))   # 바닥 그림자
	var q := [r[0], r[1] + d, r[2], r[3] + d]
	frame("ui_button", q, c.darkened(0.15) if down else c.lightened(0.12) if hot else c)
	box([q[0] + 8, q[3] - 9, q[2] - 8, q[3] - 6], Color(1, 1, 1, 0.10 if down else 0.22))   # 윗면 빛
	if hot and not down:
		outline(grow(q, 1), Color(1, 1, 1, 0.35), 1)
	return q


func text_w(s: String, size: int) -> float:
	s = I18n.t(s)
	return m.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, max(size, MIN_TEXT)).x


## 너비에 맞게 단어 단위로 줄바꿈 (한 단어가 너무 길면 글자 단위로)
func wrap_text(s: String, width: float, size := 22) -> Array:
	s = I18n.t(s)
	var lines := [""]
	for w in s.split(" "):
		var t: String = (lines[-1] + " " + w).strip_edges()
		if text_w(t, size) <= width or lines[-1] == "":
			lines[-1] = t
		else:
			lines.append(w)
	var out := []
	for line: String in lines:
		var l := line
		while text_w(l, size) > width and l.length() > 1:
			var n: int = l.length()
			while n > 1 and text_w(l.left(n), size) > width:
				n -= 1
			out.append(l.left(n))
			l = l.substr(n)
		out.append(l)
	return out


## 사각형 가운데에 (버튼 윗면 기준으로 살짝 위)
func text_c(r: Array, s: String, size := 22, c := INK) -> void:
	text((r[0] + r[2]) / 2.0 - text_w(s, size) / 2.0, (r[1] + r[3]) / 2.0 + 2, s, size, c)


func line(a: Vector2, b: Vector2, c: Color, w := 2.0) -> void:
	m.draw_line(Vector2(a.x, H - a.y), Vector2(b.x, H - b.y), c, w)


func polyline(pts: Array, c: Color, w := 4.0) -> void:
	m.draw_polyline(PackedVector2Array(pts.map(func(p): return Vector2(p.x, H - p.y))), c, w)


func poly(pts: Array, c: Color) -> void:   # 채운 다각형 (게임 좌표)
	m.draw_colored_polygon(PackedVector2Array(pts.map(func(p): return Vector2(p.x, H - p.y))), c)


func circle(x: float, y: float, radius: float, c: Color) -> void:
	m.draw_circle(Vector2(x, H - y), radius, c)


# ---------- 성능 그래프 ----------
const A0 := PI * 0.75   # 계기판: 왼쪽 아래(0) → 위 → 오른쪽 아래(1)
const A1 := PI * 2.25


func arc(cx: float, cy: float, rad: float, f0: float, f1: float, c: Color, w := 20.0) -> void:
	if f1 > f0:
		m.draw_arc(Vector2(cx, H - cy), rad, A0 + f0 * (A1 - A0), A0 + f1 * (A1 - A0), 48, c, w)


func at_angle(cx: float, cy: float, rad: float, f: float) -> Vector2:
	var a: float = A0 + f * (A1 - A0)
	return Vector2(cx + cos(a) * rad, cy - sin(a) * rad)   # 화면 각도 → 게임 좌표(y 위)


## 속도계: frac = 바늘 위치(0~1), tf = 목표 위치, good_high = 클수록 좋은지
func gauge(cx: float, cy: float, rad: float, frac: float, tf: float, good_high: bool, big: String, unit: String, target_label: String) -> void:
	arc(cx, cy, rad, 0, 1, Color8(30, 22, 60), 30)
	var bad := Color(PINK, 0.75)
	var good := Color(GREEN, 0.75)
	arc(cx, cy, rad, 0, tf, bad if good_high else good, 22)
	arc(cx, cy, rad, tf, 1, good if good_high else bad, 22)
	for i in 11:
		line(at_angle(cx, cy, rad - 22, i / 10.0), at_angle(cx, cy, rad - 12, i / 10.0), DIM, 2)
	line(at_angle(cx, cy, rad - 26, tf), at_angle(cx, cy, rad + 24, tf), GOLD, 5)
	var tp := at_angle(cx, cy, rad + 40, tf)
	text(tp.x - text_w(target_label, 22) / 2.0, tp.y, target_label, 22, GOLD)
	line(Vector2(cx, cy), at_angle(cx, cy, rad - 18, clampf(frac, 0, 1)), Color.WHITE, 6)
	circle(cx, cy, 12, Color.WHITE)
	var bw: float = text_w(big, 44) + 20
	box([cx - bw / 2.0, cy - 76, cx + bw / 2.0, cy - 24], PANEL)   # 바늘이 숫자를 가리지 않게
	text(cx - text_w(big, 44) / 2.0, cy - 50, big, 44, Color.WHITE)
	text(cx - text_w(unit, 22) / 2.0, cy - 88, unit, 22, QUIET)


## 온도계: 0~110°C, 위험(빨강) 85 이상
func thermo(x: float, y0: float, h: float, temp: float, label: String, col := CYAN) -> void:
	var c: Color = PINK if temp >= 85 else GOLD if temp >= 70 else col
	box([x - 10, y0, x + 10, y0 + h], Color8(30, 22, 60))
	box([x - 6, y0 + 4, x + 6, y0 + 4 + (h - 8) * clampf(temp / 110.0, 0, 1)], c)
	circle(x, y0, 16, c)
	text(x - text_w(label, 22) / 2.0, y0 - 34, label, 22, INK)   # 이름: 아래 (세 칸 같은 높이)
	var v := "%d°C" % temp
	text(x - text_w(v, 22) / 2.0, y0 + h + 22, v, 22, PINK if temp >= 85 else INK)   # 값: 위 가운데


# ---------- 모니터 속 앱: 손님 용도대로 돌아감 (게임은 계산된 FPS만큼 부드럽거나 끊김) ----------
func draw_app(s: Array, r: Dictionary, t: float, show_fps := true) -> void:
	var sw: float = s[2] - s[0]
	var sh: float = s[3] - s[1]
	box(s, Color8(10, 8, 24))
	match r.get("kind", "office"):
		"game":
			draw_game(s, r, t, show_fps)
		"render", "code":
			var dur: float = r["value"] * (0.45 if r["kind"] == "render" else 0.06)   # 1분 = 0.45초, 1초 = 0.06초로 압축
			var p: float = clampf(t / maxf(dur, 0.1), 0.0, 1.0)
			if r["kind"] == "render":
				for i in 4:   # 렌더 중인 영상 미리보기 칸
					var fx: float = s[0] + 10 + i * (sw - 20) / 4.0
					box([fx, s[3] - sh * 0.55, fx + (sw - 20) / 4.0 - 8, s[3] - 10], [Color8(60, 40, 120), Color8(46, 120, 130), Color8(120, 40, 90), Color8(90, 70, 30)][i] if p * 4 > i else Color8(30, 22, 60))
			else:
				for i in int(p * 8):   # 빌드 터미널 줄
					box([s[0] + 10, s[3] - 14 - i * sh * 0.07, s[0] + 10 + sw * (0.3 + 0.08 * (i % 4)), s[3] - 9 - i * sh * 0.07], GREEN if i % 3 else CYAN)
			box([s[0] + 10, s[1] + 10, s[2] - 10, s[1] + 26], Color8(30, 22, 60))   # 진행 막대
			box([s[0] + 12, s[1] + 12, s[0] + 12 + (sw - 24) * p, s[1] + 24], GREEN if p >= 1.0 else GOLD)
			if show_fps and sh > 120:
				var lbl := ("완료! " if p >= 1.0 else "%d%%  " % roundi(p * 100)) + Bench.value_text(r)
				text(s[0] + 12, s[1] + 46, lbl, 22, GREEN if p >= 1.0 and r["ok"] else INK)
		_:
			for i in 4:   # 화상회의 4명: 웹캠 2 (대각선) + 카메라 끈 2 (이니셜 동그라미 · 이름표) — 실제 회의 화면처럼
				var tx: float = s[0] + 6 + (i % 2) * (sw - 12) / 2.0
				var ty: float = s[1] + 6 + (i / 2) * (sh - 12) / 2.0
				var tw: float = (sw - 12) / 2.0 - 4
				var tht: float = (sh - 12) / 2.0 - 4
				var talk: bool = int(t / 3.0) % 2 == (0 if i == 0 else 1) and i in [0, 3]   # 말하는 사람: 초록 테두리가 번갈아
				if i in [0, 3]:
					var tex := DB.tex("pixellab/cam_meet%d" % (1 if i == 0 else 2))
					var ts := tex.get_size()
					var k: float = max(tw / ts.x, tht / ts.y)   # 칸을 꽉 채우고 넘치는 쪽은 가운데만
					var src := Rect2((ts.x - tw / k) / 2.0, (ts.y - tht / k) / 2.0, tw / k, tht / k)
					m.draw_texture_rect_region(tex, Rect2(tx, H - ty - tht, tw, tht), src)
				else:
					box([tx, ty, tx + tw, ty + tht], Color8(36, 36, 44))
					var cr: float = minf(tw, tht) * 0.22
					circle(tx + tw / 2.0, ty + tht * 0.55, cr, [Color8(120, 90, 200), Color8(60, 140, 130)][i - 1])
					if cr >= 16:
						text_c([tx, ty + tht * 0.55 - cr, tx + tw, ty + tht * 0.55 + cr], ["김", "박"][i - 1], 22, Color8(240, 240, 250))
				if talk:
					outline([tx, ty, tx + tw, ty + tht], GREEN, 3)
				if tht > 70:   # 이름표 + 마이크 (끈 사람은 빨간 마이크)
					var nm: String = ["이 팀장", "김 대리", "박 주임", "최 사원"][i]
					var mute: bool = i in [1, 2]
					box([tx + 4, ty + 4, tx + 30 + text_w(nm, 22), ty + 30], Color(0, 0, 0, 0.55))
					circle(tx + 16, ty + 17, 6, PINK if mute else GREEN)
					text(tx + 26, ty + 9, nm, 22, Color8(240, 240, 250))


## 확대 팝업 배경: 조립 화면의 진짜 그 자리(world)로 카메라가 다가간 모습. world가 화면 at에 오게 k배
func zoom_under(world: Vector2, k: float, at := Vector2(640, 360), focus := Vector2(260, 220)) -> void:
	m.draw_set_transform(Vector2(at.x, H - at.y) - Vector2(world.x, H - world.y) * k, 0, Vector2(k, k))
	var nt := texts.size()
	m.modes["build"].draw_scene()
	m.draw_set_transform(Vector2.ZERO)
	if AUDIT:   # 검사: 크게 확대해 깐 조립 화면 글자는 좌표가 달라서 셈에서 뺌
		texts.resize(nt)
		frames.append([0, 0, 1280, H, "zoom", texts.size() + frames.size()])
	var f := [at.x - focus.x, at.y - focus.y, at.x + focus.x, at.y + focus.y]   # 다룰 곳만 밝게, 둘레는 어둡게
	var d := Color(0.02, 0.02, 0.06, 0.72)
	box([0, 0, 1280, f[1]], d)
	box([0, f[3], 1280, H], d)
	box([0, f[1], f[0], f[3]], d)
	box([f[2], f[1], 1280, f[3]], d)
	box([0, 560, 1280, H], Color(0.04, 0.03, 0.1, 0.82))   # 제목 · 설명 자리


func dim() -> void:
	box([0, 0, 1280, H], Color(0.04, 0.02, 0.09, 0.65))
	if AUDIT:   # 검사: 어둡게 깐 뒤 화면 글자는 팝업과 겹쳐도 셈에서 뺌
		frames.append([0, 0, 1280, H, "dim", texts.size() + frames.size()])


func icon_of(id: String) -> String:
	if DB.ITEMS.has(id):
		return id   # 소품은 put · fit이 DB.skin으로 책상 배치와 같은 그림을 씀
	if DB.px(id) != "":
		return DB.px(id)
	if DB.PARTS[id]["type"] == "CASE":
		return DB.look(id)
	return "part_" + DB.PARTS[id]["type"]


# ---------- 주문 작업 화면 공통: 상단 바 + 탭 ----------
func tab_rect(i: int) -> Array:
	if i == STORAGE:
		return [1044, 648, 1136, 714]   # 창고: 일시정지 · 소리 옆 보조 버튼
	var x := 452 + i * 140
	return [x, 648, x + 120, 714]


## 지금 의뢰의 작업 단계 (창고 빼고 · PC 조립만 하는 의뢰엔 책상 · 배선이 없음)
func tabs_now() -> Array:
	var steps := TABS.slice(0, STORAGE)
	if Game.mine or Game.order_index >= Game.todays_requests().size() or Rules.kind_of(Game.request()) not in ["pc", "upgrade"]:
		return steps
	return steps.filter(func(t): return t[0] != "desk")


func tab_at(x: float, y: float) -> String:
	if inside(x, y, tab_rect(STORAGE)):
		return "storage"
	var tb := tabs_now()
	for i in tb.size():
		if inside(x, y, tab_rect(i)):
			return tb[i][0]
	return ""


func top_bar(current: String) -> void:
	var req := Game.request()
	frame("ui_panel", [-12, BAR, 1292, H + 12])
	var room: float = tab_rect(0)[0] - 30   # 왼쪽 글자는 탭 앞까지만 (영어는 길어서)
	text(16, H - 24, clip("%d일차 · %s" % [Game.day, req["customer"]], room - 28) + " ▾", 22, CYAN)   # 누르면 의뢰 메모   # 손님이 한 말은 ll(일시정지)에서 다시 봄
	var left := Game.money_left()
	var budget_s := "남는 돈으로 꾸미기" if Game.mine else ("공임 %d만 + 부품값" % Game.repair_fee(req) if req.has("repair") else "손님 예산 %d/%d만" % [left, req["budget"]])
	budget_s = clip(budget_s, room - 110)   # 손님 돈이 먼저, 가게 돈은 남는 자리에
	text(16, H - 56, budget_s, 22, INK if left >= 0 else PINK)   # 손님 돈 (이번 주문)
	var mx := 40.0 + text_w(budget_s, 22)   # 가게 돈 (모아서 해금에 씀): 금화 + 금색
	circle(mx, H - 56, 9, GOLD)
	circle(mx, H - 56, 5, Color8(200, 150, 40))
	var shop_s := "가게 %d만" % Game.money
	if text_w(shop_s, 22) > room - mx - 16:   # 자리가 모자라면 금화 옆 돈만 (영어)
		shop_s = "%d만" % Game.money
	text(mx + 16, H - 56, clip(shop_s, room - mx - 16), 22, GOLD)
	var tb := tabs_now()
	var at: int = tb.map(func(t): return t[0]).find(current)
	for i in tb.size():   # 작업 단계: 번호 + 화살표로 순서, 지금 단계만 분홍
		var r := tab_rect(i)
		var on := i == at
		if i > 0:   # 앞 단계와 잇는 화살표
			var ax: float = r[0] - 12.0
			poly([Vector2(ax - 5, 690), Vector2(ax + 5, 681), Vector2(ax - 5, 672)], CYAN if i <= at else DIM)
		var q := press_frame(r, PINK if on else (Color8(60, 48, 110) if i > at else Color8(80, 66, 140)))
		text_c(q, "%d %s" % [i + 1, tb[i][1]], 22, Color.WHITE if on else (INK if i < at else QUIET))
	box([1028, 656, 1030, 706], DIM)   # 구분선: 여기부터 보조 버튼
	var sr := tab_rect(STORAGE)
	frame("ui_button", sr, Color8(80, 66, 140))   # 일시정지 · 소리와 같은 모양
	text_c(sr, TABS[STORAGE][1], 22, GOLD)


## 탭을 눌렀으면 그 화면으로 가고 true
func tabs(x: float, y: float) -> bool:
	var tab := tab_at(x, y)
	if tab == "storage":
		sfx("click")
		m.push("storage")
	elif tab != "":
		sfx("click")
		m.go(tab)
	return tab != ""


func grid() -> void:
	box([0, 0, 1280, H], BG)


## 딱지: 어두운 바탕 + 색 테두리 + 색 글씨 (진한 색 채우기 위 검은 글씨는 뭉개져 보여서)
func chip(x: float, y: float, s: String, c: Color) -> void:
	var r := [x, y - 18, x + text_w(s, 22) + 24, y + 18]
	box(r, Color(0.08, 0.06, 0.16, 0.9))
	outline(r, c, 2.0)
	text(x + 12, y, s, 22, c)


## 칸에 안 들어가는 이름은 끝을 '…'로 (겹치지 않게) → 마우스를 올리면 hover_tip()으로 전체 이름
func clip(s: String, w: float, size := 22) -> String:
	s = I18n.t(s)
	if text_w(s, size) <= w:
		return s
	while s.length() > 1 and text_w(s + "…", size) > w:
		s = s.left(s.length() - 1)
	return s.strip_edges() + "…"


## 아래 띠(버튼 옆) 알림: 폭 w 안에서 한 줄, 길면 두 줄 (y = 띠 세로 가운데)
func strip_note(x: float, y: float, s: String, w: float, c := PINK) -> void:
	var lines := wrap_text(s, w)
	if lines.size() == 1:
		text(x, y, lines[0], 22, c)
		return
	text(x, y + 13, lines[0], 22, c)
	text(x, y - 13, clip(" ".join(lines.slice(1)), w), 22, c)


## 말풍선: (x, y) 오른쪽에 전체 글자
func hover_tip(x: float, y: float, s: String) -> void:
	var w := text_w(s, 22) + 20
	box([x, y - 18, x + w, y + 18], Color(0.05, 0.03, 0.12, 0.95))
	outline([x, y - 18, x + w, y + 18], CYAN, 2)
	text(x + 10, y, s, 22, INK)


## ---------- 손님 게임 화면 (장르마다 다르게 · 사양이 모자라면 실제로 끊김) ----------
## 화면이 바뀌는 횟수 = 실제 FPS 느낌: 목표 이상이면 부드럽게, 모자랄수록 뚝뚝. 1% 최저가 낮으면 주기적으로 멈칫.
func game_clock(r: Dictionary, t: float) -> Array:   # [보이는 시각, 지금 멈칫 중인지]
	var ratio: float = r["value"] / maxf(r["target"], 1.0)
	var vis: float = 60.0 if ratio >= 1.0 else clampf(60.0 * ratio * ratio, 5.0, 50.0)
	var period := 1.7
	var stall := 0.0
	if r.get("ram_low", false):
		stall = 0.45
		period = 2.2
	elif r.get("low1", 9999) < r["target"] * 0.6:
		stall = lerpf(0.12, 0.35, 1.0 - clampf(r.get("low1", 0) / (r["target"] * 0.6), 0.0, 1.0))
	var ph := fmod(t, period)
	var hitch := stall > 0 and ph < stall
	var base := t - ph if hitch else t
	return [floor(base * vis) / vis, hitch]


func draw_game(s: Array, r: Dictionary, t: float, show_fps: bool) -> void:
	var gc := game_clock(r, t)
	var tt: float = gc[0]
	match r.get("genre", "fps"):
		"aos": game_aos(s, tt)
		"open": game_open(s, tt, r.get("vram_short", false))
		_: game_fps(s, tt)
	if r.get("stream", false):   # 방송 겸용: LIVE 표시 + 채팅
		box([s[0] + 8, s[3] - 30, s[0] + 74, s[3] - 8], Color8(220, 40, 60))
		text(s[0] + 14, s[3] - 19, "LIVE", 22, Color.WHITE)
		for k in 3:
			box([s[2] - 120, s[1] + 40 + k * 18, s[2] - 30 + (k * 23) % 40, s[1] + 50 + k * 18], Color(1, 1, 1, 0.35))
	if gc[1]:   # 멈칫한 순간: 화면이 살짝 찢어짐
		box([s[0], s[1] + (s[3] - s[1]) * 0.45, s[2], s[1] + (s[3] - s[1]) * 0.47], Color(1, 1, 1, 0.25))
	if show_fps:   # 오른쪽 위 FPS 표시 (멈칫하면 1% 최저로 뚝)
		var now: float = r.get("low1", r["value"] * 0.5) if gc[1] else r["value"] * (1.0 + 0.04 * sin(t * 7.0))
		var lbl := "%d FPS" % roundi(now)
		box([s[2] - text_w(lbl, 22) - 16, s[3] - 34, s[2] - 4, s[3] - 4], Color(0, 0, 0, 0.6))
		text(s[2] - text_w(lbl, 22) - 10, s[3] - 19, lbl, 22, GREEN if now >= r["target"] else GOLD if now >= r["target"] * 0.6 else PINK)


## 게임 장면 그림을 화면에 꽉 채우고 살짝 확대 · 이동해서 움직이는 느낌 (z = 확대, pan = 그림 폭 대비 가로 이동)
func scene(name: String, s: Array, z: float, pan := 0.0) -> void:
	var tex := DB.tex(DB.skin(name))
	var ts := tex.get_size()
	var sw: float = s[2] - s[0]
	var sh: float = s[3] - s[1]
	var w: float = minf(ts.x, ts.y * sw / sh) / z
	var h: float = w * sh / sw
	var x: float = clampf((ts.x - w) / 2.0 + pan * ts.x, 0.0, ts.x - w)
	m.draw_texture_rect_region(tex, _rect(s), Rect2(x, (ts.y - h) / 2.0, w, h))


## FPS: 복도 그림이 앞으로 다가오듯 · 조준점 · 가끔 총구 섬광
func game_fps(s: Array, tt: float) -> void:
	scene("game_fps", s, 1.05 + 0.04 * sin(tt * 0.7), 0.01 * sin(tt * 1.3))
	var c := Vector2((s[0] + s[2]) / 2.0, s[1] + (s[3] - s[1]) * 0.55)
	line(c + Vector2(-10, 0), c + Vector2(10, 0), Color.WHITE, 2)   # 조준점
	line(c + Vector2(0, -10), c + Vector2(0, 10), Color.WHITE, 2)
	if fmod(tt, 0.9) < 0.08:   # 총구 섬광
		circle(s[2] - (s[2] - s[0]) * 0.22, s[1] + (s[3] - s[1]) * 0.32, 10, GOLD)


## AOS: 위에서 본 맵 그림이 천천히 흘러감 · 내 영웅 스킬 원
func game_aos(s: Array, tt: float) -> void:
	scene("game_aos", s, 1.2, 0.06 * sin(tt * 0.4))
	if fmod(tt, 1.4) < 0.4:
		var rr := fmod(tt, 1.4) / 0.4
		var h := Vector2((s[0] + s[2]) / 2.0, (s[1] + s[3]) / 2.0)
		m.draw_arc(Vector2(h.x, H - h.y), 10 + rr * 30, 0, TAU, 24, Color(0.4, 0.9, 1.0, 1.0 - rr), 3)


## 오픈월드: 길을 따라 걸어 들어가듯 천천히 확대. 그래픽 메모리가 모자라면 먼 나무 자리에 회색 덩어리가 늦게 뜸
func game_open(s: Array, tt: float, pop: bool) -> void:
	scene("game_open", s, 1.0 + 0.15 * fposmod(tt * 0.12, 1.0))
	if pop:
		var sw: float = s[2] - s[0]
		var sh: float = s[3] - s[1]
		for k in 4:
			if fposmod(tt * 0.7 + k * 0.3, 1.0) < 0.6:
				var x: float = s[0] + sw * [0.18, 0.36, 0.64, 0.84][k]
				box([x - sw * 0.04, s[1] + sh * 0.35, x + sw * 0.04, s[1] + sh * 0.6], Color8(120, 120, 130))
