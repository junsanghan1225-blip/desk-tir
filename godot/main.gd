class_name Main
extends Control
## 화면(모드) 스택 · 입력 분배 · 자동 저장. 각 화면은 godot/*.gd 의 Mode.
## 터치는 마우스로 들어온다 (Godot 기본: 터치 → 마우스 에뮬레이션). 더블탭 = 우클릭(빼기).

const H := 720
const SCREENS := {"title": "Title", "news": "News", "request": "Request", "result": "Result", "day_end": "DayEnd", "product": "Product", "receipt": "Receipt", "boot": "Boot", "pause": "Pause", "album": "Album", "bench": "BenchView", "trial": "Trial", "dex": "Dex", "ending": "Ending", "call": "Call", "uncle": "Uncle", "peddler": "Peddler", "showdown": "Showdown", "burn": "Burn", "paste": "Paste", "bios": "Bios", "power": "Power", "dust": "Dust", "slot": "Slot", "orient": "Orient", "fanplug": "FanPlug", "vesa": "Vesa", "fpanel": "FPanel", "handover": "Handover"}
const SAVED := ["news", "request", "shop", "desk", "build", "wire", "result", "day_end"]

var font: Font = load("res://resource/font.ttf")
var modes := {}
var stack: Array = []
var mouse := Vector2.ZERO   # 게임 좌표 (y 위쪽)
var held_down := false     # 왼쪽 버튼(손가락)을 누르고 있는지 → 버튼이 눌려 들어간 모습
const BTN_MUTE := [1212, 648, 1274, 714]   # 위쪽 바 오른쪽 끝 (폰엔 M · ESC 키가 없어서)
const BTN_PAUSE := [1144, 648, 1206, 714]
const PHOTOS := "user://photos"
var muted := false
var players: Array[AudioStreamPlayer] = []
var sounds := {}
var bgm := AudioStreamPlayer.new()


func _ready() -> void:
	I18n.init()
	var screens = load("res://godot/screens.gd")
	for n in SCREENS:
		modes[n] = screens.get(SCREENS[n]).new()
	for n in ["shop", "desk", "build", "wire", "diag", "storage", "arcade"]:
		modes[n] = load("res://godot/%s.gd" % n).new()
	for n in modes:
		modes[n].m = self
	for i in 6:   # 효과음이 겹쳐도 끊기지 않게
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	add_child(bgm)
	bgm.stream = load("res://resource/sfx/bgm.wav")
	bgm.volume_db = -9.0
	bgm.finished.connect(bgm.play)   # 반복
	bgm.play()
	go("title")


## 효과음 (resource/sfx/<이름>.wav). 파일이 없으면 조용히 넘어간다.
func sfx(n: String) -> void:
	if muted:
		return
	if not sounds.has(n):
		sounds[n] = load("res://resource/sfx/%s.wav" % n) if ResourceLoader.exists("res://resource/sfx/%s.wav" % n) else null
	if sounds[n] == null:
		return
	var free := players.filter(func(p): return not p.playing)
	var p: AudioStreamPlayer = free[0] if not free.is_empty() else players[0]
	p.stream = sounds[n]
	p.volume_db = -3.0
	p.play()


## 뒤로 가기 (ESC · 안드로이드 뒤로 버튼): 겹친 화면 닫기 → 일시정지 → 타이틀에선 종료
func back() -> void:
	if stack.size() > 1:
		pop()
	elif top() == modes["title"]:
		get_tree().quit()
	else:
		push("pause")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()


