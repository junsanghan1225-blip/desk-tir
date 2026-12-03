extends Mode
## 내 PC 속 미니게임 (내 책상에서 켠 모니터를 누르면 뜨는 확대 팝업).
## 바탕화면 아이콘 → 게임. 게임은 내 PC의 실제 FPS로만 화면이 갱신됨 (사양이 낮으면 뚝뚝 끊김).
## 게임 추가: GAMES에 아이콘 하나 + 해당 play 함수.

const SCR := [150, 70, 1130, 610]    # 모니터 화면
const BTN_X := [1050, 616, 1130, 656]   # 화면 위 닫기(전원 끄듯 바탕화면 · 팝업 닫기)
const GAMES := [["brick", "벽돌깨기", Color8(46, 230, 214)]]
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
				brick_start()
				last = Time.get_ticks_msec()
				acc = 0.0
				return
		return
	brick_tap()


## 실제 시간은 흐르지만 게임은 1/fps 초마다 한 번씩만 진행 → 저사양은 공 · 받침대가 끊겨 보이고 반응이 늦음
func tick() -> void:
	var now := Time.get_ticks_msec()
	acc = minf(acc + (now - last) / 1000.0, 0.25)
	last = now
	var step := 1.0 / fps
	while acc >= step:
		acc -= step
		brick_step(step)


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
		brick_draw()
	text(SCR[0], 640, "내 PC · %dfps" % roundi(fps), 22, GOLD if fps >= MAX_FPS else PINK)


func draw_desktop() -> void:
	m.draw_texture_rect(DB.tex("title_bg"), _rect(SCR), false, Color(1, 1, 1, 0.5))
	for i in GAMES.size():
		var r := icon_rect(i)
		var hot := inside(m.mouse.x, m.mouse.y, r)
		box(r, Color(GAMES[i][2], 0.35 if hot else 0.2))
		outline(r, GAMES[i][2], 2)
		for k in 3:   # 아이콘 그림: 벽돌 세 줄
			box([r[0] + 18 + k * 22, r[1] + 58, r[0] + 38 + k * 22, r[1] + 70], [CYAN, PINK, GOLD][k])
		circle(r[0] + 50, r[1] + 36, 6, INK)
		box([r[0] + 30, r[1] + 16, r[0] + 70, r[1] + 22], INK)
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


func brick_tap() -> void:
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
