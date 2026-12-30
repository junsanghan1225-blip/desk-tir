extends "res://godot/smoke.gd"
## 전체 흐름 자동 플레이: 1일차 아침 → 10일차 엔딩까지 실제 화면을 눌러 한 판을 끝내고, 손님마다 한 줄(JSON)씩 기록.
## 실행: godot --headless --path . --script godot/playtest.gd -- <성향> <시드> <조합표.json> <결과.jsonl>
## 조합표는 godot/playtest_builds.gd 로 만든다. 성향별 실수 확률 · 걸리는 시간은 '가정'이다 (사람이 아님).

const WHO := {   # miss: 짐작 · 손재주 실수 / tidy·burn·brace: 그 단계를 할 확률 / hidden: 숨은 고장을 찾을 확률 / plan: 부품 고르는 여유
	"초보": {"miss": 0.35, "tidy": 0.4, "burn": 0.6, "brace": 0.3, "hidden": 0.35, "xmp": 0.6, "off": 0.3, "plan": ["under", "tight", "safe", "over"], "extra": 1, "keep": 60},
	"보통": {"miss": 0.15, "tidy": 0.8, "burn": 0.8, "brace": 0.7, "hidden": 0.6, "xmp": 0.9, "off": 0.7, "plan": ["tight", "safe", "safe", "over"], "extra": 2, "keep": 40},
	"숙련": {"miss": 0.03, "tidy": 1.0, "burn": 1.0, "brace": 1.0, "hidden": 0.95, "xmp": 1.0, "off": 1.0, "plan": ["tight"], "extra": 4, "keep": 20},
	"급함": {"miss": 0.15, "tidy": 0.0, "burn": 0.0, "brace": 0.2, "hidden": 0.1, "xmp": 0.7, "off": 0.2, "plan": ["tight", "tight", "safe"], "extra": 0, "keep": 40},
	"빈손": {"miss": 0.0, "tidy": 0.0, "burn": 0.0, "brace": 0.0, "hidden": 0.0, "xmp": 0.0, "off": 0.0, "plan": ["tight"], "extra": 0, "keep": 0},   # 점검용: 아무것도 안 사고 바로 납품
}
var who := ""
var w := {}
var builds := {}
var out: FileAccess
var n := {}        # 이번 손님 동안 누른 횟수 {tap, drag, hold, talk, stage별 초}
var stage := ""
var notes := []    # 이상한 일


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	who = a[0]
	w = WHO[who]
	seed(int(a[1]))
	builds = DB.ints(JSON.parse_string(FileAccess.get_file_as_string(a[2])))
	out = FileAccess.open(a[3], FileAccess.WRITE)
	Game.SAVE_PATH = "user://pt_%s_%s.json" % [who.to_utf8_buffer().hex_encode(), a[1]]
	Game.delete_save()
	main = load("res://godot/main.tscn").instantiate()
	root.add_child(main)
	run()


# ---------- 기록 ----------
func did(kind: String, sec: float) -> void:
	n[kind] = n.get(kind, 0) + 1
	n["s_" + stage] = n.get("s_" + stage, 0.0) + sec
	if Game.repairing() and main.stack[0] == main.modes["build"]:
		Game.pc.smoke_tick(sec)   # 연기는 사람이 걸릴 시간만큼 짙어짐


func tap(r: Array, right := false) -> void:
	super(r, right)
	did("tap", 1.0)


func drag(a: Array, b: Array) -> void:
	super(a, b)
	did("drag", 1.8)


func talk(sec := 2.5) -> void:   # 눌러서 읽고 넘기기
	super.tap([0, 0, 100, 100])
	did("talk", sec)


func check(cond: bool, what := "") -> void:
	if not cond:
		notes.append(what)


func miss() -> bool:
	return randf() < w["miss"]


func b():
	return main.modes["build"]


func write(d: Dictionary) -> void:
	out.store_line(JSON.stringify(d))
	out.flush()


func frames(k := 2) -> void:
	for i in k:
		await process_frame


# ---------- 쇼핑 ----------
## 실제 쇼핑 화면에서 찾아 담기. 못 사면(잠김 · 없음) false
func pick(id: String, count := 1) -> bool:
	var shop = main.modes["shop"]
	if not Game.unlocked(DB.spec(id)):
		return false
	var cat: String = "parts" if DB.PARTS.has(id) else DB.ITEMS[id]["cat"]
	if shop.cat != cat:
		tap(shop.cat_rect(shop.CATS.find_custom(func(c): return c[0] == cat)))
	if cat == "parts" and shop.part_type != DB.PARTS[id]["type"]:
		tap(shop.sub_rect(shop.PART_TYPES.find_custom(func(c): return c[0] == DB.PARTS[id]["type"])))
	while shop.page > 0:
		tap(shop.BTN_PREV)
	while not id in shop.visible():
		var was: int = shop.page
		tap(shop.BTN_NEXT)
		if shop.page == was:
			notes.append("쇼핑에서 못 찾음 " + id)
			return false
	did("think", 5.0)   # 카드 비교하는 시간
	for i in count:
		tap(shop.card_rect(shop.visible().find(id)), true)
	return true