## 지금 책상(정면 뷰, top이면 탑뷰)을 사진으로 저장. 화면이 없는 테스트 환경에선 건너뜀.
func photo(name: String, top := false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var desk = modes["desk"]
	var keep: Array = stack
	var view: bool = desk.top_view
	stack = [desk]
	desk.top_view = top
	desk.held = ""
	desk.selected = null
	desk.capturing = true
	queue_redraw()
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(PHOTOS)
	var rr := get_viewport().get_final_transform() * Rect2(270, 70, 1010, 590)   # 방 부분만 (버튼 · 재고 빼고). 창 크기 · 여백 반영
	img = img.get_region(Rect2i(rr).intersection(Rect2i(Vector2i.ZERO, img.get_size())))
	img.resize(1010, 590)
	img.save_png("%s/%s.png" % [PHOTOS, name])
	desk.capturing = false
	desk.top_view = view
	stack = keep


## 납품하기 버튼: 손님 주문이면 납품, 내 책상 꾸미는 중이면 저장하고 창고로
func done() -> void:
	if Game.mine:
		Game.exit_mine()
		go("day_end")
		push("storage")
	else:
		deliver()


## 납품: 책상 사진을 찍고 결과 화면으로
func deliver() -> void:
	var b = modes["build"]
	b.prune_seat()
	if not b.seat.is_empty():   # 덜 꽂힌 부품 · 선이 있으면 납품 전에 조립 화면으로
		b.toast = "덜 꽂힌 곳을 눌러 끝까지 (딸깍)"
		go("build")
		return
	var dk = modes["desk"]
	if not Game.pc.has("CASE"):   # 노트북은 뒷면이 없어 알아서 연결
		Game.cables = Rules.auto_plug(Game.cables, Game.placed, Game.computer())
	elif dk.unplugged() > 0 and dk.warned != Game.day * 100 + Game.order_index:   # 안 꽂은 선: 한 번만 알려 주고, 또 누르면 그대로 납품(감점)
		dk.warned = Game.day * 100 + Game.order_index
		go("desk")
		dk.back = true
		dk.toast = "안 꽂은 선 %d개! 그래도 납품하려면 한 번 더 누르기 (감점)" % dk.unplugged()
		sfx("error")
		return
	await photo("day%d_%d" % [Game.day, Game.order_index + 1])
	if Rules.kind_of(Game.request()) == "full":   # 손님에게 보여 줄 탑뷰도 (앨범엔 정면만)
		await photo("_top", true)
	sfx("photo")
	go("burn" if modes["burn"].can_run() and not (Game.day == 1 and Game.order_index < 2) else "handover")   # 켜지지도 않는 PC는 번인 없이 바로 손님 앞으로 · 번인은 첫날 셋째 손님부터 (새 조작은 손님마다 하나씩)


func toggle_mute() -> void:
	muted = not muted
	bgm.stream_paused = muted


func top() -> Mode:
	return stack[-1]


## 화면 바꾸기 (자동 저장)
func go(n: String) -> void:
	stack = [modes[n]]
	top().enter()
	if n in ["desk", "build", "wire"] and Game.call_due():   # 돌발: 손님 전화
		push("call")
	if n in SAVED:
		Game.save(n)


## 겹쳐 띄우기 (상품 상세 · 영수증)
func push(n: String) -> void:
	stack.append(modes[n])
	modes[n].enter()


func pop() -> void:
	stack.pop_back()


## 화면 흔들림 (딸깍 · 켜졌다 같은 손맛 순간)
var shake_end := 0
var shake_px := 0.0


func shake(px := 4.0, ms := 150) -> void:
	shake_px = px
	shake_end = Time.get_ticks_msec() + ms
	Input.vibrate_handheld(int(px * 10))   # 휴대폰 진동: 흔들림 세기만큼 (딸깍 15~30ms · 켜졌다 80ms). PC에선 아무 일 없음


func _process(delta: float) -> void:
	if Game.repairing() and stack[0] == modes["build"]:   # 수리 중 연기는 작업대에 있을 때만 짙어짐
		Game.pc.smoke_tick(delta)
	position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake_px if Time.get_ticks_msec() < shake_end else Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	Mode.texts.clear()
	Mode.frames.clear()
	var base := stack.size() - 1
	while base > 0 and stack[base].overlay:
		base -= 1
	for i in range(base, stack.size()):
		stack[i].draw()
	var t: Mode = stack[-1]
	if stack[0] != modes["title"] and stack[0] != modes["album"] and not modes["desk"].capturing:
		t.frame("ui_button", BTN_PAUSE, Color8(80, 66, 140))
		t.text_c(BTN_PAUSE, "ll", 22, Mode.INK)
	if modes["desk"].capturing:
		return
	t.frame("ui_button", BTN_MUTE, Color8(80, 66, 140))
	t.text_c(BTN_MUTE, "♪" if not muted else "×", 22, Mode.CYAN if not muted else Mode.PINK)


func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_M:
		toggle_mute()
	elif ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		back()
	elif ev is InputEventKey and ev.pressed and ev.keycode == KEY_P and top() == modes["desk"]:
		modes["desk"].take_photo()
	if ev is InputEventMouse:
		var p: Vector2 = make_input_local(ev).position
		mouse = Vector2(p.x, H - p.y)
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			held_down = ev.pressed
		if ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if top().has_method("wheel"):
				top().wheel(mouse.x, mouse.y, -1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
			return
		if ev.pressed and Rules.inside(mouse.x, mouse.y, BTN_MUTE):
			toggle_mute()
		elif ev.pressed and stack.size() == 1 and top() in [modes["shop"], modes["desk"], modes["build"], modes["wire"]] and Rules.inside(mouse.x, mouse.y, [0, 648, 440, 720]):
			sfx("click")   # 왼쪽 위 손님 이름을 누르면 의뢰 메모
			push("pause")
		elif ev.pressed and Rules.inside(mouse.x, mouse.y, BTN_PAUSE) and stack.size() == 1 and top() != modes["title"] and top() != modes["album"]:
			sfx("click")
			push("pause")
		elif ev.pressed and ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			top().down(mouse.x, mouse.y, ev.button_index == MOUSE_BUTTON_RIGHT or ev.double_click)
		elif not ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			top().up(mouse.x, mouse.y)
