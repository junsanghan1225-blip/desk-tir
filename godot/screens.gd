## 단순한 화면들: 타이틀 · 하루 뉴스 · 손님 · 결과 · 영업 마감 · 상품 상세 · 영수증


class Title extends Mode:
	const BTN_CONTINUE := [124, 300, 524, 352]
	const BTN_NEW := [124, 230, 524, 282]
	const BTN_ALBUM := [544, 300, 704, 352]
	const BTN_PRIVACY := [124, 40, 424, 88]
	const PRIVACY_URL := "https://junsanghan1225-blip.github.io/desk-tir/privacy"   # docs/privacy.md (GitHub Pages)
	var saved := {}
	var message := ""

	func enter() -> void:
		saved = Game.peek()

	func down(x: float, y: float, _right: bool) -> void:
		if inside(x, y, BTN_ALBUM):
			sfx("click")
			m.push("album")
		elif inside(x, y, BTN_PRIVACY):
			OS.shell_open(PRIVACY_URL + ("-en" if I18n.lang == "en" else ""))
		elif not saved.is_empty() and inside(x, y, BTN_CONTINUE):
			m.go(Game.load_save())
		elif inside(x, y, BTN_CONTINUE if saved.is_empty() else BTN_NEW):
			Game.delete_save()
			Game.new_game()
			m.go("news")

	func draw() -> void:
		spr("title_bg", 640, 360)
		text(120, 470, "데스크테리어 의뢰소", 64, PINK)   # 조명은 노란빛으로 바꿔 분홍 글자와 구분 (2026-12-02 사용자 선택)
		text(124, 394, "손님의 애매한 주문을 읽고, 책상을 꾸미고 PC를 조립해 주세요", 22, Color8(200, 192, 240))
		if saved.is_empty():
			button(BTN_CONTINUE, "새 게임 시작", PINK)
		else:
			button(BTN_CONTINUE, "이어하기  ·  %d일차 · 가게 돈 %d만" % [saved["day"], saved["money"]], PINK)
			button(BTN_NEW, "새 게임 (저장 기록이 지워져요)", VIOLET)
		button(BTN_ALBUM, "앨범", CYAN)
		button(BTN_PRIVACY, "개인정보처리방침", VIOLET)
		box([BTN_ALBUM[2] + 14, BTN_ALBUM[1], BTN_ALBUM[2] + 34 + text_w("진행은 자동으로 저장돼요", 22), BTN_ALBUM[3]], Color(0.04, 0.02, 0.1, 0.6))   # 창밖 불빛 위에서도 읽히게 버튼과 같은 높이의 은은한 바탕
		text(BTN_ALBUM[2] + 24, 324, "진행은 자동으로 저장돼요", 22, Color8(200, 192, 240))   # 버튼 줄 오른쪽 끝에 같은 높이로 (조명 빛 위는 글자가 안 읽혀서)
		if message != "":
			text(124, 610, message, 20, GREEN)


class News extends Mode:
	const WEATHER := {"rain": "비", "night": "맑은 밤", "sunset": "노을", "snow": "눈", "sunny": "맑음"}

	func enter() -> void:
		Game.start_day()

	func down(_x: float, _y: float, _right: bool) -> void:
		if Game.day == 1 and Game.order_index == 0:   # 첫날 아침: 삼촌 전화로 전체 흐름 안내 (튜토리얼)
			m.push("uncle")
			return
		if DB.STORY.get("kim_visits", {}).has(str(Game.day)) and Game.order_index == 0 and not Game.stats.has("kim%d" % Game.day):   # 6 · 8일차 아침: 김사장 방문 판매 (늘 뻥파워)
			m.push("peddler")
			return
		m.go("request")

	func draw() -> void:
		var d := Game.today()
		box([0, 0, 1280, H], BG)
		m.draw_texture_rect_region(DB.tex("room_bg_" + d["weather"]), Rect2(120, H - 603, 1040, 266), Rect2(28, 242, 744, 190))  # 창밖 풍경만 크게
		text(120, 660, "%d일차 아침  ·  오늘 날씨: %s" % [Game.day, WEATHER[d["weather"]]], 24, CYAN)
		panel([120, 180, 1160, 310], true)
		text(150, 270, clip(d["news"], 990), 22)
		text(150, 222, clip(d["hint"], 990), 17, GOLD)
		text(120, 150, "오늘의 목표: %s  (+%d만)" % [Game.daily()[0], Game.daily()[1]], 22, GREEN)
		text(120, 110, "가게 돈 %d만 원  ·  가게 레벨 %d  ·  오늘 손님 %d명" % [Game.money, Game.level(), Game.todays_requests().size()], 17, QUIET)
		text(120, 66, "화면을 눌러 가게 열기", 18, DIM)
		goal_line(self, 30)
		if Game.day == 1:   # 첫날 아침: 큰 목표 이야기
			box([120, 337, 1160, 603], Color(0.03, 0.02, 0.08, 0.82))
			var intro: Array = DB.STORY["intro"]
			for i in intro.size():
				text(150, 560 - i * 56, intro[i], 22 if i < intro.size() - 1 else 33, INK if i < intro.size() - 1 else GOLD)


	## 큰 목표 진행 막대 (아침 · 마감 화면 공통)
	static func goal_line(md: Mode, y: float, x := 700.0) -> void:
		var left: int = Game.last_day() - Game.day
		md.text(x, y, "가게 지키기  %d / %d만  ·  %s" % [Game.money, Game.goal(), "오늘이 마지막 날!" if left == 0 else "D-%d" % left], 22, GREEN if Game.goal_met() else Mode.GOLD)
		md.box([x, y - 32, x + 460, y - 24], Mode.DARK)
		md.box([x, y - 32, x + 460 * minf(1.0, float(Game.money) / Game.goal()), y - 24], Mode.GREEN if Game.goal_met() else Mode.GOLD)


class Request extends Mode:
	## 가게 카운터: 손님이 문으로 들어와 카운터 앞에 섬(수리 · 업그레이드는 자기 PC를 카운터에 털썩) → 말풍선 한 줄씩 → 카운터에 주문 메모 → '수락'
	const WALK := 0.7   # 카운터 앞에 스르륵 나타나는 시간
	const MEMO := [700, 30, 1250, 630]
	const BTN_ACCEPT := [960, 50, 1230, 120]
	const BTN_AGAIN := [720, 50, 940, 120]
	var phase := 0   # 0 들어오는 중 · 1 말풍선 · 2 주문 메모 (수락 대기)
	var li := 0
	var t0 := 0
	var said := 0   # 지금 대사가 뜬 시각 (입 움직임)
	var thumped := false

	func enter() -> void:
		Game.reset_order()
		sfx("door")
		phase = 0
		li = 0
		thumped = false
		t0 = Time.get_ticks_msec()

	func t() -> float:
		return (Time.get_ticks_msec() - t0) / 1000.0

	func brings_pc() -> bool:
		return Game.request().has("repair") or Game.request().has("upgrade")

	func down(x: float, y: float, _right: bool) -> void:
		if phase == 0:   # 누르면 걸어오기 건너뜀
			phase = 1
			said = Time.get_ticks_msec()
			return
		if phase == 1:
			li += 1
			said = Time.get_ticks_msec()
			sfx("click")
			if li >= Game.lines().size():
				phase = 2
			return
		if inside(x, y, BTN_AGAIN):   # 말 다시 듣기
			phase = 1
			li = 0
			said = Time.get_ticks_msec()
			sfx("click")
			return
		if not inside(x, y, BTN_ACCEPT):   # 수락을 눌러야 넘어감
			return
		sfx("buy")
		m.modes["shop"].cat = "parts"
		if Game.request().has("repair"):   # 수리 의뢰: 맡긴 PC를 수리 화면에서 바로 살펴봄
			m.go("build")
			m.push("diag")
		elif Game.request().has("upgrade"):   # 업그레이드: 쓰던 PC를 조립대에 올려 두고 시작 (성능 테스트로 발목 찾기)
			m.go("build")
		else:
			m.go("shop")

	func mood() -> String:
		var req := Game.request()
		if not req.get("returns", false):
			return "neutral"
		return "happy" if Game.history.get(req["customer"], 0) >= 2 else "sad"

	func draw() -> void:
		var req := Game.request()
		var k := clampf(t() / WALK, 0.0, 1.0) if phase == 0 else 1.0
		if phase == 0 and k >= 1.0:
			phase = 1
			said = Time.get_ticks_msec()
		var x := STAND_X if phase < 2 else 380.0   # 메모를 볼 땐 옆으로 비켜 섬
		draw_shop()
		var walking := k < 1.0
		draw_guest("face_%s_%s" % [req["face"], mood()], x, -24.0 * (1.0 - k), k, phase == 1 and li < Game.lines().size() and is_talking(Game.lines()[li], said))   # 스르륵 떠오르며 나타남
		if brings_pc():
			if not walking and not thumped:   # 카운터에 털썩
				thumped = true
				sfx("place")
				m.shake(4.0)
		draw_counter(phase != 2)   # 메모가 뜨면 계산대 화면은 메모 뒤로 반쯤 가려지니 안 그림
		if brings_pc() and not walking:
			draw_shadow(ON_COUNTER)
			draw_tower(ON_COUNTER, false, Game.request().get("repair", Game.request().get("upgrade", {})).get("pc", {}).get("case", ""))
		draw_light()
		text(40, 680, "%d일차  ·  손님 %d/%d  ·  %s" % [Game.day, Game.order_index + 1, Game.todays_requests().size(), req["customer"]], 22, CYAN)
		if req.get("returns", false):
			chip(40, 640, "단골 손님", GOLD)
		if phase == 1:
			var ls := Game.lines()
			var shown := [("\"%s\"" % ls[li]) if li == 0 else ls[li]] if li < ls.size() else []
			talk(req["customer"], shown, "누르면 다음 ▼")
		elif phase == 2:
			draw_memo()

	func memo_rows() -> Array:
		var req := Game.request()
		var kind := Rules.kind_of(req)
		var rows := [["고장 하나 고칠 때마다 %d만 원 + 부품값 따로" % Game.REPAIR_FEE if req.has("repair") else ("부품값 %d만 원 안에서" if req.has("upgrade") else "예산 %d만 원") % req["budget"], GOLD]]
		if req.has("use"):
			rows.append(["용도: " + Bench.describe(req["use"]), CYAN])
		if Game.needs_text(req) != "":
			rows.append(["기본 부품으론 부족 · '%s' 해금 필요" % Game.needs_text(req), GOLD])
		if Game.need_text(req) != "":
			rows.append(["꼭 필요: " + Game.need_text(req), GOLD])
		if Game.twist_text(req) != "":
			rows.append(["특이 조건: " + Game.twist_text(req), Color8(190, 150, 255)])
		if Game.dislike_text(req) != "":
			rows.append([Game.dislike_text(req), PINK])
		if req.has("used"):
			rows.append(["중고도 괜찮아요" if req["used"] == "ok" else "새 제품만", GREEN if req["used"] == "ok" else PINK])
		if kind == "upgrade":
			rows.append(["성능 테스트로 발목 잡는 부품만 바꾸기. 아낄수록 점수", QUIET])
		elif kind == "pc":
			rows.append(["성능 · 조립 솜씨(구리스 · 나사 · 번인)만 봐요", QUIET])
		elif req.has("repair"):
			rows.append(["맡긴 PC를 살펴보고 원인을 찾아 고쳐요", QUIET])
		else:
			rows.append(["성능 · 분위기 · 소품 · 배치 · 모니터 모두 점수", QUIET])
		return rows

	## 카운터 위 주문 메모: 받을 돈 · 조건 · 난이도 → 수락
	func draw_memo() -> void:
		var req := Game.request()
		var kind := Rules.kind_of(req)
		var rows := memo_rows()
		var n := 0
		for rw in rows:
			n += wrap_text(rw[0], MEMO[2] - MEMO[0] - 64, 22).size()
		var MEMO := [MEMO[0], MEMO[1], MEMO[2], minf(630.0, BTN_ACCEPT[3] + 110 + n * 30 + rows.size() * 8)]   # 내용만큼만
		panel(MEMO, true)
		var badge: Array = {"repair": ["고장 수리 의뢰", PINK], "pc": ["PC 조립 의뢰 (본체만)", CYAN], "upgrade": ["업그레이드 의뢰", GOLD], "full": ["PC 조립 + 데스크테리어 의뢰", GREEN]}[kind]
		chip(MEMO[0] + 24, MEMO[3] - 34, badge[0], badge[1])
		var lv := Game.difficulty(req)
		var st := "★".repeat(lv) + "☆".repeat(3 - lv)
		text(MEMO[2] - 24 - text_w(st, 22), MEMO[3] - 34, st, 22, [GREEN, GOLD, PINK][lv - 1])
		var y: float = MEMO[3] - 84
		for rw in rows:
			for ln in wrap_text(rw[0], MEMO[2] - MEMO[0] - 64, 22):   # 좌우 여백 32
				if y > BTN_ACCEPT[3] + 20:
					text(MEMO[0] + 32, y, ln, 22, rw[1])
				y -= 30
			y -= 8
		button(BTN_AGAIN, "다시 듣기", VIOLET)
		button(BTN_ACCEPT, "수락", GREEN)


class Result extends Mode:
	var result := {}
	var pay := 0
	var tip := 0
	var cost := 0
	var wanted: Array = []

	func enter() -> void:
		Game.cables = Rules.prune(Game.cables, Game.placed, Game.computer())
		var req := Game.request()
		cost = Game.spent()
		result = Rules.score(req, Game.placed, Game.computer(), Game.cables)
		var paid := Game.settle(result)
		pay = paid[0]
		tip = paid[1]
		sfx("star" if result["stars"] else "sad")
		wanted = [] if req["theme"].is_empty() else ["분위기: " + " · ".join(req["theme"].map(func(t): return DB.THEME_NAMES[t]))]   # 숨겨져 있던 조건 공개
		for r in req["required"]:
			wanted.append("꼭 필요: %s %d개" % ["/".join(r["any"].map(func(i): return DB.ITEMS[i]["name"])), r["count"]])
		if req.has("twist"):
			wanted.append("특이 조건: " + Game.twist_text(req))
		if not req["forbidden"].is_empty():
			wanted.append("싫어함: " + ", ".join(req["forbidden"].map(func(i): return DB.ITEMS[i]["name"])))
		if req.has("use"):
			wanted.append("성능: " + Bench.short(Bench.run(Bench.parts_of(Game.computer()), req["use"])))   # 용도 설명은 의뢰 메모에 있으니 결과만
		else:
			wanted.append("PC 성능: " + "★".repeat(req["perf"]) + " 이상")

	## 솜씨표 [글자, 색]: 구리스 · BIOS · CPU 칩 · 번인
	func craft() -> Array:
		var pc := Game.computer()
		var out := []
		if pc.paste and pc.has("CPU"):
			var ph := pc.paste_heat()
			out.append(["구리스 %+d°C" % ph, GREEN if ph < 0 else PINK if ph >= 10 else GOLD])
		if pc.has("CPU") and not pc.xmp:
			out.append(["XMP 꺼짐", PINK])
		if pc.has("CPU") and pc.oc > 0:
			out.append(["클럭 +%d칸%s" % [pc.oc, " 불안정" if pc.unstable() else ""], PINK if pc.unstable() else GREEN])
		if pc.has("CPU") and pc.chip != 0:
			out.append([PCBuild.CHIP_NAMES[pc.chip].replace("!", ""), GREEN if pc.chip > 0 else PINK])
		if pc.has("PSU") and not pc.has_meta("laptop") and not pc.cables.is_empty():
			out.append(["선 정리" if pc.tidy() else "선 엉킴", GREEN if pc.tidy() else PINK])
		if pc.needs_brace():
			out.append(["지지대 딱" if pc.brace_ok() else "카드 처짐", GREEN if pc.brace_ok() else PINK])
		if not pc.fans().is_empty():
			var bad := pc.fans().filter(func(k): return not pc.fan_ok(k)).size()
			out.append(["팬 방향 OK" if bad == 0 else "팬 거꾸로 %d개" % bad, GREEN if bad == 0 else PINK])
			var loose := pc.fans().filter(func(k): return not pc.fan_wired.has(k)).size()
			if loose > 0:
				out.append(["팬 선 빠짐 %d개" % loose, PINK])
		if pc.led_bad() > 0:
			out.append(["버튼 LED 안 들어옴 %d개" % pc.led_bad(), PINK])
		if Game.burn != "":
			out.append([{"good": "번인 적정", "early": "번인 부족", "hot": "번인 과열", "crash": "번인 멈춤", "skip": "번인 생략", "skip_as": "번인 생략 → A/S"}[Game.burn], GREEN if Game.burn in ["good", "skip"] else PINK])
		return out

	func down(_x: float, _y: float, _right: bool) -> void:
		m.go("request" if Game.next_customer() else "day_end")

	func draw() -> void:
		box([0, 0, 1280, H], BG)
		text(120, 640, Game.request()["customer"], 24, Color8(200, 192, 240))
		text(120, 575, "★".repeat(result["stars"]) + "☆".repeat(3 - result["stars"]), 60, GOLD)
		text(420, 575, "%d점" % result["total"], 48, Color.WHITE)
		var i := 0
		var nrow: int = ceili(result["parts"].size() / 2.0)
		for k in result["parts"]:   # 두 줄로: 항목이 많아도 아래 정산과 안 겹치게
			var cx := 120 + (i / nrow) * 230
			var cy := 500 - (i % nrow) * 36
			text(cx, cy, k, 22, Color8(200, 192, 240))
			text(cx + 140, cy, "%d/%d" % [round(result["parts"][k]), result["max"][k]], 22, Color.WHITE)
			i += 1
		var sy := 500 - nrow * 36 - 4
		text(120, sy, clip("달성 시너지: " + (", ".join(result["synergies"]) if not result["synergies"].is_empty() else "없음"), 460, 22), 22, GREEN)
		var y := sy - 42.0   # 정산 내역: 무엇 때문에 깎이고 더해졌는지
		var margin := 0
		for b in Game.bill:
			if b[0] == "손님 예산" or b[1] != 0:
				text(120, y, b[0], 22, QUIET)
				var amt := ("%d만" % b[1]) if b[0] == "손님 예산" else ("%+d만" % b[1])
				text(560 - text_w(amt, 22), y, amt, 22, INK if b[0] == "손님 예산" else GREEN if b[1] > 0 else PINK)
				y -= 30
			margin += b[1]
		box([120, y + 8, 560, y + 10], QUIET)
		text(120, y - 14, "이번 주문 마진", 22, INK)
		var ms := "%+d만" % margin
		text(560 - text_w(ms, 26), y - 14, ms, 26, GREEN if margin >= 0 else PINK)
		var mood := "happy" if result["stars"] == 3 else "neutral" if result["stars"] > 0 else "sad"
		panel([628, 458, 792, 632], true)
		put("face_%s_%s" % [Game.request()["face"], mood], [640, 470, 780, 620])
		panel([800, 470, 1250, 620], true)
		var bub: Array = wrap_text(result["line"], 410, 22)   # 말풍선 너비에 맞춰 줄바꿈
		for j in min(bub.size(), 4):
			text(820, 590 - j * 32, bub[j], 22)
		var y2 := 420.0   # 오른쪽 열: 위에서부터 차례로 쌓음 (겹치지 않게)
		text(640, y2, "손님이 사실 원했던 것", 22, PINK)
		for w in wanted:
			for ln in wrap_text(w, 610, 22):
				y2 -= 32
				text(640, y2, ln, 22)
		var cx := 640.0   # 이번 PC 솜씨표: 초록 = 잘함 · 분홍 = 다음엔 여기만 (점수는 그대로, 보여 주기만)
		var cy := y2 - 50
		for c in craft():
			var w := text_w(c[0], 22) + 32
			if cx + w > 1260:
				cx = 640.0
				cy -= 42
			chip(cx, cy, c[0], c[1])
			cx += w
		y2 = cy - 30 if not craft().is_empty() else y2 - 20
		var notes := []
		if Game.last_gift != "":   # 만족한 손님의 선물 → 다음 손님 책상에 써 볼 수 있음
			notes.append(["손님 선물: %s (창고로)" % DB.ITEMS[Game.last_gift]["name"], GOLD])
		if not Game.new_achv.is_empty():
			notes.append(["업적 달성! " + ", ".join(Game.new_achv.map(func(k): return "%s +%d만" % [Game.ACHV[k][0], Game.ACHV[k][2]])), GOLD])
		if Game.streak >= 2:
			notes.append(["연속 만점 %d번째! 다음도 만점이면 팁이 더 커져요" % Game.streak, PINK])
		for nt in notes:
			for ln in wrap_text(nt[0], 610, 22):
				y2 -= 32
				text(640, maxf(y2, 76), ln, 22, nt[1])
		text(640, 40, "화면을 눌러 다음 손님 받기" if Game.order_index + 1 < Game.todays_requests().size() else "화면을 눌러 영업 마감", 22, DIM)


