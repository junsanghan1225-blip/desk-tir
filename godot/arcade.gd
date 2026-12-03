extends Mode
## 내 PC 속 미니게임 (내 책상에서 켠 모니터를 누르면 뜨는 확대 팝업).
## 바탕화면 아이콘 → 게임. 게임은 내 PC의 실제 FPS로만 화면이 갱신됨 (사양이 낮으면 뚝뚝 끊김).
## 게임 추가: GAMES에 한 줄 + <id>_start · _tap · _step · _draw · _icon 함수 (call로 부름).

const SCR := [150, 70, 1130, 610]    # 모니터 화면
const BTN_X := [1050, 616, 1130, 656]   # 화면 위 닫기(전원 끄듯 바탕화면 · 팝업 닫기)
const GAMES := [["brick", "벽돌깨기", Color8(46, 230, 214)], ["snake", "뱀 게임", Color8(120, 255, 170)], ["shoot", "우주 슈팅", Color8(255, 77, 141)]]
const MAX_FPS := 60.0                 # 모니터 주사율 한계

var app := ""      # "" = 바탕화면
var fps := 60.0
var acc := 0.0
var last := 0
var toast := ""


func _init() -> void:
	overlay = true


static func pc_fps(pc: PCBuild) -> float:
	var r := Bench.run(Bench.parts_of(pc), {"kind": "game", "genre": "fps", "res": "1080p", "fps": 60})
	return clampf(r.get("value", 0.0), 8.0, MAX_FPS)


func enter() -> void:
	app = ""
	fps = pc_fps(Game.pc)
	toast = ""


func icon_rect(i: int) -> Array:
	return [SCR[0] + 30 + i * 140, SCR[3] - 150, SCR[0] + 130 + i * 140, SCR[3] - 50]


func down(x: float, y: float, _right: bool) -> void:
	if inside(x, y, BTN_X):
		sfx("click")
		if app == "":
			m.pop()
		else:
			app = ""
		return
	if app == "":
		for i in GAMES.size():
			if inside(x, y, icon_rect(i)):
				sfx("click")
				app = GAMES[i][0]
				call(app + "_start")
				last = Time.get_ticks_msec()
				acc = 0.0
				return
		return
	call(app + "_tap", x, y)


func up(x: float, y: float) -> void:
	if app == "snake":
		snake_up(x, y)


## 실제 시간은 흐르지만 게임은 1/fps 초마다 한 번씩만 진행 → 저사양은 공 · 받침대가 끊겨 보이고 반응이 늦음
func tick() -> void:
	var now := Time.get_ticks_msec()
	acc = minf(acc + (now - last) / 1000.0, 0.25)
	last = now
	var step := 1.0 / fps
	while acc >= step:
		acc -= step
		call(app + "_step", step)


func draw() -> void:
	dim()
	box(grow(SCR, 18), Color8(20, 18, 30))   # 모니터 베젤
	outline(grow(SCR, 18), Color8(60, 54, 90), 3)
	box(SCR, Color8(10, 8, 22))
	button(BTN_X, "×" if app == "" else "◀", PINK)
	if app == "":
		draw_desktop()
	else:
		tick()
		call(app + "_draw")
	text(SCR[0], SCR[1] - 11, "내 PC · %dfps" % roundi(fps), 22, GOLD if fps >= MAX_FPS else PINK)


func draw_desktop() -> void:
	m.draw_texture_rect(DB.tex("title_bg"), _rect(SCR), false, Color(1, 1, 1, 0.5))
	for i in GAMES.size():
		var r := icon_rect(i)
		var hot := inside(m.mouse.x, m.mouse.y, r)
		box(r, Color(GAMES[i][2], 0.35 if hot else 0.2))
		outline(r, GAMES[i][2], 2)
		call(GAMES[i][0] + "_icon", r)
		text_c([r[0] - 20, r[1] - 34, r[2] + 20, r[1] - 4], GAMES[i][1], 22, INK)
	text(SCR[0] + 30, SCR[1] + 30, "아이콘을 눌러 실행", 22, QUIET)