## 필요한 것 {id: 개수}에서 창고에 있는 건 빼고 산다
func buy(need: Dictionary) -> bool:
	stage = "shop"
	var total := 0
	for id in need:
		total += maxi(0, need[id] - Game.stock.get(id, 0)) * Game.price_of(id)
	if total == 0:
		return true
	if total + Game.SHIP_FEE > Game.money:
		return false
	var shop = main.modes["shop"]
	if main.top() != shop:
		main.go("shop")
		did("tap", 1.0)
	for id in need:
		if need[id] > Game.stock.get(id, 0):
			pick(id, need[id] - Game.stock.get(id, 0))
	tap(shop.BTN_PAY)
	if main.top() == main.modes["receipt"]:
		tap(main.modes["receipt"].BTN_OK)
	else:
		notes.append("결제 안 됨: " + shop.toast)
	return true


# ---------- 조립 ----------
func put_in(id: String, to: Array) -> bool:
	var bd = b()
	for guard in 12:
		if id in bd.inv_ids() or bd.inv_all().is_empty():
			break
		var was: int = bd.page
		tap(bd.BTN_NEXT)
		if bd.page == was:
			while bd.page > 0:
				tap(bd.BTN_PREV)
	var i: int = bd.inv_ids().find(id)
	if i < 0:
		return false
	drag(bd.inv_row(i), to)
	return true


func do_orient() -> void:
	var o = main.modes["orient"]
	if main.top() != o:
		return
	if miss():
		tap(o.BTN_DROP)
	while o.rot != o.mark:
		tap(o.CPU)
	tap(o.BTN_DROP)
	o.done_t -= 1000
	talk(0.6)


func do_paste() -> void:
	var pa = main.modes["paste"]
	tap(b().PASTE_ROW)
	if main.top() != pa:
		notes.append("구리스 못 엶: " + b().toast)
		return
	main.mouse = pa.center(pa.CPU)
	pa.down(main.mouse.x, main.mouse.y, false)
	pa.t0 -= int(clampf(randfn(0.52, 0.03 + 0.4 * w["miss"]), 0.02, 0.98) * pa.FILL * 1000)
	pa.up(main.mouse.x, main.mouse.y)
	did("hold", 2.0)
	pa.done_t -= 1000
	talk(0.6)


func do_slot() -> void:
	var sl = main.modes["slot"]
	if main.top() != sl:
		return
	for k in 4:
		if k < 3 and randf() < w["miss"] + 0.03 * Game.day:   # 날마다 더 흔들림
			slot_in(60, 1.0)
			did("drag", 2.5)
		else:
			break
	slot_in(0, 0.05 if randf() < w["miss"] * 0.4 else 1.0)
	did("drag", 2.5)
	if sl.done_t == 0:
		notes.append("그래픽카드 못 꽂음")
		b().seat.erase("GPU")
		main.pop()
		return
	sl.done_t -= 1000
	talk(0.6)


func do_fpanel() -> void:
	var fp = main.modes["fpanel"]
	if main.top() != fp:
		return
	var order := PCBuild.FP_WIRES.duplicate()
	for wire in order:
		if wire in ["PLED", "HDD_LED"] and fp.flip[wire] and not miss():
			tap(fp.home(PCBuild.FP_WIRES.find(wire)))
		drag(fp.home(PCBuild.FP_WIRES.find(wire)), fp.SLOTS[PCBuild.FP_SLOT[wire]])
	tap(fp.BTN_DONE)


func press_seats() -> void:
	for k in b().seat.keys():
		tap(b().seat_rect(k))


func screws() -> void:
	var bd = b()
	if Game.pc.loose().is_empty():
		return
	tap(bd.BTN_DRIVER)
	for s in bd.screw_points():
		if not Game.pc.screws[s[0]][s[1]]:
			var p: Vector2 = s[2]
			tap([p.x - 1, p.y - 1, p.x + 1, p.y + 1])
			n["screw"] = n.get("screw", 0) + 1
	tap(bd.BTN_DRIVER)
	if not Game.pc.loose().is_empty():
		notes.append("안 조여지는 나사 %s" % [Game.pc.loose()])


func plug_all() -> void:
	for c in Game.pc.cable_targets():
		if Game.pc.cables.has(c):
			continue
		drag(b().psu_port(c), b().socket_rect(c))
		if c == "front":
			do_fpanel()
		press_seats()