class DayEnd extends Mode:
	const BTN_NEXT := [900, 30, 1240, 76]
	const BTN_STORAGE := [960, 110, 1240, 200]   # 업그레이드 두 칸 오른쪽 빈자리
	var toast := ""

	func up_rect(i: int) -> Array:
		return [120 + i * 420, 100, 520 + i * 420, 206]

	var daily_paid := 0
	var first_storage := false

	func enter() -> void:
		toast = ""
		first_storage = not Game.stats.has("seen_storage")
		Game.stats["seen_storage"] = 1
		daily_paid = Game.claim_daily()
		if daily_paid:
			sfx("star")

	func down(x: float, y: float, _right: bool) -> void:
		if inside(x, y, BTN_NEXT):
			if Game.day >= Game.last_day():   # 마지막 날: 김사장 증거 장면 → 엔딩 (가게를 못 지켜도 삼촌 이야기는 매듭)
				m.go("showdown")
			else:
				Game.day += 1
				Game.pay_shelf_fee()
				m.go("news")
			return
		if inside(x, y, BTN_STORAGE):
			sfx("click")
			m.push("storage")
			return
		var ids := DB.UPGRADES.keys()
		for i in ids.size():
			if inside(x, y, up_rect(i)):
				var up: Dictionary = DB.UPGRADES[ids[i]]
				if Game.upgrades.has(ids[i]):
					toast = "이미 들여놨어요"
				elif not Game.buy_upgrade(ids[i]):
					toast = "돈이 부족해요"
				else:
					toast = "%s 해금! 쇼핑몰에 새 상품이 들어와요" % up["name"]
					sfx("buy")
					Game.save("day_end")

	func draw() -> void:
		box([0, 0, 1280, H], BG)
		text(120, 684, "%d일차 영업 마감" % Game.day, 34, PINK)
		var tz := Game.teaser()   # 계속할 이유: 내일 올 손님 예고
		if toast != "":
			text(120, 56, clip(toast, 760), 22, PINK)
		elif first_storage:   # 처음 한 번만: 창고 안내
			text(120, 56, clip("창고가 열렸어요! 남는 돈으로 내 책상 꾸미기 · PC 미리 조립해 보관", 760), 22, GOLD)
		elif tz[0] > 0:
			text(120, 56, clip("내일 예약 %d명 · 그중 한 분: \"%s\"" % [tz[0], tz[1]], 760), 18, GOLD)
		News.goal_line(self, 630, 120)
		var lv := Game.level()
		text(700, 680, "가게 레벨 %d" % lv, 22, CYAN)
		frame("ui_slot", [692, 632, 1130, 668])   # 오른쪽 ll · ♪ 버튼 앞까지
		if lv < Game.LEVELS.size():
			var prev: int = Game.LEVELS[lv - 1]
			var need: int = Game.LEVELS[lv]
			box([700, 640, 700 + 422.0 * (Game.stars_total - prev) / (need - prev), 660], CYAN)
			text(700, 622, "별 %d / %d  ·  팁 %d%% → %d%%" % [Game.stars_total, need, Game.TIP_RATE[lv - 1], Game.TIP_RATE[lv]], 14, QUIET)
		else:
			box([700, 640, 1122, 660], CYAN)
			text(700, 622, "최고 레벨 · 팁 %d%%" % Game.TIP_RATE[lv - 1], 14, QUIET)
		panel([120, 250, 1160, 600])
		var heads := [[160, "손님"], [500, "별점"], [650, "받은 돈"], [820, "물건 값"], [990, "마진"]]
		for h in heads:
			text(h[0], 570, h[1], 17, QUIET)
		var total := 0
		for i in Game.ledger.size():
			var row: Dictionary = Game.ledger[i]
			var y := 520 - i * 52
			var mg: int = row["pay"] + row["tip"] - row["cost"]
			total += mg
			text(160, y, row["customer"], 20)
			text(500, y, "★".repeat(row["stars"]) + "☆".repeat(3 - row["stars"]), 20, GOLD)
			text(650, y, "%d만" % (row["pay"] + row["tip"]), 20)
			text(820, y, "%d만" % row["cost"], 20, Color8(200, 192, 240))
			text(990, y, "%+d만" % mg, 20, GREEN if mg >= 0 else PINK)
		text(160, 285, "오늘 마진 %+d만 원   ·   가게 돈 %d만 원" % [total, Game.money], 22, CYAN)
		var dd := Game.daily()
		text(700, 228, ("✓ 오늘의 목표 달성 +%d만" % dd[1]) if Game.stats.has("daily%d" % Game.day) else "✗ 오늘의 목표: " + dd[0], 22, GREEN if Game.stats.has("daily%d" % Game.day) else QUIET)
		text(120, 228, "모은 돈으로 해금", 18, PINK)
		var ids := DB.UPGRADES.keys()
		for i in ids.size():
			var up: Dictionary = DB.UPGRADES[ids[i]]
			var r := up_rect(i)
			var owned: bool = Game.upgrades.has(ids[i])
			var locked := false   # 레벨 제한 없음: 모은 가게 돈으로 해금
			panel(r, owned)
			text(r[0] + 16, r[3] - 24, clip(up["name"], r[2] - r[0] - 32), 17, DIM if locked else INK)
			text(r[0] + 16, r[3] - 54, clip("해금 완료" if owned else "%d만 원 · 눌러서 해금" % up["price"], r[2] - r[0] - 32), 14, GOLD)
			text(r[0] + 16, r[3] - 84, clip(up["desc"], r[2] - r[0] - 32), 12, QUIET)
		button(BTN_NEXT, "엔딩 보기" if Game.day >= Game.last_day() else "다음 날 영업", PINK)
		button(BTN_STORAGE, "창고 · 내 책상", CYAN)
		if first_storage and Time.get_ticks_msec() / 400 % 2:
			outline(grow(BTN_STORAGE, 4), GOLD, 3)
		if Game.shelf_fee() > 0:
			text(BTN_STORAGE[0], BTN_STORAGE[1] - 22, "보관료 -%d만/일" % Game.shelf_fee(), 22, QUIET)


class Product extends Mode:
	const BOX := [180, 90, 1100, 610]
	const BTN_MINUS := [640, 150, 690, 196]
	const BTN_PLUS := [770, 150, 820, 196]
	const BTN_ADD := [840, 150, 1080, 196]
	const BTN_CLOSE := [1030, 560, 1090, 600]
	const BTN_SELL := [640, 210, 820, 246]
	const TYPE_NAMES := {"CASE": "케이스", "MB": "메인보드", "CPU": "CPU", "COOLER": "쿨러", "SSD": "SSD", "GPU": "그래픽카드", "RAM": "RAM", "PSU": "파워", "FAN": "케이스 팬", "BRACE": "지지대", "LCD": "미니 LCD"}
	const PORT_NAMES := {"HDMI": "HDMI 케이블", "DP": "DP 케이블", "USB": "USB 케이블", "AUDIO": "오디오 케이블"}
	var id := ""
	var qty := 1
	var toast := ""

	func _init() -> void:
		overlay = true

	func open(thing: String) -> void:
		id = thing
		qty = 1
		toast = ""
		m.push("product")

	func spec_lines() -> Array:
		var p := DB.spec(id)
		if DB.ITEMS.has(id):
			var conn: String = "USB 동글 (무선)" if p.get("dongle", false) else PORT_NAMES.get(p.get("port", ""), "필요 없음")
			return ["놓는 곳  %s" % Rules.LAYER_NAMES[p["layer"]], "연결  " + conn, "분위기  " + " · ".join(p["tags"].map(func(t): return DB.THEME_NAMES[t]))]
		var rows: Array
		match p["type"]:
			"CASE": rows = ["보드 %s까지 · 공기 흐름 %s" % [p["mb_max"], ["", "약함", "보통", "좋음"][p["airflow"]]] + (" · 방음 -%ddB" % p["quiet"] if p.has("quiet") else ""), "그래픽카드 %dmm까지" % p["gpu_max"], "쿨러 높이 %dmm까지" % p["cooler_max"]]
			"MB": rows = ["소켓 %s · %s · RAM 슬롯 %d개" % [p["socket"], p["size"], p["ram_slots"]], "전원부(VRM) %dW까지 · USB %d개" % [p.get("vrm", 999), p["usb"]], "무선 Wi-Fi " + ("있음" if p.get("wifi", false) else "없음 (랜선 필요)")]
			"CPU": rows = ["%d코어 · %.1fGHz · 캐시 %dMB · 소켓 %s" % [p["cores"], p["ghz"], p.get("cache", 16), p["socket"]], "게임 %dfps까지 · 멀티 점수 %s" % [p["game"], str(p["mt"])], "발열 %dW · 내장 그래픽 %s" % [p["watt"], "있음" if p.get("igpu", 0) else "없음 (그래픽카드 필수)"]]
			"COOLER": rows = ["%dW까지 식힘 · 소음 +%ddB" % [p["tdp"], p["noise"]] + (" (팬 없음)" if p["noise"] == 0 else ""), "높이 %dmm (케이스 한계 확인)" % p["height"]]
			"SSD": rows = ["용량 %s · 읽기 %dMB/s" % [p["capacity"], p.get("read", 3500)], "느린 SSD는 부팅 · 빌드가 느려요" if p.get("read", 3500) < 1000 else "M.2 슬롯에 장착 · 없으면 부팅 불가"]
			"GPU": rows = ["1080p %dfps · VRAM %dGB" % [p["fps"], p["vram"]], "전력 %dW · 길이 %dmm · DP %d개" % [p["watt"], p["length"], p["dp"]], "보조 전원선 %d개 · 방송 인코더 %s" % [p["pcie"], "있음" if p.get("enc", false) else "없음"]]
			"LCD": rows = ["케이스 오른쪽 아래에 달고, 선을 보드 USB 단자에 꽂으면 켜져요", "누르면 그림 바꾸기: 고양이 · 밤하늘 · 게임 · 물결", "손님 취향과 맞는 그림이면 분위기 점수"]
			"BRACE": rows = ["그래픽카드 길이 %dmm 이상은 꼭 받쳐 주세요" % PCBuild.SAG_MM, "안 받치면 처져서 가끔 A/S 출장", "누르고 있으면 올라감 → 카드 밑에 닿을 때 떼기"]
			"FAN": rows = ["120mm · 소음 +%ddB" % p["noise"], "빈 자리(앞 · 위 · 뒤)에 달고 눌러서 바람 방향 뒤집기", "앞은 밖 → 안(흡기), 위 · 뒤는 안 → 밖(배기)이 시원해요"]
			"RAM": rows = ["%dGB · %dMHz" % [p["gb"], p.get("mhz", 3200)], "같은 RAM 2장이면 듀얼 채널 · 섞으면 느린 쪽 속도"]
			_: rows = ["용량 %dW · 인증 %s" % [p["capacity"], p.get("grade", "없음")], "그래픽카드 전원선 %d개" % p["pcie"]]
		return ["종류  " + TYPE_NAMES[p["type"]]] + rows

	func down(x: float, y: float, _right: bool) -> void:
		if inside(x, y, BTN_CLOSE) or not inside(x, y, BOX):
			m.pop()
		elif inside(x, y, BTN_MINUS):
			qty = max(1, qty - 1)
		elif inside(x, y, BTN_PLUS):
			qty = min(9, qty + 1)
		elif inside(x, y, BTN_ADD):
			var line: String = DB.spec(id).get("line", "")
			if line != "" and not Game.upgrades.has(line):   # 잠긴 상품: 모은 가게 돈으로 그 라인을 바로 해금
				var up: Dictionary = DB.UPGRADES[line]
				if Game.buy_upgrade(line):
					toast = "%s 해금! 이제 담을 수 있어요 (-%d만)" % [up["name"], up["price"]]
					sfx("buy")
				else:
					toast = "가게 돈이 모자라요 (해금 %d만 · 지금 %d만)" % [up["price"], Game.money]
					sfx("error")
			elif Game.add_to_cart(id, qty):
				sfx("cart")
				m.pop()
		elif inside(x, y, BTN_SELL):
			toast = "반품했어요 (산 값의 절반 환불)" if Game.sell_back(id) else "창고에 없어요"

	func draw() -> void:
		var p := DB.spec(id)
		dim()
		panel(BOX, true)
		frame("ui_slot", [210, 260, 600, 580])
		fit(icon_of(id), 405, 420, 340, 280)
		text(640, 560, p["name"], 28)
		text(640, 520, "%d만 원" % p["price"], 26, GOLD)
		var y := 482.0   # 설명 · 사양을 상자 폭(440)에 맞춰 줄바꿈하고 줄 수만큼 아래로 밀기
		for l in wrap_text(p["desc"], 440):
			text(640, y, l, 22, Color8(200, 192, 240))
			y -= 28
		y -= 12
		for s in spec_lines():
			for l in wrap_text(s, 440):
				text(640, y, l, 22)
				y -= 28
		var have: int = Game.stock.get(id, 0)
		text(210, 230, "창고 보유 %d개  ·  장바구니 %d개" % [have, Game.cart.get(id, 0)], 15, CYAN)
		if have > 0:
			button(BTN_SELL, "반품 1개", VIOLET)
		button(BTN_MINUS, "−", VIOLET)
		text(722, 173, qty, 22)
		button(BTN_PLUS, "+", VIOLET)
		var locked := not Game.unlocked(p)
		if locked:   # 잠김: 가게 돈으로 해금하는 버튼으로 바뀜
			var up: Dictionary = DB.UPGRADES[p["line"]]
			button(BTN_ADD, "해금하기  %d만" % up["price"], GOLD if Game.money >= up["price"] else DIM)
			var ly := 196.0   # 무엇이 같이 풀리는지 (이미지 아래 빈칸에, 상자 안으로 줄바꿈)
			for ln in wrap_text("%s: %s" % [up["name"], up["desc"]], 400):
				text(210, ly, ln, 22, GOLD)
				ly -= 28
		else:
			button(BTN_ADD, "장바구니 담기  %d만" % (p["price"] * qty), PINK)
		button(BTN_CLOSE, "X", DIM)
		if toast != "":
			text(210, 120, toast, 15, PINK)


class Receipt extends Mode:
	const BOX := [400, 80, 880, 640]
	const BTN_OK := [540, 100, 740, 146]
	var bought := {}

	func _init() -> void:
		overlay = true

	func show(r: Dictionary) -> void:
		bought = r
		m.push("receipt")

	func down(x: float, y: float, _right: bool) -> void:
		if inside(x, y, BTN_OK):
			m.pop()

	func draw() -> void:
		var ink := INK   # 흰 종이 + 검은 외곽선 글씨는 뭉개져서, 다른 창과 같은 어두운 바탕으로
		var quiet := QUIET
		dim()
		panel(BOX, true)
		text(430, 600, "데스크몰 영수증", 24, ink)
		text(430, 570, "%d일차 · %s 주문용" % [Game.day, Game.request()["customer"]], 14, quiet)
		var ids: Array = bought["items"].keys()
		for i in min(ids.size(), 10):
			var p := DB.spec(ids[i])
			var n: int = bought["items"][ids[i]]
			text(430, 530 - i * 30, "%s × %d" % [p["name"], n], 16, ink)
			text(770, 530 - i * 30, "%d만" % (p["price"] * n), 22, GOLD)
		if ids.size() > 10:
			text(430, 230, "외 %d개" % (ids.size() - 10), 22, quiet)
		box([430, 206, 850, 208], quiet)
		text(430, 186, "결제 금액  %d만 원" % bought["total"], 20, ink)
		text(430, 158, "남은 가게 돈  %d만 원" % Game.money, 22, quiet)
		text(670, 186, "창고로 배송 완료", 22, CYAN)
		button(BTN_OK, "확인", PINK)