# ---------- 벽돌깨기 ----------
const COLS := 10
const ROWS_N := 5
const BRICK_H := 26.0
const PAD_W := 150.0
const PAD_Y := 110.0      # 받침대 윗면 높이
const BALL_R := 9.0
const SPEED := 560.0
const LIVES := 3
var bricks := []
var ball := Vector2.ZERO
var vel := Vector2.ZERO
var pad_x := 640.0
var lives := LIVES
var score := 0
var stuck := true     # 공이 받침대 위에 붙어 있음 (누르면 발사)


func brick_rect(i: int) -> Array:
	var w: float = (SCR[2] - SCR[0] - 40) / float(COLS)
	var x: float = SCR[0] + 20 + (i % COLS) * w
	var y: float = SCR[3] - 80 - (i / COLS) * (BRICK_H + 8)
	return [x + 3, y - BRICK_H, x + w - 3, y]


func brick_start() -> void:
	bricks = []
	for i in COLS * ROWS_N:
		bricks.append(true)
	lives = LIVES
	score = 0
	stuck = true
	pad_x = (SCR[0] + SCR[2]) / 2.0


func brick_icon(r: Array) -> void:   # 벽돌 세 줄 + 공 + 받침대
	for k in 3:
		box([r[0] + 18 + k * 22, r[1] + 58, r[0] + 38 + k * 22, r[1] + 70], [CYAN, PINK, GOLD][k])
	circle(r[0] + 50, r[1] + 36, 6, INK)
	box([r[0] + 30, r[1] + 16, r[0] + 70, r[1] + 22], INK)


func brick_tap(_x: float, _y: float) -> void:
	if lives <= 0 or not bricks.has(true):
		brick_start()
		return
	if stuck:
		stuck = false
		ball = Vector2(pad_x, PAD_Y + BALL_R + 1)
		vel = Vector2(0.45, 1).normalized() * SPEED
		sfx("click")


func brick_step(dt: float) -> void:
	if m.held_down or stuck:
		pad_x = clampf(m.mouse.x, SCR[0] + PAD_W / 2, SCR[2] - PAD_W / 2)
	if stuck:
		ball = Vector2(pad_x, PAD_Y + BALL_R + 1)
		return
	if lives <= 0 or not bricks.has(true):
		return
	var n := ceili(SPEED * dt / 6.0)   # 저 FPS에서도 벽돌을 뚫고 지나가지 않게 잘게 나눠 움직임
	for _k in n:
		ball += vel * dt / n
		if ball.x < SCR[0] + BALL_R or ball.x > SCR[2] - BALL_R:
			vel.x = absf(vel.x) * (1 if ball.x < SCR[0] + BALL_R else -1)
		if ball.y > SCR[3] - BALL_R:
			vel.y = -absf(vel.y)
		if vel.y < 0 and ball.y - BALL_R <= PAD_Y and ball.y > PAD_Y - 14 and absf(ball.x - pad_x) <= PAD_W / 2 + BALL_R:
			var off := clampf((ball.x - pad_x) / (PAD_W / 2), -1, 1)   # 받침대 끝에 맞을수록 옆으로 꺾임
			vel = Vector2(off * 0.85, 1).normalized() * SPEED
			sfx("pick")
		if ball.y < SCR[1]:
			lives -= 1
			stuck = true
			sfx("sad" if lives <= 0 else "error")
			return
		for i in bricks.size():
			if not bricks[i]:
				continue
			var r := brick_rect(i)
			if ball.x + BALL_R < r[0] or ball.x - BALL_R > r[2] or ball.y + BALL_R < r[1] or ball.y - BALL_R > r[3]:
				continue
			bricks[i] = false
			score += 10
			var ox := minf(ball.x + BALL_R - r[0], r[2] - (ball.x - BALL_R))
			var oy := minf(ball.y + BALL_R - r[1], r[3] - (ball.y - BALL_R))
			if ox < oy:
				vel.x = -vel.x
			else:
				vel.y = -vel.y
			sfx("snap")
			if not bricks.has(true):
				sfx("star")
				m.shake(3.0, 120)
			break


