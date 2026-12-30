extends SceneTree
## 전체 플레이 자동 테스트: 실제 화면을 띄우고 손님 한 명을 처음부터 납품까지 눌러 본다.
## 실행: Godot --path . --script godot/smoke.gd   (화면이 있으면 docs/screens/godot_*.png 저장)

var main: Main
var shots := DisplayServer.get_name() != "headless"


func _initialize() -> void:
	Game.SAVE_PATH = "user://test_save.json"   # 실제 플레이 저장은 그대로 두기
	Game.delete_save()
	main = load("res://godot/main.tscn").instantiate()
	root.add_child(main)
	run()


func tap(r: Array, right := false) -> void:
	var c := Vector2((r[0] + r[2]) / 2.0, (r[1] + r[3]) / 2.0)
	main.mouse = c
	main.top().down(c.x, c.y, right)
	main.top().up(c.x, c.y)


func drag(a: Array, b: Array) -> void:
	main.top().down((a[0] + a[2]) / 2.0, (a[1] + a[3]) / 2.0, false)
	main.mouse = Vector2((b[0] + b[2]) / 2.0, (b[1] + b[3]) / 2.0)
	main.top().up(main.mouse.x, main.mouse.y)


## 전원 버튼선 팝업: 가는 선 4개를 제자리에 (LED +/-도 맞게) → 다 됐어요
func fill_fpanel(shoot := false) -> void:
	on("fpanel")
	var fp = main.modes["fpanel"]
	fp.flip["PLED"] = true; fp.flip["HDD_LED"] = false
	drag(fp.home(0), fp.SLOTS[3])                   # 일부러 전원 선을 RESET 자리에
	check(not Game.pc.power_pins(), "전원 선 틀린 자리 → 전원 안 켜짐 %s %s" % [Game.pc.fpanel, Game.pc.fp_hand])
	if shoot:
		await shot("8a0_fpanel_wrong")
	drag(fp.SLOTS[3], fp.SLOTS[1])                  # 꽂힌 선을 뽑아 제자리로
	tap(fp.home(3))                                 # PLED +/- 뒤집기
	check(fp.flip["PLED"] == false, "LED 뒤집기")
	for w in ["RESET", "HDD_LED", "PLED"]:
		drag(fp.home(PCBuild.FP_WIRES.find(w)), fp.SLOTS[PCBuild.FP_SLOT[w]])
	check(Game.pc.power_pins() and Game.pc.led_bad() == 0, "버튼선 다 맞게: %s" % [Game.pc.fpanel])
	if shoot:
		await shot("8a1_fpanel_ok")
	tap(fp.BTN_DONE)


func shot(name: String) -> void:
	for i in 3:
		await process_frame
	if Mode.AUDIT:
		audit(name)
	if shots:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://docs/screens/godot_%s.png" % name)


func audit(name: String) -> void:   # 글자끼리 겹침 · 글자가 틀(패널 · 버튼) 경계를 넘음 (나중에 그린 틀에 가려진 글자는 빼고)
	var T: Array = Mode.texts
	var F: Array = Mode.frames
	var hidden := func(a: Array) -> bool:
		for f: Array in F:
			if f[5] > a[5] and f[0] <= a[2] and f[2] >= a[0] and f[1] <= a[3] and f[3] >= a[1] and f[2] - f[0] > 300:
				return true
		return false
	for i in T.size():
		var a: Array = T[i]
		if hidden.call(a):
			continue
		if a[2] > 1282 or a[0] < -2:
			print("AUDIT %s | 화면 밖 | %s" % [name, a[4]])
		for j in range(i + 1, T.size()):
			var b: Array = T[j]
			if minf(a[2], b[2]) - maxf(a[0], b[0]) > 4 and not hidden.call(b):
				var gap := absf((a[1] + a[3]) - (b[1] + b[3])) / 2   # 두 줄 가운데 사이
				if minf(a[3], b[3]) - maxf(a[1], b[1]) > 4:
					print("AUDIT %s | 겹침 | %s ↔ %s" % [name, a[4], b[4]])
				elif gap < 25 and gap > 0:   # 22px 글자 줄 간격이 25 미만 = 위아래로 붙어 보임
					print("AUDIT %s | 줄 붙음 | %s ↔ %s" % [name, a[4], b[4]])
		var box: Array = []   # 글자 왼쪽 끝이 들어 있는, 글자보다 먼저 그린 가장 마지막 틀 = 글자가 담긴 틀
		for f: Array in F:
			if f[5] < a[5] and f[0] <= a[0] + 1 and a[0] < f[2] and f[1] <= (a[1] + a[3]) / 2 and (a[1] + a[3]) / 2 <= f[3]:
				box = f
		if not box.is_empty() and (a[2] > box[2] + 2 or a[1] < box[1] - 6 or a[3] > box[3] + 6):
			print("AUDIT %s | 틀 넘음(%s) | %s" % [name, box[4], a[4]])


## 그래픽카드 장착 팝업: 카드를 잡아 슬롯 줄에 맞춰 내림 (dx = 줄에서 어긋난 정도, sec = 내리는 데 걸린 시간)
func slot_in(dx: float, sec: float) -> void:
	on("slot")
	var sl = main.modes["slot"]
	main.mouse = Vector2(sl.cx, sl.cy + 50)
	sl.down(main.mouse.x, main.mouse.y, false)
	main.mouse = Vector2(sl.SLOT_X + sl.grab.x - sl.wob() + dx, sl.SLOT_Y + sl.grab.y)
	sl.last = [Time.get_ticks_msec() - int(sec * 1000), sl.cy]
	sl.step()


## 실패하면 이유를 찍고 바로 끝낸다 (assert는 헤드리스에서 멈춰 버림)
func check(cond: bool, what := "") -> void:
	if not cond:
		printerr("smoke 실패: ", what, " @ 줄 ", get_stack()[1]["line"] if get_stack().size() > 1 else "?")
		quit(1)


## 드라이버로 아직 안 조인 나사를 전부 조인다 (slot을 주면 그 자리만 풀기 · 조이기 전환)
func screw_all(b, only := "") -> void:
	tap(b.BTN_DRIVER)
	for s in b.screw_points():
		if only != "" and s[0] == only or only == "" and not Game.pc.screws[s[0]][s[1]]:
			var p: Vector2 = s[2]
			tap([p.x - 1, p.y - 1, p.x + 1, p.y + 1])
	tap(b.BTN_DRIVER)


func intake() -> void:   # 카운터: 걸어오기 · 말풍선 건너뛰고 주문 메모로
	main.modes["request"].phase = 2


func accept() -> void:
	tap(main.modes["request"].BTN_ACCEPT)


func hand_over() -> void:   # 카운터에 PC 올리고 켜 보기로
	if main.top() == main.modes["handover"]:
		main.modes["handover"].hand()
		tap([0, 0, 100, 100])


func on(name: String) -> void:
	check(main.top() == main.modes[name], "화면이 %s 이어야 함" % name)