class Boot extends Mode:
	## 부팅 연출 (조립 화면 위): 바이오스 글자가 한 줄씩 → 바탕화면. 눌러서 닫기.
	const SCREEN := [240, 110, 1040, 610]
	const STEP := 0.35
	var t0 := 0

	func _init() -> void:
		overlay = true

	func open() -> void:
		t0 = Time.get_ticks_msec()
		m.push("boot")

	func t() -> float:
		return (Time.get_ticks_msec() - t0) / 1000.0

	func lines() -> Array:
		var pc := Game.pc
		var ram := " + ".join(pc.ram.filter(func(r): return r != "").map(func(r): return DB.PARTS[r]["name"].replace("RAM ", "")))
		return ["DESK-BIOS v1.0", "CPU   %s ... OK" % pc.spec("CPU")["name"], "RAM   %s%s ... OK" % [ram, " (듀얼 채널)" if pc.dual_channel() else ""],
			"VGA   %s ... OK" % pc.spec("GPU")["name"], "M.2   %s ... OK" % pc.spec("SSD")["name"], "부팅 중 ..."]

	func down(_x: float, _y: float, _right: bool) -> void:
		if t() > 0.3:
			m.pop()

	func draw() -> void:
		var s := SCREEN
		dim()
		frame("ui_panel", grow(s, 18))   # 모니터 테두리
		box(s, Color8(4, 4, 10))
		var bios := lines()
		if t() < STEP * (bios.size() + 1.5):
			for i in min(bios.size(), int(t() / STEP) + 1):
				text(s[0] + 30, s[3] - 40 - i * 34, bios[i], 18, GREEN)
			return
		put("title_bg", s)   # 바탕화면
		var icons := [["내 PC", CYAN], ["게임", PINK], ["작업", GOLD]]
		for i in icons.size():
			frame("ui_button", [s[0] + 30, s[3] - 96 - i * 90, s[0] + 84, s[3] - 40 - i * 90], icons[i][1])
			text(s[0] + 26, s[3] - 110 - i * 90, icons[i][0], 16, Color.WHITE)
		box([s[0], s[1], s[2], s[1] + 36], Color8(18, 12, 38))
		var pc := Game.pc
		text(s[0] + 14, s[1] + 18, "성능 %s  ·  전력 %dW / %dW" % ["★".repeat(pc.stars()) if pc.stars() else "-", pc.watt(), pc.capacity()], 16)
		text(s[2] - 150, s[1] + 18, "눌러서 닫기", 16, QUIET)


class Pause extends Mode:
	## 일시정지 (ll 버튼 · 왼쪽 위 손님 이름 · ESC · 안드로이드 뒤로): 화면을 가리지 않게 아래쪽 가로 바.
	## 주문 중이면 '의뢰 메모'가 왼쪽 위 손님 이름 아래로 내려옴. 버튼 밖을 누르면 닫힘.
	const BAR_R := [-12, -12, 1292, 84]
	const MEMO := [12, 100, 800, BAR - 4]   # 위는 상단 바에 붙고, 아래는 내용만큼 (최대 하단 바 위까지)
	const BUTTONS := [["resume", "계속하기"], ["storage", "창고"], ["dex", "도감 · 업적"], ["title", "타이틀로"], ["lang", ""], ["quit", "게임 종료"]]

	func _init() -> void:
		overlay = true

	func btn_rect(i: int) -> Array:
		var x := 14 + i * 211
		return [x, 14, x + 200, 70]

	func in_order() -> bool:
		return m.stack.size() > 1 and m.stack[0] in [m.modes["shop"], m.modes["desk"], m.modes["build"], m.modes["wire"]]

	func down(x: float, y: float, _right: bool) -> void:
		for i in BUTTONS.size():
			if inside(x, y, btn_rect(i)):
				sfx("click")
				match BUTTONS[i][0]:
					"resume": m.pop()
					"dex": m.push("dex")
					"storage": m.push("storage")
					"title": m.go("title")
					"lang":
						I18n.set_lang("ko" if I18n.lang == "en" else "en")
						return   # 바를 닫지 않고 바로 바뀐 글자를 보여 줌
					_: m.get_tree().quit()
				return
		m.pop()   # 바 · 메모 밖(또는 ll · 손님 이름 다시)을 누르면 닫힘

	var big := 33     # 의뢰 메모 글자 크기: 메모에 다 들어가는 가장 큰 크기로 맞춤
	var small := 28
	var dry := false  # true면 그리지 않고 높이만 잼

	func say(x: float, y: float, s: String, size: int, c: Color) -> void:
		if not dry:
			text(x, y, s, size, c)

	func row(y: float, label: String, value: String, c: Color) -> float:   # 이름표 + 값 (길면 줄바꿈). 다음 줄 y를 돌려줌
		say(MEMO[0] + 30, y, label, 24, QUIET)
		for ln in wrap_text(value, MEMO[2] - MEMO[0] - 220, big):
			say(MEMO[0] + 170, y, ln, big, c)
			y -= big + 11
		return y - 10

	func memo(req: Dictionary) -> float:   # 의뢰 메모 내용. 마지막 줄 아래 y를 돌려줌
		var kind := Rules.kind_of(req)
		var y: float = MEMO[3] - 84
		var kinds := {"repair": "고장 수리", "pc": "PC 조립 (본체만)", "upgrade": "업그레이드", "full": "PC 조립 + 데스크테리어"}
		var sub: String = kinds[kind] + ("  ·  " + Bench.describe(req["use"]) if req.has("use") else "")   # 종류 · 용도는 제목 아래 한 줄로 작게
		for ln in wrap_text(sub, MEMO[2] - MEMO[0] - 80, maxi(22, small - 4)):
			say(MEMO[0] + 30, y, ln, maxi(22, small - 4), CYAN)
			y -= small + 6
		y -= 22   # 아래부터 지켜야 할 조건 (크게)
		if Game.need_text(req) != "":
			y = row(y, "꼭 필요", Game.need_text(req), GOLD)
		if Game.twist_text(req) != "":
			y = row(y, "특이 조건", Game.twist_text(req), Color8(190, 150, 255))
		if Game.dislike_text(req) != "":
			y = row(y, "싫어함", Game.dislike_text(req), PINK)
		if req.has("used"):
			y = row(y, "부품", "중고도 괜찮아요" if req["used"] == "ok" else "새 제품만!", GREEN if req["used"] == "ok" else PINK)
		if Game.needs_text(req) != "":
			y = row(y, "해금", "'%s'이 있어야 맞출 수 있어요" % Game.needs_text(req), GOLD)
		if req.has("repair"):
			y = row(y, "수리비", "고장당 공임 %d만 + 부품값 따로" % Game.REPAIR_FEE, INK)
		else:
			var left_s := "남은 %d만" % Game.money_left()   # 남은 돈만 크게, 전체 예산은 옆에 작게
			say(MEMO[0] + 30, y, "예산", 24, QUIET)
			say(MEMO[0] + 170, y, left_s, big, INK if Game.money_left() >= 0 else PINK)
			say(MEMO[0] + 182 + text_w(left_s, big), y, "/ %d만" % req["budget"], 24, QUIET)
			y -= big + 21
		if not dry:   # 조건과 손님 말 사이 가는 선
			line(Vector2(MEMO[0] + 30, y + 12), Vector2(MEMO[2] - 30, y + 12), Color(QUIET, 0.4), 1.0)
		for ln in wrap_text("\"%s\"" % " ".join(Game.lines()), MEMO[2] - MEMO[0] - 80, 22):   # 손님 말은 한 덩어리로 작게 (힌트라 남겨 둠)
			y -= 22 + 10
			say(MEMO[0] + 30, y - 6, ln, 22, QUIET)
		return y - 6

	func draw() -> void:
		if in_order():   # 의뢰 메모: 손님 이름 아래로 드롭다운
			var req := Game.request()
			dry = true
			var end := 0.0
			for sz in [[33, 28], [30, 26], [28, 24], [26, 22], [22, 22]]:   # 넘치면 한 단계씩 작게 (최소 22)
				big = sz[0]
				small = sz[1]
				end = memo(req)
				if end >= MEMO[1] + 10:
					break
			dry = false
			panel([MEMO[0], maxf(MEMO[1], end - 40), MEMO[2], MEMO[3]], true)   # 마지막 줄 아래 여백
			text(MEMO[0] + 30, MEMO[3] - 38, clip(req["customer"], MEMO[2] - MEMO[0] - 60, 30), 30, PINK)
			memo(req)
		frame("ui_panel", BAR_R)   # 하단 가로 바
		for i in BUTTONS.size():
			var label: String = BUTTONS[i][1] if BUTTONS[i][0] != "lang" else ("한국어" if I18n.lang == "en" else "English")
			button(btn_rect(i), label, PINK if i == 0 else VIOLET)


class Album extends Mode:
	## 앨범: 납품할 때 자동으로 찍힌 책상 사진 + 직접 찍은 사진 (user://photos)
	const COLS := 3
	const ROWS := 2
	const TW := 370
	const TH := 216
	const BTN_PREV := [500, 20, 560, 60]
	const BTN_NEXT := [720, 20, 780, 60]
	const BTN_BACK := [1060, 20, 1260, 60]
	var files: Array = []
	var page := 0
	var cache := {}

	func enter() -> void:
		page = 0
		files = Array(DirAccess.get_files_at(Main.PHOTOS)).filter(func(f): return f.ends_with(".png"))
		files.sort_custom(func(a, b): return FileAccess.get_modified_time(Main.PHOTOS + "/" + a) > FileAccess.get_modified_time(Main.PHOTOS + "/" + b))

	func pages() -> int:
		return max(1, ceili(files.size() / float(COLS * ROWS)))

	func thumb(i: int) -> Array:
		var x := 50 + (i % COLS) * (TW + 30)
		var y2 := 620 - (i / COLS) * (TH + 64)
		return [x, y2 - TH, x + TW, y2]

	func caption(f: String) -> String:
		var n := f.get_basename()
		if n.begins_with("day"):
			var p := n.substr(3).split("_")
			return "%s일차 손님 %s 납품" % [p[0], p[1]]
		return "직접 찍은 사진"

	func tex(f: String) -> Texture2D:
		if not cache.has(f):
			cache[f] = ImageTexture.create_from_image(Image.load_from_file(Main.PHOTOS + "/" + f))
		return cache[f]

	func down(x: float, y: float, _right: bool) -> void:
		if inside(x, y, BTN_BACK):
			m.pop()
		elif inside(x, y, BTN_PREV):
			page = max(0, page - 1)
		elif inside(x, y, BTN_NEXT):
			page = min(pages() - 1, page + 1)

	func draw() -> void:
		box([0, 0, 1280, H], BG)
		text(50, 680, "앨범  ·  사진 %d장" % files.size(), 26, PINK)
		if files.is_empty():
			text(50, 600, "아직 사진이 없어요. 납품하면 자동으로 찍히고, 책상 화면의 '사진' 버튼으로 직접 찍을 수 있어요.", 17, QUIET)
		var per := COLS * ROWS
		var shown := files.slice(page * per, (page + 1) * per)
		for i in shown.size():
			var r := thumb(i)
			panel(grow(r, 10), true)
			m.draw_texture_rect(tex(shown[i]), _rect(r), false)
			text(r[0], r[1] - 26, caption(shown[i]), 16)
		button(BTN_PREV, "◀", VIOLET)
		button(BTN_NEXT, "▶", VIOLET)
		text(600, 40, "%d / %d" % [page + 1, pages()], 16, QUIET)
		button(BTN_BACK, "돌아가기", PINK)


class BenchView extends Mode:
	## 성능 테스트 (조립 화면 위): 숫자를 몰라도 한눈에 — 속도계 바늘, 시간에 따른 FPS 그래프, 발목(병목) 막대, 온도계, 소음계.
	const BOX := [40, 24, 1240, 680]
	const BTN_CLOSE := [1060, 596, 1224, 664]
	const GRAPH := [420, 330, 1210, 540]
	const N := 40
	var t0 := 0
	var r := {}
	var fixit := {}

	func _init() -> void:
		overlay = true

	func open() -> void:
		var post: Array = Game.pc.post()
		if post[0] < 4 and not Game.pc.has_meta("laptop"):   # 안 켜지는 PC는 성능 테스트도 못 함 (전원 테스트와 같은 기준)
			m.modes["build"].toast = "전원이 안 켜져서 테스트를 못 해요: " + post[1]
			sfx("error")
			return
		var use: Dictionary = Game.request().get("use", {"kind": "office"})
		r = Bench.run(Bench.parts_of(Game.pc), use)
		fixit = Bench.fix(Bench.parts_of(Game.pc), use, Game.unlocked) if not r["ok"] and not Game.request().has("repair") and not Game.request().has("upgrade") else {}   # 수리 · 업그레이드는 정답을 안 알려 줌
		Game.pc.chip_known = Game.pc.has("CPU")   # 테스트하면 칩 등급도 드러남
		for e in Game.pc.used.values():   # 테스트하면 꽂힌 중고 부품의 진짜 상태가 보임
			e["known"] = true
			if e["paid"] > 0 and e["cond"] < 40:
				Game.stats["scammed"] = 1
		t0 = Time.get_ticks_msec()
		m.push("bench")
		sfx("boot_ok" if r["ok"] else "click")

	func down(x: float, y: float, _right: bool) -> void:
		if inside(x, y, BTN_CLOSE) or not inside(x, y, BOX):
			m.pop()

	func k() -> float:   # 0 → 1: 테스트 진행 (2초)
		return clampf((Time.get_ticks_msec() - t0) / 2000.0, 0.0, 1.0)

	func hbar(y: float, label: String, v: float, scale: float, hot: bool, tag: String) -> void:
		text(GRAPH[0], y, label, 22, INK)
		var x0 := 700.0
		var w: float = GRAPH[2] - x0
		box([x0, y - 18, GRAPH[2], y + 18], Color8(30, 22, 60))
		box([x0, y - 18, x0 + w * minf(1.0, v / scale) * k(), y + 18], PINK if hot else CYAN)
		text(x0 + 10, y, tag, 22, Color.WHITE)

	func text_c_x(cx: float, s: String) -> float:
		return cx - text_w(s, 22) / 2.0

	## 렌더 · 빌드: 시간에 따른 진행률. 목표 시간(세로 점선)보다 먼저 100%에 닿으면 성공
	func draw_progress() -> void:
		var g := [GRAPH[0], 220, GRAPH[2], GRAPH[3]]
		box(g, Color8(14, 10, 32))
		outline(g, DIM)
		text(g[0] + 12, g[3] - 22, "진행률", 22, QUIET)
		var tmax: float = maxf(r["value"], r["target"]) * 1.25
		var xx := func(v: float) -> float: return g[0] + (g[2] - g[0]) * v / tmax
		var tx: float = xx.call(r["target"])
		for y in range(int(g[1]), int(g[3]), 24):
			box([tx - 1.5, y, tx + 1.5, y + 12], GOLD)
		var unit: String = {"render": "%d분", "code": "%d초"}[r["kind"]]
		text(tx + 8, g[3] - 22, "목표 " + unit % r["target"], 22, GOLD)
		var line_pts := []
		for i in maxi(2, int(N * k())):
			var tt: float = tmax * i / float(N - 1)
			line_pts.append(Vector2(xx.call(tt), g[1] + (g[3] - g[1]) * minf(1.0, tt / r["value"])))
		polyline(line_pts, GREEN if r["value"] <= r["target"] else PINK, 4)
		circle(line_pts[-1].x, line_pts[-1].y, 7, Color.WHITE)


	## 게임: 손님 게임 화면이 실제로 돌아가는 모습 (오른쪽 위 FPS, 끊기면 화면이 찢어짐)
	func draw_graph() -> void:
		var g := GRAPH
		draw_app(g, r, (Time.get_ticks_msec() - t0) / 1000.0)
		outline(g, GREEN if r["ok"] else PINK, 3)
		var why := "↓ 뚝 끊김 = RAM 부족" if r.get("ram_low", false) else "↘ 점점 느려짐 = 과열" if r.get("throttle", false) else ""
		if why != "":
			box([g[0] + 4, g[1] + 4, g[0] + 20 + text_w(why, 22), g[1] + 40], Color(0.05, 0.04, 0.12, 0.9))
			text(g[0] + 12, g[1] + 22, why, 22, PINK)
		if r.has("low1"):   # 평균만 보면 모르는 '가끔 끊김'
			var bad: bool = r["low1"] < r["target"] * 0.5
			var lbl := "평균 %d · 1%% 최저 %dfps" % [roundi(r["value"]), r["low1"]]
			box([g[0] + 4, g[3] - 40, g[0] + 20 + text_w(lbl, 22), g[3] - 4], Color(0.05, 0.04, 0.12, 0.9))   # 그래프 선 위에서도 읽히게
			text(g[0] + 12, g[3] - 22, lbl, 22, PINK if bad else INK)

	func draw() -> void:
		dim()
		panel(BOX, true)
		var use: Dictionary = Game.request().get("use", {"kind": "office"})
		text(70, 646, "성능 테스트", 33, PINK)
		text(70, 606, "손님 요구: " + Bench.describe(use), 22, CYAN)
		button(BTN_CLOSE, "닫기", VIOLET)
		if Game.pc.chip_known and Game.pc.chip != 0:
			chip(520, 646, "CPU " + PCBuild.CHIP_NAMES[Game.pc.chip] + (" 성능 +5% · −4°C" if Game.pc.chip > 0 else " 성능 −5% · +4°C"), GOLD if Game.pc.chip > 0 else PINK)
		if not r.has("noise"):   # 부품이 모자라 테스트를 못 함
			for i in r["notes"].size():
				for ln in wrap_text(r["notes"][i], 1100):
					text(70, 520 - i * 50, ln, 33, PINK)
			return
		if r.get("shutdown", false):   # 테스트 중 꺼짐: 과열이면 빨간 온도계, 파워면 전력 막대
			var heat: bool = r["cpu_temp"] >= 100
			if heat:
				thermo(230, 150, 340, r["cpu_temp"] * k(), "CPU")
			else:
				box([200, 150, 260, 490], Color8(30, 22, 60))
				box([206, 156, 254, 156 + 328 * minf(1.0, k() * 1.15)], PINK)
				text(176, 120, "파워 부하", 22, INK)
			text(GRAPH[0], 460, "✗ 테스트 중 꺼졌어요", 33, PINK)
			text(GRAPH[0], 410, "CPU %d°C: 쿨러가 열을 못 따라가요" % r["cpu_temp"] if heat else r["notes"][0], 22, INK)
			if not fixit.is_empty():
				text(GRAPH[0], 360, "추천: 쿨러 → %s (%d만)" % [DB.PARTS[fixit["id"]]["name"], fixit["cost"]], 22, GOLD)
			return
		if r["value"] == 0.0 and r["kind"] != "office":
			var y := 520.0
			for ln in wrap_text(r["notes"][0] if not r["notes"].is_empty() else "", 1100):
				text(70, y, ln, 33, PINK)
				y -= 44
			return
		var kk := k()
		# 1) 속도계: 게임은 클수록, 시간은 작을수록 좋음. 사무용은 소음계.
		match r["kind"]:
			"game": gauge(230, 400, 120, r["value"] / (r["target"] * 1.6) * kk, 1 / 1.6, true, "%d" % roundi(r["value"] * kk), "FPS", "목표 %d" % r["target"])
			"render": gauge(230, 400, 120, r["value"] / (r["target"] * 2.0) * kk, 0.5, false, "%.1f" % (r["value"] * kk), "분 걸림", "목표 %d분" % r["target"])
			"code": gauge(230, 400, 120, r["value"] / (r["target"] * 2.0) * kk, 0.5, false, "%d" % roundi(r["value"] * kk), "초 걸림", "목표 %d초" % r["target"])
			_:
				var q: float = use.get("quiet", 40)
				gauge(230, 400, 120, r["noise"] / (q * 1.6) * kk, 1 / 1.6, false, "%d" % roundi(r["noise"] * kk), "dB 소음", "기준 %d" % q)
		# 2) 오른쪽: 게임은 FPS 그래프 + 발목 막대, 시간 작업은 목표 대비 막대
		match r["kind"]:
			"game":
				draw_graph()
				var scale: float = maxf(r["target"] * 1.4, maxf(r["cpu_fps"], r["gpu_fps"]))
				hbar(284, "CPU 한계", r["cpu_fps"], scale, r["limit"] == "CPU", "%dfps" % r["cpu_fps"] + ("  ← 발목" if r["limit"] == "CPU" else ""))
				hbar(238, "그래픽카드 한계" if Game.pc.has("GPU") else "내장 그래픽 한계", r["gpu_fps"], scale, r["limit"] != "CPU", "%dfps" % r["gpu_fps"] + ("  ← 발목" if r["limit"] != "CPU" else ""))
			"render", "code":
				draw_progress()
			_:
				text(GRAPH[0], 520, "켜지기만 하면 되는 손님이에요.", 22, INK)
				text(GRAPH[0], 480, "소음만 기준보다 조용하면 OK", 22, QUIET)
		# 3) 왼쪽 아래: 온도계 2개 + 소음 막대
		# 3) 왼쪽 아래: CPU · 그래픽 · 소음을 같은 폭 · 같은 높이로 (색은 조금씩만 다르게)
		thermo(96, 104, 100, r["cpu_temp"] * kk, "CPU", CYAN)
		thermo(206, 104, 100, r["gpu_temp"] * kk, "그래픽", Color8(90, 220, 170))
		var q2: float = use.get("quiet", 40)
		var loud: bool = r["noise"] > q2
		var nc: Color = PINK if loud else Color8(120, 190, 245)
		for i in 6:   # 소리 막대 (높을수록 시끄러움), 온도계와 같은 높이 100
			var on: bool = i < int(6 * minf(1.0, r["noise"] / 50.0) * kk + 0.5)
			box([280 + i * 12, 104, 288 + i * 12, 120 + i * 16.8], nc if on else Color8(30, 22, 60))
		var nv := "%ddB" % roundi(r["noise"] * kk)
		text(316 - text_w(nv, 22) / 2.0, 226, nv, 22, PINK if loud else INK)
		text(316 - text_w("소음", 22) / 2.0, 70, "소음", 22, INK)
		if kk < 1.0:
			text(GRAPH[0], 180, "테스트 중" + ".".repeat(int((Time.get_ticks_msec() - t0) / 250) % 4), 33, QUIET)
			return
		# 4) 판정 + 쉬운 말 + 가장 싼 해결책
		text(70, 262, "✓ 목표 달성!" if r["ok"] else "✗ 자꾸 끊겨요" if r.get("ram_low", false) and r["kind"] == "game" else "✗ 너무 시끄러워요" if r["ratio"] >= 1.0 else "✗ 목표 미달", 33, GREEN if r["ok"] else PINK)
		var ny: float = 430.0 if r["kind"] == "office" else 160.0   # 한 줄만: 고칠 방법, 없으면 원인
		var tip := ""
		if not fixit.is_empty():
			var p: Dictionary = DB.PARTS[fixit["id"]]
			var what: String = {"CPU": "CPU", "GPU": "그래픽카드", "RAM": "RAM", "COOLER": "쿨러", "CASE": "케이스"}[fixit["type"]]
			var with_mb: String = " + %s" % DB.PARTS[fixit["mb"]]["name"] if fixit.get("mb", "") != "" else ""
			tip = "추천: %s → %s%s%s (%d만)" % [what, p["name"], " ×2" if fixit["type"] == "RAM" else "", with_mb, fixit["cost"]]
		elif not r["ok"] and Game.request().has("repair"):
			tip = "원인은 수리 화면(조립 → 수리)에서 찾아보세요"
		elif not r["ok"]:
			tip = r["notes"][0].split(" →")[0] if not r["notes"].is_empty() else "빨간 막대(발목)부터 바꿔 보세요"
		for ln in wrap_text(tip, 800):
			text(GRAPH[0], ny, ln, 22, GOLD)
			ny -= 30