func brick_draw() -> void:
	var cols := [PINK, GOLD, GREEN, CYAN, VIOLET]
	for i in bricks.size():
		if bricks[i]:
			var r := brick_rect(i)
			box(r, cols[i / COLS])
			box([r[0], r[3] - 4, r[2], r[3]], Color(1, 1, 1, 0.3))
	box([pad_x - PAD_W / 2, PAD_Y - 14, pad_x + PAD_W / 2, PAD_Y], INK)
	circle(ball.x, ball.y, BALL_R, Color.WHITE)
	text(SCR[0] + 16, SCR[1] + 24, "점수 %d" % score, 22, INK)
	text(SCR[2] - 120, SCR[1] + 24, "공 %d" % maxi(lives, 0), 22, INK)
	var msg := ""
	if not bricks.has(true):
		msg = "클리어! 눌러서 다시"
	elif lives <= 0:
		msg = "게임 오버 · 눌러서 다시"
	elif stuck:
		msg = "끌어서 받침대 · 눌러서 발사"
	if msg != "":
		text_c([SCR[0], SCR[1] + 200, SCR[2], SCR[1] + 250], msg, 33, GOLD)


# ---------- 뱀 게임 ----------
const CELL := 30.0
const GW := 32
const GH := 16
const SNAKE_O := Vector2(SCR[0] + 10, SCR[1] + 10)   # 칸 (0,0)의 왼쪽 아래
var body: Array = []     # 머리부터 칸 좌표 (Vector2i)
var prev: Array = []     # 한 칸 전 위치 (부드럽게 미끄러지게 그릴 때)
var dir := Vector2i.RIGHT
var want := Vector2i.RIGHT   # 스와이프로 고른 방향 (다음 게임 프레임에 적용)
var food := Vector2i.ZERO
var move_t := 0.0
var alive := false
var press := Vector2.ZERO


func snake_icon(r: Array) -> void:   # 초록 뱀 + 빨간 먹이
	for k in 4:
		box([r[0] + 14 + k * 16, r[1] + 40, r[0] + 28 + k * 16, r[1] + 54], GREEN.darkened(0.1 * k))
	box([r[0] + 14, r[1] + 54, r[0] + 28, r[1] + 70], GREEN.darkened(0.4))
	circle(r[2] - 18, r[1] + 47, 6, PINK)


func snake_start() -> void:
	body = [Vector2i(8, 8), Vector2i(7, 8), Vector2i(6, 8)]
	prev = body.duplicate()
	dir = Vector2i.RIGHT
	want = dir
	score = 0
	move_t = 0.0
	alive = false   # 눌러야 출발
	snake_food()


func snake_food() -> void:
	var free := []
	for x in GW:
		for y in GH:
			if not body.has(Vector2i(x, y)):
				free.append(Vector2i(x, y))
	food = free.pick_random() if not free.is_empty() else Vector2i(-1, -1)


func snake_tap(x: float, y: float) -> void:
	press = Vector2(x, y)


func snake_up(x: float, y: float) -> void:   # 스와이프 = 방향, 그냥 누름 = 출발 · 다시
	var d := Vector2(x, y) - press
	if d.length() < 30:
		if not alive:
			if move_t < 0:
				snake_start()
			alive = true
			sfx("click")
		return
	var v := Vector2i(signi(roundi(d.x)), 0) if absf(d.x) > absf(d.y) else Vector2i(0, signi(roundi(d.y)))
	if v != -dir:   # 바로 뒤로는 못 돎
		want = v


func snake_wait() -> float:   # 길어질수록 조금씩 빨라짐
	return maxf(0.07, 0.14 - body.size() * 0.002)


func snake_step(dt: float) -> void:
	if not alive:
		return
	move_t += dt
	if move_t < snake_wait():
		return
	move_t = 0.0
	if want != -dir:
		dir = want
	var head: Vector2i = body[0] + dir
	var eat := head == food
	if head.x < 0 or head.y < 0 or head.x >= GW or head.y >= GH or body.slice(0, body.size() - (0 if eat else 1)).has(head):
		alive = false
		move_t = -1.0   # 게임 오버 표시
		sfx("sad")
		m.shake(3.0, 120)
		return
	prev = body.duplicate()
	body.push_front(head)
	if eat:
		score += 10
		prev.push_back(prev[-1])
		sfx("pick")
		snake_food()
	else:
		body.pop_back()


