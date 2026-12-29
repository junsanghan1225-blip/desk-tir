class_name I18n
## 영어판: 화면에 그리는 순간 한국어 글자를 영어로 바꾼다 (Mode.text · text_w · wrap_text · clip 한 곳에서).
## 사전 = data/en.json { "한국어": "English" }. 숫자는 {0} {1}…로 바꿔서 찾는다 ("예산 120만 원" → "예산 {0}").
## 사전 키에 %s가 있으면 그 자리에 아무 글이나 맞춰 보고, 그 글도 다시 번역한다 (영어 쪽 {s0} {s1}로 순서 바꾸기).
## 못 찾으면 " · " / ": " 로 나눠서 조각마다 번역해 본다.
## 사전 만들기: I18N_LANG=en I18N_DUMP=파일 로 smoke.gd를 돌리면 사전에 없는 문장이 파일로 모인다.

const PATH := "res://data/en.json"
const SETTINGS := "user://lang.txt"
static var lang := ""          # "ko" | "en"
static var dict := {}
static var pats := []         # [RegEx, 영어] (키에 %s 있는 것)
static var cache := {}
static var misses := {}
static var _num := RegEx.create_from_string("([+-]?)(\\d[\\d,]*)(?: ?만 ?원?|(?=/[+-]?\\d[\\d,]* ?만))|\\d[\\d,.]*")   # 65/200만 의 65도 돈   # 돈(만 원)은 ₩K/M으로, 나머지 숫자는 그대로
static var _ph := RegEx.create_from_string("\\{(\\d+)\\}")
static var _ko := RegEx.create_from_string("[가-힣]")
static var _lead := RegEx.create_from_string("^[^가-힣]+")
static var _tail := RegEx.create_from_string("[^가-힣]+$")
static var depth := 0


static func init() -> void:
	if ResourceLoader.exists(PATH):
		dict = load(PATH).data
	for k: String in dict:
		if k.contains("%s"):   # 키에 %s → 정규식. 숫자 자리 {n}도 아무 번호나 맞게 (실제 글에선 번호가 밀려 있음)
			var re := ""
			var kinds := []
			var i := 0
			while i < k.length():
				if k.substr(i, 2) == "%s":
					re += "(.*?)"
					kinds.append(-1)
					i += 2
					continue
				var ph := _ph.search(k, i)
				if ph and ph.get_start() == i:
					re += "\\{(\\d+)\\}"
					kinds.append(int(ph.get_string(1)))
					i = ph.get_end()
					continue
				var c := k[i]
				re += "\\" + c if "\\^$.|?*+()[]{}".contains(c) else c
				i += 1
			pats.append([RegEx.create_from_string("^" + re + "$"), dict[k], kinds])
	var s := FileAccess.open(SETTINGS, FileAccess.READ)
	if s:
		lang = s.get_as_text().strip_edges()
	if OS.get_environment("I18N_LANG") != "":   # 테스트용: 언어 강제 · 모르는 문장을 파일로
		lang = OS.get_environment("I18N_LANG")
	if lang not in ["ko", "en"]:
		lang = "ko" if OS.get_locale_language() == "ko" else "en"


static func set_lang(l: String) -> void:
	lang = l
	cache.clear()
	var s := FileAccess.open(SETTINGS, FileAccess.WRITE)
	if s:
		s.store_string(l)


static func t(s: String) -> String:
	if lang != "en" or _ko.search(s) == null:
		return s
	if cache.has(s):
		return cache[s]
	var nums := []
	var key := ""
	var at := 0
	for mt in _num.search_all(s):
		key += s.substr(at, mt.get_start() - at) + "{%d}" % nums.size()
		nums.append(won(mt.get_string(1), mt.get_string(2)) if mt.get_string(2) != "" else mt.get_string())
		at = mt.get_end()
		if s.left(mt.get_start()).ends_with("구독자 ") or s.substr(at).strip_edges().begins_with("명"):   # 구독자 1만은 돈이 아님
			nums[-1] = nums[-1].replace("₩", "")
	key += s.substr(at)
	var out := find(key)
	if out == "":
		_dump(key)
		out = s
	else:
		for k in range(nums.size() - 1, -1, -1):
			out = out.replace("{%d}" % k, nums[k])
	cache[s] = out
	return out


## 숫자 자리표시가 든 키 → 영어 (자리표시 그대로). 못 찾으면 ""
static func find(key: String) -> String:
	if _ko.search(key) == null:
		return key
	if dict.has(key):
		return dict[key]
	if depth > 8:
		return ""
	depth += 1
	var out := _find(key)
	depth -= 1
	return out


