extends SceneTree
## 의뢰별 최저 비용 · 마진 점검:  godot --headless --path . --script godot/margin.gd
## 최저 비용 = 성능 조건을 맞추는 가장 싼 새 PC (+ 책상 의뢰면 필수 소품 · 조건 맞는 모니터 · 키보드 · 마우스)
## 해금은 의뢰 날짜에 맞춰: 1~2일 기본, 3일 게이밍 라인, 4일~ 하이엔드까지 (돈을 모아 산다고 가정)

const KB := 2       # 가장 싼 키보드
const MOUSE := 4    # 가장 싼 마우스


func by_type(t: String, lines: Array) -> Array:
	var a := DB.PARTS.keys().filter(func(id): return DB.PARTS[id]["type"] == t and (not DB.PARTS[id].has("line") or DB.PARTS[id]["line"] in lines))
	a.sort_custom(func(x, y): return DB.PARTS[x]["price"] < DB.PARTS[y]["price"])
	return a


func p(id: String) -> Dictionary:
	return DB.PARTS[id] if id != "" else {}


func cheapest_pc(use: Dictionary, lines: Array) -> Array:
	var best := 99999
	var pick := {}
	var cases := by_type("CASE", lines)
	var psus := by_type("PSU", lines)
	var ssds := by_type("SSD", lines)
	var mbs := by_type("MB", lines)
	for cpu in by_type("CPU", lines):
		for gpu in [""] + by_type("GPU", lines):
			for ram in by_type("RAM", lines):
				var base: int = p(cpu)["price"] + (p(gpu).get("price", 0)) + 2 * p(ram)["price"]
				if base >= best:
					continue
				for cool in by_type("COOLER", lines):
					if base + p(cool)["price"] >= best:
						break
					for mb in mbs:
						if p(mb)["socket"] != p(cpu)["socket"]:
							continue
						var c1: int = base + p(cool)["price"] + p(mb)["price"]
						if c1 >= best:
							break
						for cs in cases:
							var cc: Dictionary = p(cs)
							if c1 + cc["price"] >= best:
								break
							if (p(mb)["size"] == "ATX" and cc["mb_max"] != "ATX") or p(cool)["height"] > cc["cooler_max"] or (gpu != "" and p(gpu)["length"] > cc["gpu_max"]):
								continue
							for psu in psus:
								if c1 + cc["price"] + p(psu)["price"] >= best:
									break
								if gpu != "" and p(gpu).get("pcie", 0) > p(psu).get("pcie", 0):
									continue
								for ssd in ssds:
									var cost: int = c1 + cc["price"] + p(psu)["price"] + p(ssd)["price"]
									if cost >= best:
										break
									var d := {"CPU": cpu, "GPU": gpu, "RAM": [ram, ram], "COOLER": cool, "CASE": cs, "MB": mb, "PSU": psu, "SSD": ssd, "faults": {}, "loose": [], "tidy": false, "paste_heat": 0, "chip": 0, "xmp": false, "oc": 0, "laptop": false, "pin_bent": false, "fans": 0, "fan_noise": 0, "dead_cooler": false, "cond": {}}
									if Bench.run(d, use)["ok"]:
										best = cost
										pick = d
	return [best, pick]


func cheapest_item(ids: Array, lines: Array) -> int:
	var c := 99999
	for id in ids:
		var it: Dictionary = DB.ITEMS[id]
		if not it.has("line") or it["line"] in lines:
			c = mini(c, it["price"])
	return c


func cheapest_monitor(use: Dictionary, lines: Array, need: Array) -> int:
	var c := 99999
	for id in DB.ITEMS:
		if not Rules.is_monitor(id) or (DB.ITEMS[id].has("line") and DB.ITEMS[id]["line"] not in lines):
			continue
		if not need.is_empty() and not (id in need or "monitor" in need):
			continue
		if Rules.screen_fit([{"id": id, "layer": "desk", "x": 400, "y": 0}], use) >= 1.0:
			c = mini(c, DB.ITEMS[id]["price"])
	return c


func _init() -> void:
	print("일차 | 종류 | 손님 | 예산 | 최저 비용 | 남는 돈(별0~3: 40/80/100/100% + 팁 4%×별)")
	var from := int(OS.get_cmdline_user_args()[0]) if not OS.get_cmdline_user_args().is_empty() else 0   # -- 6 → 6일차부터만
	for r in DB.REQUESTS:
		var kind := Rules.kind_of(r)
		var day: int = r["day"] if r["day"] > 0 else 3
		var lines := [] if day <= 2 else ["gamer"] if day == 3 else ["gamer", "premium"]
		if kind == "repair" or r["day"] < from or (OS.get_cmdline_user_args().size() > 1 and kind != "upgrade"):
			continue
		if kind == "upgrade":   # 손님 PC에서 한 부품만 바꿔서 되는지 · 그 값
			var d := Bench.parts_of(PCBuild.full(r["upgrade"]["pc"]))
			var now := Bench.run(d, r["use"])
			var fx := Bench.fix(d, r["use"], func(q): return not q.has("line") or q["line"] in lines)
			print("%d | upgrade | %s | %d | %s" % [r["day"], r["customer"], r["budget"], "이미 목표 넘음!" if now["ok"] else "부품 하나로 안 됨" if fx.is_empty() else "%s 교체 %d만 (+보드 %s)" % [fx["id"], fx["cost"], fx["mb"]]])
			continue
		var pc := cheapest_pc(r["use"], lines)
		var cost: int = pc[0]
		var mon_need := []
		if kind == "full":
			for q in r["required"]:
				if q["any"].any(func(i): return Rules.is_monitor(i) or i == "monitor"):
					mon_need = q["any"]
					continue
				cost += cheapest_item(q["any"], lines) * q["count"]
			cost += cheapest_monitor(r["use"], lines, mon_need) + KB + MOUSE
		var b: int = r["budget"]
		var tip := b * 4 / 100
		print("%d | %s | %s | %d | %d | 별3 %+d · 별2 %+d · 별1 %+d · 별0 %+d" % [r["day"], kind, r["customer"], b, cost, b + 3 * tip - cost, roundi(b * 0.8) + 2 * tip - cost, roundi(b * 0.4) + tip - cost, -cost])
	quit()