func tidy() -> void:
	var bd = b()
	for guard in 6:
		var left: Array = bd.messy()
		if left.is_empty():
			break
		left.sort_custom(func(x, y): return not Game.pc.ties.has(x) and Game.pc.ties.has(y))   # 안 만진 선부터
		for k in [1.0, 0.7, 0.4]:   # 한가운데가 부품(지지대)에 가리면 다른 곳을 잡음
			var p: Vector2 = bd.cable_pts(left[0])[0].lerp(bd.cable_pts(left[0])[1], k)
			bd.down(p.x, p.y, false)
			if bd.held.size() > 1 and bd.held[0] == "tie":
				break
			bd.held = []
		var c: String = bd.held[1] if bd.held.size() > 1 and bd.held[0] == "tie" else left[0]   # 겹친 곳에선 다른 선이 잡힐 수도: 잡힌 선부터
		main.mouse = bd.tidy_path(c)[1]
		bd.up(main.mouse.x, main.mouse.y)
		did("drag", 2.2)
	if not Game.pc.tidy():
		notes.append("길잡이대로 해도 선 정리 안 됨 %s" % [Game.pc.snarl.keys()])


func assemble(d: Dictionary) -> void:
	stage = "build"
	var bd = b()
	put_in(d["case"], bd.CASE_AREA)
	put_in(d["mb"], bd.mb_rect())
	tap(bd.lever_rect())
	put_in(d["cpu"], bd.cpu_rect())
	do_orient()
	tap(bd.lever_rect())
	do_paste()
	put_in(d["cooler"], bd.cooler_rect())
	var slots := [1, 3] if Game.pc.ram_slots() == 4 and not miss() else [0, 1]
	for i in d["ram"].size():
		put_in(d["ram"][i], bd.ram_rect(slots[i]))
	put_in(d["ssd"], bd.ssd_rect())
	if d["gpu"] != "":
		put_in(d["gpu"], bd.gpu_rect())
		do_slot()
	press_seats()
	put_in(d["psu"], bd.PSU_BAY)
	plug_all()
	if Game.pc.needs_brace() and Game.stock.get("brace1", 0) > 0:
		put_in("brace1", bd.brace_rect())
		var r: Array = bd.brace_rect()
		main.top().down((r[0] + r[2]) / 2.0, 100, false)
		bd.held[1] -= int(bd.BRACE_MS * 0.8)
		main.top().up((r[0] + r[2]) / 2.0, 100)
		did("hold", 2.0)
	screws()
	if randf() < w["tidy"]:
		tidy()
	power_on()


## 전원 → 안 켜지면 증상 보고 고치기 → BIOS → 부팅
func power_on() -> void:
	var bd = b()
	for k in 5:
		tap(bd.BTN_POST)
		if main.top() != main.modes["power"]:
			notes.append("전원 안 눌림: " + bd.toast)
			return
		talk(2.5)
		talk(1.0)
		n["power"] = n.get("power", 0) + 1
		if bd.post[0] == 4:
			break
		if Game.pc.wobbly != "":
			did("think", 8.0)
			tap(bd.seat_rect(Game.pc.wobbly))
		elif bd.post[0] == -1 and not Game.pc.power_pins():
			Game.pc.fpanel = {}
			tap(bd.socket_rect("front"))
			do_fpanel()
		else:
			notes.append("안 켜짐: %s" % bd.post[1])
			return
	if main.top() == main.modes["bios"]:
		var bi = main.modes["bios"]
		if randf() < w["xmp"]:
			tap(bi.BTN_XMP)
		var oc: int = [0, 1, 1, 2, 3].pick_random() if randf() < w["miss"] * 2 else 1
		if oc > 0:
			tap(bi.dial(oc))
		tap(bi.BTN_SAVE)
	if main.top() == main.modes["boot"]:
		main.modes["boot"].t0 -= 10000
		talk(3.0)
	if who != "급함" and not Game.repairing():
		tap(bd.BTN_BENCH)
		if main.top() == main.modes["bench"]:
			n["bench_ok"] = 1 if main.modes["bench"].r["ok"] else 0
			main.modes["bench"].t0 -= 3000
			talk(4.0)
			if main.top() == main.modes["bench"]:
				main.pop()


# ---------- 책상 ----------
func place(id: String, cx: float, z: float) -> bool:
	var dk = main.modes["desk"]
	var wall: bool = DB.ITEMS[id]["layer"] == "wall"
	if dk.top_view == wall:
		tap(dk.BTN_VIEW)
	for guard in 8:
		if id in dk.rows() or dk.all_ids().is_empty():
			break
		var was: int = dk.page
		tap(dk.BTN_NEXT)
		if dk.page == was:
			while dk.page > 0:
				tap(dk.BTN_PREV)
	var i: int = dk.rows().find(id)
	if i < 0:
		return false
	var before := Game.placed.size()
	var to := [cx, 520.0, cx, 520.0]
	if not wall:
		var sx: float = Rules.AREA_X1 + (cx - Rules.AREA_X1) * dk.K
		var sy: float = dk.TOP_BACK - (z + Rules.depth_of(id) / 2.0) * dk.K
		to = [sx, sy, sx, sy]
		if Rules.mount_of(id) in ["monitor", "arm"]:
			var ms := Game.placed.filter(func(p): return Rules.is_monitor(p["id"]))
			if ms.is_empty():
				return false
			to = dk.shown_rect(ms[0])
	drag(dk.row_rect(i), to)
	if main.top() == main.modes["vesa"]:
		var v = main.modes["vesa"]
		for k in 4:
			v.spin(k, TAU * 3)
		for k in 4:
			v.spin(k, -TAU * 3)
		did("hold", 24.0)
		tap(v.BTN_CLOSE)
	return Game.placed.size() > before