class Trial extends Mode:
	## 납품: 손님이 책상 정면 → 탑뷰를 둘러보고(수리는 건너뜀) → 전원을 켜고(부팅) → 손님 용도대로 써 보면서 성능 · 온도 · 소음 · 모니터 Hz까지 같이 확인 → 손님 반응.
	## 게임은 계산된 FPS(모니터 Hz까지만 보임)만큼 부드럽거나 끊기고, 렌더 · 빌드는 진행 막대, 사무는 화상회의.
	const SCREEN := [380, 170, 1240, 610]
	const BOOT := 2.6   # 부팅 연출 시간(초)
	var t0 := 0
	var r := {}
	var shown_r := {}   # 모니터 Hz로 잘린 '눈에 보이는' 결과
	var hz := 0
	var boot := true
	var beeped := false
	var stage := 2   # 0 책상 정면 · 1 탑뷰 · 2 부팅
	var views := [null, null]   # 납품 때 찍은 [정면, 탑뷰] 사진
	var sc := {}   # 점수 (정면 · 탑뷰 반응용)

	func enter() -> void:
		stage = 2 if Game.request().has("repair") or Game.request().get("type") in ["pc", "upgrade"] else 0   # 본체만 · 수리는 책상 구경 없이 바로 전원
		var names := ["%s/day%d_%d.png" % [Main.PHOTOS, Game.day, Game.order_index + 1], Main.PHOTOS + "/_top.png"]
		for i in 2:
			views[i] = ImageTexture.create_from_image(Image.load_from_file(names[i])) if stage == 0 and FileAccess.file_exists(names[i]) else null
		sc = Rules.score(Game.request(), Game.placed, Game.computer(), Game.cables)
		var use: Dictionary = Game.request().get("use", {"kind": "office"})
		var cp := Game.computer()
		boot = cp.picture() and "GPU" not in cp.loose()
		r = Bench.run(Bench.parts_of(cp), use)
		hz = Rules.best_screen(Game.placed)[0]
		shown_r = r.duplicate()
		if r["kind"] == "game" and hz > 0 and r["value"] > hz:   # 60Hz 모니터면 200fps도 60으로 보임
			shown_r["value"] = float(hz)
		t0 = Time.get_ticks_msec()
		beeped = false

	func t() -> float:
		return (Time.get_ticks_msec() - t0) / 1000.0

	func down(_x: float, _y: float, _right: bool) -> void:
		if t() <= 1.0:
			return
		if stage < 2:
			stage += 1
			t0 = Time.get_ticks_msec()   # 부팅 연출은 이 단계에 들어올 때부터
			beeped = false
			sfx("click")
		else:
			m.go("result")

	## 책상 둘러보기: 정면은 분위기, 탑뷰는 배치를 보고 한마디
	func draw_view() -> void:
		var req := Game.request()
		var tt := t()
		var key: String = ["테마 일치", "배치"][stage]
		var f: float = sc["parts"][key] / sc["max"][key]
		var rx: Array = (["happy", DB.say(req, "view_good")] if f >= 0.8 else ["neutral", DB.say(req, "view_mid")] if f >= 0.5 else ["sad", DB.say(req, "view_bad")]) if stage == 0 			else (["happy", DB.say(req, "top_good")] if f >= 0.8 else ["neutral", DB.say(req, "top_mid")] if f >= 0.5 else ["sad", DB.say(req, "top_bad")])
		var r2 := [380, 110, 1240, 610]
		box([0, 0, 1280, 720], BG)
		text(40, 670, "%s 님이 책상을 %s 보는 중" % [req["customer"], ["앞에서", "위에서"][stage]], 33, PINK)
		chip(40, 628, ["1/3 책상 정면", "2/3 탑뷰"][stage], CYAN)
		frame("ui_panel", [r2[0] - 14, r2[1] - 14, r2[2] + 14, r2[3] + 14])
		if views[stage]:
			m.draw_texture_rect(views[stage], _rect(r2), false)
		else:
			box(r2, Color8(30, 24, 50))
			text_c(r2, ["책상 정면 사진", "탑뷰 사진"][stage], 22, QUIET)
		if stage == 0:
			box(r2, Color(0.02, 0.01, 0.05, clamp(1.0 - (tt - 0.3) / 1.2, 0.0, 1.0) * 0.92))   # 불 켜지기
		var shown := tt > 1.2
		panel([40, 270, 340, 570], true)
		put("face_%s_%s" % [req["face"], rx[0] if shown else "neutral"], [60, 290, 320, 550])
		if shown:
			panel([40, 100, 340, 250], true)
			var y := 212.0
			for ln in wrap_text(rx[1], 270):
				text(56, y, ln, 22, INK)
				y -= 30
			text_c([380, 50, 1240, 100], "누르면 " + ["탑뷰 보기", "전원 켜기"][stage], 22, QUIET)

	func reaction() -> Array:   # [기분, 한마디]
		var req := Game.request()
		if not boot or r.get("shutdown", false):
			return ["sad", DB.say(req, "no_screen")]
		var bad: bool = r.get("ram_low", false) and r["kind"] == "game"
		if r["kind"] == "game" and hz > 0 and hz < r["target"] and r["ratio"] >= 1.0:
			return ["neutral", DB.say(req, "hz_low") % hz]
		if r["kind"] == "game" and r.get("low1", 9999) < r["target"] * 0.5 and r["ratio"] >= 1.0:
			return ["neutral", DB.say(req, "dips")]
		if r["ratio"] >= 1.0 and not r["ok"] and not bad:   # 성능은 되는데 소음 기준을 넘음
			return ["neutral", DB.say(req, "loud_fast")]
		match r["kind"]:
			"game":
				if r["ok"] and not bad: return ["happy", DB.say(req, "game_great")] if r["ratio"] >= 1.3 else ["happy", DB.say(req, "game_good")]
				return ["sad", DB.say(req, "game_ram")] if bad else ["neutral" if r["ratio"] >= 0.75 else "sad", DB.say(req, "game_lag")]
			"render", "code":
				return ["happy", DB.say(req, "work_fast")] if r["ok"] else ["neutral", DB.say(req, "work_slow")]
		if not r["ok"]:
			return ["neutral", DB.say(req, "loud")]
		return ["happy", DB.say(req, "quiet")]

	## 부팅 화면: 삐 → 로고 → 바탕화면
	func draw_boot(sc: Array, tt: float) -> void:
		box(sc, Color8(4, 3, 10))
		if not boot:
			if tt > 0.8:
				text_c(sc, "신호 없음", 33, QUIET)
			return
		var c := center(sc)
		if tt < 0.6:
			return
		if tt < 1.7:
			for q in 4:
				box([c.x - 30 + (q % 2) * 32, c.y + 2 - (q / 2) * 32, c.x - 2 + (q % 2) * 32, c.y + 30 - (q / 2) * 32], CYAN)
			for d in 6:
				var a := tt * 6.0 + d * TAU / 6.0
				circle(c.x + cos(a) * 18, c.y - 70 + sin(a) * 18, 3.0 + d * 0.6, Color(1, 1, 1, 0.3 + d * 0.12))
			return
		m.draw_texture_rect(DB.tex("title_bg"), _rect(sc), false)
		box([sc[0], sc[1], sc[2], sc[1] + 34], Color(0.05, 0.03, 0.12, 0.92))
		text(sc[0] + 16, sc[1] + 17, "시작", 22, INK)

	func draw() -> void:
		if stage < 2:
			draw_view()
			return
		draw_shop(false)   # 카운터 앞에서 손님이 켜 봄
		draw_counter()
		draw_shadow(ON_COUNTER)
		draw_tower(ON_COUNTER, boot, Game.computer().parts.get("CASE", ""))
		draw_light()
		box([0, 0, 1280, 720], Color(0.05, 0.03, 0.1, 0.5))
		var req := Game.request()
		var tt := t()
		if tt > 0.6 and not beeped and boot:
			beeped = true
			sfx("boot_ok")
		var run_t := tt - BOOT
		text(40, 670, "%s 님 앞에서 %s" % [req["customer"], "전원을 켜는 중" if run_t < 0 else "써 보는 중"], 33, PINK)
		text(40, 628, Bench.describe(req.get("use", {"kind": "office"})), 22, CYAN)
		if run_t < 0 or not boot or r.get("shutdown", false):
			frame("ui_panel", [SCREEN[0] - 14, SCREEN[1] - 14, SCREEN[2] + 14, SCREEN[3] + 14])
			draw_boot(SCREEN, tt)
			if boot and r.get("shutdown", false) and run_t > 1.0:   # 부하 걸리자 꺼짐
				box(SCREEN, Color8(4, 3, 10))
				text_c(SCREEN, "…갑자기 꺼졌어요", 33, PINK)
		elif r["kind"] == "office":
			frame("ui_panel", [SCREEN[0] - 14, SCREEN[1] - 14, SCREEN[2] + 14, SCREEN[3] + 14])
			draw_app(SCREEN, r, run_t)
		else:   # 나란히: 손님이 원한 성능 vs 지금 PC → 부드러움 · 속도 차이가 바로 보임
			var want := r.duplicate()
			want.merge({"value": r["target"], "ratio": 1.0, "ok": true, "ram_low": false, "throttle": false, "low1": r["target"], "vram_short": false}, true)
			var now_lbl := "지금 " + Bench.value_text(r) + (" → 화면 %dHz" % hz if shown_r["value"] < r["value"] else "")
			var sides := [[[380, 240, 800, 560], want, "손님이 원한 " + Bench.value_text(want), QUIET], [[820, 240, 1240, 560], shown_r, now_lbl, GREEN if r["ratio"] >= 1.0 and shown_r["value"] >= r["target"] else PINK]]
			for sd in sides:
				var sc: Array = sd[0]
				frame("ui_panel", [sc[0] - 10, sc[1] - 10, sc[2] + 10, sc[3] + 10], Color.WHITE if sd[1] == shown_r else Color8(110, 100, 160))
				draw_app(sc, sd[1], run_t, false)
				text_c([sc[0], sc[1] - 64, sc[2], sc[1] - 16], sd[2], 33 if text_w(sd[2], 33) < sc[2] - sc[0] else 22, sd[3])
		if run_t >= 0 and boot and r.has("noise"):   # 실시간 측정값
			var live := "CPU %d°C  ·  그래픽 %d°C  ·  소음 %ddB  ·  %dW  ·  모니터 %s" % [r["cpu_temp"], r["gpu_temp"], r["noise"], r.get("watt", 0), "%dHz" % hz if hz else "없음"]
			text_c([380, 116, 1240, 156], live, 22, INK)
		var rx := reaction()
		var shown: bool = run_t > 2.5 or (not boot and tt > 2.0)
		panel([40, 270, 340, 570], true)
		put("face_%s_%s" % [req["face"], rx[0] if shown else "neutral"], [60, 290, 320, 550])
		if shown:
			panel([40, 100, 340, 250], true)
			var y := 212.0
			for ln in wrap_text(rx[1], 270):
				text(56, y, ln, 22, INK)
				y -= 30
			text_c([380, 50, 1240, 100], "누르면 결과 보기", 22, QUIET)


class Burn extends Mode:
	## 납품 전 번인(스트레스) 테스트: 오래 돌릴수록 숨은 불량은 잡히지만 열이 쌓인다. 초록 구간에서 멈추기.
	## 초록 끝(과열)은 CPU 온도로 정해져서 쿨러 · 케이스가 약하면 구간이 좁아짐. 끝까지 두면 과열로 자동 정지.
	const DUR := 9.0   # 바늘이 끝까지 가는 시간(초)
	const GAUGE := [120, 330, 1160, 390]
	const BTN_STOP := [500, 150, 780, 240]
	const BTN_RUN := [260, 260, 620, 360]    # 고르기: 번인 돌리기
	const BTN_SKIP := [660, 260, 1020, 360]  # 고르기: 바로 납품
	var picking := true   # 처음엔 돌릴지 말지 고름
	var t0 := 0
	var zone := [0.45, 0.85]
	var temp := 60
	var stop_k := -1.0   # 멈춘 자리 (-1 = 돌아가는 중)
	var stop_t := 0

	func can_run() -> bool:
		var cp := Game.computer()
		var r := Bench.run(Bench.parts_of(cp), Game.request().get("use", {"kind": "office"}))
		return cp.picture() and "GPU" not in cp.loose() and r.has("noise") and not r.get("shutdown", false)

	func enter() -> void:
		var r := Bench.run(Bench.parts_of(Game.computer()), Game.request().get("use", {"kind": "office"}))
		temp = r.get("cpu_temp", 60)
		Game.computer().chip_known = true
		zone = Game.burn_zone(temp, randf_range(-0.06, 0.06))
		Game.burn = ""
		stop_k = -1.0
		picking = true
		t0 = Time.get_ticks_msec()

	func k() -> float:
		if picking:
			return 0.0
		return clampf((Time.get_ticks_msec() - t0) / 1000.0 / DUR, 0.0, 1.0) if stop_k < 0 else stop_k

	func stop() -> void:
		stop_k = k()
		stop_t = Time.get_ticks_msec()
		Game.burn = Game.burn_grade(stop_k, zone)
		sfx("star" if Game.burn == "good" else "sad")

	func down(x: float, y: float, _right: bool) -> void:
		if picking:
			if inside(x, y, BTN_RUN):
				picking = false
				t0 = Time.get_ticks_msec()
				sfx("click")
			elif inside(x, y, BTN_SKIP):
				Game.skip_burn()
				sfx("click")
				m.go("handover")
			return
		if stop_k < 0:
			if Time.get_ticks_msec() - t0 > 300:
				stop()
		elif Time.get_ticks_msec() - stop_t > 600:
			m.go("handover")

	func draw() -> void:
		if picking:
			box([0, 0, 1280, H], BG)
			text(40, 670, "출고 전 번인 테스트, 할까요?", 33, PINK)
			var v := maxi(2, Game.pay_base() * 4 / 100)   # burn_money와 같은 4%
			text(40, 620, "돌리면: 초록 구간에서 멈추면 +%d만, 너무 일찍 · 늦게 멈추면 -%d만." % [v, v], 22, INK)
			text(40, 580, "건너뛰면: 바로 납품. 대부분 괜찮지만 %d%%쯤은 며칠 뒤 A/S 출장 (-%d만)." % [Game.SKIP_AS, 2 * maxi(2, Game.pay_base() * 4 / 100)], 22, QUIET)
			if Game.computer().oc > 0:
				text(40, 540, "클럭을 올린 PC는 건너뛰면 위험해요.", 22, GOLD)
			button(BTN_RUN, "번인 돌리기", VIOLET, 33)
			button(BTN_SKIP, "바로 납품", PINK, 33)
			return
		if stop_k < 0 and k() >= 1.0:   # 끝까지 두면 과열로 꺼짐
			stop()
		if stop_k < 0 and Game.computer().unstable() and k() >= zone[0] * 0.8:   # 칩이 못 버티는 클럭: 초록 직전에 멈춤
			stop_k = k()
			stop_t = Time.get_ticks_msec()
			Game.burn = "crash"
			sfx("boot_fail")
		box([0, 0, 1280, H], BG)
		var kk := k()
		text(40, 670, "출고 전 번인 테스트", 33, PINK)
		text(40, 626, "오래 돌릴수록 숨은 불량이 잡혀요. 대신 열이 쌓여요.", 22, INK)
		text(40, 590, "초록 구간에서 멈추세요. 쿨러가 약하면 초록이 짧아요.", 22, QUIET)
		var cp := Game.computer()
		if cp.chip != 0:
			chip(40, 540, "CPU " + PCBuild.CHIP_NAMES[cp.chip], GOLD if cp.chip > 0 else PINK)
		var w: float = GAUGE[2] - GAUGE[0]
		var zx := [GAUGE[0] + w * zone[0], GAUGE[0] + w * zone[1]]
		box([GAUGE[0], GAUGE[1], zx[0], GAUGE[3]], Color8(60, 52, 96))
		box([zx[0], GAUGE[1], zx[1], GAUGE[3]], Color(GREEN, 0.75))
		box([zx[1], GAUGE[1], GAUGE[2], GAUGE[3]], Color(PINK, 0.75))
		outline(GAUGE, INK)
		text(GAUGE[0], GAUGE[3] + 30, "덜 됨", 22, QUIET)
		text((zx[0] + zx[1]) / 2.0 - text_w("적정", 22) / 2.0, GAUGE[3] + 30, "적정", 22, GREEN)
		text(GAUGE[2] - text_w("과열", 22), GAUGE[3] + 30, "과열", 22, PINK)
		var nx: float = GAUGE[0] + w * kk
		box([nx - 4, GAUGE[1] - 22, nx + 4, GAUGE[3] + 8], Color.WHITE)
		# 온도: 초록 끝에서 95°C에 닿게 (뜨거운 PC일수록 빨리 오름)
		var now: float = 35.0 + 60.0 * kk / zone[1]
		var tc: Color = PINK if now >= 90 else GOLD if now >= 75 else CYAN
		var ts := "CPU %d°C" % roundi(now)
		text(640 - text_w(ts, 33) / 2.0, 460, ts, 33, tc)
		if stop_k < 0:
			button(BTN_STOP, "멈추기", VIOLET, 33)
			return
		var msg: String = {"good": "✓ 딱 좋아요! 안정성 확인", "early": "✗ 너무 일찍 멈췄어요", "hot": "✗ 너무 오래 돌려서 과열", "crash": "✗ 화면이 멈췄어요! 클럭이 칩 한계를 넘었어요"}[Game.burn]
		var v := Game.burn_money(Game.pay_base())
		text_c([0, 220, 1280, 260], msg, 33, GREEN if Game.burn == "good" else PINK)
		text_c([0, 160, 1280, 200], "%s  %+d만" % [Game.BURN[Game.burn], v], 22, GREEN if v > 0 else PINK)
		text_c([0, 60, 1280, 100], "화면을 눌러 손님에게 보여 주기", 22, QUIET)