func cell_xy(c: Vector2) -> Vector2:
	return SNAKE_O + c * CELL


func snake_draw() -> void:
	box([SNAKE_O.x, SNAKE_O.y, SNAKE_O.x + GW * CELL, SNAKE_O.y + GH * CELL], Color8(16, 22, 30))
	outline([SNAKE_O.x, SNAKE_O.y, SNAKE_O.x + GW * CELL, SNAKE_O.y + GH * CELL], Color8(60, 80, 90), 2)
	var f := cell_xy(Vector2(food)) + Vector2(CELL, CELL) / 2
	circle(f.x, f.y, CELL * 0.35, PINK)
	var k := clampf(move_t / snake_wait(), 0, 1) if alive else 1.0   # 칸 사이를 미끄러짐 (FPS 높을수록 부드러움)
	for i in range(body.size() - 1, -1, -1):
		var p := cell_xy(Vector2(prev[mini(i, prev.size() - 1)]).lerp(Vector2(body[i]), k))
		box([p.x + 2, p.y + 2, p.x + CELL - 2, p.y + CELL - 2], GREEN.darkened(minf(0.5, i * 0.03)) if i else GREEN.lightened(0.2))
	text(SCR[0] + 16, SCR[3] - 18, "점수 %d" % score, 22, INK)
	var msg := ""
	if move_t < 0:
		msg = "게임 오버 · 눌러서 다시"
	elif not alive:
		msg = "스와이프로 방향 · 눌러서 출발"
	if msg != "":
		text_c([SCR[0], SCR[1] + 250, SCR[2], SCR[1] + 300], msg, 33, GOLD)


# ---------- 세로 슈팅 ----------
const SHIP_Y := 120.0
const SHOT_SPEED := 900.0
const FIRE := 0.18
var ship := Vector2.ZERO
var shots: Array = []      # Vector2
var foes: Array = []       # {p: Vector2, hp: int, ph: float, cool: float}
var drops: Array = []      # 적 탄 Vector2
var fire_t := 0.0
var spawn_t := 0.0
var run_t := 0.0
var hurt_t := 0.0         # 맞은 뒤 잠깐 무적 (깜빡임)
var playing := false


func shoot_icon(r: Array) -> void:   # 비행기 + 적 둘
	poly([Vector2(r[0] + 50, r[1] + 44), Vector2(r[0] + 36, r[1] + 14), Vector2(r[0] + 64, r[1] + 14)], CYAN)
	box([r[0] + 18, r[1] + 66, r[0] + 34, r[1] + 82], PINK)
	box([r[0] + 66, r[1] + 70, r[0] + 82, r[1] + 86], PINK)
	box([r[0] + 49, r[1] + 50, r[0] + 51, r[1] + 62], GOLD)


func shoot_start() -> void:
	ship = Vector2((SCR[0] + SCR[2]) / 2.0, SHIP_Y)
	shots = []
	foes = []
	drops = []
	score = 0
	lives = LIVES
	run_t = 0.0
	spawn_t = 0.0
	hurt_t = 0.0
	playing = false   # 눌러야 시작


func shoot_tap(_x: float, _y: float) -> void:
	if not playing:
		if lives <= 0:
			shoot_start()
		playing = true
		sfx("click")