func theme_of(id: String, req: Dictionary) -> bool:
	return DB.ITEMS[id]["tags"].any(func(t): return t in req["theme"])


func cheap(ids: Array) -> String:
	var ok := ids.filter(func(i): return Game.unlocked(DB.ITEMS[i]) and not DB.ITEMS[i].has("pc"))
	ok.sort_custom(func(x, y): return DB.ITEMS[x]["price"] < DB.ITEMS[y]["price"])
	return "" if ok.is_empty() else ok[0]


## 책상에 놓을 것 목록: 모니터 · 키보드 · 마우스 · 꼭 필요 · 분위기 소품
func desk_plan(req: Dictionary, mb: String) -> Array:
	var out_ids := []
	var mons := 1
	var want_mon := []
	for r in req["required"]:
		if r["any"].any(func(i): return i == "monitor" or Rules.is_monitor(i)):
			mons = r["count"]
			want_mon = r["any"]
	if req.get("twist", {}).get("kind", "") == "dual" and not miss():
		mons = 2
	var pool := DB.ITEMS.keys().filter(func(i): return Rules.is_monitor(i) and i != "monitor_pivot" and (want_mon.is_empty() or "monitor" in want_mon or i in want_mon))
	var fit := pool.filter(func(i): return Rules.screen_fit([{"id": i, "layer": "desk", "x": 400, "y": 0}], req["use"]) >= 1.0)
	var mon := cheap(pool if fit.is_empty() or miss() else fit)
	for k in mons:
		if mon != "":
			out_ids.append(mon if k == 0 else (cheap(pool) if want_mon.is_empty() or "monitor" in want_mon else mon))
	out_ids.append("keyboard")
	out_ids.append("mouse_vertical")
	for r in req["required"]:
		if r["any"] == want_mon:
			continue
		var id := cheap(r["any"])
		if id == "":
			notes.append("해금 안 해서 못 사는 필수 소품: " + DB.ITEMS[r["any"][0]]["name"])
			continue
		if id in ["gaming_kb", "kb_mini"]:
			out_ids.erase("keyboard")
		if id == "mouse_gaming":
			out_ids.erase("mouse_vertical")
		if miss() and not r.get("named", false):   # 힌트를 잘못 짐작해 같은 칸의 다른 물건
			var wrong := DB.ITEMS.keys().filter(func(i): return DB.ITEMS[i]["cat"] == DB.ITEMS[id]["cat"] and Game.unlocked(DB.ITEMS[i]) and DB.ITEMS[i]["price"] <= 15 and not i in out_ids and not Rules.is_mounted({"id": i}))
			if not wrong.is_empty():
				id = wrong.pick_random()
		for k in r["count"]:
			out_ids.append(id)
	var room := 9
	if req.get("twist", {}).get("kind", "") == "few" and not miss():
		room = req["twist"]["n"] - out_ids.filter(func(i): return DB.ITEMS[i]["layer"] == "desk" and not Rules.is_mounted({"id": i})).size()
	var extra := DB.ITEMS.keys().filter(func(i): return DB.ITEMS[i]["price"] <= 4 and Game.unlocked(DB.ITEMS[i]) and not DB.ITEMS[i].has("port") and not Rules.is_mounted({"id": i}) and not i in req["forbidden"] and not i in out_ids and theme_of(i, req) and (DB.ITEMS[i]["layer"] == "wall" or room > 0))
	extra.shuffle()
	out_ids += extra.slice(0, mini(w["extra"], maxi(room, 1)))
	var usb := out_ids.filter(func(i): return DB.ITEMS[i].get("port", "") == "USB").size()
	if usb > DB.PARTS[mb]["usb"] and not miss():
		out_ids.append("usb_hub")
	return out_ids


func arrange(ids: Array, req: Dictionary) -> void:
	stage = "desk"
	var left: bool = req.get("twist", {}).get("kind", "") == "left" and not miss()
	var mon_x := [725.0, 470.0] if ids.filter(Rules.is_monitor).size() < 2 else [560.0, 890.0]
	var k := 0
	var side := 0
	var sorted := ids.filter(Rules.is_monitor) + ids.filter(func(i): return not Rules.is_monitor(i))
	for id in sorted:
		var x := 0.0
		var z := 0.0
		if Rules.is_monitor(id):
			x = mon_x[mini(k, 1)]
			k += 1
		elif id in Rules.KEYBOARDS:
			x = mon_x[0]
			z = 230
		elif id in Rules.MICE:
			x = mon_x[0] + (-190 if left else 190)
			z = 230
		else:
			x = [360.0, 1090.0, 420.0, 1030.0, 480.0, 970.0, 600.0, 850.0][side % 8]
			side += 1
			z = 20 if DB.ITEMS[id].get("zone", "back") == "back" else 240
		if miss():
			x = clampf(x + randf_range(-250, 250), 340, 1110)
			z = randf_range(0, 260)
		if not place(id, x, z):
			notes.append("책상에 못 놓음 %s: %s" % [DB.ITEMS[id]["name"], main.modes["desk"].toast])