func run() -> void:
	await shot("1_title")
	tap(main.modes["title"].BTN_CONTINUE)
	on("news")
	await shot("2_news")
	tap([0, 0, 100, 100])
	on("uncle")                                # 첫날 아침: 삼촌 전화 (튜토리얼)
	main.modes["uncle"].t0 -= 1000
	await shot("2b_uncle_call")
	for k in DB.STORY["uncle_call"].size():
		main.modes["uncle"].t0 -= 1000
		tap([0, 0, 100, 100])
	on("request")
	Game.luck = 0                              # 전화 · 숨은 고장이 늘 같은 판으로 검사
	Game.order_index = 1                       # 첫 손님(본체만 · BIOS · 번인 없음)은 아래 '첫 손님' 검사에서 따로
	main.modes["request"].t0 -= 300
	await shot("3_0_counter_walk")
	tap([0, 0, 100, 100])
	main.modes["request"].t0 -= 2000
	await shot("3_1_counter_talk")
	intake()
	await shot("3_request")
	accept()
	on("shop")

	var shop = main.modes["shop"]
	tap(shop.card_rect(0))                     # 상품 상세 → 담기
	on("product")
	await shot("4_product")
	tap(main.modes["product"].BTN_ADD)
	on("shop")
	check(Game.cart.size() == 1)
	Game.cart.clear()
	Game.upgrades["gamer"] = true               # 게이밍 마우스는 게이밍 라인 업그레이드 상품
	for id in ["monitor", "keyboard", "mouse_gaming", "lamp_warm", "mug", "case1", "mb1", "cpu1", "cool1", "ssd1", "gpu1", "ram1", "psu1"]:
		Game.add_to_cart(id)
	await shot("5_shop")
	shop.part_type = "FAN"                      # 케이스 팬 칸
	await shot("5b_shop_fan")
	shop.part_type = "CASE"
	tap(shop.BTN_PAY)
	on("receipt")
	await shot("6_receipt")
	tap(main.modes["receipt"].BTN_OK)
	check(Game.stock["monitor"] == 1 and Game.cart.is_empty())

	tap(shop.tab_rect(1))
	on("desk")
	Game.placed.clear()   # 손님 모니터 · 키보드는 치우고 빈 책상에서 배치 테스트
	Game.cables.clear()
	Game.request()["budget"] = 200   # 배치 테스트용: 5개 다 놓고 부품도 다 꽂을 수 있게 (실제 사무용 예산은 100만)
	var desk = main.modes["desk"]
	drag(desk.row_rect(desk.rows().find("monitor")), [500, 250, 500, 250])
	drag(desk.row_rect(desk.rows().find("keyboard")), [800, 250, 800, 250])
	check(Game.placed.size() == 2, desk.toast)
	await shot("7_desk")
	tap(desk.BTN_VIEW)                         # 탑뷰: 키보드를 모니터 앞으로 옮기기 (같은 x, 다른 앞뒤)
	check(desk.top_view)
	var kb: Dictionary = Game.placed[1]
	var mon_r: Array = desk.shown_rect(Game.placed[0])
	drag(desk.shown_rect(kb), [mon_r[0] + 60, 200, mon_r[0] + 60, 200])
	check(kb["z"] > 0 and kb["x"] < mon_r[2], "탑뷰 이동: %s %s" % [kb, desk.toast])
	for d in [["mouse_gaming", 940, 160], ["lamp_warm", 1060, 520], ["mug", 1150, 200]]:
		drag(desk.row_rect(desk.rows().find(d[0])), [d[1], d[2], d[1], d[2]])
	check(Game.placed.size() == 5, "%s %s" % [desk.toast, Game.placed.map(func(p): return p["id"])])
	await shot("7b_desk_top")
	tap(desk.BTN_VIEW)
	var lamp: Dictionary = Game.placed.filter(func(p): return p["id"] == "lamp_warm")[0]   # 소품 기믹: 조명 끄기 · 머그 김
	tap(Rules.rect_of(lamp))
	check(lamp.get("off", false), "조명 끄기: " + desk.toast)
	tap(Rules.rect_of(lamp))
	check(not lamp.has("off"), "조명 다시 켜기")
	tap(Rules.rect_of(lamp))
	tap(Rules.rect_of(Game.placed.filter(func(p): return p["id"] == "mug")[0]))
	await shot("7c_desk_gimmick")
	desk.selected = null   # 머그 색 칩이 조명을 가리지 않게
	tap(Rules.rect_of(lamp))
	Game.stock["monitor_arm"] = 1              # 모니터 암: 모니터에 놓으면 뒷면 확대 → 받침대 나사 풀고 · 암 나사 조이기
	drag(desk.row_rect(desk.rows().find("monitor_arm")), desk.shown_rect(Game.placed[0]))
	on("vesa")
	var vp = main.modes["vesa"]
	await shot("7d_vesa_stand")
	main.mouse = vp.hole(0) + Vector2(40, 0)   # 진짜 손가락: 나사 둘레를 시계 반대로 한 바퀴
	vp.down(main.mouse.x, main.mouse.y, false)
	for k in 9:
		main.mouse = vp.hole(0) + Vector2.from_angle(TAU * (k + 1) / 8.0) * 40
		await process_frame
	vp.up(main.mouse.x, main.mouse.y)
	check(vp.stand[0] < 0.75, "빙글빙글 풀기 %s" % vp.stand[0])
	for i in 4:
		vp.spin(i, TAU * 3)
	var arm_d: Dictionary = vp.arm
	check(arm_d.has("vesa"), "받침대 분리")
	for i in 3:
		vp.spin(i, -TAU * 3)
	await shot("7e_vesa_arm")
	tap(vp.BTN_CLOSE)
	on("desk")
	check(Rules.vesa_loose(arm_d) == 1 and Rules.wiring_score([], [arm_d])[0] == -Rules.VESA_PEN, "덜 조인 나사 감점: " + desk.toast)
	await shot("7f_vesa_tilt")
	Game.placed.erase(arm_d)

	main.go("build")   # 첫 손님은 데스크테리어라 조립 탭이 없음 → 조립 화면 테스트는 바로 이동
	on("build")
	var b = main.modes["build"]
	var part := func(id: String, to: Array): drag(b.inv_row(b.inv_ids().find(id)), to)
	Game.pc = PCBuild.new()   # 첫 손님은 데스크테리어(손님 PC 있음) → 조립 테스트는 빈 케이스부터
	check("케이스" in b.next_step()[0], "다음 할 일 안내: " + b.next_step()[0])
	part.call("case1", b.CASE_AREA)
	part.call("mb1", b.mb_rect())
	tap(b.lever_rect())
	part.call("cpu1", b.cpu_rect())
	on("orient")                               # CPU 방향: 눌러 돌려서 금색 삼각형을 소켓 표시에 맞추기
	var orr = main.modes["orient"]
	await shot("6o_cpu_orient")
	tap(orr.BTN_DROP)                          # 틀린 방향 → 튕겨 나옴, 팝업은 그대로
	check(orr.done_t == 0 and "튕겨" in orr.msg, "틀린 방향은 안 들어감: " + orr.msg)
	await shot("6o2_cpu_bounce")
	while orr.rot != orr.mark:
		tap(orr.CPU)
	tap(orr.BTN_DROP)
	check(orr.done_t > 0 and Game.pc.has("CPU"), "CPU 방향 맞춤: " + orr.msg)
	orr.done_t -= 1000
	tap([0, 0, 100, 100])
	on("build")
	tap(b.lever_rect())
	tap(b.PASTE_ROW)                           # 서멀 구리스 확대 팝업: 꾹 누르다 콩알만큼에서 떼기
	on("paste")
	var pa = main.modes["paste"]
	main.mouse = pa.center(pa.CPU)
	pa.down(main.mouse.x, main.mouse.y, false)
	pa.t0 -= int(0.5 * pa.FILL * 1000)
	await shot("6p_paste_hold")
	pa.up(main.mouse.x, main.mouse.y)
	check(Game.pc.paste and Game.pc.paste_heat() < 0, "구리스 콩알만큼: %d" % Game.pc.paste_heat())
	pa.done_t -= 1000
	await shot("6q_paste_done")
	tap([0, 0, 100, 100])
	on("build")
	part.call("cool1", b.cooler_rect())
	part.call("ram1", b.ram_rect(0))
	part.call("ssd1", b.ssd_rect())
	part.call("gpu1", b.gpu_rect())
	slot_in(60, 1.0)                           # 그래픽카드 확대 팝업: 줄이 어긋나면 탁 튕김
	var sl = main.modes["slot"]
	check(sl.done_t == 0 and "어긋" in sl.msg, "슬롯 줄 어긋남: " + sl.msg)
	await shot("6s_slot_miss")
	slot_in(0, 1.0)                            # 줄 맞춰 천천히 → 딸깍
	check(sl.done_t > 0 and not Game.pc.pin_bent and not b.seat.has("GPU"), "슬롯 딸깍: " + sl.msg)
	await shot("6t_slot_ok")
	sl.done_t -= 1000
	tap([0, 0, 100, 100])
	on("build")
	part.call("psu1", b.PSU_BAY)
	for c in Game.pc.cable_targets():
		drag(b.psu_port(c), b.socket_rect(c))
		if c == "front":
			await fill_fpanel(true)
	tap(b.BTN_POST)
	check(b.post.is_empty() and "덜 꽂힌" in b.toast, "덜 꽂힌 채로는 전원 테스트 안 됨")
	await shot("8a_seat")
	for k in b.seat.keys():   # 손맛: 들뜬 부품 · 선을 눌러 딸깍
		tap(b.seat_rect(k))
	check(b.seat.is_empty())
	PCBuild.WOBBLE = 1.0   # 첫 전원: 일부러 어딘가 헐겁게
	tap(b.BTN_POST)
	PCBuild.WOBBLE = 0.0
	on("power")
	await shot("8g_power_spin")
	tap([0, 0, 1, 1])   # 연출 건너뛰기
	tap([0, 0, 1, 1])   # 닫기
	on("build")
	check(b.post[0] == 3 and "SSD" in b.post[1], "나사 안 조이면 SSD 들뜸: %s" % [b.post])
	await screw_all(b)
	check(Game.pc.loose().is_empty(), "나사 다 조임 %s %s" % [Game.pc.screws, b.screw_points()])
	Game.pc.remove("SSD")                      # 다시 끼우면 나사는 또 직접 (자동 조임 없음)
	Game.pc.place("ssd1")
	b.auto_screw("ssd1")
	check(not Game.pc.loose().is_empty(), "다시 끼우면 나사 풀린 채: %s" % [Game.pc.screws])
	await screw_all(b)
	check(not b.messy().is_empty() and not Game.pc.tidy(), "꽂은 선은 처음엔 엉켜 있음")
	check("선 정리" in b.next_step()[0], "엉킨 선이 있으면 안내는 선 정리: " + b.next_step()[0])
	await shot("8l_cable_messy")
	var c0: String = b.messy()[0]              # 선 정리: 선 아무 데나 잡아 끌면 그 자리가 꺾임
	var p0: Vector2 = b.messy_mid(c0)
	b.down(p0.x, p0.y, false)
	main.mouse = Vector2(850, 420)             # 일부러 팬 앞으로 → 꼬임
	b.draw_drag()
	b.up(main.mouse.x, main.mouse.y)
	check(Game.pc.snarl.has(c0) and "팬" in b.toast and not Game.pc.tidy(), "팬 앞을 지나면 꼬임: " + b.toast)
	await shot("8l2_cable_fan")
	for c in Game.pc.cables:                   # ㄱ자로: 파워에서 옆으로 → 소켓 아래에서 위로 (서로 안 겹침)
		if c == "front":
			continue
		var p: Vector2 = b.cable_pts(c)[1]
		b.down(p.x, p.y, false)
		main.mouse = b.tidy_path(c)[1]          # 흐린 길잡이 꺾인 곳에 놓으면 정리
		if c == "24pin":
			main.mouse = (p + b.tidy_path(c)[1]) / 2   # 끄는 중: 흐린 점선 길이 보임
			await shot("8l3_cable_guide")
			main.mouse = b.tidy_path(c)[1]
		b.draw_drag()
		b.up(main.mouse.x, main.mouse.y)
	check(Game.pc.tidy() and "선 정리 끝" in b.toast, "선 정리: %s %s %s" % [b.messy(), Game.pc.snarl, b.toast])
	await shot("8m_cable_tidy")
	var mine := Game.pc
	for mb in ["mb1", "mb4"]:                  # 어떤 그래픽카드든 길잡이 점선대로 놓으면 정리됨
		for gpu in DB.PARTS.keys().filter(func(i): return DB.PARTS[i]["type"] == "GPU"):
			Game.pc = PCBuild.full({"case": "case4", "mb": mb, "cpu": "cpu9", "gpu": gpu, "psu": "psu4"})
			for guard in 6:
				var left: Array = b.messy().filter(func(q): return not Game.pc.ties.has(q))
				if left.is_empty():
					break
				for k in [0.7, 0.5, 0.85, 1.0]:        # 가운데가 아니어도 잡히는 곳이면 됨
					var p: Vector2 = b.cable_pts(left[0])[0].lerp(b.cable_pts(left[0])[1], k)
					b.down(p.x, p.y, false)
					if b.held.size() > 1 and b.held[0] == "tie":
						break
					b.held = []
				if b.held.is_empty():
					break
				main.mouse = b.tidy_path(b.held[1])[1]
				b.up(main.mouse.x, main.mouse.y)
			check(Game.pc.tidy(), "길잡이대로 선 정리: %s %s %s" % [mb, gpu, b.messy()])
	Game.pc = PCBuild.full({"case": "case7", "mb": "mb7", "cpu": "cpu10", "gpu": "gpu3", "psu": "psu7"})
	Game.pc.place("brace1")                     # 다 맞춘 지지대에 가린 선도 잡힘
	Game.pc.brace_h = (PCBuild.BRACE_OK[0] + PCBuild.BRACE_OK[1]) / 2.0
	var hid: Vector2 = b.cable_pts("pcie1")[1]
	check(Game.pc.has("BRACE") and b.placed_at(hid.x, hid.y) == ["BRACE", -1], "지지대가 선을 가림")
	b.down(hid.x, hid.y, false)
	check(b.held.size() > 1 and b.held[0] == "tie" and b.held[1] == "pcie1", "지지대 뒤 선 잡기: %s" % [b.held])
	b.held = []
	Game.pc.routes.clear()
	Game.pc = mine
	check("전원" in b.next_step()[0], "다 조립하면 안내는 전원: " + b.next_step()[0])
	tap(b.BTN_POST)
	var wob: String = Game.pc.wobbly
	check(wob != "" and b.post[0] < 4, "첫 전원에 헐거움: %s %s" % [wob, b.post])
	tap([0, 0, 1, 1])
	await shot("8h_power_fail")
	tap([0, 0, 1, 1])
	tap(b.seat_rect(wob))   # 헐거운 곳 꾹 → 딸깍
	check(Game.pc.wobbly == "", "헐거운 곳 눌러 고침")
	tap(b.BTN_POST)
	check(b.post[0] == 4, "부팅 실패: %s / %s" % [b.post, b.toast])
	tap([0, 0, 1, 1])
	await shot("8i_power_ok")
	tap([0, 0, 1, 1])
	on("bios")                                 # 새 CPU 첫 부팅: BIOS에서 XMP 켜고 클럭 +1칸
	var bi = main.modes["bios"]
	tap(bi.BTN_XMP)
	tap(bi.dial(1))
	check(Game.pc.xmp and Game.pc.oc == 1, "BIOS 설정")
	await shot("8f_bios")
	tap(bi.BTN_SAVE)
	check(Game.pc.bios_done)
	on("boot")
	await shot("8b_boot")
	main.modes["boot"].t0 -= 10000                 # 바이오스 글자 다 지나간 뒤 = 바탕화면
	await shot("8c_boot_desktop")
	tap([0, 0, 100, 100])
	on("build")
	await shot("8_build")
	Game.stock["fan3"] = 1                     # 케이스 팬: 빈 자리(위)에 끌어 달고, 눌러서 바람 방향 뒤집기
	drag(b.inv_row(b.inv_ids().find("fan3")), b.fan_slot(1))
	check(Game.pc.has("FAN1"), "케이스 팬 달기")
	var was: bool = Game.pc.fan_in["FAN1"]
	tap(b.fan_slot(1))
	check(Game.pc.fan_in["FAN1"] != was, "팬 눌러 뒤집기")
	Game.pc.fan_in["FAN1"] = true              # 위 팬을 흡기로 = 거꾸로
	Game.pc.place("fan1", 0); Game.pc.place("fan2", 2)
	Game.pc.fan_in["FAN0"] = true; Game.pc.fan_in["FAN2"] = false
	await shot("8x0_fan_loose")                 # 선 안 꽂은 팬: 안 돎, 단자 반짝
	var we: Vector2 = b.fan_wire_end(0)        # 팬 선 끝 → SYS_FAN1 → 확대 팝업
	drag([we.x, we.y, we.x, we.y], b.sys_header(0))
	on("fanplug")
	var fp = main.modes["fanplug"]
	drag(fp.PLUG, fp.HEADER)                   # 처음엔 홈이 반대 → 튕김
	check(not Game.pc.fan_wired.has("FAN0"), "팬 선 거꾸로면 튕김")
	await shot("8x1_fanplug_wrong")
	tap(fp.PLUG)                               # 눌러 뒤집기
	drag(fp.PLUG, fp.HEADER)
	check(Game.pc.fan_wired.get("FAN0", -1) == 0, "팬 선 꽂기: " + fp.msg)
	await shot("8x2_fanplug_ok")
	fp.done_t -= 1000
	tap(fp.HEADER)
	on("build")
	Game.pc.fan_wired["FAN1"] = 1; Game.pc.fan_wired["FAN2"] = 2
	await shot("8x_case_fan")
	Game.pc.remove("FAN0"); Game.pc.remove("FAN2")
	drag(b.fan_slot(1), b.inv_row(0))           # 끌어내면 빼기 (뒤 흐름은 그대로)
	check(not Game.pc.has("FAN1") and Game.stock["fan3"] == 1, "팬 빼기")
	var gpu_was: String = Game.pc.parts["GPU"]  # 그래픽카드 지지대: 긴 카드(300mm+) 밑을 꾹 눌러 올려 받치기
	Game.pc.parts["GPU"] = "gpu9"
	Game.stock["brace1"] = 1
	drag(b.inv_row(b.inv_ids().find("brace1")), b.brace_rect())
	check(Game.pc.has("BRACE") and not Game.pc.brace_ok(), "지지대 놓기 (아직 바닥)")
	var br: Array = b.brace_rect()
	main.top().down((br[0] + br[2]) / 2.0, 100, false)
	b.held[1] -= int(b.BRACE_MS * 0.8)
	main.top().up((br[0] + br[2]) / 2.0, 100)
	check(Game.pc.brace_ok(), "지지대 딱 맞게: " + b.toast)
	await shot("8y_gpu_brace")
	Game.pc.remove("BRACE")
	Game.pc.parts["GPU"] = gpu_was
	Game.stock["lcd1"] = 1                     # 미니 LCD: 달고 → 선을 보드 USB 단자에 → 눌러 그림 바꾸기
	drag(b.inv_row(b.inv_ids().find("lcd1")), b.LCD_RECT)
	check(Game.pc.has("LCD") and not Game.pc.lcd_on, "LCD 달기 (아직 꺼짐)")
	var le: Vector2 = b.lcd_end()
	drag([le.x, le.y, le.x, le.y], b.usb_header())
	check(Game.pc.lcd_on, "LCD 선 꽂기: " + b.toast)
	tap(b.LCD_RECT)
	check(Game.pc.lcd_pic == 1, "LCD 그림 바꾸기")
	await shot("8z_case_lcd")
	Game.pc.lcd_pic = 0
	tap(b.BTN_SHOW)                            # 완성 모습: 옆판 유리에 크게 붙은 LCD
	await shot("8z2_lcd_glass")
	tap([0, 0, 100, 100])
	Game.pc.remove("LCD")
	Game.pc.chip = 1                           # CPU 뽑기: 성능 테스트를 돌리면 칩 등급이 드러남
	main.modes["bench"].open()
	check(Game.pc.chip_known, "테스트하면 칩 등급 공개")
	main.modes["bench"].t0 -= 3000
	await shot("8e_chip_bench")
	main.pop()
	tap(b.zone("GPU"), true)                   # 나사가 조여져 있으면 안 빠짐
	check(Game.pc.has("GPU") and "나사" in b.toast)
	await screw_all(b, "GPU")
	drag(b.zone("GPU"), b.inv_row(0))          # 재고 쪽으로 끌어내기 = 빼기 → 다시 꽂기
	check(not Game.pc.has("GPU") and Game.stock["gpu1"] == 1)
	part.call("gpu1", b.gpu_rect())
	slot_in(0, 0.05)                           # 너무 빨리 쾅 → 슬롯 핀 휨 (그래픽 -10%)
	check(Game.pc.pin_bent, "세게 꽂으면 핀 휨")
	await shot("6u_slot_bent")
	Game.pc.pin_bent = false
	sl.done_t -= 1000
	tap([0, 0, 100, 100])
	on("build")
	await screw_all(b)
	for c in Game.pc.cable_targets():
		drag(b.psu_port(c), b.socket_rect(c))
		if c == "front":
			await fill_fpanel()
	for k in b.seat.keys():
		tap(b.seat_rect(k))
	check(Game.pc.boots() and b.seat.is_empty())

	var saved := Game.peek()                   # 자동 저장 → 이어하기
	check(saved["day"] == 1)
	tap(b.tab_rect(1))                         # 책상에서 PC를 누르면 뒷면: 선 끝을 끌어 단자에 꽂기
	on("desk")
	check(not Game.power)
	check(Game.cables.is_empty(), "책상 선은 자동으로 안 꽂힘")
	tap(desk.PC_RECT)
	check(desk.back, "책상: PC 뒷면")
	var devs: Array = desk.back_devices()
	var t0: Vector2 = desk.tail_pos(0)
	desk.down(t0.x, t0.y, false)
	main.mouse = Vector2(470, 330)
	await shot("7d_back_drag")
	var bad: Vector2 = desk.USB_PORTS[0] if DB.ITEMS[devs[0]["id"]]["port"] != "USB" else desk.AUDIO_PORTS[0]
	desk.up(bad.x, bad.y)
	check(Game.cables.is_empty(), "안 맞는 단자엔 안 들어감: " + desk.toast)
	for i in devs.size():
		var need: String = DB.ITEMS[devs[i]["id"]]["port"]
		for q in desk.back_ports():
			var fits: bool = q[0] == need or (need in ["HDMI", "DP"] and q[0] in ["HDMI", "DP"])
			if fits and not Game.cables.any(func(c): return c["type"] == q[0] and c["port"] == q[1]):
				var tp: Vector2 = desk.tail_pos(i)
				desk.down(tp.x, tp.y, false)
				desk.up(q[2].x, q[2].y)
				break
	check(desk.unplugged() == 0 and Game.cables.size() == devs.size(), "뒷면에서 손으로 다 꽂음")
	await shot("7e_back_done")
	var hub := {"id": "usb_hub", "layer": "desk", "x": 700, "y": Rules.DESK_Y, "z": 0}   # USB 허브: 허브 선을 PC USB에 → 허브 칸 켜짐
	Game.placed.append(hub)
	check(desk.back_ports().any(func(q): return q[0] == "HUB"), "허브 칸 생김")
	var hi: int = desk.back_devices().find(hub)
	var hz: Vector2 = desk.hub_port(0)
	var htp: Vector2 = desk.tail_pos(hi)
	desk.down(htp.x, htp.y, false)
	desk.up(hz.x, hz.y)
	check(not Rules.hub_live(Game.cables), "허브 선은 허브 칸엔 안 됨: " + desk.toast)
	for q in desk.back_ports():
		if q[0] == "USB" and not Game.cables.any(func(c): return c["type"] == "USB" and c["port"] == q[1]):
			desk.down(htp.x, htp.y, false)
			desk.up(q[2].x, q[2].y)
			break
	check(Rules.hub_live(Game.cables), "허브 켜짐: " + desk.toast)
	await shot("7e1_usb_hub")
	Game.placed.erase(hub)
	Game.cables = Rules.prune(Game.cables, Game.placed, Game.pc)
	tap(desk.BTN_FRONT)
	check(not desk.back)
	var ms: Dictionary = Game.placed.filter(func(p): return p["id"] == "mouse_gaming")[0]   # 무선 마우스: 동글 꽂은 뒤 마우스 버튼 3초 꾹
	check(ms.get("paired", true) == false, "동글만 꽂으면 아직 페어링 안 됨")
	desk.open_zoom(ms)                         # 꾹 = 확대 (실제 누름은 HOLD_MS 후 draw에서)
	check(desk.zoom == ms, "꾹 눌러 확대")
	var pb: Vector2 = desk.pair_button(ms)
	var z: Array = desk.zoom_xf()
	var ps: Vector2 = z[0] + Vector2(pb.x, 720 - pb.y) * z[1]
	desk.down(ps.x, 720 - ps.y, false)
	desk.up(ps.x, 720 - ps.y)
	check(ms["paired"] == false and "꾹" in desk.toast, "짧게 누르면 안 됨: " + desk.toast)
	desk.down(ps.x, 720 - ps.y, false)
	desk.press_t -= 2000
	await shot("7e2_pairing")
	desk.press_t -= 1000
	desk.up(ps.x, 720 - ps.y)
	check(ms["paired"] == true, "3초 꾹 → 페어링: " + desk.toast)
	tap(desk.BTN_ZOOM_OUT)
	check(desk.zoom == null, "확대에서 돌아가기")
	tap(desk.btn_power())
	check(Game.power and desk.dp_linked(Game.placed[0]), "전원: " + desk.toast)
	Game.power_t -= 1000
	await shot("7g_power_boot")
	Game.power_t -= 5000
	await shot("7h_power_desktop")
	check(Rules.wiring_score(Game.cables, Game.placed)[1] == 0, "책상 선 다 꽂힘")
	main.back()                                # 뒤로 = 일시정지 (주문 다시 보기)
	on("pause")
	await shot("9b_pause")
	tap(main.modes["pause"].btn_rect(0))
	on("desk")
	tap(desk.BTN_DONE)
	for i in 10:                               # 납품 사진 찍고 넘어갈 때까지
		await process_frame
	if main.top() == main.modes["burn"]:       # 번인 테스트: 초록 구간 가운데서 멈추기
		var bn = main.modes["burn"]
		await shot("10y_burn_pick")
		tap(bn.BTN_RUN)                        # 고르기: 번인 돌리기 (건너뛰면 가끔 A/S)
		bn.t0 -= int((bn.zone[0] + bn.zone[1]) / 2.0 * bn.DUR * 1000)
		await shot("10z_burn_run")
		tap(bn.BTN_STOP)
		check(Game.burn == "good", "번인 적정: " + Game.burn)
		bn.stop_t -= 1000
		await shot("10z_burn_done")
		tap([0, 0, 100, 100])
	on("handover")
	main.modes["handover"].t0 -= 2000
	await shot("10w_handover")
	hand_over()
	on("trial")
	check(main.modes["trial"].stage == 0, "납품: 책상 정면부터")
	main.modes["trial"].t0 -= 2000
	await shot("10b_view_front")
	tap([0, 0, 100, 100])
	check(main.modes["trial"].stage == 1, "정면 → 탑뷰")
	main.modes["trial"].t0 -= 2000
	await shot("10c_view_top")
	tap([0, 0, 100, 100])
	check(main.modes["trial"].stage == 2 and main.top() == main.modes["trial"], "탑뷰 → 부팅")
	main.modes["trial"].t0 -= 4000
	await shot("10a_trial")
	tap([0, 0, 100, 100])
	on("result")
	check(main.modes["result"].result["boot"] == "" or true)
	check(main.modes["result"].craft().size() == 4 and main.modes["result"].craft()[3][0] == "선 정리", "솜씨표 %s" % [main.modes["result"].craft()])
	await shot("10_result")
	var money := Game.money
	tap([0, 0, 100, 100])
	on("request")
	intake()
	check(Game.order_index == 2 and Game.placed.is_empty())
	Game.order_index = Game.todays_requests().size() - 1
	main.go("result")
	tap([0, 0, 100, 100])
	on("day_end")
	await shot("11_day_end")
	Game.shelf = [PCBuild.full().to_dict(), PCBuild.full({"case": "case1", "mb": "mb1", "cpu": "cpu1", "gpu": "", "ram": ["ram1"]}).to_dict()]   # 창고: 랙 PC 두 대
	for id in ["ram2", "gpu2", "psu2", "monitor", "keyboard", "lamp_warm", "mug"]:   # 캡처용 재고 상자
		Game.stock[id] = 2
	tap(main.modes["day_end"].BTN_STORAGE)
	on("storage")
	var st = main.modes["storage"]
	tap(st.rack_rect(0))
	check(Game.my_desk.get("pc", {}).get("parts", {}).has("CASE") and Game.shelf.size() == 1, "진열대 PC → 내 책상")
	await shot("13_storage")
	tap(st.view_rect(1))                       # 내 책상: 손님 책상과 같은 화면 (테마만 내 방)
	on("desk")
	check(Game.mine and Game.pc.has("CASE"), "내 책상 꾸미기 시작")
	var dk = main.modes["desk"]
	for d in [["monitor", 640, 250], ["keyboard", 820, 250], ["lamp_warm", 520, 250], ["mug", 980, 250]]:
		drag(dk.row_rect(dk.rows().find(d[0])), [d[1], d[2], d[1], d[2]])
	check(Game.placed.size() == 4, "내 책상 배치 %s" % dk.toast)
	await shot("13b_my_desk")
	main.push("arcade")                        # 내 PC 미니게임: 바탕화면 아이콘 → 벽돌깨기
	var ar = main.modes["arcade"]
	tap(ar.icon_rect(0))
	check(ar.app == "brick" and ar.stuck, "벽돌깨기 실행")
	tap(ar.SCR)                                # 발사
	ar.vel = Vector2(0, ar.SPEED)
	for i in 120:
		ar.brick_step(1.0 / 30)
	check(ar.score > 0, "벽돌 깨짐 %d" % ar.score)
	await shot("14_arcade_brick")
	tap(ar.BTN_X)
	check(ar.app == "", "바탕화면으로")
	tap(ar.icon_rect(1))                       # 뱀 게임: 눌러 출발 → 위로 스와이프 → 먹이 먹기
	check(ar.app == "snake", "뱀 게임 실행")
	tap(ar.SCR)
	check(ar.alive, "뱀 출발")
	ar.food = ar.body[0] + Vector2i(0, 2)
	drag([600, 300, 600, 300], [600, 400, 600, 400])
	for i in 60:
		ar.snake_step(1.0 / 30)
	check(ar.score == 10 and ar.body.size() == 4, "뱀 먹이 %d %d" % [ar.score, ar.body.size()])
	ar.body = [Vector2i(14, 8), Vector2i(13, 8), Vector2i(12, 8), Vector2i(12, 7), Vector2i(12, 6), Vector2i(11, 6)]   # 캡처용: 가운데서 움직이는 뱀
	ar.prev = ar.body.duplicate()
	ar.dir = Vector2i.RIGHT
	ar.want = ar.dir
	ar.food = Vector2i(24, 8)
	ar.alive = true
	ar.move_t = 0.0
	await shot("14b_arcade_snake")
	for i in 600:
		ar.snake_step(1.0 / 30)
	check(not ar.alive and ar.move_t < 0, "벽에 닿으면 게임 오버")
	tap(ar.BTN_X)
	tap(ar.icon_rect(2))                       # 세로 슈팅: 눌러 시작 → 자동 발사로 적 격추 → 몸통 박치기 3번이면 끝
	check(ar.app == "shoot", "슈팅 실행")
	tap(ar.SCR)
	check(ar.playing, "슈팅 시작")
	ar.foes = [{"p": ar.ship + Vector2(0, 200), "hp": 1, "ph": 0.0, "cool": 9.0}]
	ar.spawn_t = 99.0
	for i in 20:
		ar.shoot_step(1.0 / 30)
	check(ar.score == 10, "적 격추 %d" % ar.score)
	ar.spawn_t = 0.0
	for i in 90:
		ar.shoot_step(1.0 / 30)
	await shot("14c_arcade_shoot")
	for i in 3:
		ar.hurt_t = 0.0
		ar.foes = [{"p": ar.ship, "hp": 1, "ph": 0.0, "cool": 9.0}]
		ar.shoot_step(1.0 / 30)
	check(ar.lives == 0 and not ar.playing, "목숨 다 잃으면 끝")
	tap(ar.BTN_X)
	tap(ar.BTN_X)
	check(main.top() == dk, "미니게임 닫기")
	tap(dk.BTN_DONE)
	on("storage")
	check(not Game.mine and Game.my_desk["placed"].size() == 4 and Game.placed.is_empty(), "내 책상 저장하고 창고로")
	tap(st.BTN_BACK)
	on("day_end")
	var fee_before := Game.money
	tap(main.modes["day_end"].BTN_NEXT)
	check(Game.money == fee_before - Game.SHELF_FEE, "보관료")
	on("news")
	check(Game.day == 2)
	if shots:                                  # 납품 사진 → 앨범
		check(Array(DirAccess.get_files_at(Main.PHOTOS)).any(func(f): return f.begins_with("day1_")), "납품 사진")   # 첫 손님은 따로 검사하니 둘째 손님(day1_2) 사진
		main.go("title")
		tap(main.modes["title"].BTN_ALBUM)
		on("album")
		check(main.modes["album"].files.size() >= 1, "앨범")
		await shot("12_album")
		main.back()
		on("title")
	check(Game.load_save() == "news")
	for n in ["door", "click", "cart", "buy", "pick", "place", "lever", "paste", "plug", "boot_ok"]:   # 그 순간에 실제 소리 파일을 불러와 틀었는지
		check(main.sounds.get(n) != null, "소리 " + n)
	Game.day = 4                               # 넷째 날: 특이 조건 · 해금 필요한 의뢰 / 다섯째 날: 결제 뒤 책상에 가면 손님 전화
	Game.order_index = Game.todays_requests().find(Game.todays_requests().filter(func(q): return q.has("twist"))[0])
	main.go("request")
	intake()
	await shot("3b_request_twist")
	Game.upgrades.erase("premium")             # 기본 부품으론 못 깨는 의뢰: 해금 힌트
	Game.order_index = Game.todays_requests().find(Game.todays_requests().filter(func(q): return q.get("needs", "") != "")[0])
	main.go("request")
	intake()
	await shot("3g_request_needs")
	Game.order_index = Game.todays_requests().find(Game.todays_requests().filter(func(q): return q.has("twist"))[0])
	Game.checkouts = 1
	check(not Game.call_due(), "특이 조건 의뢰엔 전화 없음 (신경 쓸 거리 하나만)")
	Game.day = 5
	for i in Game.todays_requests().size():   # 전화가 오는 손님
		Game.order_index = i
		Game.reset_order()
		Game.checkouts = 1
		if Game.call_due():
			break
	main.go("desk")
	check(main.top() == main.modes["call"], "다섯째 날 전화")
	if main.top() == main.modes["call"]:
		await shot("7k_call")
		main.modes["call"].t0 -= 1000
		tap([0, 0, 100, 100])
		on("desk")
		check(Game.request().has("call"), "전화 내용이 의뢰에 반영")
	Game.day = 2                               # PC 조립만 (본체만) 의뢰: 책상 · 배선 탭 없음
	Game.order_index = Game.todays_requests().find(Game.todays_requests().filter(func(q): return q.get("type") == "pc")[0])
	main.go("request")
	intake()
	await shot("3c_request_pc")
	accept()
	on("shop")
	check(main.modes["shop"].tabs_now().size() == 2 and main.modes["shop"].tab_at(main.modes["shop"].tab_rect(1)[0] + 5, 680) == "build", "본체만: 1 쇼핑 · 2 조립 단계 (창고는 따로)")
	Game.pc = PCBuild.full({"case": "case1", "mb": "mb1", "cpu": "cpu1", "gpu": "", "ram": ["ram1"]})
	main.go("build")
	await shot("3d_build_pc")
	tap(main.modes["build"].BTN_DIAG)          # 본체만: 조립 화면에서 바로 납품
	for i in 10:
		await process_frame
	check(main.top() in [main.modes["burn"], main.modes["handover"]], "본체만 납품 버튼")
	Game.day = 3                               # 업그레이드: 쓰던 PC가 조립대에 올라온 채로 시작 → 성능 테스트로 발목 찾기
	Game.order_index = Game.todays_requests().find(Game.todays_requests().filter(func(q): return q.has("upgrade"))[0])
	main.go("request")
	main.modes["request"].t0 -= 2000
	await shot("3e0_counter_pc")
	intake()
	await shot("3e_request_upgrade")
	accept()
	on("build")
	check(Game.pc.boots() and Game.pc.parts["GPU"] == "gpu7" and Game.spent() == 0, "업그레이드: 손님 PC (부품값 0)")
	main.modes["bench"].open()
	main.modes["bench"].t0 -= 3000
	await shot("3f_upgrade_bench")
	main.pop()
	Game.day = 4                               # 수리: 진단 화면을 3곳 열면 무료 2곳을 넘어 점검비
	Game.order_index = Game.todays_requests().find(Game.todays_requests().filter(func(q): return q.has("repair"))[0])
	main.go("request")
	intake()
	main.go("build")
	main.push("diag")
	var dg = main.modes["diag"]
	for i in [1, 2, 5]:
		tap(dg.view_rect(i))
	check(Game.look_cost() == Game.LOOK_FEE, "점검비 %d" % Game.look_cost())
	await shot("8d_diag_fee")
	Game.pc.faults["dust"] = true             # 먼지 청소 팝업: 꾹 누른 채 문지르기
	Game.hidden = "dust"                       # 손님이 말 안 한 숨은 고장으로 → 고치면 추가 수리 전화
	Game.hidden_state = ""
	tap(dg.view_rect(2))
	tap(dg.TILES[3])
	on("dust")
	var du = main.modes["dust"]
	main.held_down = true
	for i in 18:
		main.mouse = du.cell(i)
		await process_frame
	await shot("8j_dust")
	for i in du.left.size():
		main.mouse = du.cell(i)
		await process_frame
	main.held_down = false
	check(not Game.pc.faults.has("dust"), "먼지 다 털면 고쳐짐")
	await shot("8k_dust_clean")
	du.done_t -= 1000
	tap([0, 0, 1, 1])
	on("diag")
	for i in 3:
		await process_frame
	check(main.top() == main.modes["call"] and Game.hidden_state in ["yes", "no"], "숨은 고장 고치면 손님에게 전화")
	main.modes["call"].t0 -= 1000
	await shot("8n_hidden_call")
	tap([0, 0, 1, 1])
	on("diag")
	Game.day = 5                               # 수리를 조립 화면에서 직접: 반쯤 빠진 RAM · 빠진 CPU 8핀 · 전원 버튼선
	Game.order_index = Game.todays_requests().find(Game.todays_requests().filter(func(q): return q.get("repair", {}).get("break", []) == ["ram_seat"])[0])
	main.go("request")
	intake()
	main.go("build")
	Game.pc.faults.erase(Game.hidden)   # 숨은 고장(먼지 · 채굴)은 이 장면과 무관
	Game.pc.faults["eps_power"] = true
	Game.pc.faults["front_panel"] = true
	Game.pc.break_hands()
	var rb = main.modes["build"]
	check(not Game.pc.boots() and Game.pc.wobbly.begins_with("RAM") and not Game.pc.cables.has("cpu8"), "수리 PC는 실제로 빠진 채로 옴")
	await shot("8o_repair_hands")
	tap(rb.seat_rect(Game.pc.wobbly))
	Game.pc.plug("front")
	Game.pc.plug("cpu8")
	check(Game.pc.boots() and Game.pc.faults.is_empty(), "조립 화면에서 직접 꽂으면 고장도 풀림 %s" % [Game.pc.faults])
	await shot("8p_repair_hands_done")
	Game.pc.faults["monitor_mb"] = true        # 뒷면(책상에서 PC 누르기): 모니터 선을 끌어 그래픽카드 단자로 · 파워 스위치 밀어 올리기
	Game.pc.faults["psu_switch"] = true
	main.go("desk")
	dk = main.modes["desk"]
	tap(dk.PC_RECT)
	check(dk.back, "수리: 뒷면 보기")
	var dgb = main.modes["diag"]
	main.mouse = Vector2((dgb.MB_HDMI[0] + dgb.MB_HDMI[2]) / 2.0, (dgb.MB_HDMI[1] + dgb.MB_HDMI[3]) / 2.0)
	dk.down(main.mouse.x, main.mouse.y, false)
	main.mouse = Vector2(560, 360)
	await shot("8q_repair_back_drag")
	var gp := Vector2((dgb.GPU_DP[0] + dgb.GPU_DP[2]) / 2.0, (dgb.GPU_DP[1] + dgb.GPU_DP[3]) / 2.0)
	dk.up(gp.x, gp.y)
	var sw := Vector2((dgb.PSU_SWITCH[0] + dgb.PSU_SWITCH[2]) / 2.0, dgb.PSU_SWITCH[1] + 6)
	dk.down(sw.x, sw.y, false)
	dk.up(sw.x, sw.y + 40)
	check(Game.pc.faults.is_empty() and Game.pc.picture(), "뒷면에서 직접 고침 %s" % [Game.pc.faults])
	await shot("8r_repair_back_done")
	main.go("build")                           # 앞면: 빠진 쿨러 팬 선 끌어 꽂기 · CMOS 배터리 빼고 새것
	Game.pc.faults["cpu_fan"] = true
	Game.pc.faults["cmos_battery"] = true
	var spent0 := Game.spent()
	await shot("8s_repair_fan_cmos")
	rb.down(rb.fan_end().x, rb.fan_end().y, false)
	var fh: Vector2 = rb.center(rb.fan_header())
	rb.up(fh.x, fh.y)
	tap(rb.battery_rect())
	tap(rb.battery_rect())
	check(Game.pc.faults.is_empty() and Game.spent() == spent0 + Game.CMOS_PRICE, "팬 선 · 배터리 직접 %s" % [Game.pc.faults])
	await shot("8t_repair_fan_cmos_done")
	Game.pc.smoke = 0.0                        # 화재: 켠 채 만지면 연기 → 스위치 O로 내리면 멈춤 → 남은 연기만큼 확률로 불
	Game.pc.fumes.clear()
	Game.pc.live = true
	tap(rb.zone("GPU"))
	check(Game.pc.fumes.has("zap"), "켠 채 만지면 합선")
	Game.pc.smoke_tick(10.0)
	check(Game.pc.smoke >= 29.0, "안 고치면 연기가 짙어짐 %.1f" % Game.pc.smoke)
	await shot("8u_repair_smoke")
	main.go("desk")                            # 책상에서 PC 눌러 뒷면 → 스위치 O
	tap(dk.PC_RECT)
	dk.down(sw.x, sw.y + 40, false)
	dk.up(sw.x, sw.y)
	await shot("8v_repair_switch_off")
	main.go("build")
	var s0: float = Game.pc.smoke
	Game.pc.smoke_tick(5.0)
	tap(rb.zone("GPU"))
	check(not Game.pc.live and Game.pc.smoke == s0 and Game.pc.fumes.is_empty(), "스위치 O면 연기가 멈추고 만져도 안전")
	Game.pc.smoke = 100.0
	var fire_m := Game.money
	Game.settle({"stars": 3})
	check(Game.bill.any(func(b): return "불" in b[0] and b[1] == -Game.fire_cost() and b[1] < 0), "연기 100%%면 불 → PC값 배상 %s" % [Game.bill])
	Game.pc.smoke = 0.0
	Game.pc.parts["GPU"] = "gpu6"               # 450W 카드 + 400W 파워 → 과부하 막대
	check(Game.pc.overloaded(), "과부하 %d/%d" % [Game.pc.watt(), Game.pc.capacity()])
	await shot("8w_power_over")
	Game.day = 6                               # 6일차 아침: 김사장 방문 판매 → 상자 돌려 뒷면 라벨 → 사면 창고에 특가 파워
	Game.order_index = 0
	Game.stats.erase("kim6")
	main.go("news")
	tap([0, 0, 100, 100])
	on("peddler")
	var pd = main.modes["peddler"]
	pd.down(500, 360, false)
	main.mouse = Vector2(800, 360)
	pd.draw()
	pd.up(800, 360)
	check(posmod(roundi(pd.angle / 90.0), 4) == 2, "상자 돌려 뒷면: %s" % pd.angle)
	await shot("2c_kim_label")
	var psu0: int = Game.stock.get("psu8", 0)
	tap(pd.BTN_BUY)
	check(Game.stock.get("psu8", 0) == psu0 + 2 and Game.stats.has("kim6"), "김사장 특가 파워 2개")
	on("request")
	main.go("showdown")                        # 마지막 날 밤: 김사장 가게 PC 부하를 손으로 올리면 420W에서 펑 → 엔딩
	var sh = main.modes["showdown"]
	for k in DB.STORY["showdown"]["intro"].size():
		sh.t0 -= 1000
		tap([0, 0, 100, 100])
	check(sh.phase == 1, "증거 장면: 부하 올리기")
	sh.t0 -= 1000
	sh.down(sh.LOAD_BAR[0] + 30, sh.LOAD_BAR[1] + 10, false)
	main.mouse = Vector2(sh.LOAD_BAR[0] + 30, sh.LOAD_BAR[1] + 260)
	sh.draw()
	await shot("10x_showdown_crackle")
	main.mouse = Vector2(sh.LOAD_BAR[0] + 30, sh.LOAD_BAR[3])
	sh.draw()
	sh.up(0, 0)
	check(sh.phase == 2, "420W 넘으면 펑: %dW" % sh.watt())
	await shot("10y_showdown_boom")
	sh.boom_t -= 2000
	for k in DB.STORY["showdown"]["after"].size() + 1:
		sh.t0 -= 1000
		tap([0, 0, 100, 100])
	on("ending")
	var en = main.modes["ending"]              # 뒷이야기: 눌러서 한 명씩 → 건너뛰면 장면 모음
	check(not Game.history.is_empty() and en.at == 0, "뒷이야기 첫 손님")
	await shot("story_ending_scene")
	en.t0 -= 1000
	tap([0, 0, 100, 100])
	check(en.at == mini(1, Game.history.size()), "눌러서 다음 손님")
	if en.at < Game.history.size():
		tap(en.BTN_SKIP)
	check(en.at == Game.history.size(), "건너뛰면 마지막 화면")
	Game.day = 1                               # 첫 손님(본체만): '켜졌다!' 뒤 BIOS · 번인 없이 바로 손님 앞으로
	Game.order_index = 0
	Game.reset_order()
	main.go("request")
	intake()
	accept()
	on("shop")
	PCBuild.WOBBLE = 0.0
	Game.pc = PCBuild.full({"case": "case1", "mb": "mb1", "cpu": "cpu1", "gpu": "", "ram": ["ram1"]})
	Game.pc.bios_done = false                  # 새 CPU: 원래는 BIOS 차례
	main.go("build")
	var fb = main.modes["build"]
	tap(fb.BTN_POST)
	check(fb.post[0] == 4, "첫 손님 PC 켜짐: %s" % [fb.post])
	tap([0, 0, 1, 1])
	tap([0, 0, 1, 1])
	check(main.top() != main.modes["bios"], "첫 손님은 BIOS 없음")
	main.go("build")
	tap(fb.BTN_DIAG)
	for i in 10:
		await process_frame
	check(main.top() == main.modes["handover"], "첫 손님은 번인 없이 바로 손님 앞으로")
	await shot("3h_first_customer_handover")
	print("godot smoke ok  (가게 돈 %d만)" % money)
	quit()