class Paste extends Mode:
	## 서멀 구리스 (조립 화면 위 확대 팝업): CPU를 꾹 누르고 있으면 구리스가 짜지고, 손을 떼면 멈춤. 콩알만큼(가운데 링)이 가장 시원함.
	const FILL := 2.2          # 끝(1.0)까지 짜지는 시간(초). 넘치면 자동으로 멈춤
	const CPU := [440, 140, 840, 540]
	var t0 := 0                 # 누르기 시작한 시각
	var pressing := false
	var amt := -1.0             # 다 짠 양 (-1 = 아직)
	var done_t := 0

	func _init() -> void:
		overlay = true

	func enter() -> void:
		pressing = false
		amt = -1.0

	func now() -> float:
		if amt >= 0:
			return amt
		return clampf((Time.get_ticks_msec() - t0) / 1000.0 / FILL, 0.0, 1.0) if pressing else 0.0

	func finish() -> void:
		amt = now()
		done_t = Time.get_ticks_msec()
		Game.pc.apply_paste(amt)
		var g := PCBuild.paste_grade(amt)
		m.modes["build"].toast = "서멀 구리스: %s (CPU %+d°C)" % [g[1], g[0]]
		sfx("paste" if g[0] < 0 else "click")

	func down(x: float, y: float, _right: bool) -> void:
		if amt >= 0:
			if Time.get_ticks_msec() - done_t > 400:
				m.pop()
		elif inside(x, y, grow(CPU, 40)):
			t0 = Time.get_ticks_msec()
			pressing = true

	func up(_x: float, _y: float) -> void:
		if pressing and amt < 0:
			finish()

	func draw() -> void:
		if pressing and amt < 0 and now() >= 1.0:   # 너무 오래 누름 → 넘침
			finish()
		var bp = m.modes["build"]
		zoom_under(bp.center(bp.cpu_rect()), 400.0 / (bp.cpu_rect()[2] - bp.cpu_rect()[0]), Vector2(640, 340))   # 진짜 CPU 위로 다가감
		text(390, 640, "서멀 구리스", 33, PINK)
		text(390, 600, "CPU를 꾹 누르고, 콩알만큼에서 떼세요", 22, INK)
		var c := center(CPU)
		var big := 180.0
		var a := now()
		if a > 0:
			circle(c.x, c.y, big * a, Color8(225, 225, 232))
		for g in [0.4, 0.65]:   # 콩알 범위: 두 링 사이에서 떼기
			m.draw_arc(Vector2(c.x, H - c.y), big * g, 0, TAU, 64, GREEN, 3)
		if amt < 0:
			text_c([360, 70, 920, 120], "누르고 있는 중…" if pressing else "CPU를 꾹 누르기", 22, QUIET)
			return
		var g := PCBuild.paste_grade(amt)
		text_c([360, 90, 920, 130], "%s  ·  CPU %+d°C" % [g[1], g[0]], 33, GREEN if g[0] < 0 else GOLD if g[0] < 10 else PINK)


class Dust extends Mode:
	## 먼지 청소 (수리 진단 위 확대 팝업): 쿨러 위를 꾹 누른 채 문지르면 에어 스프레이로 먼지가 날아감. 거의 다 털면 끝
	const FAN := [440, 140, 840, 540]
	const N := 8   # 먼지 칸 N×N
	var left := []
	var done_t := 0

	func _init() -> void:
		overlay = true

	func enter() -> void:
		left = []
		for i in N * N:
			left.append(true)
		done_t = 0

	func cell(i: int) -> Vector2:
		var w: float = (FAN[2] - FAN[0]) / float(N)
		return Vector2(FAN[0] + w * (i % N + 0.5), FAN[1] + w * (i / N + 0.5))

	func dirty() -> float:
		return left.count(true) / float(N * N)

	func down(_x: float, _y: float, _right: bool) -> void:
		if done_t > 0 and Time.get_ticks_msec() - done_t > 400:
			m.pop()

	func draw() -> void:
		if done_t == 0 and m.held_down:   # 누른 채 문지르기: 손가락 둘레 먼지가 날아감
			var hit := false
			for i in left.size():
				if left[i] and cell(i).distance_to(m.mouse) < 46:
					left[i] = false
					hit = true
			if hit and randf() < 0.3:
				sfx("push")
			if dirty() <= 0.05:
				done_t = Time.get_ticks_msec()
				m.modes["diag"].fixed("dust", "에어 스프레이로 먼지를 싹 날렸어요")
				m.shake(3.0, 120)
		dim()
		panel([360, 60, 920, 680], true)
		text(390, 640, "먼지 청소", 33, PINK)
		text(390, 600, "쿨러 위를 꾹 누른 채 문지르세요", 22, INK)
		put("zoom_fan", FAN)   # 쿨러 팬 (위에서 본 그림)
		var w: float = (FAN[2] - FAN[0]) / float(N)
		for i in left.size():
			if left[i]:
				var p := cell(i)
				circle(p.x, p.y, w * 0.62, Color8(150, 140, 120, 230))
		if done_t > 0:
			text_c([360, 80, 920, 130], "깨끗! CPU 온도가 내려가요", 33, GREEN)
		else:
			text_c([360, 80, 920, 130], "먼지 %d%%" % roundi(dirty() * 100), 22, QUIET)


class Power extends Mode:
	## 전원 연출 (조립 화면 위 팝업): 팬이 돌고 디버그 LED가 하나씩 → 멈춘 곳이 빨갛게 깜빡 + 증상, 다 지나가면 "켜졌다!"
	const STEP := 450   # LED 한 칸 (ms)
	var t0 := 0
	var post: Array = []
	var told := false

	func _init() -> void:
		overlay = true

	func enter() -> void:
		post = m.modes["build"].post
		t0 = Time.get_ticks_msec()
		told = false
		sfx("click")

	func lit() -> int:   # 지금까지 켜진 LED 수
		return int((Time.get_ticks_msec() - t0) / STEP)

	func stop_at() -> int:   # LED가 멈추는 칸 (-1 = 아예 반응 없음)
		return post[0]

	func done() -> bool:
		return lit() > max(stop_at(), 0) + (1 if stop_at() == 4 else 0)

	func down(_x: float, _y: float, _right: bool) -> void:
		if not done():   # 탭하면 연출 건너뛰기
			t0 -= 100000
			return
		m.pop()
		if post[0] == 4:
			if Game.day == 1 and Game.order_index == 0:   # 첫 손님은 '켜졌다!'까지만: BIOS는 둘째 손님부터 (2026-12-03 결정)
				Game.pc.bios_done = true
			if Game.pc.bios_done:
				m.modes["boot"].open()
			else:
				m.push("bios")   # 새 CPU 첫 부팅: BIOS 설정부터

	func draw() -> void:
		var ok: bool = post[0] == 4
		var end := done()
		if end and not told:
			told = true
			sfx("boot_ok" if ok else "boot_fail")
			m.shake(8.0 if ok else 3.0, 260 if ok else 120)
		var dead: bool = post[0] < 0   # 반응 없음: 팬도 거의 안 돎
		var ms := Time.get_ticks_msec() - t0
		dim()
		box([300, 120, 980, 640], Color8(12, 10, 26))   # 케이스 속 (임시 그림)
		outline([300, 120, 980, 640], VIOLET, 3)
		# 팬: 돌아가는 날개 4개. 반응 없으면 살짝 꿈틀만
		var spin: float = (min(ms, 300) / 300.0 * 0.6) if dead else ms / 1000.0 * (8.0 if not end or ok else 2.0)
		circle(470, 430, 110, Color8(30, 26, 60))
		for i in 4:
			var a: float = spin + i * PI / 2
			line(Vector2(470, 430), Vector2(470, 430) + Vector2(cos(a), sin(a)) * 100, CYAN if not dead else DIM, 18)
		circle(470, 430, 22, Color8(60, 50, 110))
		# 디버그 LED
		text(640, 540, "디버그 LED", 22, QUIET)
		for i in 4:
			var r := [640, 470 - i * 70, 920, 520 - i * 70]
			var c := Color8(40, 32, 70)
			if ok and end:
				c = GREEN
			elif not dead and i < min(lit(), post[0]):
				c = Color8(60, 120, 90)
			elif not dead and i == post[0] and lit() >= i:
				c = PINK if int(ms / 250) % 2 == 0 else Color8(90, 30, 60)   # 멈춘 곳 깜빡
			box(r, c)
			text_c(r, PCBuild.POST_STAGES[i], 22, BG if ok and end else Color.WHITE)
		if not end:
			text_c([300, 140, 980, 210], "위이잉…", 30, INK)
		elif ok:
			text_c([300, 140, 980, 230], "켜졌다!", 54, GREEN)
		else:
			var y := 200.0
			for ln in wrap_text(post[1], 640):
				text(330, y, ln, 22, PINK)
				y -= 30
			text(330, 150, "어딘가 헐거운지 꾹 눌러 보세요" if Game.pc.wobbly != "" else "눌러서 닫기", 22, GOLD)


class Bios extends Mode:
	## 첫 부팅 BIOS (조립 화면 위 팝업): XMP 켜기 + CPU 클럭 다이얼 0~3칸. 칩 등급은 아직 모름 → '한 칸 더?' 욕심과 위험
	const BTN_XMP := [420, 430, 860, 490]
	const BTN_SAVE := [500, 110, 780, 180]

	func _init() -> void:
		overlay = true

	func dial(i: int) -> Array:
		var x := 420 + i * 112
		return [x, 290, x + 100, 350]

	func down(x: float, y: float, _right: bool) -> void:
		var pc := Game.pc
		if inside(x, y, BTN_XMP):
			pc.xmp = not pc.xmp
			sfx("click")
		for i in 4:
			if inside(x, y, dial(i)):
				pc.oc = i
				sfx("click")
		if inside(x, y, BTN_SAVE):
			pc.bios_done = true
			m.pop()
			m.modes["boot"].open()

	func draw() -> void:
		var pc := Game.pc
		dim()
		box([360, 60, 920, 680], Color8(8, 20, 60))   # BIOS 파란 화면 (임시 그림)
		outline([360, 60, 920, 680], CYAN, 3)
		text(390, 640, "BIOS 설정 (첫 부팅)", 33, CYAN)
		text(390, 596, "RAM 속도와 CPU 클럭을 정해요", 22, INK)
		text(420, 520, "RAM XMP (제 속도)", 22, INK)
		button(BTN_XMP, "켜짐 ✓" if pc.xmp else "꺼짐 (기본 속도, 조금 느림)", GREEN.darkened(0.5) if pc.xmp else VIOLET)
		text(420, 390, "CPU 클럭 (칸마다 성능 +4% · +5°C)", 22, INK)
		for i in 4:
			button(dial(i), "기본" if i == 0 else "+%d" % i, PINK if i == pc.oc else Color8(60, 48, 110))
		var wy := 250.0
		for ln in wrap_text("칩이 못 버티는 칸이면 번인 중에 멈춰요. 칩 등급은 아직 몰라요.", 480):
			text(420, wy, ln, 22, GOLD)
			wy -= 30
		button(BTN_SAVE, "저장하고 부팅", CYAN)


class Call extends Mode:
	## 돌발: 주문 중에 손님이 전화 (예산 깎기 · 추가 요청). 누르면 닫힘
	var said := ""
	var t0 := 0

	func _init() -> void:
		overlay = true

	var mine := false   # 숨은 고장을 고치고 내가 거는 전화 (추가 수리비 제안)

	func enter() -> void:
		mine = Game.hidden_state == "due"
		said = Game.take_upsell() if mine else Game.take_call()
		t0 = Time.get_ticks_msec()
		sfx("door")

	func down(_x: float, _y: float, _right: bool) -> void:
		if Time.get_ticks_msec() - t0 > 600:   # 실수로 바로 닫히지 않게
			m.pop()

	func draw() -> void:
		dim()
		var req := Game.request()
		var r := [240, 170, 1040, 560]
		panel(r, true)
		var shake := sin(Time.get_ticks_msec() / 40.0) * 3.0 if Time.get_ticks_msec() - t0 < 700 else 0.0   # 전화벨 흔들림
		chip(r[0] + 30 + shake, r[3] - 40, "손님에게 전화: 추가 수리 제안" if mine else "따르릉! 손님 전화", PINK)
		put("face_%s_neutral" % req["face"], [r[0] + 30, r[1] + 60, r[0] + 230, r[1] + 260])
		text(r[0] + 260, r[3] - 100, req["customer"], 22, CYAN)
		var y: float = r[3] - 150
		if mine:   # 내가 먼저 전하는 말
			for ln in wrap_text({"dust": "속에 먼지가 꽉 차 있어서 싹 털었어요", "bloat": "몰래 돌던 이상한 프로그램도 지웠어요"}[Game.hidden], r[2] - r[0] - 300, 22):
				text(r[0] + 260, y, ln, 22, QUIET)
				y -= 32
			y -= 8
		for ln in wrap_text("\"%s\"" % said, r[2] - r[0] - 300, 24):
			text(r[0] + 260, y, ln, 24, INK)
			y -= 34
		var after := {"budget": "예산이 %d만으로 줄었어요." % req["budget"], "extra": "꼭 필요한 게 하나 늘었어요."}
		var note: String = ("추가 수리비 +%d만 (정산 때)" % Game.HIDDEN_POOL[Game.hidden] if Game.hidden_state == "yes" else "추가 수리비는 못 받지만, 손님 PC는 좋아졌어요") if mine else after[req["call"]]
		text(r[0] + 260, y - 10, note, 22, GOLD)
		text_c([r[0], r[1] + 10, r[2], r[1] + 50], "누르면 계속", 22, QUIET)


class Uncle extends Mode:
	## 첫날 아침 삼촌 전화: 한 줄씩 눌러 넘기고, 다 들으면 첫 손님
	var i := 0
	var t0 := 0

	func _init() -> void:
		overlay = true

	func enter() -> void:
		i = 0
		t0 = Time.get_ticks_msec()
		sfx("door")

	func down(_x: float, _y: float, _right: bool) -> void:
		if Time.get_ticks_msec() - t0 < 400:   # 실수로 넘기지 않게
			return
		t0 = Time.get_ticks_msec()
		i += 1
		if i >= DB.STORY["uncle_call"].size():
			m.go("request")

	func draw() -> void:
		dim()
		var lines: Array = DB.STORY["uncle_call"]
		var r := [240, 170, 1040, 560]
		panel(r, true)
		var shake := sin(Time.get_ticks_msec() / 40.0) * 3.0 if i == 0 and Time.get_ticks_msec() - t0 < 700 else 0.0   # 전화벨 흔들림
		chip(r[0] + 30 + shake, r[3] - 40, "따르릉! 삼촌 전화", PINK)
		text(r[0] + 30, r[3] - 100, "삼촌", 22, CYAN)
		var y: float = r[3] - 150
		for ln in wrap_text("\"%s\"" % lines[mini(i, lines.size() - 1)], r[2] - r[0] - 60, 24):
			text(r[0] + 30, y, ln, 24, INK)
			y -= 34
		text_c([r[0], r[1] + 10, r[2], r[1] + 50], "누르면 계속  %d / %d" % [mini(i, lines.size() - 1) + 1, lines.size()], 22, QUIET)