func plug_desk() -> void:
	stage = "back"
	var dk = main.modes["desk"]
	if dk.back_devices().is_empty() or not Game.pc.has("CASE"):
		return
	if dk.top_view:
		tap(dk.BTN_VIEW)
	tap(dk.PC_RECT)
	var devs: Array = dk.back_devices()
	devs.sort_custom(func(x, _y): return x["id"] == "usb_hub")   # 허브부터
	for d in devs:
		var need: String = DB.ITEMS[d["id"]]["port"]
		var ports: Array = dk.back_ports().filter(func(q): return (q[0] == need or (need in ["HDMI", "DP"] and q[0] in ["HDMI", "DP"]) or (need == "USB" and q[0] == "HUB" and d["id"] != "usb_hub")) and not Game.cables.any(func(c): return c["type"] == q[0] and c["port"] == q[1]))
		if need == "AUDIO" and not miss():
			ports = ports.filter(func(q): return q[1] == Rules.jack_of(d["id"]))
		if ports.is_empty():
			notes.append("꽂을 단자가 모자람: %s" % DB.ITEMS[d["id"]]["name"])
			continue
		var t: Vector2 = dk.tail_pos(dk.back_devices().find(d))
		drag([t.x, t.y, t.x, t.y], [ports[0][2].x, ports[0][2].y, ports[0][2].x, ports[0][2].y])
	tap(dk.BTN_FRONT)
	for d in dk.back_devices():
		if d.get("paired", true) == false and not miss():
			dk.open_zoom(d)
			dk.pair_down = true
			dk.press_t = Time.get_ticks_msec() - 4000
			dk.zoom_up()
			did("hold", 4.5)
			tap(dk.BTN_ZOOM_OUT)


# ---------- 수리 ----------
func repair() -> void:
	stage = "diag"
	var dg = main.modes["diag"]
	var bd = b()
	did("think", 6.0)
	var todo: Array = Game.pc.faults.keys().filter(func(f): return f != Game.hidden)
	if Game.hidden != "" and randf() < w["hidden"]:
		todo.append(Game.hidden)
	var view_of: Dictionary = dg.SEE.duplicate()
	view_of.merge({"ram_channel": 5, "cmos_battery": 5}, true)
	var by_hand: Array = todo.filter(func(f): return f in ["cpu_fan", "cmos_battery", "ram_seat", "eps_power", "front_panel", "ram_channel", "paste_dry", "monitor_mb", "psu_switch"])
	for f in by_hand:   # 원인 찾기 (진단 화면에선 보기만)
		await look(f, view_of)
	fix_by_hand(by_hand)
	for f in todo.filter(func(q): return not q in by_hand):
		await look(f, view_of)
	while main.stack.size() > 1:
		main.pop()
	main.go("build")
	tap(bd.BTN_POST)
	if main.top() == main.modes["power"]:
		talk(2.5)
		talk(1.0)
	if main.top() == main.modes["boot"]:
		main.modes["boot"].t0 -= 10000
		talk(3.0)


func look(f: String, view_of: Dictionary) -> void:
	stage = "diag"
	var dg = main.modes["diag"]
	if main.top() != dg:
		main.push("diag")
		did("tap", 1.0)
	while miss():   # 헛다리: 엉뚱한 화면부터
		tap(dg.view_rect(randi_range(1, 5)))
		did("think", 4.0)
	if miss():
		tap(dg.BTN_HINT)
	tap(dg.view_rect(view_of[f]))
	did("think", 4.0)
	match f:
		"gpu_power": tap(dg.TILES[2])
		"dust":
			tap(dg.TILES[3])
			var du = main.modes["dust"]
			if main.top() == du:
				main.held_down = true
				for i in du.left.size():
					if not du.left[i]:
						continue
					main.mouse = du.cell(i)
					await process_frame
				main.held_down = false
				did("hold", 7.0)
				du.done_t -= 1000
				talk(0.6)
		"cap_bulge":
			tap(dg.TILES[4])
			tap(dg.BTN_IRON)
			for k in 2:
				dg.temp = 340.0
				for j in 2:
					dg.holding = j
					for q in (30 if miss() else 11):
						if dg.solder:
							dg.holding = j
							dg.solder_tick(0.1)
					did("hold", 2.0)
				dg.holding = -1
				if k == 0:
					tap(dg.BTN_NEWCAP)
			if dg.solder:
				notes.append("납땜 안 끝남")
				dg.solder = false
			if Game.pc.fumes.has("iron"):
				Game.pc.fumes.erase("iron")   # 인두 끄기
		"boot_order": tap([700, 226, 1000, 274])
		"xmp_off": tap([700, 334, 1000, 382])
		"bloat":
			tap([60, 414, 900, 466])
			tap(dg.KILL_BTN)
	await frames(3)
	if main.top() == main.modes["call"]:
		main.modes["call"].t0 -= 1000
		n["upsell"] = Game.hidden_state
		talk(3.0)


