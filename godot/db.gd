class_name DB
## data/*.json 과 resource/*.png 를 읽는다 (pico2d 버전과 같은 파일).

const THEME_NAMES := {"cozy": "아늑", "focus": "집중", "gamer": "게이머", "minimal": "미니멀"}
static var ITEMS := {}
static var PARTS := {}
static var REQUESTS := []
static var UPGRADES := {}
static var DAYS := {}
static var STORY := {}   # 큰 목표 · 시작 이야기 · 손님별 뒷이야기 (Godot 판)
static var VOICES := {}  # 손님 말투: say = 상황별 대사(말투마다), who = 손님별 말투 · 찾으러 올 때(ask) · 마음에 들 때(best)
static var _tex := {}


static func _static_init() -> void:
	for it in _load("items"):
		ITEMS[it["id"]] = it
	for p in _load("parts"):
		PARTS[p["id"]] = p
	REQUESTS = _load("requests")
	for r in REQUESTS:   # 손님마다 자기 얼굴 ("face"는 그림이 없는 pico2d 버전이 씀)
		r["face"] = r.get("art", r["face"])
	for u in _load("upgrades"):
		UPGRADES[u["id"]] = u
	for d in _load("days"):
		DAYS[d["day"]] = d
	STORY = _load("story")
	VOICES = _load("voices")


## 손님이 상황(key)에 하는 말. 말투가 없거나 그 말투에 없는 상황이면 기본 말투
static func say(req: Dictionary, key: String) -> String:
	var who: Dictionary = VOICES["who"].get(req.get("customer", ""), {})
	if key in ["ask", "best"] and who.has(key):   # 손님마다 다른 말. 다시 왔을 땐 다음 말 (수리로 온 날은 안 셈)
		var before := REQUESTS.filter(func(r): return r["customer"] == req["customer"] and r["day"] < req.get("day", 0) and r["day"] > 0 and not r.has("repair")).size()
		return who[key][mini(before, who[key].size() - 1)]
	var s: Dictionary = VOICES["say"]["game_good" if key == "best" else "put" if key == "ask" else key]
	return s.get(who.get("voice", "base"), s["base"])


static func _load(name: String):
	return ints(load("res://data/%s.json" % name).data)


## JSON 숫자는 전부 실수로 읽히므로, 소수점 없는 값은 정수로 되돌린다 (가격이 "25.0만"으로 찍히지 않게).
static func ints(v):
	if v is float and v == floor(v):
		return int(v)
	if v is Array:
		for i in v.size():
			v[i] = ints(v[i])
	elif v is Dictionary:
		for k in v:
			v[k] = ints(v[k])
	return v


static func spec(id: String) -> Dictionary:
	return ITEMS[id] if ITEMS.has(id) else PARTS[id]


## 부품 아이콘용 PixelLab 그림 이름 (resource/pixellab/). 부품 id → 닮은 부품(look) → 종류 공통 순으로 찾음.
const PX_TYPE := {"CPU": "cpu", "SSD": "ssd", "PSU": "psu", "FAN": "zoom_fan", "BRACE": "brace", "LCD": "lcd_cozy"}   # 종류 전체가 한 그림


## 부품 아이콘: PixelLab 그림 → 같은 화풍으로 바꾼 그림(styled/) → "" (기존 그림)
static func px(id: String) -> String:
	var t: String = PARTS[id]["type"] if PARTS.has(id) else ""
	for c in [id, look(id), PX_TYPE.get(t, "")]:
		if c != "" and _has("pixellab/" + c):
			return "pixellab/" + c
	return "styled/" + id if _has("styled/" + id) else ""


## 조립 화면(보드 위) 그림: 부품 id → 닮은 부품 → 종류 공통. 쇼핑 아이콘과 같은 제품으로 보이게
const INB_TYPE := {"CPU": "cpu", "SSD": "ssd", "PSU": "psu"}
static func inb(id: String) -> String:
	for c in [id, look(id)]:
		if _has("pixellab/inb_" + c):
			return "inb_" + c
	return "inb_" + INB_TYPE.get(PARTS[id]["type"], look(id))


static var _skin := {}


## 그림 이름(소품 id · id__c색 · top_ · inb_ · front_case …)을 PixelLab 그림으로 바꿔 줌. 쇼핑 · 책상 · 조립 · 창고 어디서나 같은 그림.
## 없으면 같은 화풍으로 바꾼 원래 그림(styled/), 그것도 없으면 원래 그림.
static func skin(name: String) -> String:
	if not _skin.has(name):
		var s := name
		if _has("pixellab/" + name):
			s = "pixellab/" + name
		elif ITEMS.has(name.get_slice("__", 0)) and _has("styled/" + name):
			s = "styled/" + name
		_skin[name] = s
	return _skin[name]


static func _has(name: String) -> bool:
	return ResourceLoader.exists("res://resource/real/%s.png" % name) or ResourceLoader.exists("res://resource/%s.png" % name)


static func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		var real := "res://resource/real/%s.png" % name   # 실제 비율 정면 그림이 있으면 그걸로 (pico2d는 원래 그림)
		var px := "res://resource/pixellab/%s.png" % name   # UI 틀(ui_*)은 PixelLab 그림 우선 (다른 그림은 skin()으로)
		_tex[name] = load(px if name.begins_with("ui_") and ResourceLoader.exists(px) else real if ResourceLoader.exists(real) else "res://resource/%s.png" % name)
		if name.begins_with("pixellab/") or name.begins_with("styled/"):   # 투명 여백을 잘라 다른 아이콘처럼 칸을 채우게
			var at := AtlasTexture.new()
			at.atlas = _tex[name]
			at.region = Rect2(_tex[name].get_image().get_used_rect())
			_tex[name] = at
	return _tex[name]


## 그림이 따로 없는 확장 부품은 비슷한 부품 그림을 빌려 씀 (parts.json "look")
static func look(id: String) -> String:
	return PARTS[id].get("look", id) if PARTS.has(id) else id


## 소품은 실제 비율 그림(5.5px/cm)을 책상 축척(Rules.UNIT)에 맞춰 줄인 크기
static func size_of(name: String) -> Vector2i:
	var s := tex(name).get_size()
	return Vector2i((s * Rules.UNIT / 5.5).round()) if ITEMS.has(name.get_slice("__", 0)) else Vector2i(s)