class Peddler extends Mode:
	## 아침 방문 판매: 김사장이 '특가 파워'를 권함. 상자를 손가락으로 돌려 뒷면 라벨을 봐야 가짜인 걸 앎
	const BTN_BUY := [380, 40, 620, 100]
	const BTN_NO := [660, 40, 900, 100]
	const BOX := Vector2(640, 360)
	const FACE_W := [380.0, 170.0]   # 앞 · 뒤 폭, 옆 폭
	var v := {}
	var angle := 0.0   # 상자 돌린 각도 (도)
	var grab_x := -1.0
	var toast := ""

	func enter() -> void:
		v = DB.STORY["kim_visits"][str(Game.day)]
		angle = 0.0
		grab_x = -1.0
		toast = ""
		sfx("door")

	func down(x: float, y: float, _right: bool) -> void:
		if inside(x, y, BTN_BUY):
			if Game.money < v["price"]:
				toast = "가게 돈이 모자라요"
				return
			Game.money -= v["price"]
			Game.stock["psu8"] = Game.stock.get("psu8", 0) + v["n"]
			sfx("buy")
			done()
		elif inside(x, y, BTN_NO):
			done()
		else:
			grab_x = x

	func up(_x: float, _y: float) -> void:
		grab_x = -1.0

	func done() -> void:
		Game.stats["kim%d" % Game.day] = 1
		m.go("request")

	func draw() -> void:
		if grab_x >= 0:   # 끄는 만큼 상자가 돌아감
			angle += (m.mouse.x - grab_x) * 0.6
			grab_x = m.mouse.x
		dim()
		put("face_kim_happy", [40, 500, 240, 700])
		dialog("중고 장사 김사장", v["lines"], "", [260, 540, 1240, 700])
		var k := angle / 90.0   # 돌리는 중엔 두 면이 같이 보임 (앞면이 줄면 옆면이 늘어남)
		var fa := posmod(floori(k), 4)
		var fb := (fa + 1) % 4
		var f := k - floorf(k)
		var wa: float = FACE_W[fa % 2] * cos(f * PI / 2)
		var wb: float = FACE_W[fb % 2] * sin(f * PI / 2)
		var x0: float = BOX.x - (wa + wb) / 2
		draw_ellipse(Vector2(BOX.x, BOX.y - 136), (wa + wb) / 2 + 30, 14, Color(0, 0, 0, 0.35))   # 바닥 그림자
		poly([Vector2(x0, BOX.y + 130), Vector2(x0 + wa + wb, BOX.y + 130), Vector2(x0 + wa + wb - 16, BOX.y + 152), Vector2(x0 + 16, BOX.y + 152)], Color8(196, 160, 112))   # 윗면 (골판지)
		draw_box([x0, BOX.y - 130, x0 + wa, BOX.y + 130], fa, wa > FACE_W[fa % 2] * 0.85)
		draw_box([x0 + wa, BOX.y - 130, x0 + wa + wb, BOX.y + 130], fb, wb > FACE_W[fb % 2] * 0.85)
		text_c([BOX.x - 300, BOX.y - 190, BOX.x + 300, BOX.y - 150], toast if toast != "" else "상자를 옆으로 밀어 돌려 보기", 22, PINK if toast != "" else QUIET)
		button(BTN_BUY, "살게요 (%d만)" % v["price"], GOLD)
		button(BTN_NO, "됐어요", CYAN)


	## 싸구려 파워 상자 (코드 그림): 골판지 테두리 · 윗면 · 그림자, 면마다 앞(700W) · 옆(줄무늬) · 뒤(라벨)
	func draw_box(r: Array, face: int, show: bool) -> void:
		var x0: float = r[0]
		var x1: float = r[2]
		if x1 - x0 < 1:
			return
		var dark := Color8(26, 24, 30)
		var red := Color8(206, 44, 52)
		var cx: float = (x0 + x1) / 2
		var gold := Color8(250, 204, 60)
		match face:
			0:
				box(r, dark)
				poly([Vector2(x0, r[1]), Vector2(x0 + (x1 - x0) * 0.55, r[1]), Vector2(x0 + (x1 - x0) * 0.35, r[1] + 70), Vector2(x0, r[1] + 70)], red)   # 아래 빨간 띠
				bolt(Vector2(x0 + (x1 - x0) * 0.84, BOX.y - 40), 0.8 * (x1 - x0) / FACE_W[0], gold)
			2:
				box(r, Color8(200, 168, 120))   # 뒤: 맨 골판지 + 흰 라벨 스티커
				box([cx - (x1 - x0) * 0.45, BOX.y - 110, cx + (x1 - x0) * 0.45, BOX.y + 110], Color8(244, 242, 236))
			_:
				box(r, red)
				for i in 3:   # 옆: 검은 줄무늬
					box([x0, r[1] + 40 + i * 70, x1, r[1] + 64 + i * 70], dark)
				bolt(Vector2((x0 + x1) / 2, BOX.y + 40), 0.6 * (x1 - x0) / FACE_W[1], gold)
		outline(r, Color8(12, 10, 14), 3)
		box([x0 + 3, r[3] - 8, x1 - 3, r[3] - 3], Color(1, 1, 1, 0.12))   # 윗변 광택
		if not show:   # 돌아가는 중엔 글씨 없이
			return
		match face:
			0:
				text(cx - 150, BOX.y + 90, "MEGA POWER", 22, red)
				text(cx - 150, BOX.y - 20, "700W", 66, gold)
				circle(cx + 120, BOX.y + 80, 38, Color8(240, 70, 120))   # 특가 스티커
				circle(cx + 120, BOX.y + 80, 32, Color8(255, 110, 150))
				text(cx + 93, BOX.y + 70, "특가!", 22, Color.WHITE)
			2:
				var lb := [cx - (x1 - x0) * 0.45, BOX.y - 110, cx + (x1 - x0) * 0.45, BOX.y + 110]
				outline(lb, Color8(160, 156, 150), 1)
				var ink := Color8(40, 38, 46)
				text(lb[0] + 14, lb[3] - 36, "MEGA POWER  PX-700", 22, ink)
				text(lb[0] + 14, lb[3] - 70, "AC 220V  50/60Hz", 22, ink)
				for i in 4:   # 인증 마크 자리 (비어 있음)
					var q := [lb[0] + 14, lb[1] + 62, lb[0] + 94, lb[1] + 122]
					line(Vector2(q[0] + i * 20, q[1]), Vector2(q[0] + i * 20 + 10, q[1]), Color8(150, 146, 140), 2)
					line(Vector2(q[0] + i * 20, q[3]), Vector2(q[0] + i * 20 + 10, q[3]), Color8(150, 146, 140), 2)
				line(Vector2(lb[0] + 14, lb[1] + 62), Vector2(lb[0] + 14, lb[1] + 122), Color8(150, 146, 140), 2)
				line(Vector2(lb[0] + 94, lb[1] + 62), Vector2(lb[0] + 94, lb[1] + 122), Color8(150, 146, 140), 2)
				for i in 22:   # 바코드
					box([lb[0] + 130 + i * 8, lb[1] + 62, lb[0] + 130 + i * 8 + (2 + (i * 7) % 4), lb[1] + 122], ink)
				text(lb[0] + 14, lb[1] + 20, "+12V 정격 35A (420W)", 22, Color8(110, 106, 112))   # 작은 글씨: 진짜 힘
			_:
				text(x0 + 30, BOX.y - 110, "700W", 33, gold)

	func bolt(c: Vector2, k: float, col: Color) -> void:   # 번개 무늬
		poly([c + Vector2(10, 60) * k, c + Vector2(-26, -4) * k, c + Vector2(-2, -4) * k, c + Vector2(-14, -60) * k, c + Vector2(26, 8) * k, c + Vector2(2, 8) * k], col)


class Showdown extends Mode:
	## 마지막 날 밤: 경찰 앞에서 김사장 가게 PC의 부하를 손으로 끌어 올림 → 420W 넘으면 자기 뻥파워가 펑 → 엔딩
	const LOAD_BAR := [1000, 180, 1060, 560]   # 부하 막대 (아래 0% → 위 100%)
	const PC_R := [420, 220, 560, 480]
	const SCREEN := [600, 300, 920, 500]
	const BOOM_W := 420.0
	var sd := {}
	var phase := 0   # 0 들어가며 대화 · 1 부하 올리기 · 2 터진 뒤 · 3 대화
	var li := 0
	var amt := 0.0
	var grabbing := false
	var boom_t := 0
	var crackled := false
	var t0 := 0

	func enter() -> void:
		sd = DB.STORY["showdown"]
		phase = 0
		li = 0
		amt = 0.0
		grabbing = false
		crackled = false
		boom_t = 0
		t0 = Time.get_ticks_msec()

	func watt() -> float:
		return 140.0 + amt * 340.0   # 대기 140W → 끝까지 480W

	func down(x: float, y: float, _right: bool) -> void:
		if Time.get_ticks_msec() - t0 < 400:
			return
		t0 = Time.get_ticks_msec()
		match phase:
			0:
				li += 1
				if li >= sd["intro"].size():
					phase = 1
			1:
				grabbing = inside(x, y, grow(LOAD_BAR, 30))
			2:
				if Time.get_ticks_msec() - boom_t > 1500:
					phase = 3
					li = 0
			3:
				li += 1
				if li >= sd["after"].size():
					m.go("ending")

	func up(_x: float, _y: float) -> void:
		grabbing = false

	func draw() -> void:
		box([0, 0, 1280, H], Color8(14, 12, 20))
		var now := Time.get_ticks_msec()
		if phase == 1 and grabbing:   # 손가락 높이 = 부하
			amt = maxf(amt, clampf((m.mouse.y - LOAD_BAR[1]) / (LOAD_BAR[3] - LOAD_BAR[1]), 0.0, 1.0))   # 한번 올린 부하는 안 내려감
			if watt() >= 400 and not crackled:
				crackled = true
				sfx("error")
			if watt() >= BOOM_W:
				phase = 2
				boom_t = now
				sfx("boot_fail")
				m.shake(12.0, 500)
		var boomed := phase >= 2
		box([0, 0, 1280, 200], Color8(30, 26, 34))   # 가게 진열대 바닥
		for i in 6:   # 뒤 선반의 중고 부품 상자들
			box([80 + i * 190, 560, 220 + i * 190, 640], Color8(52 + i * 6, 44, 40))
			outline([80 + i * 190, 560, 220 + i * 190, 640], Color8(90, 80, 70), 1)
		var jit := Vector2(randf_range(-3, 3), randf_range(-3, 3)) if phase == 1 and watt() >= 400 else Vector2.ZERO   # 지지직: 떨림
		draw_tower([PC_R[0] + jit.x, PC_R[1] + jit.y, PC_R[2] + jit.x, PC_R[3] + jit.y], not boomed)
		box(SCREEN, Color8(8, 8, 12))
		outline(SCREEN, Color8(90, 90, 104), 3)
		if not boomed:
			var bars := int(amt * 10)
			text(SCREEN[0] + 20, SCREEN[3] - 40, "부하 테스트", 22, GREEN)
			for i in bars:
				box([SCREEN[0] + 20 + i * 28, SCREEN[1] + 30, SCREEN[0] + 42 + i * 28, SCREEN[1] + 100], GREEN if i < 7 else GOLD if i < 9 else PINK)
		if phase >= 1:
			box(LOAD_BAR, Color8(40, 38, 50))
			var top: float = LOAD_BAR[1] + (LOAD_BAR[3] - LOAD_BAR[1]) * amt
			box([LOAD_BAR[0], LOAD_BAR[1], LOAD_BAR[2], top], PINK if watt() >= 400 else GOLD)
			outline(LOAD_BAR, Color8(140, 136, 160), 2)
			box([LOAD_BAR[0] - 10, top - 8, LOAD_BAR[2] + 10, top + 8], INK)   # 손잡이
			text(LOAD_BAR[0] - 60, LOAD_BAR[3] + 30, "부하 올리기", 22, GOLD)
			text(1080, 470, "파워 표시 700W", 22, QUIET)
			text(1080, 430, "지금 %dW" % roundi(watt()), 22, PINK if watt() >= 400 else INK)
			if phase == 1 and watt() >= 400:
				text(1080, 390, "지지직…", 22, PINK)
			if phase == 1 and amt < 0.05:
				text(LOAD_BAR[0] - 220, LOAD_BAR[1] - 40, "손가락으로 끌어 올려요", 22, QUIET)
		if boomed:   # 펑: 번쩍 → 연기가 피어오름
			var dt := (now - boom_t) / 1000.0
			if dt < 0.25:
				box([0, 0, 1280, H], Color(1, 1, 0.9, 1.0 - dt * 4))
			for i in 7:
				var k := fmod(dt * 0.5 + i * 0.14, 1.0)
				var cx: float = PC_R[0] + 40 + sin(i * 2.3 + dt) * 30
				circle(cx, PC_R[1] + 40 + k * 260, 18 + k * 40, Color(0.45, 0.45, 0.5, 0.5 * (1.0 - k)))
			if dt < 1.2:
				text(PC_R[0] - 10, PC_R[3] + 40, "펑!", 44, PINK)
		var lines: Array = sd["intro"] if phase == 0 else sd["after"] if phase == 3 else []
		if phase == 0 and li == 0:
			text_c([0, 640, 1280, 700], sd["caption"], 22, QUIET)
		if not lines.is_empty():
			var ln: Array = lines[mini(li, lines.size() - 1)]
			dialog(ln[0], [ln[1]], "누르면 다음 ▼", [60, 14, 1220, 180])


class Dex extends Mode:
	## 도감: 고친 고장(증상 · 단서 · 고치는 법), 납품에 써 본 부품, 업적
	const TABS3 := ["고장", "부품", "업적", "손님"]
	const BTN_BACK := [12, 648, 172, 714]
	var tab := 0
	var sel := 0

	func tab_r(i: int) -> Array:
		return [190 + i * 232, 648, 412 + i * 232, 714]

	func fault_row(i: int) -> Array:
		return [20, 572 - i * 56, 440, 622 - i * 56]

	func part_cell(i: int) -> Array:
		var x := 20 + (i % 8) * 155
		var y := 630 - (i / 8 + 1) * 102
		return [x, y + 4, x + 148, y + 100]

	func parts_all() -> Array:
		var ids := DB.PARTS.keys()
		ids.sort_custom(func(a, b): return DB.PARTS[a]["type"] + str(DB.PARTS[a]["price"]).pad_zeros(4) < DB.PARTS[b]["type"] + str(DB.PARTS[b]["price"]).pad_zeros(4))
		return ids

	func down(x: float, y: float, _right: bool) -> void:
		if inside(x, y, BTN_BACK):
			m.pop()
			return
		for i in 4:
			if inside(x, y, tab_r(i)):
				tab = i
				sel = 0
				sfx("click")
				return
		if tab == 0:
			for i in PCBuild.FAULTS.size():
				if inside(x, y, fault_row(i)):
					sel = i
		elif tab == 1:
			for i in parts_all().size():
				if inside(x, y, part_cell(i)):
					sel = i

	func count(prefix: String) -> int:
		return Game.dex.keys().filter(func(k): return k.begins_with(prefix)).size()

	func draw() -> void:
		box([0, 0, 1280, H], BG)
		frame("ui_panel", [-12, BAR, 1292, H + 12])
		button(BTN_BACK, "◀ 닫기", VIOLET)
		var labels := ["고장 %d/%d" % [count("f:"), PCBuild.FAULTS.size()], "부품 %d/%d" % [count("p:"), DB.PARTS.size()], "업적 %d/%d" % [Game.achv.size(), Game.ACHV.size()], "손님 %d" % Game.visits.size()]
		for i in 4:
			frame("ui_button", tab_r(i), CYAN if i == tab else Color8(80, 66, 140))
			text_c(tab_r(i), labels[i], 22, Color.WHITE if i == tab else QUIET)
		match tab:
			0: draw_faults()
			1: draw_parts()
			2: draw_achv()
			3: draw_people()

	## 단골 수첩: 손님마다 방문 기록(별)과 지금 기분
	func draw_people() -> void:
		var names := Game.visits.keys()
		if names.is_empty():
			text(60, 560, "아직 만난 손님이 없어요", 33, QUIET)
		for i in mini(names.size(), 9):
			var v: Array = Game.visits[names[i]]
			var r := [40, 568 - i * 62, 1240, 622 - i * 62]
			frame("ui_slot", r)
			fit("face_%s_%s" % [face_of(names[i]), "happy" if v[-1] >= 2 else "sad"], r[0] + 32, r[1] + 27, 48, 48)
			text(r[0] + 70, r[1] + 27, names[i], 22, INK)
			text(r[0] + 330, r[1] + 27, "  ".join(v.map(func(s): return "★".repeat(s) + "☆".repeat(3 - s))), 22, GOLD)
			text(r[0] + 760, r[1] + 27, "또 오고 싶대요" if v[-1] >= 2 else "실망했어요…", 22, GREEN if v[-1] >= 2 else PINK)

	func face_of(name: String) -> String:
		for q in DB.REQUESTS:
			if q["customer"] == name:
				return q["face"]
		return "student"

	func draw_faults() -> void:
		var keys := PCBuild.FAULTS.keys()
		for i in keys.size():
			var on: bool = Game.dex.has("f:" + keys[i])
			frame("ui_button", fault_row(i), PINK if i == sel else Color8(60, 50, 110))
			text(fault_row(i)[0] + 16, fault_row(i)[1] + 25, (PCBuild.FAULT_INFO[keys[i]][0] if on else "???") + "  " + "★".repeat(PCBuild.FAULTS[keys[i]]), 22, INK if on else DIM)
		var k: String = keys[sel]
		panel([460, 20, 1260, 622], true)
		if not Game.dex.has("f:" + k):
			text(500, 560, "아직 고쳐 본 적 없는 고장이에요", 33, QUIET)
			text(500, 500, "수리 의뢰에서 고치면 기록돼요", 22, DIM)
			return
		var info: Array = PCBuild.FAULT_INFO[k]
		text(500, 570, info[0], 33, PINK)
		var y := 500.0
		for row in [["증상", info[1], INK], ["단서", info[2], CYAN], ["고치기", info[3], GOLD]]:
			text(500, y, row[0], 22, QUIET)
			for ln in wrap_text(row[1], 600):
				text(620, y, ln, 22, row[2])
				y -= 34
			y -= 24

	func draw_parts() -> void:
		var ids := parts_all()
		for i in ids.size():
			var r := part_cell(i)
			var on: bool = Game.dex.has("p:" + ids[i])
			frame("ui_slot", r, PINK if i == sel else Color.WHITE)
			if on:
				fit(icon_of(ids[i]), (r[0] + r[2]) / 2.0, r[1] + 58, 80, 56)
			else:
				text_c(r, "?", 33, DIM)
			text_c([r[0], r[1] + 2, r[2], r[1] + 30], clip(DB.PARTS[ids[i]]["name"], 140) if on else "", 22, QUIET)
		var p: Dictionary = DB.PARTS[ids[sel]]
		if Game.dex.has("p:" + ids[sel]):
			text(30, 70, "%s · %d만 원" % [p["name"], p["price"]], 22, GOLD)
			text(30, 36, clip(p.get("desc", ""), 1200), 22, INK)
		else:
			text(30, 52, "납품한 PC에 넣으면 기록돼요", 22, DIM)

	func draw_achv() -> void:
		var keys := Game.ACHV.keys()
		for i in keys.size():
			var a: Array = Game.ACHV[keys[i]]
			var on: bool = Game.achv.has(keys[i])
			var r := [40, 560 - i * 66, 1240, 618 - i * 66]
			frame("ui_slot", r, GOLD if on else Color.WHITE)
			text(r[0] + 20, r[1] + 29, "✓" if on else "○", 22, GREEN if on else DIM)
			text(r[0] + 70, r[1] + 29, a[0], 22, INK if on else QUIET)
			text(r[0] + 330, r[1] + 29, a[1], 22, QUIET)
			text(r[2] - 150, r[1] + 29, "+%d만" % a[2], 22, GOLD if on else DIM)


