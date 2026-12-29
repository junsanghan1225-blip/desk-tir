extends Mode
## PC 조립 (케이스 옆판을 연 시점): 재고에서 부품을 끌어 제자리에 꽂고, 전원선을 끌어 소켓에 꽂는다.
## 끄는 동안 갈 자리가 하늘색(가능) / 분홍(불가 + 이유). 두 번 누르기(우클릭) = 빼기.

const ORDER := ["CASE", "MB", "CPU", "COOLER", "RAM", "SSD", "GPU", "PSU", "FAN", "BRACE", "LCD"]
const TYPE_NAMES := {"CASE": "케이스", "MB": "메인보드", "CPU": "CPU", "COOLER": "쿨러", "RAM": "RAM", "SSD": "M.2 SSD", "GPU": "그래픽카드", "PSU": "파워", "FAN": "케이스 팬", "BRACE": "지지대", "LCD": "미니 LCD"}
const CABLE_NAMES := {"24pin": "메인 24핀", "cpu8": "CPU 8핀", "pcie0": "GPU 8핀 #1", "pcie1": "GPU 8핀 #2", "front": "전원 버튼선"}
const PSU_CABLES := ["24pin", "cpu8", "pcie0", "pcie1"]
const PORT_SHORT := {"24pin": "24핀", "cpu8": "CPU", "pcie0": "GPU1", "pcie1": "GPU2"}   # 파워 단자 칸 이름 (칸이 작아서 짧게)
const FRONT_SRC := [820, 84, 890, 112]   # 케이스 앞면 버튼에서 나오는 선
const INV_W := 270
const ROW_H := 34
const ROW_TOP := 600
const CASE_AREA := [290, 70, 900, 636]
const PSU_BAY := [306, 84, 520, 196]
const BTN_POST := [930, 70, 1096, 116]
const BTN_DIAG := [1104, 70, 1270, 116]
const BTN_SHOW := [690, 6, 900, 60]   # 완성 모습 (옆판 유리 너머로 본 PC)
const BTN_BENCH := [930, 6, 1270, 62]
const BTN_REPAIR_DONE := [1104, 6, 1270, 62]   # 수리: 성능 테스트 옆 납품하기
const PER := 14
const BTN_PREV := [14, 70, 64, 100]
const BTN_NEXT := [206, 70, 256, 100]
const PASTE_ROW := [10, 570, 260, 600]   # 서멀 구리스: 항상 있는 도구
const BTN_DRIVER := [10, 6, 260, 62]    # 도구: 드라이버(나사 조이기 · 풀기)
const MARGIN := {"CASE": 0, "MB": 0, "CPU": 20, "COOLER": 10, "SSD": 16, "GPU": 16, "PSU": 16, "BRACE": 24, "LCD": 16}

var held: Array = []   # ["part", id] | ["cable", 이름] | ["out", …]
var toast := ""
var post: Array = []   # 마지막 전원 테스트 [단계, 메시지]
var page := 0
var tool := ""         # "" = 손(끌어 꽂기) · "driver"
var seat := {}         # 덜 꽂힌 것: "RAM0"~"RAM3" · "GPU" · "SSD" · 선 이름 → 눌러서 끝까지 (딸깍)
var press := {}        # 키 → 누른 시각 (쑥 들어가고 딸깍 연출)
const SEAT_MS := 240.0
const SEAT_SFX := {"GPU": "latch", "SSD": "snap", "24pin": "push"}   # RAM은 걸쇠 두 번(latch), 나머지 선은 snap
var fresh := {}         # 방금 끼워서 아직 직접 다 안 조인 자리 (숙련 횟수 세기용, 풀었다 조이기로 못 올림)
var spin := {}         # 나사 키 -> 돌리기 시작한 시각 (돌아가는 연출)
var showcase := false  # 완성 모습 보는 중
var hold_t := 0        # 누르기 시작한 시각 · 자리 (폰: 길게 누르면 부품 이름)
var hold_at := Vector2.ZERO


func enter() -> void:
	Game.power = false   # 조립을 만지면 전원은 꺼진 상태로
	held = []
	toast = ""
	post = []
	tool = ""
	showcase = false


# ---------- 좌표 ----------
func mb_rect() -> Array:
	var mb = Game.pc.spec("MB")
	if mb and mb["size"] == "mATX":
		return [330, 300, 700, 600]
	return [330, 236, 790, 600]


func cpu_rect() -> Array:
	var b := mb_rect()
	return [b[0] + 60, b[3] - 150, b[0] + 160, b[3] - 50]


func cooler_rect() -> Array:
	return grow(cpu_rect(), 18)


func ram_rect(i: int) -> Array:
	var b := mb_rect()
	return [b[0] + 214 + i * 26, b[3] - 196, b[0] + 228 + i * 26, b[3] - 24]


func gpu_rect() -> Array:
	var length := 280
	if Game.pc.has("GPU"):
		length = Game.pc.spec("GPU")["length"]
	elif held.size() == 2 and held[0] == "part" and DB.PARTS[pid_of(held[1])]["type"] == "GPU":
		length = DB.PARTS[pid_of(held[1])]["length"]
	var b := mb_rect()
	return [b[0] + 10, b[1] + 4, b[0] + 10 + int(length * 1.25), b[1] + 64]


func ssd_rect() -> Array:
	var b := mb_rect()
	return [b[0] + 60, b[1] + 88, b[0] + 190, b[1] + 104]


func lever_rect() -> Array:
	var c := cpu_rect()
	return [c[0] - 30, c[1], c[0] - 14, c[3]]


func socket_rect(c: String) -> Array:
	var b := mb_rect()
	match c:
		"front": return [b[2] - 60, b[1] + 110, b[2] - 12, b[1] + 130]
		"24pin": return [b[2] - 30, b[3] - 150, b[2] - 10, b[3] - 40]
		"cpu8": return [b[0] + 16, b[3] - 30, b[0] + 90, b[3] - 10]
	var g := gpu_rect()
	var i := int(c.right(1))
	return [g[2] - 70 + i * 34, g[3] - 4, g[2] - 42 + i * 34, g[3] + 14]


func psu_port(c: String) -> Array:
	if c == "front":
		return FRONT_SRC
	var i := PSU_CABLES.find(c)
	return [PSU_BAY[2] + 14, PSU_BAY[3] - 30 - i * 28, PSU_BAY[2] + 96, PSU_BAY[3] - 4 - i * 28]   # 글자 22px가 들어가는 높이 (칸끼리 2px 띄움)


func zone(t: String) -> Array:
	match t:
		"CASE": return CASE_AREA
		"MB": return mb_rect()
		"CPU": return cpu_rect()
		"COOLER": return cooler_rect()
		"SSD": return ssd_rect()
		"GPU": return gpu_rect()
		"BRACE": return brace_rect()
		"LCD": return LCD_RECT
	return PSU_BAY


## 놓은 위치가 그 부품의 자리 위면 RAM 슬롯 번호(RAM이 아니면 -1), 아니면 -2
func target_for(pid: String, x: float, y: float) -> int:
	var t: String = DB.PARTS[pid]["type"]
	if t == "RAM":
		for i in 4:
			if inside(x, y, grow(ram_rect(i), 10)):
				return i
		return -2
	if t == "FAN":
		for i in PCBuild.FAN_SLOTS.size():
			if inside(x, y, grow(fan_slot(i), 16)):
				return i
		return -2
	return -1 if inside(x, y, grow(zone(t), MARGIN[t])) else -2


## 나사 위치 [자리, 번호, Vector2]
func screw_points() -> Array:
	var out := []
	for slot in Game.pc.screws:
		var r: Array = zone(slot)
		var pts: Array
		match slot:
			"MB", "COOLER", "PSU":
				var k := 14.0 if slot != "COOLER" else 8.0
				pts = [Vector2(r[0] + k, r[3] - k), Vector2(r[2] - k, r[3] - k), Vector2(r[0] + k, r[1] + k), Vector2(r[2] - k, r[1] + k)]
				if slot == "MB":   # 아래쪽 나사는 그래픽카드에 안 가리게 위로
					pts[2] = Vector2(r[0] + k, r[1] + 90)
					pts[3] = Vector2(r[2] - k, r[1] + 90)
				if slot == "PSU":
					pts = [pts[0], pts[2]]
			"GPU": pts = [Vector2(r[0] - 16, (r[1] + r[3]) / 2.0)]   # 브래킷 나사
			"SSD": pts = [Vector2(r[2] + 8, (r[1] + r[3]) / 2.0)]
		for i in pts.size():
			out.append([slot, i, pts[i]])
	return out


## 조립이 마지막 단계라 여기서도 바로 납품 (수리 의뢰는 같은 자리에 '수리' 버튼)
func deliver_here() -> bool:
	return not Game.mine and Game.order_index < Game.todays_requests().size() and not Game.request().has("repair")


func use_tool(x: float, y: float) -> bool:
	var pc := Game.pc
	if tool == "driver":
		var near := screw_points().filter(func(q): return Vector2(x, y).distance_to(q[2]) < 24)
		near.sort_custom(func(a, b): return Vector2(x, y).distance_to(a[2]) < Vector2(x, y).distance_to(b[2]))
		for s in near.slice(0, 1):   # 가장 가까운 나사 하나
			var on: bool = pc.turn(s[0], s[1])
			spin["%s%d" % [s[0], s[1]]] = Time.get_ticks_msec()
			sfx("screw" if ResourceLoader.exists("res://resource/sfx/screw.wav") else "place")
			toast = ("%s 나사 조임 (%d/%d)" if on else "%s 나사 풀림 (%d/%d)") % [TYPE_NAMES[s[0]], pc.tight(s[0]), PCBuild.SCREWS[s[0]]]
			if on and fresh.has(s[0]) and pc.tight(s[0]) == PCBuild.SCREWS[s[0]]:
				fresh.erase(s[0])
			post = []
			return true
		toast = "나사(동그라미)를 눌러 조여요"
		return true
	return false


# ---------- 재고 ----------
func inv_all() -> Array:
	var out := []
	for t in ORDER:
		out += DB.PARTS.keys().filter(func(p): return DB.PARTS[p]["type"] == t and Game.stock.get(p, 0) > 0)
	for i in Game.used.size():   # 중고 창고 (손님이 두고 간 헌 부품 · 장터에서 산 것)
		out.append("u%d" % i)
	return out


## 재고 줄 키 → 부품 id ("u3" = 중고 3번)
func pid_of(key: String) -> String:
	return Game.used[int(key.substr(1))]["id"] if key.begins_with("u") else key


func used_label(e: Dictionary) -> String:
	if e["known"] and e.get("dead", false):
		return "고장"
	return "%d%%" % e["cond"] if e["known"] else "상태?"