func fix_by_hand(by_hand: Array) -> void:
	var dg = main.modes["diag"]
	var bd = b()
	if by_hand.is_empty():
		return
	stage = "build"
	while main.stack.size() > 1:
		main.pop()
	var dk = main.modes["desk"]
	var sw: Array = dg.PSU_SWITCH
	var sx: float = (sw[0] + sw[2]) / 2.0
	var off: bool = randf() < w["off"]
	var flip := func(up: bool) -> void:
		main.go("desk")
		if main.top() == main.modes["call"]:
			main.pop()
		tap(dk.PC_RECT)
		var y0: float = sw[1] + (6.0 if up else 46.0)
		drag([sx, y0, sx, y0], [sx, y0 + (40 if up else -40), sx, y0 + (40 if up else -40)])
	if by_hand.has("monitor_mb") or by_hand.has("psu_switch"):
		main.go("desk")
		tap(dk.PC_RECT)
		if by_hand.has("monitor_mb"):
			drag(dg.MB_HDMI, dg.GPU_DP)
		if by_hand.has("psu_switch"):
			drag([sx, sw[1] + 6, sx, sw[1] + 6], [sx, sw[1] + 46, sx, sw[1] + 46])
	elif off:
		flip.call(false)
	main.go("build")
	did("tap", 1.0)
	for f in by_hand:
		match f:
			"cpu_fan":
				var e: Vector2 = bd.fan_end()
				drag([e.x, e.y, e.x, e.y], bd.fan_header())
			"cmos_battery":
				tap(bd.battery_rect())
				tap(bd.battery_rect())
			"ram_seat": tap(bd.seat_rect(Game.pc.wobbly))
			"eps_power", "front_panel": plug_all()
			"ram_channel":
				for q in [[0, 1], [2, 3]]:
					var id: String = Game.pc.ram[q[0]]
					drag(bd.ram_rect(q[0]), [40, 300, 60, 320])
					var u := Game.used.size() - 1
					bd.page = 0
					put_in("u%d" % u, bd.ram_rect(q[1]))
					press_seats()
					if Game.pc.ram[q[1]] != id:
						notes.append("RAM 옮기기 실패: " + bd.toast)
			"paste_dry":
				var spot: Array = bd.cooler_rect()
				tap(bd.BTN_DRIVER)
				for s in bd.screw_points():
					if s[0] == "COOLER":
						tap([s[2].x, s[2].y, s[2].x, s[2].y])
				tap(bd.BTN_DRIVER)
				drag(spot, [40, 300, 60, 320])
				if Game.pc.has("COOLER"):
					notes.append("쿨러 못 뗌: " + bd.toast)
				else:
					do_paste()
					put_in("u%d" % (Game.used.size() - 1), bd.cooler_rect())
					screws()
	if Game.pc.fumes.has("zap") and not miss():   # 연기를 보고서야 스위치를 내림
		flip.call(false)
		main.go("build")
	Game.pc.smoke_tick(0.0)
	if not Game.pc.live:
		flip.call(true)
		main.go("build")


# ---------- 업그레이드 ----------
func upgrade(req: Dictionary) -> void:
	stage = "build"
	var bd = b()
	tap(bd.BTN_BENCH)
	if main.top() == main.modes["bench"]:
		talk(5.0)
		main.pop()
	var use: Dictionary = req["use"]
	var fx := Bench.fix(Bench.parts_of(Game.pc), use, Game.unlocked)
	if fx.is_empty():
		notes.append("업그레이드: 부품 하나로는 목표 못 맞춤")
		return
	if miss():   # 엉뚱한 걸 의심: 같은 종류의 다른 부품
		var alt := DB.PARTS.keys().filter(func(i): return DB.PARTS[i]["type"] == fx["type"] and Game.unlocked(DB.PARTS[i]) and Game.pc.check(i, 0) != "이 보드엔 그 RAM 슬롯이 없어요" and DB.PARTS[i].get("socket", "") == DB.PARTS[fx["id"]].get("socket", "") and DB.PARTS[i]["price"] <= req["budget"])
		if not alt.is_empty():
			fx["id"] = alt.pick_random()
	n["fix"] = fx["id"]
	var need := {fx["id"]: 2 if fx["type"] == "RAM" else 1}
	if fx["mb"] != "" or fx["type"] in ["CASE", "MB"]:
		notes.append("업그레이드가 통째 분해: %s" % fx)
		return
	if not buy(need):
		notes.append("돈 부족 (업그레이드)")
		return
	main.go("build")
	did("tap", 1.0)
	stage = "build"
	var t: String = fx["type"]
	if t == "RAM":
		for i in 4:
			if Game.pc.ram[i] != "":
				drag(bd.ram_rect(i), [40, 300, 60, 320])
				put_in(fx["id"], bd.ram_rect(i))
				press_seats()
	else:
		var chain := ["COOLER", "CPU"] if t == "CPU" else [t]
		var cooler_id: String = Game.pc.parts["COOLER"]
		tap(bd.BTN_DRIVER)
		for s in bd.screw_points():
			if s[0] in chain:
				tap([s[2].x, s[2].y, s[2].x, s[2].y])
				n["screw"] = n.get("screw", 0) + 1
		tap(bd.BTN_DRIVER)
		var ram_was: Array = Game.pc.ram.duplicate()
		for c in chain:
			if c == "CPU":
				tap(bd.lever_rect())
			tap(bd.zone(c), true)
			if Game.pc.has(c):
				notes.append("업그레이드 때 %s 못 뺌: %s" % [c, bd.toast])
				return
		if t == "CPU":
			put_in(fx["id"], bd.cpu_rect())
			do_orient()
			tap(bd.lever_rect())
			do_paste()
			put_in("u%d" % Game.used.find_custom(func(e): return e["id"] == cooler_id), bd.cooler_rect())
		elif t == "COOLER":
			do_paste() if not Game.pc.paste else null
			put_in(fx["id"], bd.cooler_rect())
		elif t == "GPU":
			put_in(fx["id"], bd.gpu_rect())
			do_slot()
		press_seats()
		check(ram_was == Game.pc.ram, "업그레이드 중 RAM이 빠짐")
	plug_all()
	screws()
	power_on()


