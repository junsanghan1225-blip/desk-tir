extends SceneTree
## 규칙 자체 테스트 (Python 쪽 자체 테스트와 같은 경우들):  godot --headless --script godot/tests.gd

var failed := 0


func ok(cond: bool, what: String) -> void:
	if not cond:
		failed += 1
		printerr("실패: ", what)


func _initialize() -> void:
	I18n.init()
	I18n.lang = "en"
	ok(I18n.t("구독자 1만 스트리머") == "10K-sub streamer", "구독자 수는 돈이 아님: " + I18n.t("구독자 1만 스트리머"))
	ok(I18n.t("예산 50만").contains("₩500K"), "예산은 돈: " + I18n.t("예산 50만"))
	I18n.lang = "ko"
	var rooms: Dictionary = load("res://godot/desk.gd").ROOMS
	for r in DB.REQUESTS:   # 책상을 꾸미는 손님은 모두 자기 방이 있음
		ok(r.get("type", "full") != "full" or r.has("repair") or rooms.has(r["face"]), "손님 방 없음: " + r["customer"])
	for k in rooms:
		ok(DB._has("pixellab/room_" + rooms[k]), "방 그림 없음: " + rooms[k])
	for r in DB.REQUESTS:   # 손님마다 얼굴 · 움직임 그림이 다 있는지
		for n in ["guest_%s_neutral", "guest_%s_happy", "guest_%s_sad", "guest_%s_blink", "guest_%s_talk", "face_%s_neutral", "face_%s_happy", "face_%s_sad"]:
			ok(DB._has("pixellab/" + n % r["face"]), "손님 그림 없음: " + n % r["face"])
	ok(Mode.guest_frame("guest_dev_neutral", 50, true) == "guest_dev_blink", "눈 깜빡임")
	ok(Mode.guest_frame("guest_dev_neutral", 520, true) == "guest_dev_talk", "말하는 입")
	ok(Mode.guest_frame("guest_dev_neutral", 520, false) == "guest_dev_neutral", "말 안 하면 입 다묾")
	ok(Mode.guest_frame("guest_dev_happy", 50, true) == "guest_dev_happy", "웃는 얼굴은 그대로")
	Game.SAVE_PATH = "user://test_save.json"   # 실제 플레이 저장은 그대로 두기
	# --- 조립 (pcbuild.py) ---
	var b := PCBuild.new()
	ok(b.check("mb2") == "케이스부터 끼워야 해요", "케이스 먼저")
	b.place("case1")
	ok("안 들어가요" in b.check("mb3"), "ATX 보드 → 미니 케이스")
	b.place("mb2")
	ok(b.check("cpu2") == "소켓 레버를 먼저 열어 주세요", "레버")
	b.toggle_lever()
	ok("소켓" in b.check("cpu1"), "AM CPU → LGA 보드")
	b.place("cpu2")
	b.toggle_lever()
	ok("옆판" in b.check("cool2") and "너무 길어요" in b.check("gpu2") and b.check("ram1", 2) != "", "쿨러 높이 · GPU 길이 · RAM 슬롯")
	b.place("cool1"); b.place("psu1"); b.plug("24pin")
	ok(b.post()[0] == -1 and "전원 버튼" in b.post()[1], "전원 버튼선")
	b.plug("front"); b.plug("cpu8")
	ok("서멀" in b.post()[1], "구리스 없이 쿨러")
	b.remove("COOLER"); b.apply_paste(0.1); b.place("cool1")
	ok(b.paste_heat() == 12 and PCBuild.paste_grade(0.5)[0] < 0 and PCBuild.paste_grade(1.0)[1] == "넘침", "구리스 양: 적으면 뜨겁고 콩알이 가장 시원")
	b.paste_amt = 0.5
	var b_mid := Bench.run(Bench.parts_of(PCBuild.full()), {"kind": "code", "sec": 60})
	var good_chip := PCBuild.full()
	good_chip.chip = 1
	var b_top := Bench.run(Bench.parts_of(good_chip), {"kind": "code", "sec": 60})
	ok(b_top["value"] < b_mid["value"] and b_top["cpu_temp"] == b_mid["cpu_temp"] - 4, "상급 칩: 빌드가 빠르고 4°C 시원함")
	var fan_pc := PCBuild.full()
	ok(fan_pc.check("fan1", 0) == "" and fan_pc.check("fan1", 5) != "", "케이스 팬: 앞 · 위 · 뒤 자리만")
	fan_pc.place("fan1", 0); fan_pc.place("fan2", 2)
	fan_pc.fan_wired = {"FAN0": 0, "FAN2": 1}
	fan_pc.fan_in = {"FAN0": true, "FAN2": false}   # 앞 흡기 · 뒤 배기 = 정답
	var t_ok: int = Bench.run(Bench.parts_of(fan_pc), {"kind": "code", "sec": 60})["cpu_temp"]
	fan_pc.fan_in = {"FAN0": false, "FAN2": true}   # 둘 다 거꾸로
	var t_bad: int = Bench.run(Bench.parts_of(fan_pc), {"kind": "code", "sec": 60})["cpu_temp"]
	ok(fan_pc.fan_score() == -2 and t_ok == b_mid["cpu_temp"] - 8 and t_bad == b_mid["cpu_temp"] + 8 and "이미 팬" in fan_pc.check("fan3", 0), "케이스 팬 방향: 맞으면 시원 · 거꾸로면 뜨거움")
	fan_pc.fan_wired = {}
	ok(fan_pc.fan_score() == 0, "팬 선 안 꽂으면 안 돎")
	ok(fan_pc.blockers("CASE").has("FAN") and fan_pc.remove("FAN0") == ["fan1"] and not fan_pc.fan_in.has("FAN0"), "팬 빼기")
	var long_pc := PCBuild.full({"gpu": "gpu3", "case": "case4", "psu": "psu4"})
	ok(long_pc.needs_brace() and not PCBuild.full().needs_brace() and long_pc.check("brace1") == "", "긴 카드(300mm+)는 지지대 필요")
	long_pc.place("brace1"); long_pc.brace_h = 0.5
	ok(not long_pc.brace_ok() and long_pc.blockers("GPU").has("BRACE"), "지지대 낮음 = 처짐, 카드 빼기 전에 지지대부터")
	long_pc.brace_h = 0.8
	ok(long_pc.brace_ok(), "지지대 딱")
	var oc_pc := PCBuild.full()
	oc_pc.oc = 2
	var b_oc := Bench.run(Bench.parts_of(oc_pc), {"kind": "code", "sec": 60})
	ok(b_oc["value"] < b_mid["value"] and b_oc["cpu_temp"] == b_mid["cpu_temp"] + 10 and not oc_pc.unstable(), "클럭 +2칸: 빠르고 10°C 뜨거움, 보통 칩은 버팀")
	oc_pc.oc = 3
	ok(oc_pc.unstable(), "보통 칩에 +3칸은 불안정")
	oc_pc.xmp = false
	oc_pc.oc = 0
	ok(Bench.run(Bench.parts_of(oc_pc), {"kind": "code", "sec": 60})["value"] > b_mid["value"], "XMP 끄면 느림")
	var wob_pc := PCBuild.full()   # 첫 전원 헐거움: 원인마다 LED 단계가 다름, 이미 뽑았으면 다시 안 뽑음
	wob_pc.shaken = false
	PCBuild.WOBBLE = 1.0
	wob_pc.shake()
	PCBuild.WOBBLE = 0.3
	ok(wob_pc.wobbly != "" and wob_pc.post()[0] < 4, "첫 전원에 어딘가 헐거우면 안 켜짐")
	wob_pc.wobbly = "RAM0"
	ok(wob_pc.post()[0] == 1, "RAM 헐거움은 DRAM 불")
	wob_pc.wobbly = "cpu8"
	ok(wob_pc.post()[0] == 0, "CPU 8핀 헐거움은 CPU 불")
	wob_pc.wobbly = ""
	wob_pc.shake()
	ok(wob_pc.post()[0] == 4, "고친 뒤엔 다시 안 흔들림")
	ok(b.post()[0] == 1, "RAM 없음")
	b.place("ram1", 0); b.place("gpu1")
	ok(b.post()[0] == 3 and "SSD" in b.post()[1], "SSD 없음")
	b.place("ssd1")
	ok(b.post()[0] == 3 and "나사" in b.post()[1], "SSD 나사 안 조임")
	for t in b.screws:
		b.screws[t].fill(true)
	ok(b.boots() and b.throttled() and b.perf() == 4 + 1 + 3 - 3, "부팅 · 쓰로틀링 · 성능 %d" % b.perf())
	var out := b.remove("MB")
	out.sort()   # 새 부품은 id 문자열로 돌아옴
	ok(out == ["cool1", "cpu2", "gpu1", "mb2", "ram1", "ssd1"] and b.cables.is_empty() and not b.paste, "보드를 빼면 위의 것도 다 빠짐")
	var good := PCBuild.full()
	ok(good.boots() and good.dual_channel() and good.perf() == 13, "기본 완성 PC 성능 13: %d" % good.perf())
	ok(PCBuild.full({"psu": "psu1"}).post()[0] == 2, "400W 파워엔 GPU 전원선 없음")
	var top := PCBuild.full({"case": "case3", "cpu": "cpu3", "mb": "mb3", "cooler": "cool2", "gpu": "gpu3", "psu": "psu3", "ram": ["ram3", "ram3"]})
	ok(top.boots() and top.stars() == 3 and top.watt() == 520 and top.perf() == 26, "최고 사양")

	# --- 배치 (room.py) ---
	var placed := []
	ok(Rules.fits_at(placed, "monitor", "desk", 360, Rules.DESK_Y) and not Rules.fits_at(placed, "monitor", "wall", 306, 450), "레이어")
	var lamp := Rules.place_slot(placed, "lamp_warm", "desk", 0)
	ok(not Rules.fits_at(placed, "book", "desk", lamp["x"] + 10, Rules.DESK_Y), "겹침 금지")
	var book := {"id": "book", "layer": "desk", "x": lamp["x"] + DB.size_of("lamp_warm").x + 10, "y": Rules.DESK_Y}
	placed.append(book)
	var mz := {"id": "monitor", "layer": "desk", "x": 400, "y": Rules.DESK_Y, "z": 0}
	ok(not Rules.fits_at([mz], "monitor", "desk", 400, Rules.DESK_Y, null, 30) and Rules.fits_at([mz], "monitor", "desk", 400, Rules.DESK_Y, null, Rules.depth_of("monitor")), "탑뷰: 앞뒤로 비키면 같은 x에 놓임")
	ok(absi(Rules.free_z([mz], "monitor", 400) - Rules.depth_of("monitor")) < Rules.Z_STEP and not Rules.fits_at([], "monitor", "desk", 400, Rules.DESK_Y, null, 350), "빈 앞뒤 자리 · 책상 밖")
	ok(not Rules.fits_at([], "monitor_curve", "desk", Rules.AREA_X2 - 100, Rules.DESK_Y) and Rules.drop_target("keyboard", 0, Rules.DESK_Y) != null and Rules.fits_at([], "keyboard", "desk", Rules.drop_target("keyboard", 0, Rules.DESK_Y)[1], Rules.DESK_Y), "실제 크기도 책상 안에")
	# 배치는 강제 자리 없음: 탑뷰는 놓은 자리 그대로, 정면은 구역으로 앞뒤만
	var mn := {"id": "monitor", "layer": "desk", "x": 500, "y": Rules.DESK_Y, "z": 0}
	ok(Rules.magnet([mn], "keyboard", 470, 40) == [[470, 40]], "탑뷰: 키보드도 놓은 자리 그대로")
	ok(Rules.magnet([], "monitor", 600, -1)[0][1] == 0 and Rules.magnet([], "keyboard", 470, -1)[0][0] == 470, "정면: 모니터는 벽쪽, x는 그대로")
	var kbd := {"id": "keyboard", "layer": "desk", "x": 470, "y": Rules.DESK_Y, "z": Rules.depth_of("monitor") + 10}
	var bar := {"id": "monitor_bar", "layer": "desk", "host": mn, "slot": 0}
	var cam := {"id": "webcam", "layer": "desk", "host": mn, "slot": 1}
	var lay := [mn, kbd, bar, cam]
	Rules.sync_mounts(lay)
	ok(absf(Rules.center_x(bar) - Rules.center_x(mn)) < 1 and Rules.rect_of(bar)[1] < Rules.rect_of(mn)[3] and Rules.rect_of(bar)[3] > Rules.rect_of(mn)[3] and Rules.free_slot(lay, mn) == -1, "라이트바 · 웹캠 → 모니터 위")
	mn["x"] = 700
	Rules.sync_mounts(lay)
	ok(absf(Rules.center_x(bar) - Rules.center_x(mn)) < 1 and Rules.mounts_on(lay, mn).size() == 2, "모니터 옮기면 따라감")
	var hs := {"id": "headset", "layer": "desk", "x": 400}
	Rules.mount_pos(hs)
	ok(Rules.rect_of(hs)[3] > Rules.DESK_Y and Rules.rect_of(hs)[3] < Rules.DESK_Y + 20 and not Rules.edge_fits([hs], "headset", 420), "헤드셋 → 책상 모서리 걸이, 겹치지 않게")
	# 성능 테스트: 병목 · 발열 · 소음 · 고치는 방법
	var all := func(_p): return true
	var fps144 := {"kind": "game", "genre": "fps", "res": "1080p", "fps": 144}
	var weak_cpu := Bench.run({"CPU": "cpu1", "GPU": "gpu3", "RAM": ["ram2", "ram2"], "COOLER": "cool2", "CASE": "case2", "MB": "mb1"}, fps144)
	ok(weak_cpu["limit"] == "CPU" and not weak_cpu["ok"] and weak_cpu["value"] < 144, "CPU 병목: 비싼 그래픽카드도 소용없음")
	var fixed := Bench.fix({"CPU": "cpu1", "GPU": "gpu3", "RAM": ["ram2", "ram2"], "COOLER": "cool2", "CASE": "case2", "MB": "mb1"}, fps144, all)
	ok(fixed.get("type") == "CPU" and fixed["value"] >= 144, "고치는 방법: CPU 바꾸기")
	var basic := func(p): return not p.has("line")   # 업그레이드 전 가게
	var stream := {"kind": "game", "genre": "fps", "res": "1080p", "fps": 170, "stream": true}   # 같은 소켓(AM) 중급으론 모자람
	var swap := Bench.fix({"CPU": "cpu1", "GPU": "gpu3", "RAM": ["ram2", "ram2"], "COOLER": "cool2", "CASE": "case3", "MB": "mb1"}, stream, basic)
	ok(swap.get("type") == "CPU" and DB.PARTS[swap["id"]]["socket"] == "LGA" and swap["mb"] != "", "소켓이 다르면 보드까지 같이 추천 %s" % [swap])
	var hot := Bench.run({"CPU": "cpu3", "GPU": "gpu2", "RAM": ["ram2", "ram2"], "COOLER": "cool1", "CASE": "case1"}, fps144)
	ok(hot.get("shutdown", false) and not hot["ok"], "쿨러가 턱없이 모자라면 과열로 꺼짐")
	var warm := Bench.run({"CPU": "cpu2", "GPU": "gpu2", "RAM": ["ram2", "ram2"], "COOLER": "cool1", "CASE": "case1"}, fps144)
	ok(warm["cpu_temp"] >= 90 and warm["cpu_temp"] < 100 and warm["notes"].any(func(n): return n.contains("뜨거워")), "쿨러 조금 부족 → 스로틀링")
	var quiet := {"kind": "office", "quiet": 30}
	ok(not Bench.run({"CPU": "cpu1", "GPU": "gpu1", "RAM": ["ram2"], "COOLER": "cool1", "CASE": "case2"}, quiet)["ok"] and Bench.run({"CPU": "cpu1", "GPU": "gpu1", "RAM": ["ram2"], "COOLER": "cool2", "CASE": "case2"}, quiet)["ok"], "기본 쿨러는 시끄러움")
	ok(Bench.run({"CPU": "cpu5", "GPU": "gpu2", "RAM": ["ram3", "ram3"], "COOLER": "cool2", "CASE": "case2"}, {"kind": "render", "min": 8})["ok"], "렌더 8분")
	for req in DB.REQUESTS:   # 모든 손님 목표는 예산 안에서 달성 가능해야 함
		var u: Dictionary = req["use"]
		ok(u["kind"] == "office" or Bench.run({"CPU": "cpu3" if u["kind"] != "game" else "cpu5", "GPU": "gpu6", "RAM": ["ram3", "ram3"], "COOLER": "cool3", "CASE": "case3"}, u)["ratio"] >= 1.0, "달성 가능: " + req["customer"])
	ok(Rules.adjacent(lamp, book) and Rules.fits_at(placed, "mug", "desk", book["x"] + 20, Rules.DESK_Y, book), "인접 · 자기 자리 무시")
	ok(Rules.drop_target("frame", 500, 100) == null and Rules.drop_target("mug", 10, 300) == ["desk", Rules.AREA_X1, Rules.DESK_Y], "놓을 자리")

	# --- 배선 (cables.py) ---
	placed = []
	var mon := Rules.place_slot(placed, "monitor", "desk", 0)
	var kb := Rules.place_slot(placed, "keyboard", "desk", 2)
	var pc := PCBuild.full({"gpu": "gpu1", "psu": "psu1"})
	ok(Rules.port_count("DP", pc) == 1 and Rules.port_count("USB", pc) == 4 and Rules.port_count("DP", PCBuild.new()) == 0, "포트 수")
	var wired := [{"dev": mon, "type": "DP", "port": 0}, {"dev": kb, "type": "USB", "port": 0}]
	ok(Rules.wiring_score(wired, placed) == [0.0, 0, 0] and Rules.wiring_score([wired[1]], placed) == [-10.0, 1, 0], "배선: 다 꽂으면 감점 없음 · 모니터 빠지면 -10")
	var sp := Rules.place_slot(placed, "speaker", "desk", 4)
	var tangled := [{"dev": kb, "type": "AUDIO", "port": 1}, {"dev": sp, "type": "USB", "port": 0}]
	ok(Rules.crossings(tangled, placed) == 1, "꼬임 1")
	ok(Rules.prune(wired, placed, PCBuild.new()).is_empty(), "부품이 없으면 선이 뽑힘")

	var auto := Rules.auto_plug([], placed, pc)
	ok(Rules.wiring_score(auto, placed)[1] == 0 and Rules.auto_plug(auto, placed, pc).size() == auto.size(), "한 번에 꽂기: 다 꽂고, 두 번 눌러도 그대로")

	# --- 채점 (scorer.py) ---
	var dev: Dictionary = DB.REQUESTS.filter(func(r): return r["customer"] == "밤샘 개발자")[0]
	placed = []
	for s in [["lamp_warm", "desk", 0], ["book", "desk", 1], ["monitor", "desk", 2], ["monitor", "desk", 4], ["wall_light", "wall", 0]]:
		Rules.place_slot(placed, s[0], s[1], s[2])
	wired = [{"dev": placed[2], "type": "DP", "port": 0}, {"dev": placed[3], "type": "DP", "port": 1}]
	var syn := Rules.synergies(placed, good)
	ok("독서 콤보" in syn and "균형 조명" in syn and syn.size() == 2, "시너지 %s" % [syn])
	var r := Rules.score(dev, placed, good, wired)
	ok(Rules.kind_of(dev) == "full" and r["parts"]["PC 성능"] == 28.5 and r["parts"]["모니터"] == 10 and not r["parts"].has("배선") and r["stars"] >= 2, "PC + 데스크 의뢰 채점 (기본 쿨러라 빌드가 목표보다 조금 느림) %s" % [r])
	ok("선" in Rules.score(dev, placed, good, [])["line"], "선 안 꽂음")
	Rules.place_slot(placed, "lamp_cool", "desk", 6)
	var bad := Rules.score(dev, placed, PCBuild.full({"psu": "psu1"}), wired)
	ok(bad["parts"]["PC 성능"] == 0 and bad["parts"]["필수 · 금지"] == 7.5 and "VGA" in bad["line"], "금지 소품 · 부팅 실패")

	# --- 배치: 모니터는 벽 쪽 · 키보드는 그 앞 ---
	var arr := [{"id": "monitor", "layer": "desk", "x": 600, "y": Rules.DESK_Y, "z": 0}, {"id": "keyboard", "layer": "desk", "x": 600 + (DB.size_of("monitor").x - DB.size_of("keyboard").x) / 2, "y": Rules.DESK_Y, "z": 250}]
	ok(Rules.layout_score(arr) == 1.0, "키보드가 모니터 바로 앞이면 배치 만점")
	arr[1]["x"] = Rules.AREA_X1
	ok(Rules.layout_score(arr) == 0.5 and Rules.layout_score([]) == 0.0, "키보드가 모니터와 떨어지면 감점")

	# --- 특이 조건 ---
	var tw := [{"id": "keyboard", "layer": "desk", "x": 600, "y": Rules.DESK_Y, "z": 250}, {"id": "mouse_vertical", "layer": "desk", "x": 500, "y": Rules.DESK_Y, "z": 250}]
	ok(Rules.twist_ok({"kind": "left"}, tw) and Rules.twist_ok({"kind": "few", "n": 2}, tw) and not Rules.twist_ok({"kind": "few", "n": 1}, tw), "왼손잡이 · 좁은 책상")
	tw[1]["x"] = 800
	ok(not Rules.twist_ok({"kind": "left"}, tw) and not Rules.twist_ok({"kind": "dual"}, tw), "오른쪽 마우스 · 모니터 1대")

	# --- 가게 (state.py) ---
	Game.new_game()
	ok(Game.money == 300 and Game.todays_requests().size() == 3 and not Game.add_to_cart("cpu3"), "새 게임 · 잠긴 상품")
	Game.add_to_cart("monitor", 2); Game.add_to_cart("monitor", -1)
	var rc := Game.checkout()
	ok(rc["total"] == 13 and Game.money == 287 and Game.stock["monitor"] == 1 and Game.cart.is_empty(), "결제")
	Game.add_to_cart("cpu6", 100)
	ok(Game.checkout().is_empty(), "돈이 모자라면 결제 안 됨")
	Game.cart.clear()
	ok(Game.sell_back("monitor") and Game.money == 293, "반품 반값")
	Game.stars_total = 3
	ok(Game.buy_upgrade("gamer") and Game.add_to_cart("mic"), "가게 돈으로 게이밍 라인 해금")
	Game.stars_total = 0
	Game.cart.clear()
	Game.placed = [{"id": "lamp_warm", "layer": "desk", "x": 306, "y": 210}]
	var before := Game.money
	Game.order_index = 1   # 첫날 둘째 손님 (예산 100, 첫 손님은 본체만)
	var paid_now := Game.settle({"stars": 2})
	ok(paid_now[0] == 100 and Game.money == before + paid_now[0] + paid_now[1] + Game.ACHV["first"][2] and Game.ledger[-1]["cost"] == 4, "정산")
	ok(Game.settle({"stars": 0}) == [40, 0] and Game.settle({"stars": 1})[0] == 80, "실망하면 깎아서 냄 (별0 = 40%, 별1 = 80%)")
	ok(Game.settle({"stars": 1, "boot": "메인보드가 없어요"}) == [0, 0], "안 켜지는 PC는 책상이 예뻐도 0원 · 팁 없음")
	ok(Game.bill.any(func(b): return b[0] == "물건 값"), "정산 내역")
	var up_req: Dictionary = DB.REQUESTS.filter(func(q): return q.has("upgrade"))[0]
	var up_pc := PCBuild.full(up_req["upgrade"]["pc"])
	var up0 := Rules.score(up_req, [], up_pc, [])
	up_pc.remove("GPU"); up_pc.place("gpu4"); up_pc.plug("pcie0"); up_pc.screws["GPU"].fill(true)
	var up1 := Rules.score(up_req, [], up_pc, [])
	ok(Rules.kind_of(up_req) == "upgrade" and up0["stars"] == 0 and up1["stars"] == 3, "업그레이드: 병목 그래픽카드만 바꾸면 별 3개 %s → %s" % [up0["parts"], up1["parts"]])
	var pc_req: Dictionary = DB.REQUESTS.filter(func(q): return q.get("type") == "pc")[0]
	var pr := Rules.score(pc_req, [], PCBuild.full(), [])
	ok(Rules.kind_of(pc_req) == "pc" and pr["parts"].keys() == ["PC 성능", "조립 마감"] and pr["parts"]["조립 마감"] == 30 and pr["total"] > 50, "PC 조립만 의뢰: 성능 + 조립 마감만 채점 %s" % [pr])
	var burn_cool := Game.burn_zone(50, 0.0)
	var burn_hot := Game.burn_zone(88, 0.0)
	ok(burn_cool[1] - burn_cool[0] > burn_hot[1] - burn_hot[0] and Game.burn_grade(0.3, burn_cool) == "early" and Game.burn_grade(0.6, burn_cool) == "good" and Game.burn_grade(0.6, burn_hot) == "hot", "번인: 뜨거우면 적정 구간이 좁음")
	Game.burn = "good"
	var burn_m0 := Game.money
	var burn_p := Game.settle({"stars": 2})
	ok(Game.money - burn_m0 - burn_p[0] - burn_p[1] == Game.burn_money(Game.request()["budget"]) and Game.burn_money(100) == 4 and Game.bill.any(func(b): return b[0] == Game.BURN["good"]), "번인 보너스 정산")
	var ov := PCBuild.full()
	ok(not ov.overloaded() and ov.live and ov.smoke == 0.0, "새 PC: 과부하 없음 · 연기 없음")
	ov.fumes["zap"] = true
	ov.smoke_tick(2.0)
	ov.live = false
	ov.smoke_tick(2.0)
	ok(is_equal_approx(ov.smoke, 2.0 * PCBuild.SMOKE_RATE) and ov.fumes.is_empty() and ov.post()[0] == -1, "켠 채 만지면 연기, 스위치 O면 멈추고 안 켜짐")
	Game.burn = "hot"
	ok(Game.burn_money(100) == -4, "번인 과열 감점")
	var pro: Dictionary = DB.REQUESTS.filter(func(q): return q.get("needs", "") == "premium")[0]
	Game.upgrades.erase("premium")
	ok(Game.needs_text(pro) == "하이엔드 부품 거래처", "해금 힌트")
	Game.upgrades["premium"] = true
	ok(Game.needs_text(pro) == "", "해금하면 힌트 없음")
	Game.upgrades.erase("premium")
	Game.burn = ""
	Game.computer().oc = 9   # 칩이 못 버티는 클럭에서 번인을 건너뛰면 반드시 A/S
	Game.skip_burn()
	ok(Game.burn == "skip_as" and Game.burn_money(100) == -8, "번인 생략: 불안정하면 A/S %s" % Game.burn)
	Game.computer().oc = 0
	Game.burn = ""
	Game.history["자취 1년차 대학생"] = 3
	var regular: Dictionary = DB.REQUESTS.filter(func(q): return q.get("returns", false) and q["customer"] == "자취 1년차 대학생")[0]
	ok("과제" in Game.lines(regular)[0], "단골 대사")

	# --- 수리 의뢰: 고장 난 채로 와서, 원인을 고치면 별 3개 ---
	var fixes := {"재택근무 회사원": func(b: PCBuild): b.faults.erase("monitor_mb"),
		"웹소설 작가": func(b: PCBuild): b.faults.erase("cpu_fan"),
		"동네 카페 사장님": func(b: PCBuild): b.wobbly = "",   # 반쯤 빠진 RAM을 꾹 (조립 화면)
		"손녀 바보 할머니": func(b: PCBuild): b.faults.clear(),
		"은퇴한 교수님": func(b: PCBuild): b.faults.erase("cap_bulge"),
		"프로게이머 지망생": func(b: PCBuild):   # 쿨러 떼기 → 굳은 구리스 닦기 → 새로 바르기 → 쿨러 → BIOS XMP
			b.remove("COOLER")
			b.apply_paste()
			b.place("cool2")
			b.screws["COOLER"].fill(true)
			b.faults.erase("xmp_off")
			for k in [[0, 1], [2, 3]]:   # A1 · B1 → A2 · B2로 옮겨 꽂기 (조립 화면)
				b.place_used(b.remove("RAM", k[0])[0], k[1]),
		"첫 조립한 공대생": func(b: PCBuild):   # 빠진 전원 버튼선 · CPU 8핀을 직접 꽂기 (조립 화면)
			b.plug("front")
			b.plug("cpu8"),
		"세무사 사무실 실장님": func(b: PCBuild): b.faults.erase("cmos_battery")}
	var fix_any := func(b: PCBuild):   # 반쯤 빠진 건 꾹 · 빠진 선은 꽂고 · 굳은 구리스는 쿨러 떼고 다시 바름 · 나머지는 고친 셈
		b.wobbly = ""
		if b.faults.has("paste_dry"):
			var cool: String = b.parts["COOLER"]
			b.remove("COOLER")
			b.apply_paste()
			b.place(cool)
			b.screws["COOLER"].fill(true)
		for c in b.cable_targets():
			b.plug(c)
		b.faults.clear()
	var hidden_seen := 0
	for i in DB.REQUESTS.size():
		var q: Dictionary = DB.REQUESTS[i]
		if not q.has("repair"):
			continue
		Game.day = q["day"]
		Game.order_index = Game.todays_requests().find(q)
		Game.reset_order()
		ok(Game.spent() == 0 and Rules.score(q, [], Game.pc, [])["stars"] == 0 and Game.difficulty(q) >= 1, "수리 전엔 증상: " + q["customer"])
		fixes.get(q["customer"] if q["day"] <= 5 else "", fix_any).call(Game.pc)   # 6일차부터는 고장 종류대로 고침
		var rs := Rules.score(q, [], Game.pc, [])
		ok(rs["stars"] == 3 and Game.spent() <= q["budget"], "수리 후 %s %s 비용 %d" % [q["customer"], rs, Game.spent()])
		if Game.hidden != "" and Game.pc.faults.has(Game.hidden):   # 숨은 고장: 놓치면 -1, 고치고 손님이 받아 주면 +수리비
			ok(Game.pc.faults.has(Game.hidden) and Game.hidden_bill()[1] == -1, "숨은 고장 놓침 감점: " + q["customer"])
			Game.pc.faults.erase(Game.hidden)
			Game.hidden_state = "yes"
			ok(Game.hidden_bill()[1] == Game.HIDDEN_POOL[Game.hidden], "숨은 고장 추가 수리비")
			hidden_seen += 1
	ok(hidden_seen >= 1, "숨은 고장이 나오는 수리 의뢰가 하나 이상")
	var old: Dictionary = Game.pc.remove("RAM", Game.pc.ram.map(func(r): return r != "").find(true))[0]   # 손님 헌 RAM은 상태째로 나옴 → 중고 창고에 남아 다음에 씀
	ok(old["id"] in ["ram1", "ram2"] and old["paid"] == 0 and old["cond"] < 100, "손님 헌 부품 %s" % [old])

	# --- 중고 · 노후화 ---
	Game.new_game()
	Game.money = 999
	var os := Game.offers()
	ok(os.size() == 3 and Game.offers() == os, "오늘 매물 3개 (날짜로 고정)")
	ok(Game.buy_offer(os[0]) and Game.used.size() == 1 and Game.offers().size() == 2 and Game.money == 999 - os[0]["price"], "중고 구매")
	var lie_seen := false
	for dd in range(1, 40):   # 판매자 말과 실제 상태가 다른 매물이 있어야 '모르면 손해'
		Game.day = dd
		for o in Game.offers():
			lie_seen = lie_seen or (o["claim"].contains("새것") and o["cond"] < 55)
	ok(lie_seen, "상태를 부풀린 매물")
	var oldpsu := PCBuild.full({"case": "case3", "cpu": "cpu5", "mb": "mb1", "cooler": "cool2", "gpu": "gpu3", "psu": "psu3"})
	var fps_use := {"kind": "game", "genre": "fps", "res": "1080p", "fps": 144}
	ok(not Bench.run(Bench.parts_of(oldpsu), fps_use).get("shutdown", false), "새 파워는 버팀")
	oldpsu.used["PSU"] = {"id": "psu3", "cond": 25, "paid": 4, "known": false}
	ok(Bench.run(Bench.parts_of(oldpsu), fps_use).get("shutdown", false), "낡은 파워(25%)는 부하에 꺼짐")
	oldpsu.used["COOLER"] = {"id": "cool2", "cond": 40, "paid": 1, "known": false}
	oldpsu.used.erase("PSU")
	var worn := Bench.run(Bench.parts_of(oldpsu), fps_use)
	ok(worn["cpu_temp"] > Bench.run(Bench.parts_of(PCBuild.full({"case": "case3", "cpu": "cpu5", "mb": "mb1", "cooler": "cool2", "gpu": "gpu3", "psu": "psu3"})), fps_use)["cpu_temp"], "낡은 쿨러는 더 뜨거움")
	Game.pc = oldpsu
	ok(Game.spent() == 1 + DB.PARTS["case3"]["price"] + DB.PARTS["cpu5"]["price"] + DB.PARTS["mb1"]["price"] + DB.PARTS["gpu3"]["price"] + DB.PARTS["psu3"]["price"] + DB.PARTS["ram2"]["price"] * 2 + DB.PARTS["ssd1"]["price"], "중고는 산 값으로 계산 %d" % Game.spent())
	Game.new_game()

	# --- 도감 · 업적 · 일일 목표 ---
	Game.new_game()
	for q in DB.REQUESTS:
		if q.has("repair") and q["customer"] == "동네 카페 사장님":
			Game.day = q["day"]
			Game.order_index = Game.todays_requests().find(q)
	Game.ledger = []
	Game.reset_order()
	Game.pc.faults.clear()
	Game.pc.wobbly = ""   # 반쯤 빠진 RAM 꾹
	var m0 := Game.money
	Game.settle(Rules.score(Game.request(), [], Game.pc, []))
	ok(Game.dex.has("f:ram_seat") and Game.dex.has("p:cpu6") and Game.achv.has("first") and "first" in Game.new_achv, "도감 · 첫 납품 업적 %s" % [Game.new_achv])
	ok("silent" in Game.new_achv and Game.money == m0 + Game.ledger[0]["pay"] + Game.ledger[0]["tip"] + Game.bill[3][1] + Game.bill[4][1] + Game.new_achv.reduce(func(a, k): return a + Game.ACHV[k][2], 0), "업적 보상 (조용한 사무용 PC라 숨죽인 PC도)")
	ok(Game.bill[4][1] == 2, "힌트 없이 고치면 명탐정 보너스")
	Game.day = 4   # 목표: 수리 의뢰 별 3개 (카페 수리는 5일차 장부지만 목표 판정만 봄)
	ok(Game.daily()[2] == "repair3" and Game.daily_done() and Game.claim_daily() == Game.daily()[1] and Game.claim_daily() == 0, "일일 목표 보상은 한 번만")

	# --- 큰 목표 · 손님 이야기 ---
	ok(Game.visits["동네 카페 사장님"] == [3] and Game.epilogue("동네 카페 사장님").contains("두 배"), "단골 기록 · 좋은 뒷이야기")
	Game.history["웹소설 작가"] = 0
	ok(Game.epilogue("웹소설 작가").contains("휴재"), "나쁜 뒷이야기")
	Game.money = Game.goal() - 1
	ok(not Game.goal_met(), "목표 미달")
	for nm in DB.REQUESTS.map(func(q): return q["customer"]):
		ok(DB.STORY["epilogue"].has(nm), "뒷이야기 있음: " + nm)
	for q in DB.REQUESTS:
		ok(DB._has("pixellab/ep_%s_good" % q["face"]) and DB._has("pixellab/ep_%s_bad" % q["face"]), "뒷이야기 그림: " + q["customer"])

	# --- 내장 그래픽: 사무용은 그래픽카드 없이 ---
	var office := PCBuild.full({"cpu": "cpu6", "mb": "mb2", "cooler": "cool1", "ram": ["ram2", "ram2"]})
	office.remove("GPU")
	ok(office.boots() and Rules.port_count("DP", office) == 1 and Rules.port_count("HDMI", office) == 1, "내장 그래픽이면 그래픽카드 없이 부팅")
	ok(Bench.run(Bench.parts_of(office), {"kind": "office"})["ok"], "사무용 테스트 OK")
	ok(Bench.run(Bench.parts_of(office), {"kind": "game", "genre": "fps", "res": "1080p", "fps": 144})["value"] < 60, "내장 그래픽으로 게임은 힘듦")
	var amd := PCBuild.full({"cpu": "cpu4", "mb": "mb1"})
	amd.remove("GPU")
	ok(amd.post()[0] == 2 and "내장" in amd.post()[1] and not Bench.run(Bench.parts_of(amd), {"kind": "office"}).has("noise"), "내장 그래픽 없는 CPU는 그래픽카드 필요")

	# --- 확장 부품 수치 ---
	var fps144s := {"kind": "game", "genre": "fps", "res": "1080p", "fps": 144, "stream": true}
	var base_pc := {"CPU": "cpu2", "GPU": "gpu1", "RAM": ["ram2", "ram2"], "COOLER": "cool2", "CASE": "case2", "MB": "mb3", "PSU": "psu3"}
	var with_enc := base_pc.duplicate()
	with_enc["GPU"] = "gpu8"
	ok(Bench.run(with_enc, fps144s)["cpu_fps"] > Bench.run(base_pc, fps144s)["cpu_fps"], "인코더 있는 그래픽카드는 방송 부담이 적음")
	var weak_mb := base_pc.duplicate()
	weak_mb["MB"] = "mb6"
	ok(Bench.run(weak_mb, fps144s)["cpu_fps"] < Bench.run(base_pc, fps144s)["cpu_fps"] and "VRM" in " ".join(Bench.run(weak_mb, fps144s)["notes"]), "약한 보드 전원부")
	var fast := base_pc.duplicate()
	fast["RAM"] = ["ram6", "ram6"]
	ok(Bench.run(fast, fps144s)["cpu_fps"] > Bench.run(base_pc, fps144s)["cpu_fps"], "빠른 RAM")
	var fake := base_pc.duplicate()
	fake["GPU"] = "gpu9"
	fake["PSU"] = "psu8"
	ok(Bench.run(fake, fps144s).get("shutdown", false), "인증 없는 700W는 부하에 꺼짐")
	var silent := base_pc.duplicate()
	silent["CASE"] = "case8"
	ok(Bench.run(silent, {"kind": "office"})["noise"] <= Bench.run(base_pc, {"kind": "office"})["noise"] - 4, "방음 케이스 -4dB")
	var bl := PCBuild.full()
	ok(bl.blockers("MB").size() >= 4 and bl.blockers("CASE") == ["MB", "PSU"] and bl.blockers("GPU").is_empty(), "위에 꽂힌 것부터 빼기 %s" % [bl.blockers("CASE")])

	# --- 오디오 잭 색: 틀려도 꽂히지만 소리 안 남 ---
	var spk := {"id": "speaker"}
	var tt := {"id": "turntable"}
	ok(Rules.mute([{"dev": spk, "type": "AUDIO", "port": 0}, {"dev": {"id": "headset"}, "type": "AUDIO", "port": 1}]).is_empty(), "초록을 스피커가 쓰면 헤드셋은 봐줌")
	ok(Rules.mute([{"dev": spk, "type": "AUDIO", "port": 0}, {"dev": tt, "type": "AUDIO", "port": 2}]).is_empty(), "스피커 초록 · 턴테이블 파랑 = 소리 남")
	ok(Rules.mute([{"dev": spk, "type": "AUDIO", "port": 1}]).size() == 1 and Rules.wiring_score([{"dev": spk, "type": "AUDIO", "port": 1}], [spk])[0] == -Rules.WIRE_PEN, "스피커를 분홍(마이크)에 → 소리 안 남 · 감점")

	var mpair := {"id": "mouse_gaming", "paired": false}
	ok(Rules.wiring_score([{"dev": mpair, "type": "USB", "port": 0}], [mpair])[1] == 1, "페어링 안 한 무선 마우스 = 안 꽂은 셈")

	# --- USB 허브 ---
	var hubp := {"id": "usb_hub"}
	var kbh := {"id": "keyboard"}
	var on_hub := [{"dev": kbh, "type": "HUB", "port": 0}]
	ok(Rules.wiring_score(on_hub, [hubp, kbh])[1] == 2, "허브 선 안 꽂으면 허브에 꽂은 키보드도 안 됨")
	ok(Rules.wiring_score(on_hub + [{"dev": hubp, "type": "USB", "port": 0}], [hubp, kbh])[1] == 0, "허브 켜지면 다 됨")
	ok(Rules.prune(on_hub, [kbh], PCBuild.full()).is_empty(), "허브 치우면 허브 선도 뽑힘")

	# --- F_PANEL: 틀려도 꽂히고 증상으로 ---
	var fpc := PCBuild.full()
	ok(fpc.power_pins() and fpc.led_bad() == 0, "자동(예전 저장)은 다 맞게")
	fpc.fp_hand = true
	fpc.fpanel = {"RESET": [1, false], "PLED": [0, true]}
	ok(fpc.power_pins() and fpc.led_bad() == 2, "리셋 선을 전원 자리에 → 켜짐 · LED 거꾸로/빠짐 2")
	fpc.fpanel = {"PWR_SW": [3, false]}
	ok(not fpc.power_pins() and fpc.post()[0] == -1, "전원 선이 리셋 자리 → 안 켜짐")

	# --- 모니터 암: 집게는 제자리, 모니터가 팔 길이보다 멀어지면 집게가 따라감 ---
	var mp := []
	var mon_a := Rules.place_slot(mp, "monitor_144", "desk", 2)
	var arm_p := {"id": "monitor_arm", "layer": "desk", "host": mon_a}
	Rules.mount_pos(arm_p)
	mp.append(arm_p)
	var x0: int = arm_p["x"]
	mon_a["x"] += 60
	Rules.sync_mounts(mp)
	ok(arm_p["x"] == x0, "조금 옮기면 집게는 그대로")
	ok(Rules.vesa_loose(arm_p) == 0 and Rules.vesa_loose({"vesa": [1.0, 0.5, 1.0, 0.0]}) == 2, "VESA 덜 조인 나사 수")
	mon_a["x"] += 400
	Rules.sync_mounts(mp)
	ok(absf(arm_p["x"] - Rules.center_x(mon_a)) <= Rules.ARM_REACH and "모니터 암 정리" in Rules.synergies(mp, PCBuild.new()), "멀리 옮기면 집게가 미끄러져 따라옴")

	# --- 고장 난 중고 · 새 제품만 손님 ---
	var dead_seen := false
	for dd in range(1, 30):
		Game.day = dd
		dead_seen = dead_seen or Game.offers().any(func(o): return o["dead"])
	ok(dead_seen, "가끔 아예 안 되는 중고")
	Game.day = 1
	var dpc := PCBuild.full()
	dpc.used["GPU"] = {"id": "gpu2", "cond": 80, "paid": 20, "known": false, "dead": true}
	ok(dpc.post()[0] == 2 and not "고장" in dpc.post()[1], "고장 난 중고 그래픽카드: VGA 불 (원인은 안 알려 줌)")
	var newonly: Dictionary = DB.REQUESTS.filter(func(q): return q.get("used", "") == "new")[0]
	var upc := PCBuild.full()
	upc.used["RAM1"] = {"id": "ram2", "cond": 90, "paid": 3, "known": true}
	ok("새 제품" in Rules.score(newonly, [], upc, [])["line"], "새 제품만 손님에게 중고")

	# --- 손님 말투 ---
	for q in DB.REQUESTS:
		ok(DB.VOICES["who"].has(q["customer"]), "말투 없는 손님: " + q["customer"])
	var lord := {"customer": "건물주", "day": 10}
	ok(DB.say(lord, "loud") == "귀에 거슬리는군." and DB.say({}, "loud") == "소리가 좀 신경 쓰이네요.", "말투별 대사 · 이름 없는 손님은 기본")
	ok(DB.say({"customer": "새내기 스트리머", "day": 5}, "ask") != DB.say({"customer": "새내기 스트리머", "day": 3}, "ask"), "다시 온 손님은 다른 말")
	I18n.lang = "en"
	var said := []
	for k in DB.VOICES["say"]:
		said += DB.VOICES["say"][k].values().map(func(s): return s % ("쿠키 병" if "%s" in s else 20) if "%" in s else s)
	for w in DB.VOICES["who"].values():
		said += w["ask"] + w["best"]
	for q in DB.REQUESTS:
		said += q.get("lines", []) + q.get("lines_good", []) + q.get("lines_bad", []) + [q["customer"]]
	for d in DB.DAYS.values():
		said += [d["news"], d["hint"]]
	for s in said:
		ok(I18n._ko.search(I18n.t(s)) == null and not "{" in I18n.t(s), "영어 없는 대사: %s → %s" % [s, I18n.t(s)])
	I18n.lang = "ko"

	# --- 저장 ---
	Game.pc = PCBuild.full()
	Game.placed = []
	var m2 := Rules.place_slot(Game.placed, "monitor", "desk", 2)
	Game.cables = [{"dev": m2, "type": "DP", "port": 0}]
	Game.cart = {"book": 1}
	var money_then := Game.money
	Game.save("build")
	Game.new_game()
	ok(Game.load_save() == "build" and Game.money == money_then and Game.cart == {"book": 1} and Game.pc.boots()
		and is_same(Game.cables[0]["dev"], Game.placed[0]) and Game.placed[0]["x"] is int, "저장 · 이어하기")
	Game.delete_save()

	# --- PixelLab 아이콘 대응표: 모든 id가 실제 물건이고 그림이 있으면 그걸 씀 ---
	for id in DB.PARTS:   # 부품마다 자기 그림 (빌려 쓰지 않음) · 조립 화면 그림도 있음
		if DB.PARTS[id]["type"] not in ["BRACE", "LCD"]:
			ok(DB.px(id) == "pixellab/" + id, "부품 아이콘: %s → %s" % [id, DB.px(id)])
		if DB.PARTS[id]["type"] not in ["CASE", "FAN", "BRACE", "LCD"]:
			ok(DB._has("pixellab/" + DB.inb(id)), "조립 그림: " + DB.inb(id))
	for k in range(1, 13):   # 케이스마다 책상 정면 · 조립 옆모습 그림
		ok(DB._has("pixellab/front_case%d" % k) and DB._has("pixellab/side_case%d" % k), "케이스 그림 case%d" % k)
	var tiny := PCBuild.new()
	tiny.place("case10")
	ok(PCBuild.full({"case": "case10", "mb": "mb10", "cooler": "cool1", "gpu": "gpu11", "ram": ["ram8", "ram8"], "psu": "psu9"}).boots() and "안 들어가요" in tiny.check("mb11"), "3차 부품: 손잡이 미니 케이스 조립 · ATX는 안 들어감")
	for id in DB.ITEMS:   # 모든 소품이 새 화풍 (쇼핑 아이콘 = 책상 배치 그림)
		ok(DB.skin(id) != id, "새 화풍 그림 없음: " + id)
		if DB.ITEMS[id].get("godot", false):   # 2차 소품 40개: 실제 크기 그림 + 위에서 본 그림
			ok(DB._has(id) and DB._has("pixellab/top_" + id), "소품 크기 · 위에서 본 그림: " + id)
			ok(absf(DB.size_of(id).x - Rules.foot_of(id).x) <= 2, "정면 폭 = 책상 폭: " + id)
	ok(DB.skin("mug__c1") == "pixellab/mug__c1" and DB.skin("top_mug") == "pixellab/top_mug" and DB.skin("inb_gpu3") == "pixellab/inb_gpu3", "색 · 위에서 본 그림 · 조립 그림도 PixelLab")

	# --- 수리 점검비: 정면 빼고 2곳까지 무료, 그다음 화면마다 1만 ---
	Game.looks = {1: true, 2: true}
	ok(Game.look_cost() == 0, "무료 점검 2곳")
	Game.looks[3] = true
	Game.looks[4] = true
	ok(Game.look_cost() == 2 * Game.LOOK_FEE, "점검비")
	Game.reset_order()
	ok(Game.looks.is_empty(), "다음 손님은 점검 새로")

	# --- 손님 전화 (돌발): 첫날은 없고, 둘째 날부터 가끔. 전화 내용이 의뢰에 반영되고 다음 손님 땐 사라짐 ---
	Game.new_game()
	var plans := {}   # 판마다 다른 손님에게 전화 · 숨은 고장, 같은 판에선 늘 같음
	for l in [1, 1, 2, 3, 4, 5]:
		Game.luck = l
		var plan := []
		for d in [2, 3, 4, 5]:
			Game.day = d
			for i in Game.todays_requests().size():
				Game.order_index = i
				Game.reset_order()
				Game.checkouts = 1
				plan.append([Game.call_due(), Game.hidden])
		ok(not plans.has(l) or plans[l] == plan, "같은 판은 전화 · 숨은 고장이 그대로")
		plans[l] = plan
	ok(plans.values().any(func(x): return x != plans[1]), "판마다 전화 · 숨은 고장이 달라짐")
	Game.luck = 77
	Game.save("day_end")
	Game.luck = 0
	Game.load_save()
	ok(Game.luck == 77, "이어하기는 같은 판")
	Game.delete_save()
	Game.new_game()
	Game.luck = 0
	var calls := 0
	for d in [1, 2, 3, 4, 5]:
		Game.day = d
		for i in Game.todays_requests().size():
			Game.order_index = i
			Game.reset_order()
			ok(not Game.call_due(), "결제 전엔 전화 없음")
			Game.checkouts = 1
			if not Game.call_due():
				continue
			ok(d >= 2, "첫날은 전화 없음")
			calls += 1
			var base: Dictionary = Game.todays_requests()[i]
			Game.take_call()
			var now := Game.request()
			ok(now["budget"] < base["budget"] or now["required"].size() > base["required"].size(), "전화 반영: %s" % now["call"])
			ok(not Game.call_due() and Game.need_text(now) != "", "전화는 한 번만")
			Game.reset_order()
			ok(not Game.request().has("call"), "다음 주문엔 원래대로")
	ok(calls >= 3, "전화가 여러 번 옴: %d" % calls)

	# --- 창고: 미리 조립 PC 랙 (켜지는 것만 · 조건 맞을 때만 · 보관료) · 내 책상 전시 ---
	Game.new_game()
	var fit_i := Game.todays_requests().find(Game.todays_requests().filter(func(q): return not q.has("repair") and q.get("use", {}).get("kind", "office") == "office")[0])
	Game.order_index = fit_i
	Game.reset_order()
	ok(Game.shelve() != "", "빈 조립대는 보관 못 함")
	Game.pc = PCBuild.full()
	Game.pc.remove("SSD")
	ok("켜지는" in Game.shelve(), "안 켜지는 PC 보관 못 함")
	Game.pc = PCBuild.full()
	ok(Game.shelve() == "" and Game.shelf.size() == 1 and not Game.pc.has("CASE"), "보관")
	var fee_m := Game.money
	ok(Game.pay_shelf_fee() == Game.SHELF_FEE and Game.money == fee_m - Game.SHELF_FEE, "보관료")
	Game.order_mod = {"budget": 999}   # 사무용 손님 예산(100)으론 기본 PC가 비쌈 → 예산 검사는 아래에서
	ok(Game.shelf_fits(0) and Game.unshelve(0) == "" and Game.pc.boots() and Game.shelf.is_empty(), "맞는 손님에게 꺼내기")
	ok(Game.shelve() == "", "다시 보관")
	Game.order_mod = {}
	ok(Game.unshelve(0) == "" and Game.money_left() < 0 and Game.pc.has("CASE"), "예산 넘어도 꺼냄 (넘은 만큼 가게 돈)")
	Game.shelve()
	Game.order_mod = {"use": {"kind": "game", "genre": "open", "res": "4K", "fps": 240}}
	ok(not Game.shelf_fits(0) and Game.unshelve(0) != "" and Game.shelf.size() == 1, "안 맞는 손님엔 못 꺼냄")
	Game.order_mod = {"used": "new"}
	Game.shelf[0]["used"] = {"GPU": {"id": "gpu2", "cond": 80, "paid": 3, "known": true}}
	ok(not Game.shelf_fits(0), "새 제품만 손님엔 중고 든 PC 안 됨")
	Game.order_mod = {}
	Game.pc_to_desk(0)
	ok(Game.shelf.is_empty() and Game.my_desk["pc"]["parts"].has("CASE"), "진열대 PC → 내 책상")
	Game.order_index = Game.todays_requests().size()   # 영업 마감 뒤
	Game.stock["mug"] = 1
	Game.enter_mine()
	ok(Game.mine and Game.request()["customer"] == "내 책상" and Game.pc.boots() and Game.money_left() > 9000, "내 책상 꾸미기: 예산 제한 없음 · 내 PC")
	Game.take("mug")
	Rules.place_slot(Game.placed, "mug", "desk", 2)
	Game.save("desk")
	ok(Game.peek()["mode"] == "day_end" and Game.peek()["order"] == null, "꾸미는 중 저장은 영업 마감으로")
	Game.exit_mine()
	ok(not Game.mine and Game.placed.is_empty() and Game.my_desk["placed"].size() == 1, "나오면 내 책상 보관")
	Game.save("day_end")
	Game.new_game()
	Game.load_save()
	ok(Game.shelf.is_empty() and Game.my_desk["placed"].size() == 1 and PCBuild.from_dict(Game.my_desk["pc"]).boots() and not Game.mine, "창고 · 내 책상 저장 · 불러오기")
	Game.delete_save()

	Game.day = 1
	ok(Rules.kind_of(Game.todays_requests()[0]) == "pc", "첫 손님은 본체만 (처음 10분은 가볍게)")
	print("godot rules ok" if failed == 0 else "godot rules FAILED: %d" % failed)
	quit(1 if failed else 0)