func inv_ids() -> Array:
	return inv_all().slice(page * PER, (page + 1) * PER)


func inv_row(i: int) -> Array:
	var y := ROW_TOP - (i + 1) * ROW_H
	return [10, y - ROW_H + 4, INV_W - 10, y]


# ---------- 입력 ----------
## 누른 곳에 끼워진 부품 [자리, RAM 슬롯] (위에 올라간 것 먼저)
func placed_at(x: float, y: float) -> Array:
	var pc := Game.pc
	for i in 4:
		if pc.ram[i] != "" and inside(x, y, ram_rect(i)):
			return ["RAM", i]
	for i in PCBuild.FAN_SLOTS.size():
		if pc.has("FAN%d" % i) and inside(x, y, grow(fan_slot(i), 6)):
			return ["FAN%d" % i, -1]
	for slot in ["LCD", "BRACE", "COOLER", "CPU", "SSD", "GPU", "PSU", "MB", "CASE"]:
		if pc.has(slot) and inside(x, y, zone(slot)):
			return [slot, -1]
	return []


func down(x: float, y: float, right: bool) -> void:
	var pc := Game.pc
	if showcase:   # 아무 데나 누르면 닫힘
		showcase = false
		return
	if tabs(x, y):
		return
	toast = ""   # 지난 안내는 다음 손길에 지움 (엉뚱한 때 남아 있지 않게)
	hold_t = Time.get_ticks_msec()
	hold_at = Vector2(x, y)
	if Game.repairing() and pc.live and tool != "driver" and touching(x, y):
		zap()
	if Game.repairing() and repair_down(x, y):
		return
	if pc.has("CASE") and inside(x, y, BTN_SHOW):
		showcase = true
		sfx("boot_ok" if pc.boots() else "click")
		return
	prune_seat()
	if not seat.is_empty() and (inside(x, y, BTN_BENCH) or inside(x, y, BTN_POST) or ((Game.request().has("repair") or deliver_here()) and inside(x, y, BTN_DIAG))):
		toast = "덜 꽂힌 곳을 눌러 끝까지 (딸깍)"
		sfx("error")
		return
	for k in seat.keys() + ([pc.wobbly] if pc.wobbly != "" else []):   # 손맛: 들뜬 부품 · 선 · 첫 전원에 헐거워진 곳을 눌러 끝까지 밀어 넣기
		if tool == "" and not right and inside(x, y, grow(seat_rect(k), 6)):
			seat.erase(k)
			if k == pc.wobbly:
				pc.wobbly = ""
			press[k] = Time.get_ticks_msec()
			sfx(SEAT_SFX.get(k, "latch" if k.begins_with("RAM") else "snap"))
			m.shake(6.0 if k == "GPU" else 4.0)
			toast = "딸깍! 끝까지 들어갔어요"
			post = []
			return
	if inside(x, y, BTN_BENCH):
		sfx("click")
		m.modes["bench"].open()
		return
	for tb in [[BTN_DRIVER, "driver"]]:
		if inside(x, y, tb[0]):
			tool = "" if tool == tb[1] else tb[1]
			toast = "드라이버: 나사를 눌러 조이기 · 다시 누르면 풀기" if tool == "driver" else ""
			sfx("click")
			return
	if tool != "" and inside(x, y, CASE_AREA) and Game.repairing() and pc.live and placed_at(x, y).size() > 0:
		zap()
	if tool != "" and inside(x, y, CASE_AREA) and use_tool(x, y):
		return
	if deliver_here() and inside(x, y, BTN_DIAG) or Game.repairing() and inside(x, y, BTN_REPAIR_DONE):
		m.done()
		return
	if Game.request().has("repair") and inside(x, y, BTN_DIAG):
		sfx("click")
		m.push("diag")
		return
	if inside(x, y, BTN_POST):
		if not pc.bios_done:   # 새 PC 첫 전원: 가끔 어딘가 헐거움
			pc.shake()
		post = pc.post()
		if Game.repairing() and pc.live and pc.overloaded():   # 용량 넘게 켜면 파워가 달아오름
			pc.fumes["over"] = true
		if post[0] < 4:   # 안 켜지면 고장 난 중고가 들통남
			for e in pc.used.values():
				if e.get("dead", false) and e["paid"] > 0:
					e["known"] = true
		m.push("power")   # 팬 · LED 연출 → 성공이면 BIOS 또는 부팅
		return
	if inside(x, y, BTN_PREV) or inside(x, y, BTN_NEXT):
		var last: int = max(0, (inv_all().size() - 1) / PER)
		page = max(0, page - 1) if inside(x, y, BTN_PREV) else min(last, page + 1)
		return
	if pc.has("MB") and inside(x, y, grow(lever_rect(), 12)):
		toast = pc.toggle_lever()
		sfx("lever" if toast == "" else "error")
		if toast == "":
			toast = "레버를 열었어요" if pc.lever_open else "레버를 닫았어요"
		post = []
		return
	if inside(x, y, PASTE_ROW):   # 확대 팝업에서 직접 짜기
		toast = pc.paste_check()
		if toast == "":
			m.push("paste")
		else:
			sfx("error")
		return
	if tool == "" and not right and pc.cables.has("front") and inside(x, y, grow(socket_rect("front"), 6)):   # 꽂은 버튼선 다시 보기
		m.push("fpanel")
		return
	for c in CABLE_NAMES:   # 파워 전원선 + 케이스 전원 버튼선
		if pc.has("CASE" if c == "front" else "PSU") and inside(x, y, psu_port(c)):
			if right:
				pc.cables.erase(c)
				seat.erase(c)
				if c == pc.wobbly:   # 뽑았다 다시 꽂아도 고쳐짐
					pc.wobbly = ""
			elif c in pc.cable_targets():
				held = ["cable", c]
				toast = ""
			else:
				toast = why_no_cable(c)
			post = []
			return
	var ids := inv_ids()
	for i in ids.size():
		if inside(x, y, inv_row(i)):
			if right and ids[i].begins_with("u"):   # 중고 두 번 누르기 = 되팔기
				var nm: String = DB.PARTS[pid_of(ids[i])]["name"]
				toast = "중고 %s 되팔기 +%d만" % [nm, Game.sell_used(int(ids[i].substr(1)))]
				sfx("buy")
				return
			held = ["part", ids[i]]
			toast = ""
			return
	if tool == "" and inside(x, y, CASE_AREA):   # 손으로 나사를 눌러도 드라이버로 조여 줌
		for s in screw_points():
			if Vector2(x, y).distance_to(s[2]) < 18:
				tool = "driver"
				use_tool(x, y)
				tool = ""
				return
	for i in PCBuild.FAN_SLOTS.size():   # 케이스 팬 선 끝을 잡아 보드 SYS_FAN 단자로
		if tool == "" and pc.has("FAN%d" % i) and not pc.fan_wired.has("FAN%d" % i) and Vector2(x, y).distance_to(fan_wire_end(i)) < 22:
			held = ["fanwire", i]
			return
	if tool == "" and pc.has("LCD") and not pc.lcd_on and Vector2(x, y).distance_to(lcd_end()) < 24:   # 미니 LCD 선 끝을 잡아 보드 USB 단자로
		held = ["lcd_cable"]
		return
	var hit := placed_at(x, y)
	var grab := cable_at(Vector2(x, y))
	var braced: bool = not hit.is_empty() and hit[0] == "BRACE" and pc.brace_ok() and not grab.is_empty() and grab[0] in messy()   # 다 맞춘 지지대 뒤에 가린 선: 정리할 게 남았으면 선 먼저
	if tool == "" and not grab.is_empty() and (hit.is_empty() or hit[0] in ["MB", "CASE"] or braced):   # 선 정리: 선 아무 데나 잡아 끌면 그 자리가 꺾임 (부품 위에선 부품이 먼저)
		var c: String = grab[0]
		if not Game.pc.routes.has(c):
			Game.pc.routes[c] = [messy_mid(c)]
		var bends: Array = Game.pc.routes[c]
		var i: int = grab[1]
		if grab[2]:   # 몸통의 새 자리 → 꺾이는 점 추가
			bends.insert(i, Vector2(x, y))
		held = ["tie", c, i]
		toast = ""
		return
	if hit.is_empty():
		return
	if right:   # 두 번 누르기(우클릭) = 바로 빼기
		take_out(hit)
	elif tool == "" and hit[0] == "BRACE":   # 지지대: 누르고 있으면 바닥부터 올라감, 떼면 멈춤 (재고 쪽으로 끌면 빼기)
		held = ["brace", Time.get_ticks_msec()]
	elif tool == "":   # 끌어서 재고 쪽에 놓으면 빼기 (실수로 조립이 풀리지 않게 놓는 곳이 정해짐)
		held = ["out", hit[0], hit[1]]


## 꽂힌 부품을 빼서 재고로 [자리, RAM 슬롯]
func take_out(hit: Array) -> void:
	var pc := Game.pc
	var kids := pc.blockers(hit[0])
	if not kids.is_empty():   # 위에 꽂힌 부품부터 (케이스 · 보드를 통째로 빼서 조립이 날아가지 않게)
		toast = "%s부터 빼 주세요" % ", ".join(kids.map(func(k): return TYPE_NAMES[k]))
		sfx("error")
		return
	if pc.tight(hit[0]) > 0:
		toast = "나사 %d개를 먼저 풀어요 (드라이버)" % pc.tight(hit[0])
		sfx("error")
		return
	var pid: String = pc.ram[hit[1]] if hit[0] == "RAM" else pc.parts[hit[0]]
	for id in pc.remove(hit[0], hit[1]):
		if id is Dictionary:   # 중고는 상태째로 중고 창고에
			Game.used.append(id)
		else:
			Game.give_back(id)
	post = []
	toast = "%s을(를) 뺐어요" % DB.PARTS[pid]["name"]
	sfx("pick")


## 선을 꽂을 수 없는 이유를 구체적으로
func why_no_cable(c: String) -> String:
	if not Game.pc.has("MB"):
		return "메인보드를 먼저 장착해요"
	if c == "cpu8":
		return "CPU를 먼저 꽂아요"
	if c.begins_with("pcie"):
		var i := int(c.right(1))
		if not Game.pc.has("GPU"):
			return "그래픽카드를 먼저 꽂아요"
		if Game.pc.pcie_needed() == 0:
			return "이 그래픽카드는 보조전원이 필요 없어요 (슬롯 전기로 충분)"
		if i >= Game.pc.pcie_needed():
			return "이 그래픽카드는 8핀 %d개만 써요" % Game.pc.pcie_needed()
		return "이 파워엔 그래픽카드 선이 %d개뿐이에요" % Game.pc.spec("PSU")["pcie"]
	return "지금은 이 선을 꽂을 데가 없어요"