static func _find(key: String) -> String:
	for p in pats:
		var mt: RegExMatch = p[0].search(key)
		if mt == null:
			continue
		var en: String = p[1]
		var parts := []
		var nums := {}
		var ok := true
		for g in range(1, mt.get_group_count() + 1):
			var kind: int = p[2][g - 1]
			if kind >= 0:
				nums[kind] = mt.get_string(g)
				continue
			var tr := part(mt.get_string(g)) if mt.get_string(g) != "" else ""
			if tr == "" and mt.get_string(g) != "":
				ok = false
				break
			parts.append(tr)
		if not ok:
			continue
		var out := ""   # 영어 쪽 {n} → 실제 번호
		var at := 0
		for ph in _ph.search_all(en):
			out += en.substr(at, ph.get_start() - at) + "{%s}" % nums.get(int(ph.get_string(1)), ph.get_string(1))
			at = ph.get_end()
		en = out + en.substr(at)
		for g in parts.size():
			if en.contains("{s%d}" % g):
				en = en.replace("{s%d}" % g, parts[g])
			else:
				var i := en.find("%s")
				if i >= 0:
					en = en.left(i) + parts[g] + en.substr(i + 2)
		return en
	var lead := _lead.search(key)
	var tail := _tail.search(key)
	if key.length() > 2 and key.begins_with("\"") and key.ends_with("\""):   # 손님 말 "…"
		var mid := part(key.substr(1, key.length() - 2))
		if mid != "":
			return "\"" + mid + "\""
	# 앞뒤 기호 · 따옴표 · 숫자는 그대로 두고 가운데만
	if lead and lead.get_end() < key.length():   # 앞 기호 · 숫자만 떼고
		var b := part(key.substr(lead.get_end()))
		if b != "":
			return lead.get_string() + b
	if tail and tail.get_start() > 0:
		var a := part(key.left(tail.get_start()))
		if a != "":
			return a + tail.get_string()
	for sep in ["  ·  ", " · ", ": ", " → "]:   # 이어 붙인 글: 조각마다
		var i := key.find(sep)
		if i <= 0 or i + sep.length() >= key.length():
			continue
		var cut := i + 2 if sep == ": " else i
		var a := part(key.left(cut))
		var b := part(key.substr(cut if sep == ": " else i + sep.length()))
		if a != "" and b != "":
			return a + b if sep == ": " else a + sep + b
	for i in range(key.length() - 1, 0, -1):   # 사전에 있는 가장 긴 앞부분 + 나머지
		if dict.has(key.left(i)):
			var b := part(key.substr(i))
			if b != "":
				return dict[key.left(i)] + b
	for i in range(1, key.length()):   # 앞부분 + 사전에 있는 가장 긴 뒷부분
		if dict.has(key.substr(i)) and not key.substr(i).contains("{"):
			var a := part(key.left(i))
			if a != "":
				return a + dict[key.substr(i)]
	return ""


## 조각 번역: 조각 안의 {3} {4} 같은 번호를 {0} {1}로 바꿔 찾고 다시 되돌림
static func part(s: String) -> String:
	if _ko.search(s) == null:
		return s
	var ids := []
	var local := ""
	var at := 0
	for mt in _ph.search_all(s):
		local += s.substr(at, mt.get_start() - at) + "{%d}" % ids.size()
		ids.append(mt.get_string(1))
		at = mt.get_end()
	local += s.substr(at)
	var en := find(local)
	if en == "" or ids.is_empty():
		return en
	var out := ""
	at = 0
	for mt in _ph.search_all(en):
		out += en.substr(at, mt.get_start() - at) + "{%s}" % ids[int(mt.get_string(1))]
		at = mt.get_end()
	return out + en.substr(at)


static func _dump(key: String) -> void:
	if misses.has(key):
		return
	misses[key] = true
	var path := OS.get_environment("I18N_DUMP")
	if path != "":
		var d := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
		d.seek_end()
		d.store_line(key.replace("\n", "\\n"))


## 만 원 → ₩320K · ₩1.05M (사용자 결정 2026-12-04)
static func won(sign: String, man: String) -> String:
	var n := int(man.replace(",", ""))
	if n < 100:
		return "%s₩%dK" % [sign, n * 10]
	var m := ("%.2f" % (n / 100.0)).rstrip("0").rstrip(".")
	return "%s₩%sM" % [sign, m]