class Ending extends Mode:
	## 마지막 날 마감 뒤: 손님마다 그 뒤 이야기를 한 장면씩 → 마지막에 가게를 지켰는지 + 장면 모음
	const PIC := [256, 178, 1024, 610]   # 256x144 그림 3배
	const BTN_SKIP := [972, 648, 1128, 704]   # 일시정지 · 소리 왼쪽
	const SHOW_MS := 4500   # 안 눌러도 넘어가는 시간
	var t0 := 0
	var at := 0   # 지금 손님. names.size() = 마지막 화면

	func enter() -> void:
		at = 0
		t0 = Time.get_ticks_msec()
		if Game.history.is_empty():
			finish()

	func since() -> int:
		return Time.get_ticks_msec() - t0

	func finish() -> void:
		at = Game.history.size()
		t0 = Time.get_ticks_msec()
		sfx("star" if Game.goal_met() else "sad")

	func next() -> void:
		at += 1
		t0 = Time.get_ticks_msec()
		if at >= Game.history.size():
			finish()

	func down(x: float, y: float, _right: bool) -> void:
		if at < Game.history.size():
			if inside(x, y, BTN_SKIP):
				sfx("click")
				finish()
			elif since() > 250:   # 두 번 눌려 한 명을 건너뛰지 않게
				sfx("click")
				next()
			return
		if since() < 1500:
			return
		m.modes["title"].message = "엔딩: %s · 단골 %d명 · 고장 도감 %d/%d" % ["가게를 지켰어요" if Game.goal_met() else "가게 문을 닫았어요", happy(), Game.faults_known(), PCBuild.FAULTS.size()]
		Game.delete_save()
		m.go("title")

	func happy() -> int:
		return Game.history.values().filter(func(s): return s >= 2).size()

	static func picture(name: String) -> String:   # 손님 이름 → 뒷이야기 그림
		for q in DB.REQUESTS:
			if q["customer"] == name:
				return "pixellab/ep_%s_%s" % [q["face"], "good" if Game.history.get(name, 0) >= 2 else "bad"]
		return ""

	func draw() -> void:
		box([0, 0, 1280, H], BG)
		if at < Game.history.size():
			draw_guest_story()
		else:
			draw_last()

	func draw_guest_story() -> void:
		var names := Game.history.keys()
		if since() > SHOW_MS:
			next()
			return
		var who: String = names[at]
		var good: bool = Game.history[who] >= 2
		var k := clampf(since() / 350.0, 0.0, 1.0)
		text(80, 672, "그 뒤 손님들은…", 22, GOLD)
		text_c([PIC[0], 650, PIC[2], 694], "%d / %d" % [at + 1, names.size()], 22, QUIET)
		button(BTN_SKIP, "건너뛰기", VIOLET)
		box(grow(PIC, 6), CYAN if good else DIM)
		box(PIC, Color.BLACK)
		if picture(who) != "":
			m.draw_texture_rect(DB.tex(picture(who)), _rect(PIC), false, Color(1, 1, 1, k))
		text_c([80, 116, 1200, 156], who, 22, CYAN if good else QUIET)
		var lines := wrap_text(Game.epilogue(who), 1080, 22)
		for i in lines.size():
			text_c([80, 72 - i * 34, 1200, 112 - i * 34], lines[i], 22, INK)

	func draw_last() -> void:
		var ok := Game.goal_met()
		text(80, 672, "가게를 지켰어요!" if ok else "가게 문을 닫았어요…", 44, GREEN if ok else PINK)
		text(80, 622, (("건물주가 서재 책상을 보고 웃었어요. 임대료를 내고도 %d만 원이 남았어요." if Game.history.get("건물주", 0) == 3 else "임대료를 내고도 %d만 원이 남았어요. 의뢰소는 내일도 문을 열어요.") % (Game.money - Game.goal())) if ok else ("%d만 원이 모자랐어요. 건물주가 열쇠를 가져갔어요." % (Game.goal() - Game.money)), 22, INK)
		var names := Game.history.keys()
		var cols := 8   # 42명 = 6줄까지 들어감
		for i in mini(names.size(), int(since() / 40.0)):   # 장면 모음: 차르륵 (망한 장면은 어둡게)
			var x := 80 + i % cols * 141
			var y := 510 - i / cols * 85
			var good: bool = Game.history[names[i]] >= 2
			box([x - 2, y - 2, x + 130, y + 76], CYAN if good else DIM)
			if picture(names[i]) != "":
				m.draw_texture_rect(DB.tex(picture(names[i])), _rect([x, y, x + 128, y + 74]), false, Color.WHITE if good else Color(0.45, 0.45, 0.5))
		text(80, 30, "단골 %d명  ·  고장 도감 %d/%d  ·  업적 %d/%d     화면을 눌러 타이틀로" % [happy(), Game.faults_known(), PCBuild.FAULTS.size(), Game.achv.size(), Game.ACHV.size()], 22, QUIET)



class Slot extends Mode:
	## 그래픽카드 장착 (조립 화면 위 확대 팝업): 손에 든 카드가 좌우로 조금씩 흔들림. 손가락으로 끌어 내려 PCIe 슬롯 줄에 맞추면 딸깍.
	## 줄이 어긋나면 탁 튕겨 다시 · 너무 빨리 쾅 내리면 슬롯 핀이 휨(PCBuild.pin_bent → 그래픽 -10%)
	const SLOT_X := 640.0
	const SLOT_Y := 200.0       # 슬롯 윗면
	const HALF := 180.0         # 카드 반폭
	const TOL := 16.0           # 줄 허용 오차(px)
	const SPEED := 1100.0       # 이보다 빨리 꽂으면 핀이 휨 (px/s)
	const WOBBLE := 26.0        # 1일차 손 흔들림 폭. 날마다 +5 (최대 50): 매번 하니까 날이 갈수록 조금씩 어렵게
	var cx := SLOT_X
	var cy := 520.0             # 카드 아래(금색 단자) 높이
	var grab := Vector2.ZERO    # 잡은 곳 - 카드
	var pressing := false
	var last := [0, 0.0]        # [시각, cy] (속도 계산)
	var speed := 0.0
	var done_t := 0             # 끝난 시각 (0 = 아직)
	var bounce_t := 0
	var msg := ""

	func _init() -> void:
		overlay = true

	func enter() -> void:
		cy = 520.0
		pressing = false
		done_t = 0
		bounce_t = 0
		msg = ""
		speed = 0.0

	func wob() -> float:   # 손 흔들림: 느린 사인 두 개를 겹쳐 박자를 못 외우게
		var t := Time.get_ticks_msec() / 1000.0
		return minf(50.0, WOBBLE + 5.0 * (Game.day - 1)) * (0.65 * sin(t * 2.1) + 0.35 * sin(t * 5.3 + 1.0))

	func down(x: float, y: float, _right: bool) -> void:
		if done_t > 0:
			if Time.get_ticks_msec() - done_t > 500:
				m.pop()
			return
		pressing = true
		grab = Vector2(x - cx, y - cy)
		last = [Time.get_ticks_msec(), cy]

	func up(_x: float, _y: float) -> void:
		pressing = false

	func finish(bent: bool) -> void:
		done_t = Time.get_ticks_msec()
		pressing = false
		var b = m.modes["build"]
		b.seat.erase("GPU")
		b.press["GPU"] = done_t
		Game.pc.pin_bent = Game.pc.pin_bent or bent
		msg = "콱! 너무 세게 눌러서 슬롯 핀이 휘었어요 (그래픽 -10%)" if bent else "딸깍! 슬롯에 딱 맞게 들어갔어요"
		b.toast = msg
		sfx("error" if bent else "latch")
		m.shake(8.0 if bent else 6.0)

	func step() -> void:
		if done_t > 0 or not pressing:
			if done_t == 0 and not pressing and cy < 520.0 and Time.get_ticks_msec() - bounce_t > 300:
				cy = minf(520.0, cy + 6.0)   # 손을 떼면 카드가 살짝 들림
			cx = SLOT_X + wob() * 0.6 if done_t == 0 else cx
			return
		var now := Time.get_ticks_msec()
		cx = m.mouse.x - grab.x + wob()
		var ny := clampf(m.mouse.y - grab.y, SLOT_Y, 560.0)
		if now > int(last[0]):
			speed = maxf(0.0, (float(last[1]) - ny) / ((now - int(last[0])) / 1000.0))   # 내려가는 속도
		last = [now, ny]
		cy = ny
		if cy <= SLOT_Y + 2.0:
			if absf(cx - SLOT_X) > TOL:   # 줄이 어긋남 → 탁 튕김
				msg = "탁! 줄이 %s쪽으로 어긋났어요. 다시" % ("오른" if cx > SLOT_X else "왼")
				sfx("error")
				m.shake(3.0)
				cy = 330.0
				pressing = false
				bounce_t = now
			else:
				finish(speed > SPEED)

	func draw() -> void:
		step()
		dim()
		panel([300, 36, 980, 680], true)   # 아래 알림 줄이 틀에 붙지 않게 여유
		text(330, 640, "그래픽카드 장착", 33, PINK)
		text(330, 600, "카드를 잡고 내려서 금색 줄을 슬롯에 맞추세요. 천천히!", 22, INK)
		box([SLOT_X - HALF - 10, SLOT_Y - 26, SLOT_X + HALF + 10, SLOT_Y], Color8(30, 30, 36))   # PCIe 슬롯
		box([SLOT_X - HALF, SLOT_Y - 8, SLOT_X + HALF, SLOT_Y - 2], Color8(200, 170, 60))
		for yy in range(int(SLOT_Y) + 10, 560, 22):   # 가운데 맞춤 점선
			box([SLOT_X - 1, yy, SLOT_X + 1, yy + 10], Color(1, 1, 1, 0.25))
		var ok := absf(cx - SLOT_X) <= TOL
		put("zoom_gpu", [cx - HALF, cy + 14, cx + HALF, cy + 150])   # 손에 든 그래픽카드
		box([cx - HALF + 30, cy, cx + HALF - 30, cy + 14], Color8(230, 190, 70) if not ok else GREEN)   # 금색 단자
		box([cx - 1, cy + 14, cx + 1, cy + 150], Color(1, 1, 1, 0.4))
		var sp := clampf(speed / SPEED, 0.0, 1.2) if pressing else 0.0
		text(330, 120, clip("누르는 속도", 160), 22, QUIET)
		box([500, 108, 940, 128], DARK)
		box([500, 108, 500 + 440 * minf(sp, 1.0), 128], GREEN if sp < 0.7 else GOLD if sp < 1.0 else PINK)
		if msg != "":
			text_c([300, 70, 980, 104], msg, 22, GREEN if msg.begins_with("딸깍") else PINK)
		if done_t > 0:
			text_c([300, 150, 980, 180], "눌러서 닫기", 22, QUIET)



class Orient extends Mode:
	## CPU 방향 맞추기 (조립 화면 위 확대 팝업): CPU를 눌러 90°씩 돌려서, 모서리 금색 삼각형을 소켓의 삼각형 표시에 맞춘 뒤 내려놓기.
	## 틀린 방향이면 안 들어가고 튕겨 나옴 → 돌려서 다시
	const CPU := [490, 230, 790, 530]
	const BTN_DROP := [520, 90, 760, 146]
	var rot := 0          # CPU 삼각형 모서리 0~3 (0 왼아래 · 1 왼위 · 2 오른위 · 3 오른아래)
	var mark := 0         # 소켓 표시 모서리
	var done_t := 0
	var msg := ""

	func _init() -> void:
		overlay = true

	func enter() -> void:
		mark = randi() % 4
		rot = (mark + 1 + randi() % 3) % 4   # 처음엔 늘 틀린 방향
		done_t = 0
		msg = ""

	func corner(r: Array, i: int, inset: float) -> Vector2:
		return Vector2(r[0] + inset if i < 2 else r[2] - inset, r[1] + inset if i in [0, 3] else r[3] - inset)

	func down(x: float, y: float, _right: bool) -> void:
		if done_t > 0:
			if Time.get_ticks_msec() - done_t > 500:
				m.pop()
			return
		if inside(x, y, CPU):
			rot = (rot + 1) % 4
			sfx("click")
		elif inside(x, y, BTN_DROP):
			if rot != mark:
				msg = "탁! 방향이 안 맞아 튕겨 나왔어요 → 돌려서 다시"
				sfx("error")
				m.shake(4.0)
				return
			done_t = Time.get_ticks_msec()
			msg = "쏙, 딱 맞게 앉았어요"
			m.modes["build"].toast = msg
			sfx("place")
			m.shake(3.0)

	func draw() -> void:
		var bp = m.modes["build"]
		zoom_under(bp.center(bp.cpu_rect()), 300.0 / (bp.cpu_rect()[2] - bp.cpu_rect()[0]), Vector2(640, 380))
		text(390, 640, "CPU 올리기", 33, PINK)
		text(390, 600, "눌러 돌려서 금색 ▲를 소켓의 흰 ▲에 맞추기", 22, INK)
		var sock := grow(CPU, 26)
		put("zoom_socket", grow(sock, 40))   # 소켓 (위에서 본 그림, 핀 칸이 CPU 자리와 맞게 크게)
		var sm := corner(sock, mark, 6)
		var sx := 1.0 if mark < 2 else -1.0
		var sy := 1.0 if mark in [0, 3] else -1.0
		poly([sm, sm + Vector2(22 * sx, 0), sm + Vector2(0, 22 * sy)], Color.WHITE)   # 소켓 삼각형 표시
		if done_t == 0 or rot == mark:
			put("zoom_cpu", CPU)
			var c := corner(CPU, rot, 10)
			var cx := 1.0 if rot < 2 else -1.0
			var cy := 1.0 if rot in [0, 3] else -1.0
			poly([c, c + Vector2(26 * cx, 0), c + Vector2(0, 26 * cy)], GOLD)   # CPU 금색 삼각형
		else:
			put("zoom_cpu", CPU, Color(1, 1, 1, 0.6))
		if done_t == 0:
			button(BTN_DROP, "내려놓기", PINK)
			if msg != "":
				text_c([360, 160, 920, 200], msg, 22, PINK)
		else:
			text_c([360, 90, 920, 150], msg, 22, GREEN if rot == mark else PINK)
			text_c([360, 160, 920, 200], "눌러서 닫기", 22, QUIET)


class FanPlug extends Mode:
	## 케이스 팬 4핀 선 꽂기 (확대 팝업): 플러그를 눌러 180° 뒤집어 홈을 단자 턱에 맞추고, 위로 밀어 넣기.
	## 틀리면 턱에 걸려 튕겨 나옴
	const HEADER := [568, 374, 712, 446]   # 보드의 진짜 SYS_FAN 단자 자리 (6배 확대와 맞춤)   # 보드 단자 (핀 4개 + 한쪽 턱)
	const PLUG := [570, 170, 710, 236]
	var k := "FAN0"
	var j := 0
	var tab := 0          # 단자 턱 쪽 0 왼 · 1 오른
	var notch := 0        # 플러그 홈 쪽
	var grab := Vector2.ZERO
	var holding := false
	var done_t := 0
	var msg := ""

	func _init() -> void:
		overlay = true

	func enter() -> void:
		tab = randi() % 2
		notch = 1 - tab   # 처음엔 늘 반대
		holding = false
		done_t = 0
		msg = ""

	func down(x: float, y: float, _right: bool) -> void:
		if done_t > 0:
			if Time.get_ticks_msec() - done_t > 400:
				m.pop()
			return
		if inside(x, y, grow(PLUG, 10)):
			grab = Vector2(x, y)
			holding = true

	func up(x: float, y: float) -> void:
		if not holding:
			return
		holding = false
		if Vector2(x, y).distance_to(grab) < 14:   # 톡 = 뒤집기
			notch = 1 - notch
			msg = ""
			sfx("click")
		elif y > HEADER[1] - 60:   # 위로 밀어 올림
			if notch != tab:
				msg = "턱! 홈이 안 맞아 튕겨 나왔어요 → 눌러 뒤집기"
				sfx("error")
				m.shake(3.0)
				return
			Game.pc.fan_wired[k] = j
			done_t = Time.get_ticks_msec()
			msg = "딸깍! %s 팬 선을 SYS_FAN%d에" % [PCBuild.FAN_SLOTS[int(k.right(1))], j + 1]
			m.modes["build"].toast = "%s 팬이 돌아요 · 앞은 안으로, 위·뒤는 밖으로 (팬 눌러 뒤집기)" % PCBuild.FAN_SLOTS[int(k.right(1))]   # 화살표가 뜨는 때에 바람 규칙만 (맞는지는 플레이어가 판단)
			sfx("plug")
			m.shake(2.0)

	func plug_rect() -> Array:
		if done_t > 0 and notch == tab:
			return [HEADER[0] + 10, HEADER[1] - 6, HEADER[2] - 10, HEADER[3] + 30]
		if holding:
			var d := m.mouse - grab
			return [PLUG[0] + d.x, PLUG[1] + d.y, PLUG[2] + d.x, PLUG[3] + d.y]
		return PLUG

	func draw() -> void:
		var bp = m.modes["build"]
		zoom_under(bp.center(bp.sys_header(j)), 6.0, Vector2(640, 410), Vector2(130, 60))   # 보드의 그 SYS_FAN 단자로 다가감
		text(390, 640, "팬 선 꽂기 (SYS_FAN%d)" % (j + 1), 33, PINK)
		text(390, 600, "눌러 뒤집어 홈을 턱에 맞추고, 위로 밀어 넣기", 22, INK)

		var pcb := [500, 330, 860, 520]   # 보드 기판 조각
		box(pcb, Color8(24, 66, 46))
		for i in 6:   # 기판 배선
			polyline([Vector2(510 + i * 44, 330), Vector2(510 + i * 44, 360), Vector2(530 + i * 44, 372)], Color8(36, 92, 64), 2)
		text(HEADER[2] + 24, HEADER[1] + 30, "SYS_FAN%d" % (j + 1), 18, Color8(235, 240, 235))
		box([HEADER[0], HEADER[1], HEADER[2], HEADER[1] + 22], Color8(18, 18, 22))   # 검은 받침
		var tx: float = HEADER[0] - 12 if tab == 0 else HEADER[2] - 2
		box([tx, HEADER[1], tx + 14, HEADER[3] - 6], Color8(236, 236, 230))   # 하얀 가이드 턱
		outline([tx, HEADER[1], tx + 14, HEADER[3] - 6], Color8(150, 150, 140), 1)
		for i in 4:   # 금색 핀
			var px: float = HEADER[0] + 26 + i * 30
			box([px, HEADER[1] + 4, px + 10, HEADER[3] + 14], Color8(196, 160, 70))
			box([px + 2, HEADER[1] + 4, px + 4, HEADER[3] + 14], Color8(250, 226, 140))
		var p := plug_rect()
		var cols := [Color8(20, 20, 24), Color8(200, 40, 40), Color8(230, 200, 40), Color8(50, 110, 220)]   # GND 12V 센서 PWM
		if notch == 1:
			cols.reverse()
		for i in 4:   # 선 4가닥: 플러그 아래로 처져 화면 밖으로
			var a := Vector2(p[0] + 26 + i * 30, p[1])
			var pts := PackedVector2Array()
			for t in 17:
				pts.append(a.bezier_interpolate(a + Vector2(0, -60), Vector2(600 + i * 10, -20), Vector2(560 + i * 12, -60), t / 16.0))
			polyline(pts, Color8(8, 8, 10), 7)
			polyline(pts, cols[i], 5)
		box(p, Color8(26, 26, 30))   # 검은 4핀 하우징
		outline(p, Color8(140, 140, 150), 2)
		box([p[0] + 4, p[3] - 10, p[2] - 4, p[3] - 4], Color8(52, 52, 60))   # 윗면 하이라이트
		for i in 4:   # 핀 구멍
			box([p[0] + 24 + i * 30, p[3] - 18, p[0] + 38 + i * 30, p[3] - 12], Color8(6, 6, 8))
		var nx: float = p[0] if notch == 0 else p[2] - 16
		box([nx, p[1] + 8, nx + 16, p[3] - 8], Color8(70, 70, 78))   # 홈 (턱이 들어갈 자리)
		outline([nx, p[1] + 8, nx + 16, p[3] - 8], Color8(110, 110, 120), 1)
		if done_t == 0:
			if msg != "":
				text_c([300, 292, 980, 324], msg, 22, PINK)
		else:
			text_c([300, 292, 980, 324], msg, 22, GREEN)
			text_c([360, 100, 920, 140], "눌러서 닫기", 22, QUIET)