func up(x: float, y: float) -> void:
	if held.is_empty():
		return
	var pc := Game.pc
	var h := held
	held = []
	post = []
	if h[0] == "part" and Game.repairing() and pc.live and inside(x, y, CASE_AREA):
		zap()
	if h[0] == "fan":
		if inside(x, y, grow(fan_header(), 20)):
			pc.faults.erase("cpu_fan")
			toast = "딸깍! 쿨러 팬 선을 CPU_FAN 단자에"
			sfx("plug")
			m.shake(3.0)
		else:
			toast = "팬 선을 보드의 CPU_FAN 단자(쿨러 오른쪽 위)까지 끌어요"
		return
	if h[0] == "tie":
		pc.routes[h[1]][h[2]] = clamp_case(Vector2(x, y))
		retie()
		var n := messy().size()
		if pc.snarl.has(h[1]):
			toast = "%s → 꺾인 곳을 옮겨 풀어요" % pc.snarl[h[1]]
			sfx("click")
		elif n == 0:
			toast = "선 정리 끝! 바람길이 트여 조금 시원해져요"
			sfx("plug")
			m.shake(1.5, 80)
		else:
			toast = "깔끔해요 (남은 선 %d개)" % n
			sfx("click")
		return
	if h[0] == "fanwire":
		for j in 3:
			if pc.has("MB") and inside(x, y, grow(sys_header(j), 16)) and not j in pc.fan_wired.values():
				m.modes["fanplug"].k = "FAN%d" % h[1]
				m.modes["fanplug"].j = j
				m.push("fanplug")   # 확대 팝업: 눌러 뒤집어 홈 맞추고 밀어 넣기
				return
		toast = "팬 선을 보드의 SYS_FAN 단자(반짝이는 곳)까지 끌어요" if pc.has("MB") else "메인보드를 먼저 달아요"
		return
	if h[0] == "lcd_cable":
		if inside(x, y, grow(usb_header(), 18)) and pc.has("MB"):
			pc.lcd_on = true
			toast = "딸깍! 미니 LCD가 켜졌어요 · 누르면 그림 바꾸기"
			sfx("plug")
			m.shake(2.0)
		else:
			toast = "LCD 선을 보드의 USB 단자(반짝이는 곳)까지 끌어요" if pc.has("MB") else "메인보드를 먼저 달아요"
		return
	if h[0] == "brace":
		if x < INV_W:
			take_out(["BRACE", -1])
			return
		pc.brace_h = brace_now(h[1])
		if pc.brace_ok():
			toast = "딱! 카드 밑에 꼭 맞게 받쳤어요"
			sfx("latch")
			m.shake(2.0, 80)
		else:
			toast = ("카드와 틈이 있어요" if pc.brace_h < PCBuild.BRACE_OK[0] else "너무 높아 카드를 밀어 올려요") + " → 다시 누르면 바닥부터"
			sfx("error")
		return
	if h[0] == "out":
		if x < INV_W:
			take_out([h[1], h[2]])
		elif h[1] == "LCD" and inside(x, y, LCD_RECT):   # 눌렀다 떼면 그림 바꾸기
			pc.lcd_pic = (pc.lcd_pic + 1) % PCBuild.LCD_PICS.size()
			toast = "LCD 그림: %s" % ["고양이 (아늑)", "밤하늘 (집중)", "게임 (게이머)", "물결 (미니멀)"][pc.lcd_pic]
			sfx("click")
		elif h[1].begins_with("FAN") and inside(x, y, grow(fan_slot(int(h[1].right(1))), 6)):   # 팬을 눌렀다 떼면 바람 방향 뒤집기
			pc.fan_in[h[1]] = not pc.fan_in.get(h[1], false)
			toast = "%s 팬: %s" % [PCBuild.FAN_SLOTS[int(h[1].right(1))], "흡기 (밖 → 안)" if pc.fan_in[h[1]] else "배기 (안 → 밖)"]
			sfx("click")
		return
	if h[0] == "cable":
		if inside(x, y, grow(socket_rect(h[1]), 16)):
			toast = pc.plug(h[1])
			sfx("plug" if toast == "" else "error")
			if toast == "" and h[1] == "front":   # 확대 팝업: 가는 선 4개를 핀 자리에 (새로 꽂으면 처음부터)
				pc.fpanel = {}
				m.push("fpanel")
			elif toast == "":
				seat[h[1]] = true
				toast = "반쯤 꽂혔어요 → 커넥터를 눌러 딸깍"
		return
	var key: String = h[1]
	var pid := pid_of(key)
	var slot := target_for(pid, x, y)
	if slot == -2:
		if inside(x, y, CASE_AREA):
			toast = "%s 자리가 아니에요" % TYPE_NAMES[DB.PARTS[pid]["type"]]
		return
	toast = pc.check(pid, slot)
	if toast != "":
		sfx("error")
		return
	if key.begins_with("u"):
		var e: Dictionary = Game.used[int(key.substr(1))]
		var over_u: bool = e["paid"] > Game.money_left()
		Game.used.remove_at(int(key.substr(1)))
		pc.place_used(e, slot)
		sfx("place")
		m.shake(2.0, 90)
		mark_seat(pid, slot)
		toast = Game.OVER if over_u else "중고 %s (%s) 장착" % [DB.PARTS[pid]["name"], used_label(e)]
		auto_screw(pid)
	elif not Game.take(pid):
		toast = "재고가 없어요"
	else:
		var over: bool = DB.PARTS[pid]["price"] > Game.money_left()
		pc.place(pid, slot)
		sfx("place")
		m.shake(2.0, 90)
		mark_seat(pid, slot)
		auto_screw(pid)
		if over:
			toast = Game.OVER


## 숙련: 손에 익은 자리면 끼우자마자 나사를 다 조임. 아니면 직접 조인 횟수를 셀 자리로 표시
func auto_screw(pid: String) -> void:
	var t: String = DB.PARTS[pid]["type"]
	if not Game.pc.screws.has(t):
		return
	fresh[t] = true   # 나사는 매번 직접 조임 (숙련 자동 조임 없앰, 2026-12-03 사용자 결정)


## 끼운 직후엔 반쯤 걸쳐 있음 → 눌러야 딸깍 (RAM · 그래픽카드 · M.2)
func mark_seat(pid: String, slot: int) -> void:
	var t: String = DB.PARTS[pid]["type"]
	if t == "CPU":   # 직접 꽂은 CPU는 칩 등급을 뽑음 (테스트해야 보임)
		Game.pc.roll_chip()
		if m.modes.has("orient"):   # 확대 팝업: 금색 삼각형을 소켓 표시에 맞춰 돌려 놓기
			m.push("orient")
	if t == "RAM":
		seat["RAM%d" % slot] = true
		if Game.pc.wobbly == "RAM%d" % slot:   # 다시 꽂으면 헐거움도 풀림
			Game.pc.wobbly = ""
	elif t == "GPU" and m.modes.has("slot"):   # 그래픽카드: 확대 팝업에서 슬롯 줄에 맞춰 내리기
		seat[t] = true
		m.push("slot")
	elif t in ["GPU", "SSD"]:
		seat[t] = true
	if seat.size() > 0 and toast == "":
		toast = "반쯤 걸쳤어요 → 눌러서 딸깍"


func prune_seat() -> void:   # 빼거나 손님이 바뀌면 지움
	var pc := Game.pc
	for k in seat.keys():
		var ok: bool = (pc.ram[int(k.right(1))] != "") if k.begins_with("RAM") else pc.has(k) if k in ["GPU", "SSD"] else pc.cables.has(k)
		if not ok:
			seat.erase(k)


func seat_rect(k: String) -> Array:
	if k.begins_with("RAM"):
		return ram_rect(int(k.right(1)))
	if k == "GPU":
		return gpu_rect()
	if k == "SSD":
		return ssd_rect()
	return grow(socket_rect(k), 10)


## 들뜬 높이(px): 덜 꽂혔으면 최대, 누르면 쑥 내려가고 살짝 튕김
func lift(k: String) -> float:
	var top := 9.0 if k in CABLE_NAMES else 12.0
	if seat.has(k):
		return top + 1.5 * sin(Time.get_ticks_msec() / 160.0)   # 살짝 들썩여서 '눌러 줘' 신호
	if press.has(k):
		var t: float = (Time.get_ticks_msec() - press[k]) / SEAT_MS
		if t < 1.0:
			return top * (1.0 - t) * (1.0 - t) - (2.0 * sin(t * PI) if t > 0.6 else 0.0)
	return 0.0


## 선이 빠져나오는 방향 (보드 오른쪽 소켓은 옆으로, 나머지는 위로)
func out_dir(c: String) -> Vector2:
	return Vector2(1, 0) if c in ["24pin", "front"] else Vector2(0, 1)


func shifted(r: Array, d: Vector2) -> Array:
	return [r[0] + d.x, r[1] + d.y, r[2] + d.x, r[3] + d.y]


## 덜 꽂힌 곳: 하늘색 테두리가 깜빡 + 아래 화살표
func draw_seat_hints() -> void:
	if seat.is_empty() or tool != "":
		return
	var a := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 200.0)
	for k in seat:
		var r := grow(seat_rect(k), 4)
		outline(r, Color(CYAN.r, CYAN.g, CYAN.b, a), 2)
		var c := center(r)
		poly([Vector2(c.x - 8, r[3] + 18), Vector2(c.x + 8, r[3] + 18), Vector2(c.x, r[3] + 6)], Color(1, 1, 1, a))


## 딸깍 순간: 반짝 선 4개 + '딸깍' 글자가 떠오름
func draw_clicks() -> void:
	var now := Time.get_ticks_msec()
	for k in press.keys():
		var t: float = (now - press[k]) / 1000.0
		if t > 0.7:
			press.erase(k)
			continue
		if t < SEAT_MS / 1000.0 * 0.6:
			continue
		var c := center(seat_rect(k))
		var a := clampf(1.0 - t / 0.7, 0.0, 1.0)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			line(c + d * (10 + t * 30), c + d * (18 + t * 40), Color(1, 1, 1, a), 2)
		text(c.x - 20, c.y + 24 + t * 40, "딸깍", 22, Color(1, 1, 0.7, a))


