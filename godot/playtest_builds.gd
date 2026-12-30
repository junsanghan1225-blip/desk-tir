extends "res://godot/margin.gd"
## 자동 플레이(playtest.gd)용 부품 조합표: 의뢰 x 해금 x 목표 여유마다 가장 싼 새 PC. -- 조각번호 조각수 출력파일

const SCALE := {"under": 0.8, "tight": 1.0, "safe": 1.12, "over": 1.4}


static func scaled(use: Dictionary, k: float) -> Dictionary:
	var u := use.duplicate()
	if u.has("fps"):
		u["fps"] = u["fps"] * k
	if u.has("min"):
		u["min"] = u["min"] / k
	if u.has("sec"):
		u["sec"] = u["sec"] / k
	return u


func cheapest_pc(use: Dictionary, lines: Array) -> Array:   # margin.gd와 같은 답을 더 빨리: 나머지를 최고로 둬도 안 되는 CPU·GPU·RAM은 건너뜀
	var best := 99999
	var pick := {}
	var T := {}
	for t in ["CASE", "PSU", "SSD", "MB", "COOLER"]:
		T[t] = by_type(t, lines)
	var ssd := ""
	for s in T["SSD"]:
		if ssd == "" and Bench.gb_of(p(s)["capacity"]) >= use.get("storage", 0):
			ssd = s
	if ssd == "":
		return [99999, {}]
	for cpu in by_type("CPU", lines):
		for gpu in [""] + by_type("GPU", lines):
			for ram in by_type("RAM", lines):
				var base: int = p(cpu)["price"] + p(gpu).get("price", 0) + 2 * p(ram)["price"] + p(ssd)["price"]
				if base >= best:
					continue
				var d := {"CPU": cpu, "GPU": gpu, "RAM": [ram, ram], "COOLER": "cool7", "CASE": "case7", "MB": "mb9", "PSU": "psu4", "SSD": ssd, "faults": {}, "loose": [], "tidy": false, "paste_heat": 0, "chip": 0, "xmp": true, "oc": 1, "laptop": false, "pin_bent": false, "fans": 0, "fan_noise": 0, "dead_cooler": false, "cond": {}}
				var loose_use := use.duplicate()
				loose_use.erase("quiet")
				if not Bench.run(d, loose_use)["ok"]:
					continue
				for mb in T["MB"]:
					if p(mb)["socket"] != p(cpu)["socket"] or base + p(mb)["price"] >= best:
						continue
					for cool in T["COOLER"]:
						for cs in T["CASE"]:
							var cc: Dictionary = p(cs)
							var c1: int = base + p(mb)["price"] + p(cool)["price"] + cc["price"]
							if c1 >= best or (p(mb)["size"] == "ATX" and cc["mb_max"] != "ATX") or p(cool)["height"] > cc["cooler_max"] or (gpu != "" and p(gpu)["length"] > cc["gpu_max"]):
								continue
							for psu in T["PSU"]:
								if c1 + p(psu)["price"] >= best:
									break
								if psu == "psu8" or p(gpu).get("pcie", 0) > p(psu).get("pcie", 0):
									continue
								d.merge({"MB": mb, "COOLER": cool, "CASE": cs, "PSU": psu}, true)
								var r := Bench.run(d, use)
								if r["ok"] and r["cpu_temp"] < 88:
									best = c1 + p(psu)["price"]
									pick = {"case": cs, "mb": mb, "cpu": cpu, "cooler": cool, "ram": [ram, ram], "gpu": gpu, "psu": psu, "ssd": ssd}
									break
	return [best, pick]


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var out := {}
	for i in DB.REQUESTS.size():
		var r: Dictionary = DB.REQUESTS[i]
		if i % int(a[1]) != int(a[0]) or r["day"] == 0 or not Rules.kind_of(r) in ["pc", "full"]:
			continue
		for lines in [[], ["gamer"], ["gamer", "premium"]]:
			for v in SCALE:
				if r["use"]["kind"] == "office" and v != "tight":
					continue
				out["%d|%d|%s" % [i, lines.size(), v]] = cheapest_pc(scaled(r["use"], SCALE[v]), lines)
	var f := FileAccess.open(a[2], FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	quit()