# ---------- 한 손님 ----------
func one_order() -> void:
	n = {}
	notes = []
	stage = "talk"
	var before := Game.money
	var rq = main.modes["request"]
	var req := Game.request().duplicate(true)
	talk(1.0)
	for l in Game.lines().size():
		talk(3.0)
	did("think", 6.0)   # 주문 메모 읽기
	var kind := Rules.kind_of(req)
	accept()
	var idx := DB.REQUESTS.find_custom(func(r): return r["day"] == Game.day and r["customer"] == req["customer"] and Rules.kind_of(r) == kind)
	var spec := {}
	if who == "빈손":
		pass
	elif kind == "repair":
		await repair()
	elif kind == "upgrade":
		upgrade(req)
	else:
		spec = make(req, kind, idx)
	if kind == "full" and who != "빈손" and Game.pc.has("CASE"):
		main.go("desk")
		plug_desk()
	await finish()
	var res: Dictionary = main.modes["result"].result
	var line := {"t": "order", "who": who, "day": Game.day, "i": Game.order_index, "customer": req["customer"], "kind": kind, "budget": req["budget"], "stars": res["stars"], "total": res["total"],
		"parts": res["parts"], "max": res["max"], "line": res["line"], "boot": res["boot"], "before": before, "after": Game.money, "margin": Game.money - before, "spent": Game.spent(), "bill": Game.bill.filter(func(x): return x[1] != 0),
		"n": n, "notes": notes, "burn": Game.burn, "build": spec, "call": Game.order_mod.get("call", ""), "hidden": Game.hidden, "hidden_state": Game.hidden_state, "gift": Game.last_gift, "achv": Game.new_achv, "items": Game.placed.map(func(p): return p["id"]), "fire": Game.bill.any(func(x): return "불!" in x[0] and x[1] < 0), "smoke": Game.pc.smoke}
	write(line)
	talk(4.0)


func make(req: Dictionary, kind: String, idx: int) -> Dictionary:
	var lines := 2 if Game.upgrades.has("premium") else 1 if Game.upgrades.has("gamer") else 0
	var plan: Array = [w["plan"].pick_random(), "tight", "under"]
	if req["use"]["kind"] == "office":
		plan = ["tight"]
	var short := false
	for v in plan:
		var c: Array = builds.get("%d|%d|%s" % [idx, lines, v], [99999, {}])
		if c[1].is_empty():
			continue
		var d: Dictionary = c[1]
		var need := {}
		for k in ["case", "mb", "cpu", "cooler", "gpu", "psu", "ssd"]:
			if d[k] != "":
				need[d[k]] = 1
		for r in d["ram"]:
			need[r] = need.get(r, 0) + 1
		if d["gpu"] != "" and DB.PARTS[d["gpu"]]["length"] >= PCBuild.SAG_MM and randf() < w["brace"]:
			need["brace1"] = 1
		var ids := []
		if kind == "full":
			ids = desk_plan(req, d["mb"])
			for i in ids:
				need[i] = need.get(i, 0) + 1
		if not buy(need):
			short = true
			continue
		if short:
			notes.append("돈 부족해서 더 싼 구성으로")
		n["plan"] = v
		if kind == "full":
			main.go("desk")
			did("tap", 1.0)
			answer_call()
			arrange(ids, req)
			for r in Game.request()["required"]:   # 전화로 늘어난 것
				if r.get("named", false) and not ids.has(r["any"][0]) and not miss():
					if buy({r["any"][0]: 1}):
						main.go("desk")
						arrange([r["any"][0]], req)
		main.go("build")
		did("tap", 1.0)
		answer_call()
		assemble(d)
		return d
	notes.append("가게 돈이 모자라 못 만듦" if short else "해금 부족 · 가능한 구성 없음")
	return {}