## 다음에 할 일 [안내, 반짝일 자리, 같이 반짝일 것: 부품 종류 · "paste" · "driver" · ""]
func next_step() -> Array:
	var pc := Game.pc
	var n: Array
	if not seat.is_empty():
		n = ["반짝이는 곳을 눌러 딸깍", seat_rect(seat.keys()[0]), ""]
	elif not pc.has("CASE"):
		n = ["케이스를 가운데로", CASE_AREA, "CASE"]
	elif not pc.has("MB"):
		n = ["메인보드를 케이스에", mb_rect(), "MB"]
	elif not pc.has("CPU"):
		n = ["CPU를 소켓에", cpu_rect(), "CPU"] if pc.lever_open else ["소켓 레버를 눌러 열기", lever_rect(), ""]
	elif pc.lever_open:
		n = ["소켓 레버를 눌러 닫기", lever_rect(), ""]
	elif not pc.paste and not pc.has("COOLER"):
		n = ["서멀 구리스를 눌러 CPU에 짜기", cpu_rect(), "paste"]
	elif not pc.has("COOLER"):
		n = ["쿨러를 CPU 위에", cooler_rect(), "COOLER"]
	elif pc.ram.all(func(r): return r == ""):
		n = ["RAM을 반짝이는 슬롯에", ram_rect(1 if pc.ram_slots() == 4 else 0), "RAM"]   # 4슬롯은 A2부터 (듀얼 채널)
	elif not pc.has("SSD"):
		n = ["M.2 SSD를 슬롯에", ssd_rect(), "SSD"]
	elif not pc.has("GPU") and not pc.igpu():
		n = ["그래픽카드를 긴 슬롯에", gpu_rect(), "GPU"]
	elif not pc.has("PSU"):
		n = ["파워를 왼쪽 아래 칸에", PSU_BAY, "PSU"]
	else:
		var left := pc.cable_targets().filter(func(c): return not pc.cables.has(c))
		if not left.is_empty() and not Game.repairing():   # 수리: 빠진 선은 직접 찾기
			n = ["선 꽂기: " + CABLE_NAMES[left[0]], psu_port(left[0]), ""]
		elif pc.needs_brace() and not pc.brace_ok() and not Game.repairing():
			n = ["긴 그래픽카드: 지지대를 꾹 눌러 카드 밑까지" if pc.has("BRACE") else "긴 그래픽카드: 지지대로 받치기", brace_rect(), "" if pc.has("BRACE") else "BRACE"]
		elif not pc.loose().is_empty():
			n = ["나사 조이기: " + TYPE_NAMES[pc.loose()[0]], zone(pc.loose()[0]), "driver"]
		elif not messy().is_empty() and not Game.repairing():   # 선 정리 (안 해도 켜지지만 바람길이 막힘)
			var p: Vector2 = cable_pts(messy()[0])[1]
			n = ["선 정리: 늘어진 선을 잡아 끌어요", [p.x - 22, p.y - 22, p.x + 22, p.y + 22], ""]
		else:
			n = ["전원을 눌러 확인!", BTN_POST, ""]
	if n[2] in TYPE_NAMES and not inv_all().any(func(k): return DB.PARTS[pid_of(k)]["type"] == n[2]):
		n[0] = "%s 재고 없음 · 쇼핑에서" % TYPE_NAMES[n[2]]
	return n


## 다음 할 자리 · 집을 재고 줄을 금색으로 깜빡 (들고 있거나 딸깍 대기 중엔 안 보임)
func draw_guide() -> void:
	if not held.is_empty() or tool != "" or not seat.is_empty():
		return
	var n := next_step()
	var col := Color(GOLD, 0.45 + 0.45 * sin(Time.get_ticks_msec() / 260.0))
	outline(grow(n[1], 4), col, 3)
	if n[2] == "paste":
		outline(grow(PASTE_ROW, 2), col, 2)
	elif n[2] == "driver":
		outline(grow(BTN_DRIVER, 2), col, 3)
	elif n[2] != "":
		var ids := inv_ids()
		for i in ids.size():
			if DB.PARTS[pid_of(ids[i])]["type"] == n[2]:
				outline(grow(inv_row(i), 2), col, 2)


# ---------- 그리기 ----------
func draw_case() -> void:
	var pc := Game.pc
	if not pc.has("CASE"):
		outline(CASE_AREA, DIM)
		text(CASE_AREA[0] + 150, 353, "케이스를 여기에 끌어다 놓으세요", 20, DIM)
		return
	var case: Dictionary = pc.spec("CASE")
	frame("ui_slot", grow(CASE_AREA, 6))
	var mb = pc.spec("MB")
	text(CASE_AREA[0] + 12, CASE_AREA[3] - 16, clip(case["name"] + ("  ·  %s (%s)" % [mb["name"], mb["size"]] if mb else ""), 420, 13), 13, QUIET)   # 오른쪽 위는 팬 자리
	for fy in [420, 540]:   # 앞면 기본 팬 (케이스에 달려 옴, 흡기)
		put("inb_casefan", [810, fy - 40, 890, fy + 40])
	draw_fans()
	var gx: float = gpu_rect()[0] + int(case["gpu_max"] * 1.25)   # 그래픽카드 길이 한계선
	if gx < CASE_AREA[2]:
		line(Vector2(gx, mb_rect()[1] - 6), Vector2(gx, mb_rect()[1] + 74), PINK, 1)


func draw_board() -> void:
	var pc := Game.pc
	var b := mb_rect()
	if not pc.has("MB"):
		outline(b, DIM)
		text(b[0] + 110, (b[1] + b[3]) / 2.0, "메인보드 자리", 18, DIM)
		return
	put(DB.inb(pc.parts["MB"]), b)
	var l := lever_rect()   # 소켓 레버: 열리면 위로 선다
	if pc.lever_open:
		box([l[0] + 5, l[3], l[2] - 5, l[3] + 56], Color8(216, 216, 224))
		box([l[0] + 2, l[3] + 50, l[2] - 2, l[3] + 58], Color8(216, 216, 224))
	else:
		box([l[0] + 5, l[1] + 4, l[2] - 5, l[3] - 4], Color8(176, 176, 188))
		box([l[0] + 2, l[1], l[2] - 2, l[1] + 8], Color8(176, 176, 188))


func draw_parts() -> void:
	var pc := Game.pc
	if pc.has("CPU"):
		put(DB.inb(pc.parts["CPU"]), cpu_rect())
		if pc.paste and not pc.has("COOLER"):
			put("inb_paste", cpu_rect())
	if pc.has("SSD"):
		put(DB.inb(pc.parts["SSD"]), shifted(ssd_rect(), Vector2(0, lift("SSD"))))
	if pc.has("COOLER"):
		put(DB.inb(pc.parts["COOLER"]), cooler_rect())
	for i in 4:
		if pc.ram[i] != "":
			var k := "RAM%d" % i
			var up := lift(k)
			put(DB.inb(pc.ram[i]), shifted(ram_rect(i), Vector2(0, up)))
			var rr := ram_rect(i)   # 양 끝 흰 걸쇠: 들떠 있으면 바깥으로 벌어짐, 끝까지 들어가면 딸깍 닫힘
			var open := up > 3.0
			for e in [[rr[1] - 2, -1.0], [rr[3] + 2, 1.0]]:
				var y0: float = e[0]
				box([rr[0] - (5 if open else 1), y0 - 4 + (e[1] * 4 if open else 0.0), rr[2] + (5 if open else 1), y0 + 4 + (e[1] * 4 if open else 0.0)], Color8(232, 230, 240) if not open else Color8(190, 188, 200))
	if not pc.has("PSU"):
		outline(PSU_BAY, DIM)
		text(PSU_BAY[0] + 60, 140, "파워 자리", 16, DIM)
		return
	var psu: Dictionary = pc.spec("PSU")
	put(DB.inb(pc.parts["PSU"]), PSU_BAY)
	var w := text_w("%dW" % psu["capacity"], 13)
	box([PSU_BAY[2] - 12 - w, PSU_BAY[1] + 5, PSU_BAY[2] - 2, PSU_BAY[1] + 31], Color(0.05, 0.04, 0.1, 0.8))   # 밝은 파워에서도 읽히게
	text(PSU_BAY[2] - 6 - w, PSU_BAY[1] + 18, "%dW" % psu["capacity"], 13)
	for c in PSU_CABLES:
		if c.begins_with("pcie") and int(c.right(1)) >= psu["pcie"]:
			continue
		var r := psu_port(c)
		var on: bool = pc.cables.has(c)
		box(r, Color8(60, 50, 100) if on else DARK)
		outline(r, CYAN if c in pc.cable_targets() and not on and not Game.repairing() else DIM)


## 파워 단자 이름: 선을 다 그린 뒤 맨 위에 (선이 이름 위로 지나가 가리지 않게)
func draw_port_labels() -> void:
	var pc := Game.pc
	if not pc.has("PSU"):
		return
	var psu: Dictionary = pc.spec("PSU")
	for c in PSU_CABLES:
		if c.begins_with("pcie") and int(c.right(1)) >= psu["pcie"]:
			continue
		var r := psu_port(c)
		var on: bool = pc.cables.has(c)
		text(r[0] + 4, (r[1] + r[3]) / 2.0, PORT_SHORT[c], 22, INK if on else QUIET if c in pc.cable_targets() else Color(1, 1, 1, 0.25))   # 지금 필요 없는 선은 흐리게


## 보드 위 부품 + 선. 그래픽카드는 선 위에 (선은 카드 뒤로 지나가고, 카드 전원선 · 커넥터만 카드 앞)
func draw_inside() -> void:
	draw_parts()
	draw_cables()
	draw_gpu()
	draw_cables(true)
	draw_lcd()
	draw_fan_wires()


## 그래픽카드는 보드 위로 튀어나와 있어서 전원선 · 버튼선보다 앞에 그린다 (선은 카드 뒤로 지나감)
func draw_gpu() -> void:
	var pc := Game.pc
	if not pc.has("GPU"):
		return
	draw_brace()
	put(DB.inb(pc.parts["GPU"]), shifted(gpu_rect(), Vector2(0, lift("GPU") + gpu_sag())))
	for i in pc.spec("GPU")["pcie"]:
		box(socket_rect("pcie%d" % i), Color8(20, 20, 28))
		outline(socket_rect("pcie%d" % i), Color8(90, 90, 100))


## 선 정리: 꽂았지만 아직 정리 안 한(또는 꼬인) 전원선 (버튼선은 가늘어서 제외)
func messy() -> Array:
	return Game.pc.cables.keys().filter(func(c): return c != "front" and (not Game.pc.ties.has(c) or Game.pc.snarl.has(c)))


## 케이스 미니 LCD: 옆판 유리 안쪽에 크게 붙음 (사용자 결정). 조립 중엔 옆판을 연 상태라 오른쪽 아래 연결 상자만 보이고, 화면은 '완성 모습' · 책상 옆모습에
const LCD_RECT := [806, 124, 894, 174]
var lcd_t := 0       # 온도 · 그림 번갈아: 마지막으로 온도를 잰 시각
var lcd_temp := ""