func shoot_step(dt: float) -> void:
	if not playing:
		return
	run_t += dt
	hurt_t = maxf(0.0, hurt_t - dt)
	if m.held_down:   # 손가락 위쪽에 비행기 (손에 안 가리게)
		ship = Vector2(clampf(m.mouse.x, SCR[0] + 30, SCR[2] - 30), clampf(m.mouse.y + 70, SCR[1] + 40, SCR[1] + 260))
	fire_t -= dt
	if fire_t <= 0:
		fire_t = FIRE
		shots.append(ship + Vector2(0, 30))
	var gone := []
	for i in shots.size():   # 이번 프레임에 지나간 구간 전체로 맞았는지 (저 FPS에서도 뚫고 안 지나가게)
		var a: Vector2 = shots[i]
		var b := a + Vector2(0, SHOT_SPEED * dt)
		shots[i] = b
		if b.y > SCR[3] - 10:
			gone.append(a)
			continue
		for f in foes:
			if f["hp"] > 0 and absf(f["p"].x - a.x) < 24 and f["p"].y + 20 > a.y and f["p"].y - 20 < b.y:
				f["hp"] -= 1
				gone.append(a)
				if f["hp"] <= 0:
					score += 10
					sfx("snap")
				break
	shots = shots.filter(func(s): return not gone.has(s))
	spawn_t -= dt
	if spawn_t <= 0:   # 시간이 갈수록 자주 · 빨리
		spawn_t = maxf(0.35, 1.1 - run_t * 0.012)
		foes.append({"p": Vector2(randf_range(SCR[0] + 40, SCR[2] - 40), SCR[3] + 20), "hp": 2 if randf() < 0.2 else 1, "ph": randf() * TAU, "cool": randf_range(0.8, 2.5)})
	var fall := 120.0 + run_t * 2.0
	for f in foes:
		f["p"] += Vector2(cos(run_t * 2.0 + f["ph"]) * 60.0, -fall) * dt
		f["cool"] -= dt
		if f["cool"] <= 0 and f["p"].y > ship.y + 80:
			f["cool"] = randf_range(1.5, 3.0)
			drops.append(f["p"])
	foes = foes.filter(func(f): return f["hp"] > 0 and f["p"].y > SCR[1] - 20)
	for i in drops.size():
		drops[i] += Vector2(0, -300.0 * dt)
	drops = drops.filter(func(d): return d.y > SCR[1])
	if hurt_t > 0:
		return
	var hit := drops.any(func(d): return d.distance_to(ship) < 20) or foes.any(func(f): return f["p"].distance_to(ship) < 40)
	if hit:
		lives -= 1
		hurt_t = 1.2
		drops = drops.filter(func(d): return d.distance_to(ship) >= 60)
		foes = foes.filter(func(f): return f["p"].distance_to(ship) >= 60)
		m.shake(4.0, 150)
		sfx("sad" if lives <= 0 else "error")
		if lives <= 0:
			playing = false


func shoot_draw() -> void:
	for k in 40:   # 흘러가는 별
		var y: float = SCR[1] + fposmod(k * 137.0 - run_t * (40 + k % 3 * 30), SCR[3] - SCR[1])
		box([SCR[0] + fposmod(k * 251.0, SCR[2] - SCR[0]), y, SCR[0] + fposmod(k * 251.0, SCR[2] - SCR[0]) + 2, y + 2], Color(1, 1, 1, 0.25))
	for s in shots:
		box([s.x - 2, s.y - 10, s.x + 2, s.y + 6], GOLD)
	for d in drops:
		circle(d.x, d.y, 6, PINK.lightened(0.3))
	for f in foes:
		var c := VIOLET if f["hp"] > 1 else PINK
		box([f["p"].x - 20, f["p"].y - 16, f["p"].x + 20, f["p"].y + 16], c)
		box([f["p"].x - 12, f["p"].y - 4, f["p"].x - 4, f["p"].y + 4], DARK)
		box([f["p"].x + 4, f["p"].y - 4, f["p"].x + 12, f["p"].y + 4], DARK)
	if lives > 0 and int(hurt_t * 10) % 2 == 0:
		poly([ship + Vector2(0, 28), ship + Vector2(-24, -18), ship + Vector2(24, -18)], CYAN)
		box([ship.x - 6, ship.y - 26, ship.x + 6, ship.y - 18], GOLD)
	text(SCR[0] + 16, SCR[3] - 24, "점수 %d" % score, 22, INK)
	text(SCR[2] - 120, SCR[3] - 24, "목숨 %d" % maxi(lives, 0), 22, INK)
	var msg := ""
	if lives <= 0:
		msg = "게임 오버 · 눌러서 다시"
	elif not playing:
		msg = "끌어서 이동 · 눌러서 시작"
	if msg != "":
		text_c([SCR[0], SCR[1] + 250, SCR[2], SCR[1] + 300], msg, 33, GOLD)