func answer_call() -> void:
	if main.top() == main.modes["call"]:
		main.modes["call"].t0 -= 1000
		talk(4.0)


func finish() -> void:
	stage = "deliver"
	for k in 4:
		if main.stack.size() > 1:
			main.pop()
		if main.stack[0] in [main.modes["burn"], main.modes["handover"]]:
			break
		await main.deliver()
		did("tap", 1.0)
		await frames(1)
		if k == 1 and not b().seat.is_empty():
			notes.append("덜 꽂힌 채 못 끝냄 %s" % [b().seat.keys()])
			b().seat = {}
	if main.top() == main.modes["burn"]:
		var bn = main.modes["burn"]
		if randf() < w["burn"]:
			tap(bn.BTN_RUN)
			var at: float = clampf(randfn((bn.zone[0] + bn.zone[1]) / 2.0, 0.02 + 0.25 * w["miss"]), 0.1, 0.99)
			bn.t0 -= int(at * bn.DUR * 1000)
			await frames(1)
			if bn.stop_k < 0:
				bn.stop()
			did("hold", at * 9.0)
			bn.stop_t -= 1000
			talk(1.0)
		else:
			tap(bn.BTN_SKIP)
	if main.top() != main.modes["handover"]:
		notes.append("납품 화면 아님")
		main.go("handover")
	drag(main.modes["handover"].START, main.modes["handover"].ON_COUNTER)
	if not main.modes["handover"].placed:
		notes.append("카운터에 PC 못 올림")
	talk(1.5)
	for k in 5:
		if main.top() != main.modes["trial"]:
			break
		main.modes["trial"].t0 -= 5000
		talk(3.0)
	check(main.top() == main.modes["result"], "결과 화면 안 뜸")


# ---------- 한 판 ----------
func run() -> void:
	while Time.get_ticks_msec() < 5000:   # 창을 건너뛰는 t0 -= … 가 0 아래로 내려가지 않게
		await process_frame
	if main.modes["title"].saved.is_empty():
		tap(main.modes["title"].BTN_CONTINUE)
	while true:
		on("news")
		n = {}
		notes = []
		stage = "talk"
		talk(6.0)
		if main.top() == main.modes["uncle"]:
			for k in DB.STORY["uncle_call"].size():
				main.modes["uncle"].t0 -= 1000
				talk(3.0)
		var kim := ""
		if main.top() == main.modes["peddler"]:
			kim = "산다" if randf() < w["miss"] else "안 산다"
			tap(main.modes["peddler"].BTN_BUY if kim == "산다" else main.modes["peddler"].BTN_NO)
		var start := Game.money
		var morning := n
		while main.top() == main.modes["request"]:
			main.modes["request"].t0 -= 2000
			await one_order()
			await frames(1)
		on("day_end")
		var bought := []
		if who != "빈손":
			for u in ["gamer", "premium"]:   # 여유가 되면 해금
				if not Game.upgrades.has(u) and Game.money - DB.UPGRADES[u]["price"] >= w["keep"] + (120 if Game.day < 3 else 0):
					tap(main.modes["day_end"].up_rect(DB.UPGRADES.keys().find(u)))
					bought.append(u)
		write({"t": "day", "who": who, "day": Game.day, "start": start, "money": Game.money, "stars": Game.stars_total, "level": Game.level(), "daily": main.modes["day_end"].daily_paid, "unlock": bought, "kim": kim, "n": morning, "notes": notes,
			"left_stock": Game.stock.keys().reduce(func(a, i): return a + Game.stock[i] * Game.price_of(i), 0)})
		talk(4.0)
		tap(main.modes["day_end"].BTN_NEXT)
		if main.top() == main.modes["showdown"]:
			break
	var sh = main.modes["showdown"]
	for k in 2:
		sh.t0 -= 1000
		talk(3.0)
	sh.t0 -= 1000
	sh.down(sh.LOAD_BAR[0] + 30, sh.LOAD_BAR[1] + 10, false)
	main.mouse = Vector2(sh.LOAD_BAR[0] + 30, sh.LOAD_BAR[3])
	await frames(3)
	sh.up(0, 0)
	sh.boom_t -= 3000
	for k in 6:
		if main.top() == sh:
			sh.t0 -= 1000
			talk(3.0)
	on("ending")
	var en = main.modes["ending"]
	var happy: int = en.happy()
	write({"t": "end", "who": who, "money": Game.money, "goal": Game.goal(), "met": Game.goal_met(), "happy": happy, "guests": Game.history.size(), "achv": Game.achv.keys(), "stars": Game.stars_total, "faults": Game.faults_known(), "notes": notes, "unlock": Game.upgrades.keys()})
	tap(en.BTN_SKIP)
	en.t0 -= 3000
	talk()
	on("title")
	Game.delete_save()
	quit()