func usb_header() -> Array:
	var b := mb_rect()
	return [b[2] - 110, b[1] + 80, b[2] - 74, b[1] + 96]


func lcd_end() -> Vector2:   # 안 꽂힌 선 끝 (LCD 왼쪽에 늘어짐)
	return Vector2(LCD_RECT[0] - 30, LCD_RECT[1] + 6)


func draw_lcd() -> void:
	var pc := Game.pc
	if not pc.has("LCD"):
		return
	var r := LCD_RECT
	box(grow(r, 3), Color8(24, 22, 30))
	var to: Vector2 = center(usb_header()) if pc.lcd_on else m.mouse if held == ["lcd_cable"] else lcd_end()
	polyline([Vector2(r[0], r[1] + 10), Vector2(r[0] - 12, r[1] + 10), to], Color8(70, 70, 84), 3)
	if pc.has("MB") and not pc.lcd_on:
		var hb := usb_header()
		outline(grow(hb, 3), Color(GOLD, 0.5 + 0.5 * sin(Time.get_ticks_msec() / 200.0)), 2)
		circle(lcd_end().x, lcd_end().y, 6, GOLD)
	lcd_face(r)
	text(r[2] - text_w("옆판 LCD", 12), r[3] + 14, "옆판 LCD", 12, QUIET)   # 오른쪽 끝 맞춤 (케이스 밖으로 안 나가게)


## LCD 화면 내용: 꺼짐 = 검정, 켜짐 = 2.5초마다 온도 ↔ 고른 그림
func lcd_face(r: Array, on := true) -> void:
	var pc := Game.pc
	if not pc.lcd_on or not on:
		box(r, Color8(10, 10, 14))
		return
	var big: float = (r[2] - r[0]) / 88.0
	var now := Time.get_ticks_msec()
	if (now / 2500) % 2 == 1:   # 2.5초마다 온도 ↔ 그림
		if now - lcd_t > 2500:
			lcd_t = now
			var bn := Bench.run(Bench.parts_of(pc), {"kind": "office"})
			lcd_temp = "CPU %s°\nGPU %s°" % [bn.get("cpu_temp", "--"), bn.get("gpu_temp", "--")]
		box(r, Color8(12, 16, 30))
		var ls := lcd_temp.split("\n")
		if big < 1.5:   # 케이스 안 작은 LCD: 글자 22로는 두 줄이 안 들어가서 한 줄씩 번갈아
			text(r[0] + 6, (r[1] + r[3]) / 2.0, ls[(now / 1250) % 2], 22, CYAN)
		else:
			for i in ls.size():
				text(r[0] + 8 * big, r[3] - 18 * big - i * 20 * big, ls[i], int(15 * big), CYAN)
	else:
		put("lcd_" + PCBuild.LCD_PICS[pc.lcd_pic], r)


## 그래픽카드 지지대: 카드 끝 쪽 아래, 케이스 바닥(파워 덮개)에서 올라오는 기둥
const BRACE_MS := 2000.0   # 바닥 → 끝까지 걸리는 시간


func brace_rect() -> Array:
	var g := gpu_rect()
	return [g[2] - 52, 84, g[2] - 30, g[1]]


## 기둥 꼭대기 높이 (brace_h 1 = 카드 밑보다 조금 더 위)
func brace_top(h: float) -> float:
	return 84 + h * (gpu_rect()[1] - 84) / 0.8


func brace_now(t0: int) -> float:
	return minf(1.0, (Time.get_ticks_msec() - t0) / BRACE_MS)


func draw_brace() -> void:
	var pc := Game.pc
	if not pc.has("BRACE"):
		return
	var h: float = brace_now(held[1]) if held.size() == 2 and held[0] == "brace" else pc.brace_h
	var r := brace_rect()
	var top := brace_top(h)
	box([r[0] + 7, 84, r[2] - 7, top], Color8(150, 150, 166))   # 기둥
	box([r[0] - 4, 84, r[2] + 4, 94], Color8(110, 110, 126))     # 받침
	box([r[0], top - 6, r[2], top], Color8(200, 200, 214))       # 머리
	if pc.needs_brace() and not pc.brace_ok() and held.is_empty():
		text(r[0] - 10, top + 16, "처짐!" if h < PCBuild.BRACE_OK[0] else "밀림!", 13, PINK)


## 그래픽카드가 처지거나(안 받침) 밀려 올라간(너무 높음) 만큼
func gpu_sag() -> float:
	var pc := Game.pc
	if not pc.has("GPU"):
		return 0.0
	var h: float = brace_now(held[1]) if held.size() == 2 and held[0] == "brace" else pc.brace_h
	var push := maxf(0.0, brace_top(h) - gpu_rect()[1]) if pc.has("BRACE") else 0.0
	if push > 0:
		return push
	return -6.0 if pc.needs_brace() and not pc.brace_ok() else 0.0


## 케이스 팬 빈 자리: 0 앞(오른쪽, 기본 팬 아래) · 1 위(윗면, 얇게 옆모습) · 2 뒤(왼쪽, 얇게 옆모습)
func fan_slot(i: int) -> Array:
	return [[810, 260, 890, 340], [740, 604, 860, 632], [294, 420, 324, 540]][i]


## 흡기일 때 바람 방향 (케이스 안쪽으로)
const FAN_IN_DIR := [Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0)]


func draw_fans() -> void:
	var pc := Game.pc
	for i in PCBuild.FAN_SLOTS.size():
		var r := fan_slot(i)
		var k := "FAN%d" % i
		if not pc.has(k):
			outline(r, DIM)
			text(r[0] + 4, (r[1] + r[3]) / 2.0, PCBuild.FAN_SLOTS[i], 13, DIM)
			continue
		var rgb: bool = pc.parts[k] == "fan3"
		if i == 0:
			put(DB.px(pc.parts[k]), r)
		else:   # 위 · 뒤는 옆에서 본 얇은 팬
			box(r, Color8(36, 34, 46))
			outline(r, Color8(90, 90, 104))
		if rgb:
			var hue := fmod(Time.get_ticks_msec() / 2000.0, 1.0)
			outline(grow(r, 2), Color.from_hsv(hue, 0.7, 1.0), 3)
		if not pc.fan_wired.has(k):   # 선 안 꽂음 → 안 돎 (바람 화살표 없음)
			continue
		var d: Vector2 = FAN_IN_DIR[i] * (1.0 if pc.fan_in.get(k, false) else -1.0)   # 정답은 안 알려 줌: 화살표만 보고 판단
		var c: Vector2 = center(r) + FAN_IN_DIR[i] * (62 if i == 0 else 34)   # 화살표는 팬 바로 안쪽에
		var a := c - d * 18
		var b := c + d * 18
		line(a, b, GOLD, 4)
		var n := Vector2(-d.y, d.x)
		poly([b + d * 8, b - d * 6 + n * 9, b - d * 6 - n * 9], GOLD)


## 팬 선: 보드 오른쪽 끝 SYS_FAN 단자 3개 (어느 팬이든 빈 단자에)
func sys_header(j: int) -> Array:
	var b := mb_rect()
	return [b[2] - 34, b[1] + 140 + j * 36, b[2] - 10, b[1] + 152 + j * 36]


func fan_wire_end(i: int) -> Vector2:   # 안 꽂은 팬 선 끝 (팬 옆에 늘어짐)
	return [Vector2(786, 286), Vector2(780, 584), Vector2(346, 440)][i]


func draw_fan_wires() -> void:
	var pc := Game.pc
	var loose := false
	for i in PCBuild.FAN_SLOTS.size():
		var k := "FAN%d" % i
		if not pc.has(k):
			continue
		var on: bool = pc.fan_wired.has(k)
		loose = loose or not on
		var to: Vector2 = center(sys_header(pc.fan_wired[k])) if on else m.mouse if held == ["fanwire", i] else fan_wire_end(i)
		polyline([center(fan_slot(i)), to], Color8(30, 30, 36), 3)
		if not on:
			circle(to.x, to.y, 6, GOLD)
	if pc.has("MB") and not pc.fans().is_empty():
		for j in 3:
			var r := sys_header(j)
			box(r, Color8(30, 30, 36))
			outline(r, Color(GOLD, 0.5 + 0.5 * sin(Time.get_ticks_msec() / 200.0)) if loose and not j in pc.fan_wired.values() else Color8(200, 200, 210), 2)
			if not in_zoom:
				text(r[0] - 40, r[3] - 2, "SYS%d" % (j + 1), 11, Color8(220, 220, 230))


func fan_rects() -> Array:   # 케이스 팬 (앞을 지나면 바람길이 막힘)
	return [[810, 380, 890, 460], [810, 500, 890, 580]] + ([fan_slot(0)] if Game.pc.has("FAN0") else [])


const MAX_BENDS := 8


## 파워 → 꺾인 점들 → 소켓 (아직 안 만진 선은 축 처진 한 점)
func cable_pts(c: String) -> Array:
	var bends: Array = Game.pc.routes.get(c, [messy_mid(c)])
	return [cable_start(c)] + bends + [center(socket_rect(c)) + out_dir(c) * lift(c)]


## 누른 곳의 선: [이름, 꺾인 점 번호, 새로 만들 점인지] · 없으면 []
func cable_at(p: Vector2) -> Array:
	var order: Array = Game.pc.cables.keys()
	order.sort_custom(func(a, b): return not Game.pc.ties.has(a) and Game.pc.ties.has(b))   # 겹친 곳에선 아직 안 만진 선부터 (다 정리한 선이 먼저 잡히지 않게)
	for c in order:
		if c == "front":
			continue
		var pts := cable_pts(c)
		for i in range(1, pts.size() - 1):
			if p.distance_to(pts[i]) < 20:
				return [c, i - 1, false]
		if p.distance_to(pts[0]) < 24 or p.distance_to(pts[-1]) < 24:   # 양 끝 커넥터는 제외
			continue
		for i in pts.size() - 1:
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])) < 16:
				if not Game.pc.routes.has(c):   # 처음 잡으면 처진 자리가 통째로 따라옴 (처짐이 꺾인 점으로 남지 않게)
					return [c, 0, false]
				if pts.size() - 2 >= MAX_BENDS:   # 너무 많으면 가까운 점을 잡음
					return [c, clampi(i, 1, pts.size() - 2) - 1, false]
				return [c, i, true]
	return []


func clamp_case(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, CASE_AREA[0] + 8, CASE_AREA[2] - 8), clampf(p.y, CASE_AREA[1] + 8, CASE_AREA[3] - 8))