class Vesa extends Mode:
	## 모니터 뒷면 확대 (모니터 암 달기): 받침대 나사 4개를 시계 반대로 빙글빙글 풀면 받침대가 빠지고,
	## 암 판을 대고 나사 4개를 시계 방향으로 조이기. 덜 조이고 닫으면 책상에서 모니터가 기울어짐
	const BACK := [400, 150, 880, 570]   # 모니터 뒷면
	const MID := Vector2(640, 360)
	const TURNS := 3.0   # 나사 하나 = 세 바퀴
	const BTN_CLOSE := [520, 26, 760, 78]
	var arm: Dictionary = {}
	var stand := [1.0, 1.0, 1.0, 1.0]   # 받침대 나사 (1 = 박힘)
	var active := -1
	var last := 0.0

	func _init() -> void:
		overlay = true

	func enter() -> void:
		stand = [0.0, 0.0, 0.0, 0.0] if arm.has("vesa") else [1.0, 1.0, 1.0, 1.0]   # 다시 열면 바로 암 나사
		active = -1

	func hole(i: int) -> Vector2:   # VESA 100 구멍 네 개
		return MID + Vector2(-90 if i in [0, 1] else 90, -90 if i in [0, 3] else 90)

	func stand_on() -> bool:
		return not arm.has("vesa")

	## 나사 i를 d 라디안 돌림 (게임 좌표 y-up: 시계 방향 = 음수)
	func spin(i: int, d: float) -> void:
		var k := -d / (TAU * TURNS)
		if stand_on():   # 받침대 나사: 시계 반대(풀기)만 먹힘
			stand[i] = clampf(stand[i] + k, 0.0, 1.0)
			if stand.all(func(v): return v <= 0.0):
				arm["vesa"] = [0.0, 0.0, 0.0, 0.0]
				sfx("place")
				m.shake(3.0)
		else:
			var was: float = arm["vesa"][i]
			arm["vesa"][i] = clampf(was + k, 0.0, 1.0)
			if was < 1.0 and arm["vesa"][i] >= 1.0:
				sfx("latch")

	func down(x: float, y: float, _right: bool) -> void:
		if not stand_on() and inside(x, y, BTN_CLOSE):
			var n := Rules.vesa_loose(arm)
			m.modes["desk"].toast = "모니터 암 단단히 고정!" if n == 0 else "나사 %d개 덜 조임 → 모니터가 기울어요" % n
			m.pop()
			return
		for i in 4:
			if Vector2(x, y).distance_to(hole(i)) < 70:
				active = i
				last = (Vector2(x, y) - hole(i)).angle()
				return

	func up(_x: float, _y: float) -> void:
		active = -1

	func draw() -> void:
		if active >= 0:   # 손가락이 나사 둘레를 돈 만큼 나사가 돎
			var a := (m.mouse - hole(active)).angle()
			spin(active, wrapf(a - last, -PI, PI))
			last = a
		dim()
		text(390, 150, "모니터 뒷면 (VESA)", 33, PINK)
		text(390, 108, "받침대 나사를 시계 반대로 빙글빙글 풀기" if stand_on() else "암 판 나사를 시계 방향으로 빙글빙글 조이기", 22, INK)
		var host = arm.get("host")
		if host != null:   # 실제 그 모니터를 뒤로 돌린 모습: 화면 부분만, 좌우 반전 + 어둡게
			var t := DB.tex(DB.skin(m.modes["desk"].art(host)))
			var f: Array = m.modes["desk"].SCREEN.get(host["id"], [0, 0, 1, 1, 1, 1])
			var k: float = (f[3] + 8.0) / f[5]
			var w := 600.0
			var h := w * t.get_height() * k / t.get_width()
			var r := [MID.x - w / 2, MID.y - h / 2, MID.x + w / 2, MID.y + h / 2]
			m.draw_set_transform(Vector2(2 * MID.x, 0), 0, Vector2(-1, 1))
			m.draw_texture_rect_region(t, _rect(r), Rect2(0, 0, t.get_width(), t.get_height() * k), Color(0.3, 0.29, 0.36))
			m.draw_set_transform(Vector2.ZERO)
			box(grow(r, -14), Color8(44, 42, 54))   # 뒷면은 화면 대신 무광 플라스틱
			for q in 6:   # 통풍구
				box([r[0] + 40, r[3] - 40 - q * 12, r[0] + 140, r[3] - 34 - q * 12], Color8(30, 28, 38))
				box([r[2] - 140, r[3] - 40 - q * 12, r[2] - 40, r[3] - 34 - q * 12], Color8(30, 28, 38))
		else:
			box(BACK, Color8(40, 38, 52))
		var plate := [MID.x - 120, MID.y - 120, MID.x + 120, MID.y + 120]
		if stand_on():
			box(plate, Color8(120, 120, 134))                              # 받침대 목
			box([MID.x - 40, 196, MID.x + 40, plate[1]], Color8(120, 120, 134))   # 받침대 목 (모니터 아래로)
		else:
			box(plate, Color8(70, 66, 96))                                 # 암 판
			box([MID.x - 16, plate[3], MID.x + 16, BACK[3]], Color8(70, 66, 96))
		for i in 4:
			var h := hole(i)
			var v: float = stand[i] if stand_on() else arm["vesa"][i]
			circle(h.x, h.y, 22, Color8(20, 20, 26))                       # 구멍
			if v > 0.0:
				circle(h.x, h.y, 10 + 12 * v, Color8(200, 200, 214))       # 나사 머리 (박힐수록 크게)
				var f: float = v * TURNS * TAU
				line(h + Vector2.from_angle(-f) * 12, h - Vector2.from_angle(-f) * 12, Color8(60, 60, 70), 4)   # 십자 홈이 돎
			if v > 0.0:
				m.draw_arc(Vector2(h.x, H - h.y), 34, -PI / 2, -PI / 2 + v * TAU, 48, GREEN if v >= 1.0 and not stand_on() else GOLD, 5)   # 박힌 정도
		if not stand_on():
			var n := Rules.vesa_loose(arm)
			button(BTN_CLOSE, "다 됐어요" if n == 0 else "닫기 (%d개 덜 조임)" % n, GREEN if n == 0 else PINK)


class FPanel extends Mode:
	## 케이스 앞면 가는 선 4개(POWER SW · RESET · HDD LED · POWER LED)를 보드 F_PANEL 핀 자리에 끌어 꽂기.
	## 틀려도 꽂힘 → 전원 안 켜짐 · LED 안 들어옴으로 나타남. LED 선은 눌러서 +/- 뒤집기
	const SLOTS := [[430, 450, 530, 486], [580, 450, 680, 486], [430, 394, 530, 430], [580, 394, 680, 430]]   # 핀 두 개씩 (간격 50)
	const SILK := ["PLED", "PWR SW", "HDD", "RESET"]   # 보드에 인쇄된 흰 글씨
	const PCB := [400, 350, 740, 545]
	const WIRE_COL := {"PWR_SW": [Color8(235, 235, 235), Color8(30, 30, 34)], "RESET": [Color8(70, 130, 230), Color8(30, 30, 34)],
		"HDD_LED": [Color8(220, 60, 60), Color8(235, 235, 235)], "PLED": [Color8(60, 190, 90), Color8(235, 235, 235)]}   # 실제 케이스 버튼선 피복 색 (+ 쪽이 색선)
	const LABEL := {"PWR_SW": "POWER SW", "RESET": "RESET SW", "HDD_LED": "H.D.D LED", "PLED": "POWER LED"}
	const BTN_DONE := [920, 84, 1160, 136]   # 늘어진 선 끝(왼쪽)과 안 겹치게 오른쪽
	var flip := {}        # 아직 안 꽂은 LED 선의 +/- 방향
	var grab := ""
	var g0 := Vector2.ZERO
	var p0 := Vector2.ZERO

	func _init() -> void:
		overlay = true

	func enter() -> void:
		Game.pc.fp_hand = true
		for w in ["HDD_LED", "PLED"]:
			flip[w] = Game.pc.fpanel[w][1] if Game.pc.fpanel.has(w) else randf() < 0.5
		grab = ""

	func home(i: int) -> Array:   # 아래에 늘어진 선 끝
		return [352 + i * 150, 180, 472 + i * 150, 222]

	func wire_rect(w: String) -> Array:
		if grab == w:
			var d := m.mouse - g0
			var h := home(PCBuild.FP_WIRES.find(w))
			return [h[0] + d.x, h[1] + d.y, h[2] + d.x, h[3] + d.y]
		if Game.pc.fpanel.has(w):
			return grow(SLOTS[Game.pc.fpanel[w][0]], -4)
		return home(PCBuild.FP_WIRES.find(w))

	func down(x: float, y: float, _right: bool) -> void:
		if inside(x, y, BTN_DONE):
			var pc := Game.pc
			m.modes["build"].toast = "전원 버튼선 꽂음 · 전원을 눌러 확인" if not pc.fpanel.is_empty() else "버튼선을 하나도 안 꽂았어요"
			if pc.fpanel.is_empty():
				pc.cables.erase("front")
			m.pop()
			return
		for w in PCBuild.FP_WIRES:
			if inside(x, y, grow(wire_rect(w), 4)):
				if Game.pc.fpanel.has(w):   # 꽂힌 선을 뽑아 다시 잡기
					flip[w] = Game.pc.fpanel[w][1]
					Game.pc.fpanel.erase(w)
				grab = w
				p0 = Vector2(x, y)
				var hc := center(home(PCBuild.FP_WIRES.find(w)))
				g0 = p0 if inside(x, y, home(PCBuild.FP_WIRES.find(w))) else hc   # 집은 곳이 손가락을 따라옴
				return

	func up(x: float, y: float) -> void:
		if grab == "":
			return
		var w := grab
		grab = ""
		if Vector2(x, y).distance_to(p0) < 10 and w in flip:   # 톡 = LED +/- 뒤집기
			flip[w] = not flip[w]
			sfx("click")
			return
		for i in 4:
			if inside(x, y, grow(SLOTS[i], 6)):
				for o in Game.pc.fpanel.keys():   # 이미 있던 선은 빠짐
					if Game.pc.fpanel[o][0] == i:
						Game.pc.fpanel.erase(o)
				Game.pc.fpanel[w] = [i, flip.get(w, false)]
				sfx("plug")
				return

	func housing(w: String) -> Array:   # 2핀 커넥터 몸통 (꽂히면 두 핀 위에)
		var r := wire_rect(w)
		var c := center(r)
		return [c.x - 70, c.y - 21, c.x + 70, c.y + 21]   # 폭 140: 'POWER LED'가 들어가게 (옆 자리와 150 간격)

	func draw() -> void:
		var bp = m.modes["build"]
		zoom_under(bp.center(bp.socket_rect("front")), 6.0, Vector2(570, 455), Vector2(170, 90))   # 보드 오른쪽 아래 F_PANEL 핀으로 다가감
		text(390, 640, "전원 버튼선 (F_PANEL)", 33, PINK)
		text(390, 600, "가는 선을 핀 이름에 맞춰 끌기 · LED는 눌러 +/- 뒤집기", 22, INK)
		box(PCB, Color8(20, 58, 42))   # 보드 기판
		for k in 5:   # 기판 배선 무늬
			line(Vector2(PCB[0], PCB[1] + 20 + k * 36), Vector2(PCB[0] + 30, PCB[1] + 34 + k * 36), Color8(30, 80, 58), 3)
		box([418, 384, 742, 494], Color8(14, 14, 18))   # 핀 받침
		var silk := Color8(225, 230, 225)
		for col in 5:   # 2x5 핀: 위 줄 10번 자리는 비어 있음(방향 표시), 아래 9번은 +5V
			for row in 2:
				var x: float = [455.0, 505.0, 605.0, 655.0, 715.0][col]
				var y := 468.0 if row == 0 else 412.0
				if col == 4 and row == 0:
					circle(x, y, 4, Color8(40, 40, 46))
					continue
				box([x - 8, y - 8, x + 8, y + 8], Color8(40, 36, 20))
				box([x - 5, y - 5, x + 5, y + 5], Color8(220, 190, 90))
		for i in 4:   # 인쇄 글씨: 위 줄은 핀 위, 아래 줄은 핀 아래
			var r: Array = SLOTS[i]
			var ty: float = r[3] + 26 if i < 2 else r[1] - 24   # 아래 줄 글씨는 꽂힌 커넥터에 안 가리게
			text(r[0] + 6, ty, SILK[i], 18, silk)
			if i in [0, 2]:
				text(r[0] + 70, ty, "+  -", 18, silk)
		for w in PCBuild.FP_WIRES:   # 선 먼저 (커넥터 뒤로)
			var hb := housing(w)
			var cols: Array = WIRE_COL[w]
			var f: bool = (Game.pc.fpanel[w][1] if Game.pc.fpanel.has(w) else flip[w]) if w in flip else false
			for k in 2:
				var a := Vector2(hb[0] + 45 + k * 50, hb[1])
				var col: Color = cols[k if not f else 1 - k]
				var pts := []
				for t in 17:
					pts.append(a.bezier_interpolate(a + Vector2(0, -70), Vector2(980, 150 + k * 6), Vector2(1290, 150 + k * 6), t / 16.0))
				polyline(pts, Color8(10, 10, 12), 5)
				polyline(pts, col, 3)
		for w in PCBuild.FP_WIRES:
			var hb := housing(w)
			box(hb, Color8(16, 16, 20))
			outline(hb, Color8(70, 70, 80), 2)
			for k in 2:
				box([hb[0] + 41 + k * 50, hb[3] - 10, hb[0] + 49 + k * 50, hb[3] - 4], Color8(120, 120, 130))   # 핀 구멍 (핀 간격 50)
			text_c([hb[0], hb[1] + 2, hb[2], hb[3] - 10], clip(LABEL[w], hb[2] - hb[0] - 10), 15, Color8(230, 230, 236))
			if w in flip:   # ▲ = + 쪽 표시
				var f: bool = Game.pc.fpanel[w][1] if Game.pc.fpanel.has(w) else flip[w]
				var tx: float = hb[2] - 14 if f else hb[0] + 6
				poly([Vector2(tx, hb[3] - 14), Vector2(tx + 8, hb[3] - 14), Vector2(tx + 4, hb[3] - 6)], Color8(240, 240, 240))
		var n: int = Game.pc.fpanel.size()
		button(BTN_DONE, "다 됐어요 (%d/4)" % n, GREEN if n == 4 else CYAN)


class Handover extends Mode:
	## 납품: 손님이 다시 가게에 옴 → 다 만든 PC를 끌어 카운터에 올림 → (카운터에서 켜서 써 보기 = Trial)
	const START := [820, 196, 930, 346]   # 카운터 상판 앞쪽에 올려 둔 PC (손님 쪽으로 밀어 줌)
	var t0 := 0
	var dragging := false
	var placed := false

	func enter() -> void:
		t0 = Time.get_ticks_msec()
		dragging = false
		placed = false
		sfx("door")

	func t() -> float:
		return (Time.get_ticks_msec() - t0) / 1000.0

	func down(x: float, y: float, _right: bool) -> void:
		if placed:
			m.go("trial")
		elif inside(x, y, grow(START, 20)):
			dragging = true

	func up(x: float, y: float) -> void:
		if not dragging:
			return
		dragging = false
		if inside(x, y, grow(ON_COUNTER, 80)):
			hand()

	func hand() -> void:   # 카운터에 탁
		placed = true
		t0 = Time.get_ticks_msec()
		sfx("place")
		m.shake(4.0)

	func draw() -> void:
		var req := Game.request()
		var k := clampf(t() / 0.7, 0.0, 1.0) if not placed else 1.0
		draw_shop()
		draw_guest("face_%s_%s" % [req["face"], "happy" if placed else "neutral"], STAND_X, -24.0 * (1.0 - k), k, k >= 1.0 and is_talking(DB.say(req, "ask"), t0 + 700))
		draw_counter()
		if placed:
			draw_shadow(ON_COUNTER)
			draw_tower(ON_COUNTER, true, Game.computer().parts.get("CASE", ""))
			draw_light()
			text(40, 680, "%s 님이 찾으러 왔어요" % req["customer"], 22, CYAN)
			talk(req["customer"], [DB.say(req, "put")], "누르면 켜 보기 ▶")
			return
		if dragging:
			var p := m.mouse
			outline(grow(ON_COUNTER, 10), CYAN, 3)
			draw_tower([p.x - 55, p.y - 75, p.x + 55, p.y + 75], false, Game.computer().parts.get("CASE", ""))
		else:
			draw_tower(START, false, Game.computer().parts.get("CASE", ""))
		draw_light()
		text(40, 680, "%s 님이 찾으러 왔어요" % req["customer"], 22, CYAN)
		if k >= 1.0:
			talk(req["customer"], [DB.say(req, "ask")], "오른쪽 PC를 끌어 카운터에 ▶", BUBBLE_L)