## 만진 선마다 다시 판정: 팬 앞을 지나거나 다른 선과 교차하면 꼬임
func retie() -> void:
	var pc := Game.pc
	for c in pc.routes:
		if not pc.cables.has(c):
			continue
		pc.ties[c] = true
		var why := snag(c)
		if why == "":
			pc.snarl.erase(c)
		else:
			pc.snarl[c] = why


func snag(c: String) -> String:
	var others := Game.pc.cables.keys().filter(func(o): return o != c and o != "front").map(cable_pts)
	return snag_of(cable_pts(c), others)


## 선 pts가 팬 앞을 지나거나 다른 선들과 교차하는지
func snag_of(pts: Array, others: Array) -> String:
	var fans := fan_rects()
	for i in pts.size() - 1:
		var n := int(pts[i].distance_to(pts[i + 1]) / 8.0) + 1
		for k in n + 1:
			var q: Vector2 = pts[i].lerp(pts[i + 1], float(k) / n)
			for f in fans:
				if inside(q.x, q.y, f):
					return "팬 앞을 지나요"
	for r in others:
		var ends := [pts[0], pts[-1], r[0], r[-1]]
		for i in pts.size() - 1:
			for j in r.size() - 1:
				var x = Geometry2D.segment_intersects_segment(pts[i], pts[i + 1], r[j], r[j + 1])
				if x != null and ends.all(func(e): return e.distance_to(x) > 12):   # 커넥터끼리 붙은 건 괜찮음
					return "다른 선과 꼬였어요"
	return ""


## 선 정리 길잡이: 파워에서 옆으로 → 소켓 아래에서 위로 (ㄱ자).
## 다른 선(정리한 건 지금 길 · 앞 순서는 그 길잡이)과 겹치면, ㄱ자 모서리에서 가장 가까운 안 겹치는 자리로 꺾는 점을 옮김
var guides := {}   # 상태 → 꺾는 점 (끄는 동안 매 프레임 다시 찾지 않게)
func tidy_path(c: String) -> Array:
	var a := cable_start(c)
	var b: Vector2 = center(socket_rect(c)) + out_dir(c) * lift(c)   # 실제 선 끝(cable_pts)과 같은 자리
	var others := []
	for o in PSU_CABLES:
		if o == c or not Game.pc.cables.has(o):
			continue
		if Game.pc.ties.has(o) and not Game.pc.snarl.has(o):
			others.append(cable_pts(o))
		elif PSU_CABLES.find(o) < PSU_CABLES.find(c):
			others.append(tidy_path(o))
	var key := hash([c, a, b, others, Game.pc.has("FAN0")])
	if not guides.has(key):
		guides[key] = guide_bend(a, b, others)
	return [a, guides[key], b]


func guide_bend(a: Vector2, b: Vector2, others: Array) -> Vector2:
	var corner := Vector2(b.x, a.y)
	if snag_of([a, corner, b], others) == "":
		return corner
	var spots := []
	for x in range(CASE_AREA[0] + 20, CASE_AREA[2] - 10, 15):
		for y in range(CASE_AREA[1] + 20, CASE_AREA[3] - 10, 15):
			spots.append(Vector2(x, y))
	spots.sort_custom(func(p, q): return p.distance_squared_to(corner) < q.distance_squared_to(corner))
	for room in [12, 6, 0]:   # 손가락이 조금 빗나가도 되는 자리부터
		for p in spots:
			if [Vector2.ZERO, Vector2(room, 0), Vector2(-room, 0), Vector2(0, room), Vector2(0, -room)].all(func(d): return snag_of([a, p + d, b], others) == ""):
				return p
	return corner


func messy_mid(c: String) -> Vector2:   # 축 처진 선의 가장 낮은 곳 (잡는 곳)
	var a := cable_start(c)
	var b := center(socket_rect(c))
	return Vector2(a.x - 150 + CABLE_NAMES.keys().find(c) * 50, (mb_rect()[1] + a.y) / 2.0)   # 보드 아래 빈 곳으로 축 처진 고리 (화면 좌표는 위가 +y)


func cable_color(c: String) -> Color:
	return Color8(230, 190, 80) if c.begins_with("pcie") else Color8(170, 160, 220) if c == "front" else Color8(220, 140, 60)


func cable_start(c: String) -> Vector2:
	var r := psu_port(c)
	return Vector2((r[0] + r[2]) / 2.0, r[3]) if c == "front" else Vector2(r[0] + text_w(CABLE_NAMES[c], 22) + 24, (r[1] + r[3]) / 2.0)   # 이름 글자 바로 오른쪽 플러그에서 출발


func draw_cables(front := false) -> void:   # front = 그래픽카드 다음: 카드 전원선 · 꺾인 점 · 커넥터 (나머지 선은 카드 뒤)
	var pc := Game.pc
	if not front:
		draw_cable_lines(false)
		return
	draw_cable_lines(true)
	for c in pc.cables:
		var r := socket_rect(c)
		var a := cable_start(c)
		var d := out_dir(c) * lift(c)
		if c != "front":
			var pts := cable_pts(c)
			for q in pts.slice(1, pts.size() - 1):
				circle(q.x, q.y, 5, PINK if pc.snarl.has(c) else Color8(150, 146, 170))
		plug(shifted(r, d), c)
		if c != "front":
			var pr := psu_port(c)
			plug([a.x - 14, pr[1] + 3, a.x, pr[3] - 3], "psu")   # 모듈러 파워 쪽 플러그


func draw_cable_lines(gpu_power: bool) -> void:
	var pc := Game.pc
	if gpu_power:
		for c in pc.cables:
			if c.begins_with("pcie"):
				real_cable(c, cable_pts(c))
		return
	box(FRONT_SRC, Color8(60, 50, 100) if pc.cables.has("front") else DARK)   # 케이스 앞면 전원 버튼선 출발점
	outline(FRONT_SRC, CYAN if "front" in pc.cable_targets() and not Game.repairing() else DIM)
	text(FRONT_SRC[0] + 4, 98, "버튼선", 11)
	for c in pc.cables:   # 파워 포트 → 오른쪽 통로 → 소켓 높이 → 소켓 (실제 선 정리처럼, 모서리는 둥글게)
		if c.begins_with("pcie"):
			continue
		var a := cable_start(c)
		var b := center(socket_rect(c))
		var lane: float = mb_rect()[2] + 24 + CABLE_NAMES.keys().find(c) * 9
		var d := out_dir(c) * lift(c)   # 반쯤 꽂혔으면 커넥터가 빠져나와 있음
		if c != "front":   # 전원선: 꺾인 점을 따라 (점은 잡을 수 있게 draw_cables(true)가 작게 표시)
			real_cable(c, cable_pts(c))
		else:
			real_cable(c, [a, Vector2(lane, a.y), Vector2(lane, b.y + d.y), b + d])


## 실제 선처럼: 24핀은 굵은 검은 슬리브, 8핀은 노랑 · 검정 가닥, 버튼선은 가는 색선 다발. 모서리는 둥글게.
func real_cable(c: String, pts: Array) -> void:
	var path := round_path(pts, 14.0)
	match c:
		"24pin":
			polyline(path, Color8(90, 86, 104), 15)   # 어두운 배경에서도 보이게 테두리
			polyline(path, Color8(22, 20, 28), 12)
			polyline(path, Color8(52, 48, 62), 2)   # 슬리브 결
		"front":
			for k in 3:
				var off := Vector2(k * 3 - 3, k * 3 - 3)
				polyline(path.map(func(p): return p + off), [Color8(230, 230, 236), Color8(220, 70, 70), Color8(40, 40, 48)][k], 2)
		_:   # CPU 8핀 · GPU 8핀: 노랑(12V) + 검정(GND) 가닥
			polyline(path, Color8(90, 86, 104), 11)
			polyline(path, Color8(22, 20, 28), 8)
			polyline(path.map(func(p): return p + Vector2(-2, 2)), Color8(220, 180, 60), 2)
			polyline(path.map(func(p): return p + Vector2(2, -2)), Color8(60, 56, 70), 2)


## 꺾인 선의 모서리를 둥글게 (모서리마다 작은 곡선 점 추가)
func round_path(pts: Array, rad: float) -> Array:
	var out := [pts[0]]
	for i in range(1, pts.size() - 1):
		var p: Vector2 = pts[i]
		var a: Vector2 = p + (pts[i - 1] - p).limit_length(rad)
		var b: Vector2 = p + (pts[i + 1] - p).limit_length(rad)
		for t in 5:
			var u := t / 4.0
			out.append(a.lerp(p, u).lerp(p.lerp(b, u), u))
	out.append(pts[-1])
	return out


## 커넥터 머리: 검은 하우징 + 걸쇠 + 핀 구멍 줄
func plug(r: Array, c: String) -> void:
	var h := grow(r, 3)
	box(h, Color8(16, 14, 20))
	outline(h, Color8(70, 66, 84), 2)
	var tall: bool = (r[3] - r[1]) > (r[2] - r[0])
	var n: int = {"24pin": 12, "cpu8": 4, "front": 5}.get(c, 4)
	for k in n:
		var t: float = (k + 0.5) / n
		var pt := Vector2(lerpf(r[0], r[2], 0.5), lerpf(r[1], r[3], t)) if tall else Vector2(lerpf(r[0], r[2], t), lerpf(r[1], r[3], 0.5))
		box([pt.x - 2, pt.y - 2, pt.x + 2, pt.y + 2], Color8(40, 38, 50))
	if c != "front":   # 딸깍 걸쇠
		box([h[2] - 2, (h[1] + h[3]) / 2.0 - 5, h[2] + 3, (h[1] + h[3]) / 2.0 + 5] if tall else [(h[0] + h[2]) / 2.0 - 5, h[3] - 2, (h[0] + h[2]) / 2.0 + 5, h[3] + 3], Color8(70, 66, 84))


## 손가락 · 마우스를 올린 자리의 이름
func draw_hover() -> void:
	var pc := Game.pc
	if not held.is_empty() or not pc.has("MB"):
		return
	var mb: Dictionary = pc.spec("MB")
	var spots := [[cpu_rect(), "CPU 소켓 %s" % mb["socket"] + (" · " + pc.spec("CPU")["name"] if pc.has("CPU") else "")],
		[lever_rect(), "소켓 레버 (눌러서 열고 닫기)"],
		[ssd_rect(), "M.2 슬롯" + (" · " + pc.spec("SSD")["name"] if pc.has("SSD") else "")],
		[gpu_rect(), "%s · %dmm" % [pc.spec("GPU")["name"], pc.spec("GPU")["length"]] if pc.has("GPU") else "PCIe x16 (그래픽카드)"],
		[socket_rect("24pin"), "메인 24핀 소켓"], [socket_rect("cpu8"), "CPU 8핀 소켓"], [socket_rect("front"), "케이스 전원 버튼 핀"]]
	for i in mb["ram_slots"]:
		spots.append([ram_rect(i), "RAM 슬롯 %d" % (i + 1) + (" · " + DB.PARTS[pc.ram[i]]["name"] if pc.ram[i] != "" else "")])
	for s in spots:
		if inside(m.mouse.x, m.mouse.y, grow(s[0], 4)):
			hover_tip(m.mouse.x + 14, m.mouse.y + 26, s[1])
			return


const SCREW_ANIM := 450.0   # 나사 돌리는 시간(ms)


## 나사: 헐거우면 살짝 떠 있고, 누르면 드라이버가 내려와 빙글빙글 돌며 쏙 들어감 (풀 땐 반대로 올라옴)
func draw_screws() -> void:
	var pc := Game.pc
	var now := Time.get_ticks_msec()
	for s in screw_points():
		var p0: Vector2 = s[2]
		var on: bool = pc.screws[s[0]][s[1]]
		var started: int = spin.get("%s%d" % [s[0], s[1]], -100000)
		var k: float = clampf((now - started) / SCREW_ANIM, 0.0, 1.0)
		var ease: float = k * k * (3 - 2 * k)
		var up: float = (1.0 - ease) if on else ease   # 0 = 끝까지 박힘, 1 = 떠 있음
		circle(p0.x, p0.y, 10, Color8(20, 16, 30))   # 나사 구멍
		var p := p0 + Vector2(5, 5) * up
		var r: float = 8.0 + 2.0 * up                  # 떠 있으면 조금 커 보임 (가까움)
		circle(p.x + 1, p.y - 2, r, Color(0, 0, 0, 0.35 * up))   # 그림자
		circle(p.x, p.y, r, Color8(150, 150, 165).lerp(Color8(214, 214, 224), 1.0 - up))
		circle(p.x - r * 0.3, p.y + r * 0.3, r * 0.35, Color(1, 1, 1, 0.25))   # 반짝
		var turns: float = (2.5 * TAU) * (ease if on else -ease)
		var a: float = 0.6 + turns
		var d := Vector2(cos(a), sin(a)) * (r - 2)
		var e := Vector2(-d.y, d.x)
		line(p - d, p + d, Color8(60, 60, 70), 2.5)
		line(p - e, p + e, Color8(60, 60, 70), 2.5)
		if k < 1.0:   # 돌리는 동안 드라이버가 나사 위에
			var tip := p + Vector2(0, 2)
			line(tip, tip + Vector2(18, 30), Color8(200, 200, 212), 4)
			var hb := tip + Vector2(18, 30)
			for q in 3:   # 손잡이 홈이 돌아가 보이게
				var off: float = fmod(turns * 3.0 + q * 2.1, TAU)
				line(hb + Vector2(cos(off) * 5, 0), hb + Vector2(cos(off) * 5 + 14, 24), PINK.darkened(0.2 * q), 6)
		elif on and now - started < SCREW_ANIM + 250:   # 다 조이면 반짝
			m.draw_arc(Vector2(p.x, H - p.y), 14, 0, TAU, 16, Color(1, 1, 1, 1.0 - (now - started - SCREW_ANIM) / 250.0), 2)
		if tool == "driver" and not on:
			outline([p0.x - 15, p0.y - 15, p0.x + 15, p0.y + 15], GOLD if fmod(now / 400.0, 2.0) < 1 else PINK, 2)


func draw_tool_cursor() -> void:
	var x := m.mouse.x
	var y := m.mouse.y
	if tool == "driver":   # 손잡이 + 축
		line(Vector2(x, y), Vector2(x + 26, y + 26), Color8(200, 200, 210), 4)
		line(Vector2(x + 26, y + 26), Vector2(x + 50, y + 50), PINK, 12)



func draw_drag() -> void:
	if held.is_empty() or held[0] == "fan":   # 팬 선은 따로 그림
		return
	var pc := Game.pc
	var x := m.mouse.x
	var y := m.mouse.y
	if held[0] == "tie":   # 잡은 꺾인 점이 손가락을 따라옴 (선은 draw_cables가 그림)
		Game.pc.routes[held[1]][held[2]] = clamp_case(m.mouse)
		var tp := tidy_path(held[1])   # 흐린 점선 길잡이: 맞추는 건 손으로
		for i in tp.size() - 1:
			var n := int(tp[i].distance_to(tp[i + 1]) / 16.0)
			for k in n:
				if k % 2 == 0:
					line(tp[i].lerp(tp[i + 1], float(k) / n), tp[i].lerp(tp[i + 1], float(k + 1) / n), Color(INK, 0.35), 3)
		for f in fan_rects():
			outline(f, Color(PINK, 0.6), 2)
		return
	if held[0] == "cable":
		outline(grow(socket_rect(held[1]), 6), CYAN, 2)
		line(cable_start(held[1]), m.mouse, GOLD, 4)
		return
	if held[0] == "out":   # 꽂힌 부품을 재고 쪽으로
		var oid: String = pc.ram[held[2]] if held[1] == "RAM" else pc.parts[held[1]]
		if m.mouse.distance_to(hold_at) > 12:
			outline([2, 2, INV_W - 2, 640], CYAN if x < INV_W else Color(CYAN, 0.5), 3)
			text_c([0, 300, INV_W, 340], "여기 놓으면 빼기", 22, CYAN)
			fit(icon_of(oid), x, y, 56, 56)
		hold_tip(oid)
		return
	var hid := pid_of(held[1])
	var t: String = DB.PARTS[hid]["type"]   # 갈 수 있는 자리 미리 보기
	var zones := []
	if t == "RAM":
		for i in pc.ram_slots():
			if pc.ram[i] == "":
				zones.append([i, ram_rect(i)])
	elif t == "FAN":
		for i in PCBuild.FAN_SLOTS.size():
			if not pc.has("FAN%d" % i):
				zones.append([i, fan_slot(i)])
	else:
		zones.append([-1, zone(t)])
	for z in zones:
		var reason := pc.check(hid, z[0])
		outline(grow(z[1], 4), CYAN if reason == "" else PINK, 2)
		if reason != "" and inside(x, y, grow(z[1], 20)):
			text(x + 20, y - 30, reason, 14, PINK)
	fit(icon_of(hid), x, y, 56, 56)
	hold_tip(hid)


## 폰엔 마우스 올림이 없어서: 제자리에서 길게 누르면 부품 이름
func hold_tip(pid: String) -> void:
	if m.held_down and Time.get_ticks_msec() - hold_t > 450 and m.mouse.distance_to(hold_at) < 12:
		var s: String = DB.PARTS[pid]["name"]
		hover_tip(clampf(m.mouse.x + 34, 0, 1270 - text_w(s, 22) - 20), m.mouse.y + 40, s)


func draw_side() -> void:
	var pc := Game.pc
	var x0 := 930
	panel([912, 122, 1276, 638])
	var steps := [["케이스", pc.has("CASE")], ["메인보드", pc.has("MB")], ["CPU (레버 닫기)", pc.has("CPU") and not pc.lever_open],
		["서멀 구리스", pc.paste], ["쿨러", pc.has("COOLER")], ["RAM", pc.ram.any(func(r): return r != "")], ["M.2 SSD", pc.has("SSD")],
		["그래픽 (내장 OK)" if pc.igpu() and not pc.has("GPU") else "그래픽카드", pc.has("GPU") or pc.igpu()], ["파워", pc.has("PSU")],
		["전원선", pc.has("PSU") and pc.cable_targets().all(func(c): return c == "front" or pc.cables.has(c))], ["전원 버튼선", pc.cables.has("front")],
		["나사 조이기", not pc.screws.is_empty() and pc.loose().is_empty()]]
	if Game.repairing():   # 수리: 진행 막대 · 예상 성능은 답을 알려 주니 숨김 (증상 → 직접 찾기)
		var rl := wrap_text("수리 중: 만지기 전엔 뒷면 스위치를 O로 (책상에서 PC 누르기)! 전원 테스트 땐 I로. 증상이 헷갈리면 '진단'", 1256 - x0)
		for i in min(rl.size(), 3):
			text(x0, 600 - i * 30, rl[i], 22, GOLD)
		text(x0, 500, clip("전원: " + ("켜짐 (I) · 만지면 위험" if pc.live else "꺼짐 (O) · 안전"), 1256 - x0), 22, PINK if pc.live else GREEN)
		if pc.smoke > 0:
			text(x0, 466, clip("%s %d%%" % [pc.smoke_word(), roundi(pc.smoke)], 1256 - x0), 22, PINK)
			var fl := pc.fumes.keys().map(func(f): return PCBuild.FUME_FIX[f])
			var fy := 436
			for f in fl:
				for ln in wrap_text(f, 1256 - x0):
					if fy >= 380:   # 아래 전력 줄 앞까지
						text(x0, fy, ln, 16, GOLD)
					fy -= 28
		draw_power(x0, 316)
	else:
		draw_progress(steps, x0)
	draw_leds(x0)


func draw_progress(steps: Array, x0: int) -> void:
	var pc := Game.pc
	var done := steps.filter(func(s): return s[1]).size()   # 진행 막대 (할 일은 아래 '다음'이 알려 줌)
	text(x0, 610, "조립 %d / %d" % [done, steps.size()], 22, PINK)
	box([x0, 566, 1258, 584], DARK)
	box([x0, 566, x0 + (1258 - x0) * done / steps.size(), 584], GREEN)
	outline([x0, 566, 1258, 584], DIM, 2)
	var nl := wrap_text("다음: " + next_step()[0], 1256 - x0)
	for i in min(nl.size(), 2):
		text(x0, 536 - i * 28, nl[i], 22, GOLD)
	var b := Bench.run(Bench.parts_of(pc), Game.request().get("use", {}))
	var el := wrap_text("예상 " + Bench.short(b), 1256 - x0)   # 영어는 두 줄
	for i in min(el.size(), 2):
		text(x0, 456 - i * 28, el[i], 22, GREEN if b["ok"] else GOLD)
	var extra := []
	if pc.dual_channel():
		extra.append("듀얼 채널 +1")
	if pc.throttled():
		extra.append("쿨러 부족 -3")
	text(x0, 400, clip("  ·  ".join(extra), 1256 - x0), 14, GOLD)
	draw_power(x0, 316)


func draw_leds(x0: int) -> void:
	var pc := Game.pc
	text(x0, 256, "디버그 LED", 15, QUIET)
	var stage: int = post[0] if not post.is_empty() else -9
	for i in 4:
		var c := Color8(40, 32, 70)
		if stage == 4:
			c = GREEN
		elif stage != -9 and i < stage:
			c = Color8(60, 120, 90)
		elif stage != -9 and i == max(stage, 0):
			c = PINK
		frame("ui_button", [x0 + i * 84, 190, x0 + i * 84 + 74, 232], c)
		text_c([x0 + i * 84, 190, x0 + i * 84 + 74, 232], PCBuild.POST_STAGES[i], 16, Color.WHITE)
	if not post.is_empty():
		var pl := wrap_text(post[1], 1256 - x0)
		for i in min(pl.size(), 2):
			text(x0, 168 - i * 28, pl[i], 22, GREEN if stage == 4 else PINK)
	button(BTN_POST, "전원", GOLD)
	if Game.request().has("repair"):   # 수리 화면은 수리 의뢰에서만
		button(BTN_DIAG, "진단", PINK)
		button([930, 6, 1096, 62], "성능 테스트", CYAN)
		button(BTN_REPAIR_DONE, "납품하기", PINK)
		return
	elif deliver_here():
		button(BTN_DIAG, "납품하기", PINK)
	button(BTN_BENCH, "성능 테스트", CYAN)


func draw_inventory() -> void:
	panel([-12, -12, INV_W, 650])
	text(14, ROW_TOP + 22, clip("부품 재고 (끌어서 장착)", INV_W - 24), 18)
	button(BTN_DRIVER, "드라이버", GOLD if tool == "driver" else VIOLET)
	frame("ui_slot", PASTE_ROW)
	circle(26, 585, 9, Color8(200, 200, 210))
	text(46, 585, clip("서멀 구리스", PASTE_ROW[2] - 52), 16)
	var ids := inv_ids()
	if ids.is_empty():
		text(14, ROW_TOP - 58, clip("부품 재고가 없어요", INV_W - 24), 15, QUIET)
		text(14, ROW_TOP - 88, clip("쇼핑 탭에서 사 오세요", INV_W - 24), 13, DIM)
	var total := inv_all().size()
	if total > PER:
		button(BTN_PREV, "▲", VIOLET)
		button(BTN_NEXT, "▼", VIOLET)
		text(92, 85, "%d/%d" % [page + 1, (total - 1) / PER + 1], 13, QUIET)
	for i in ids.size():
		var r := inv_row(i)
		var pid := pid_of(ids[i])
		var p: Dictionary = DB.PARTS[pid]
		var cy: float = (r[1] + r[3]) / 2.0
		fit(icon_of(pid), r[0] + 16, cy, 28, 26)
		if ids[i].begins_with("u"):
			var e: Dictionary = Game.used[int(ids[i].substr(1))]
			box([r[0], r[1], r[0] + 4, r[3]], GOLD)
			var lb := used_label(e)
			text(r[0] + 36, cy, clip(p["name"], r[2] - r[0] - 46 - text_w(lb, 22)), 16, GOLD)
			text(r[2] - 4 - text_w(lb, 22), cy, lb, 16, (GREEN if e["cond"] >= 60 else PINK) if e["known"] else QUIET)
		else:
			var cnt := "x%d" % Game.stock[ids[i]]
			text(r[0] + 36, cy, clip(p["name"], r[2] - r[0] - 46 - text_w(cnt, 22)), 16)
			text(r[2] - 4 - text_w(cnt, 22), cy, cnt, 16, CYAN)
		if inside(m.mouse.x, m.mouse.y, r) and held.is_empty():   # 잘린 이름은 올리면 전체
			hover_tip(INV_W + 8, cy, p["name"])


## 팝업 밑에 깔리는 확대 장면: 조립 중인 케이스 속만 (UI 없이)
var in_zoom := false   # 확대 배경으로 그릴 땐 작은 글씨 표시를 뺌 (확대하면 거대해짐)


func draw_scene() -> void:
	in_zoom = true
	box([0, 0, 1280, H], BG)
	grid()
	draw_case()
	if Game.pc.has("CASE"):
		draw_board()
		draw_inside()
		draw_port_labels()
		if Game.repairing():
			draw_repair_bits()
		draw_screws()
	in_zoom = false


func draw() -> void:
	grid()
	draw_case()
	if Game.pc.has("CASE"):
		draw_board()
		draw_inside()
		draw_port_labels()
		if Game.repairing():
			draw_repair_bits()
			draw_smoke()
		draw_screws()
		draw_seat_hints()
		draw_clicks()
	draw_inventory()
	draw_side()
	draw_guide()
	draw_drag()
	draw_hover()
	draw_tool_cursor()
	if Game.pc.has("CASE"):
		button(BTN_SHOW, "완성 모습", CYAN if Game.pc.boots() else VIOLET)
	if showcase:
		box([0, 0, 1280, H], BG)
		grid()
		var on: bool = Game.pc.boots()
		m.modes["desk"].draw_side([382, 50, 898, 603], on)
		text(382, 624, ("완성! 전원이 켜진 모습" if on else "아직 안 켜져요 (전원 테스트로 확인)") + "  ·  누르면 닫기", 22, GREEN if on else GOLD)
	top_bar("build")
	var room: float = (BTN_SHOW[0] if Game.pc.has("CASE") else BTN_BENCH[0]) - INV_W - 34   # 아래 버튼 앞까지 한 줄
	if toast != "":   # 알림이 있으면 안내 줄 자리에 (두 줄 겹침 · 버튼 침범 없이)
		strip_note(INV_W + 20, 33, toast, room)
	else:
		text(INV_W + 20, 33, clip("끌어다 꽂기 · 재고로 끌어내면 빼기", room), 13, QUIET)


# ---------- 수리: 전원이 켜진 채 부품을 만지면 합선 → 연기 ----------
func touching(x: float, y: float) -> bool:   # 케이스 말고 부품 · 보드 · 선을 건드렸는지
	var hit := placed_at(x, y)
	return (not hit.is_empty() and hit[0] != "CASE") or not cable_at(Vector2(x, y)).is_empty()


func zap() -> void:
	var pc := Game.pc
	if not pc.fumes.has("zap"):
		sfx("error")
		m.shake(5.0, 200)
	pc.fumes["zap"] = true


## 연기: 짙을수록 많이 · 진하게 피어오름 (그림은 임시)
func draw_smoke() -> void:
	var s: float = Game.pc.smoke
	if s <= 0:
		return
	var t := Time.get_ticks_msec() / 1000.0
	var n := 3 + int(s / 5.0)
	for i in n:
		var k := fmod(t * 0.25 + i * 0.618, 1.0)   # 아래에서 위로 올라가며 옅어짐
		var x := 400.0 + fmod(i * 137.0, 420.0) + sin(t + i) * 18.0
		var y := 180.0 + k * 400.0
		circle(x, y, 18.0 + k * 40.0, Color(0.55, 0.55, 0.58, (0.08 + s / 260.0) * (1.0 - k)))


## 총 전력 막대: 파워 용량 대비 (넘으면 과부하 표시. 조립 · 수리 둘 다)
func draw_power(x0: int, y: int) -> void:
	var pc := Game.pc
	var cap := pc.capacity()
	var w := pc.watt()
	var over := pc.overloaded()
	text(x0, y + 30, "전력 %dW / %s" % [w, "%dW" % cap if cap else "파워 없음"], 16, PINK if over else INK)
	box([x0, y, 1258, y + 14], DARK)
	if cap > 0:
		var f := minf(1.0, float(w) / cap)
		box([x0, y, x0 + (1258 - x0) * f, y + 14], PINK if over else GOLD if f > 0.85 else GREEN)
	outline([x0, y, 1258, y + 14], DIM, 2)
	if over:
		text(x0, y - 16, "과부하! 용량의 %d%%" % roundi(100.0 * w / cap), 16, PINK)
	else:
		text(x0, y - 16, "12V 전류 %.1fA%s" % [w / 12.0, "  ·  %d%%" % roundi(100.0 * w / cap) if cap else ""], 16, QUIET)


# ---------- 수리: 쿨러 팬 선 · CMOS 배터리 (조립 화면에서 손으로) ----------
func fan_header() -> Array:   # 보드의 CPU_FAN 단자 (쿨러 오른쪽 위)
	var c := cooler_rect()
	return [c[2] + 8, c[3] - 64, c[2] + 30, c[3] - 52]


func fan_end() -> Vector2:   # 빠져서 늘어진 팬 선 끝 (쿨러 아래)
	var c := cooler_rect()
	return Vector2(c[2] + 10, c[1] - 26)


func battery_rect() -> Array:   # 보드 위 동전 배터리 자리
	var b := mb_rect()
	return [b[0] + 282, b[3] - 166, b[0] + 314, b[3] - 134]


func repair_down(x: float, y: float) -> bool:
	var pc := Game.pc
	if pc.faults.has("cpu_fan") and pc.has("COOLER") and Vector2(x, y).distance_to(fan_end()) < 26:
		held = ["fan"]
		return true
	if pc.has("MB") and inside(x, y, grow(battery_rect(), 8)):
		if pc.cmos_out:   # 빈 자리를 누르면 새 CR2032 딸깍 (1만, 손님 부담)
			pc.cmos_out = false
			pc.new_cmos = true
			pc.faults.erase("cmos_battery")
			toast = "새 CR2032 딸깍! (부품값 %d만, 손님 부담)" % Game.CMOS_PRICE
			sfx("latch")
		elif pc.faults.has("cmos_battery"):
			pc.cmos_out = true
			toast = "헌 배터리를 톡 뺐어요 (2.1V). 빈 자리를 눌러 새것 끼우기"
			sfx("click")
		else:
			toast = "배터리 3.0V, 멀쩡해요"
		return true
	return false


func draw_repair_bits() -> void:
	var pc := Game.pc
	if pc.has("MB"):
		var r := battery_rect()
		var c := center(r)
		circle(c.x, c.y, 16, Color8(60, 60, 70))
		if not pc.cmos_out:
			circle(c.x, c.y, 13, Color8(200, 200, 210) if not pc.faults.has("cmos_battery") else Color8(150, 140, 120))
			text(c.x - 10, c.y, "CR", 11, Color8(40, 40, 50))
	if pc.has("COOLER"):
		var h := fan_header()
		box(h, Color8(30, 30, 36))
		outline(h, Color8(230, 230, 240), 2)
		text(h[0], h[3] + 8, "FAN", 11, Color8(230, 230, 240))
		var c := cooler_rect()
		var from := Vector2(c[2] - 6, c[3] - 10)
		if pc.faults.has("cpu_fan"):
			var to: Vector2 = m.mouse if not held.is_empty() and held[0] == "fan" else fan_end()
			polyline([from, Vector2(c[2] + 10, c[3] - 30), to], Color8(30, 30, 36), 4)
			box([to.x - 6, to.y - 5, to.x + 6, to.y + 5], Color8(240, 240, 240))
		else:
			polyline([from, center(h)], Color8(30, 30, 36), 4)
