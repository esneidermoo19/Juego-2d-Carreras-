extends Node2D
# Escenas (menú, garaje, carrera) y bucle principal (puerto de main.js)

const W := 1280.0
const H := 720.0
const PPM := Cfg.PPM
const ANCHOR := Cfg.ANCHOR_X
const CINE_TIME := 5.8
const HEIST_CINE := 3.7

var ctx: Ctx
var D: Dictionary
var app := {
	"scene": "menu", "next": "", "t": 0.0, "race": null, "mode": "duel", "env": null,
	"shake": 0.0, "menu_cam": -250.0, "wheel": 0.0, "garage_idx": 0, "fire_t": 0.0, "alert": 0.0,
	"zoom": 0.0, "cine": null, "flash_loot": 0.0, "eng_idx": 0,
}
var show_fps := false
var _fps_t := 0.0
var _fps_n := 0
var _fps_txt := ""
var shot_mode := false
var shot_frames := 0
var shot_scene := ""

func _ready() -> void:
	SaveData.load_game()
	D = SaveData.data
	Sfx.init(self)
	Sfx.apply_settings(D["set"])
	Sfx.set_muted(D["muted"])
	Sfx.music(true)
	var ok := false
	for s in Cfg.SCENES:
		if s["id"] == D["scene"]: ok = true
	if not ok: D["scene"] = Cfg.SCENES[0]["id"]
	ctx = Ctx.new(self)
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("(window.parent && window.parent.location ? window.parent.location.search : '') + window.location.search", true)
		if q is String and q.contains("fps"): show_fps = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_mode = true; shot_scene = a.substr(7)
	if shot_mode: _setup_shot()

func _input(e: InputEvent) -> void:
	GInput.handle(e)

func pr(k: int) -> bool:
	return GInput.was_pressed(k)

func enter_pressed() -> bool:
	return pr(KEY_ENTER) or pr(KEY_KP_ENTER)

func go(name: String) -> void:
	app["next"] = name

func scene_def() -> Dictionary:
	for s in Cfg.SCENES:
		if s["id"] == D["scene"]: return s
	return Cfg.SCENES[0]

func change_scene(dir: int) -> void:
	var i := 0
	for k in range(Cfg.SCENES.size()):
		if Cfg.SCENES[k]["id"] == D["scene"]: i = k
	D["scene"] = Cfg.SCENES[(i + dir + Cfg.SCENES.size()) % Cfg.SCENES.size()]["id"]
	SaveData.write()

var _acc_us := 0
func _process(delta: float) -> void:
	var _t0 := Time.get_ticks_usec()
	_frame(delta)
	_acc_us += Time.get_ticks_usec() - _t0

func _frame(delta: float) -> void:
	var dt := minf(0.05, delta)
	app["t"] += dt
	ctx.begin()
	ctx.fill_style = "#05020c"; ctx.fill_rect(0, 0, W, H)
	match app["scene"]:
		"menu": menu(dt)
		"garage": garage(dt)
		"race": race(dt)
		"engines": engines(dt)
		"settings": settings(dt)
	if app["scene"] != "menu" and pr(KEY_M): toggle_mute()
	if app["next"] != "":
		app["scene"] = app["next"]; app["next"] = ""
		enter(app["scene"])
	if pr(KEY_F3): show_fps = not show_fps
	if show_fps:
		_fps_t += delta; _fps_n += 1
		if _fps_t >= 1.0:
			_fps_txt = "%d FPS · %.1f ms script" % [_fps_n, _acc_us / 1000.0 / maxf(1, _fps_n)]
			if OS.has_feature("web"): print("FPS ", _fps_txt)
			_fps_t = 0.0; _fps_n = 0; _acc_us = 0
		ctx.font_size = 16; ctx.text_align = "left"; ctx.text_baseline = "top"
		ctx.fill_style = "rgba(0,0,0,0.6)"; ctx.fill_rect(6, 6, 230, 26)
		ctx.fill_style = "#7cff6b"; ctx.fill_text(_fps_txt, 12, 10)
	ctx.finish()
	if shot_mode: _shot_tick()
	GInput.end_frame()

func enter(name: String) -> void:
	Sfx.silence(); Sfx.crowd_off(); Sfx.tunnel(0)
	Sfx.music(name == "menu" or name == "garage" or name == "settings")
	if name == "race": start_race()
	if name == "garage":
		app["garage_idx"] = 0
		for i in range(Cfg.CARS.size()):
			if Cfg.CARS[i]["id"] == D["car"]: app["garage_idx"] = i
	if name == "engines":
		eng_tunnel = false; eng = null
		app["eng_idx"] = 0
		for i in range(Cfg.CARS.size()):
			if Cfg.CARS[i]["id"] == D["car"]: app["eng_idx"] = i

func toggle_mute() -> void:
	Sfx.set_muted(not Sfx.is_muted())
	D["muted"] = Sfx.is_muted()
	SaveData.write()

func sound_button() -> void:
	var label := "SONIDO NO" if Sfx.is_muted() else "SONIDO SÍ"
	if UI.button(ctx, 1090, 24, 160, 44, label, {"size": 16}) or pr(KEY_M): toggle_mute()

# ======================= MENÚ =======================
func menu(dt: float) -> void:
	app["menu_cam"] += 800 * dt
	app["wheel"] += 60 * dt
	Draw.world(ctx, app["menu_cam"], app["t"], Scenery.make_env(scene_def(), Cfg.MODES["duel"]))
	var mine := Cfg.car_by_id(D["car"])
	Draw.car(ctx, {"x": 760, "y": 580, "shape": mine["shape"], "color": D["color"], "wheel": app["wheel"], "squat": 0.4, "t": app["t"]})
	Draw.car(ctx, {"x": 1040, "y": 488, "shape": Cfg.CARS[2]["shape"], "color": "#19d3ff", "scale": 0.94, "wheel": app["wheel"], "squat": 0.4, "t": app["t"]})
	Draw.vignette(ctx, 0)

	UI.text(ctx, "NEON DRAG", 640, 140, {"size": 100, "align": "center", "italic": true, "glow": "#ff2d6f"})
	UI.text(ctx, "C A R R E R A S   D E   A R R A N Q U E", 640, 184, {"size": 20, "align": "center", "color": "#19d3ff", "glow": "#19d3ff"})

	if UI.button(ctx, 470, 204, 340, 56, "CARRERA", {"color": "#3dff7a", "size": 25}): app["mode"] = "duel"; go("race")
	if UI.button(ctx, 470, 268, 340, 56, "PERSECUCIÓN", {"color": "#ff2d6f", "size": 21}): app["mode"] = "long"; go("race")
	if UI.button(ctx, 470, 332, 340, 56, "ATRACO", {"color": "#ffd400", "size": 19}) or pr(KEY_H): app["mode"] = "heist"; go("race")
	if UI.button(ctx, 470, 396, 340, 56, "GARAJE", {"size": 25}): go("garage")
	if enter_pressed() or pr(KEY_SPACE): app["mode"] = "duel"; go("race")
	if pr(KEY_L): app["mode"] = "long"; go("race")
	if UI.button(ctx, 420, 598, 240, 52, "SALA DE MOTORES", {"size": 18, "color": "#ffd400"}) or pr(KEY_E): go("engines")
	if UI.button(ctx, 680, 598, 180, 52, "AJUSTES", {"size": 18, "color": "#b266ff"}) or pr(KEY_O): go("settings")
	if pr(KEY_G): go("garage")

	var sc := scene_def()
	UI.panel(ctx, 400, 466, 480, 100)
	UI.text(ctx, "ESCENARIO", 640, 490, {"size": 13, "align": "center", "color": "#9aa0c8", "weight": 600})
	UI.text(ctx, sc["name"], 640, 518, {"size": 28, "align": "center", "base": "middle"})
	UI.text(ctx, "Salida: " + ("banderillero" if sc["start"] == "flagger" else "semáforo") + (" · con túnel" if sc.has("tunnel") else ""), 640, 548, {"size": 15, "align": "center", "base": "middle", "color": "#cfd3ff", "weight": 600})
	if UI.button(ctx, 410, 486, 52, 60, "<", {"size": 28}) or pr(KEY_LEFT): change_scene(-1)
	if UI.button(ctx, 818, 486, 52, 60, ">", {"size": 28}) or pr(KEY_RIGHT): change_scene(1)

	UI.panel(ctx, 30, 24, 300, 96)
	UI.text(ctx, "$ " + HUD.money(D["money"]), 50, 66, {"size": 34, "color": "#ffd400", "glow": "#ffa600"})
	UI.text(ctx, "Rival nivel %d  ·  Victorias %d" % [int(D["level"]) + 1, int(D["wins"])], 50, 98, {"size": 16, "color": "#cfd3ff", "weight": 600})
	if float(D["best"]) > 0.0:
		UI.text(ctx, "Mejor tiempo (arranque): %.2f s" % float(D["best"]), 640, 584, {"size": 18, "align": "center", "color": "#cfd3ff", "weight": 600})
	sound_button()
	UI.text(ctx, "ESPACIO acelerar · SHIFT nitro · ↑↓ carril · ←→ escenario · L persecución · H atraco · E motores · O ajustes · M sonido",
		640, 690, {"size": 15, "align": "center", "color": "#9aa0c8", "weight": 600})

# ======================= SALA DE MOTORES =======================
var eng: Racer = null
var eng_gas := false
var eng_nit := false
var eng_tunnel := false
var picar := false
var picar_t := 0.0

func eng_set() -> void:
	var car: Dictionary = Cfg.CARS[app["eng_idx"]]
	eng = Racer.new(Cfg.player_stats(car, SaveData.ups(car["id"])), car["shape"], D["color"], 0)
	eng.launched = true; eng.launch_mult = 1.0; eng.launch_dur = 0.001
	Sfx.set_engine(0, car["id"])

func eng_fire(n: int) -> void:
	var car: Dictionary = Cfg.CARS[app["eng_idx"]]
	var bike: bool = car["shape"].get("bike", false)
	for i in range(n):
		get_tree().create_timer(i * 0.09).timeout.connect(func():
			Draw.fire_at(330 - car["shape"]["len"] * PPM * (1.65 if bike else 1.5) + 6, 430, 3.3 if bike else 3.0, 0.6, 0.0, {"screen": true, "k": 0.6}))

func engines(dt: float) -> void:
	if eng == null: eng_set()
	var e := eng
	var car: Dictionary = Cfg.CARS[app["eng_idx"]]
	var bike: bool = car["shape"].get("bike", false)
	var gas := GInput.gas(); var nit := GInput.nitro()
	if gas and not eng_gas and e.v < 4.0:
		e.launch_t = 0.0; e.wh_t = 0.0; e.wh_k = 1.0
	eng_gas = gas
	picar = bike and GInput.held([KEY_C], Rect2(1060, 500, 170, 50)) and not e.off
	e.step(dt, gas or picar, nit)
	var pf := Sfx.prof(car["id"])
	if picar:
		picar_t += dt
		e.rpm = 0.8 + 0.2 * (1.0 if sin(app["t"] * 55) > 0 else 0.0)
		e.v = e.stats["vmax"] * 0.6; e.wh_t = -1.0
		e.wheelie = minf(1.0, picar_t / 0.35) * (0.8 + 0.2 * sin(app["t"] * 6))
		if randf() < dt * 9.0:
			Sfx.bang(0, 1 + randi() % 2, 0.9)
			if pf.has("blip") and randf() < 0.5: Sfx.blip(pf["blip"], 0.6)
			if randf() < 0.6: eng_fire(1)
	else:
		picar_t = 0.0
		if e.wh_t < 0.0: e.wheelie *= maxf(0.0, 1.0 - dt * 5.0)
	if e.shifted:
		Sfx.pop(); eng_fire(2)
	Sfx.engine(0, e.rpm, e.thr, 1.0)
	if e.nitro_on != eng_nit:
		eng_nit = e.nitro_on; Sfx.nitro(e.nitro_on)

	garage_bg()
	UI.text(ctx, "SALA DE MOTORES", 48, 76, {"size": 48, "italic": true, "glow": "#ffd400"})
	var sc := 3.3 if bike else 3.0
	var shk := (randf() - 0.5) * 3.0 if e.nitro_on else 0.0
	ctx.save(); ctx.translate(shk, 0)
	Draw.car(ctx, {"x": 330 + car["shape"]["len"] * PPM * sc / 2, "y": 430, "shape": car["shape"], "color": D["color"], "scale": sc,
		"wheel": e.wheel, "flame": e.nf, "squat": e.squat, "heat": e.heat, "shift": e.shift_anim / 0.3, "tuck": e.v / e.stats["vmax"],
		"wheelie": e.wheelie, "hop": 1.0 if picar else 0.0, "jitter": 1.0 if (gas and e.v < 1.0) else 0.2 * (1.0 - minf(1.0, e.v)), "lights": false, "t": app["t"]})
	ctx.restore()
	Draw.update_parts(dt); Draw.draw_parts(ctx, 0.0)

	var n := Cfg.CARS.size()
	if UI.button(ctx, 90, 466, 56, 48, "<", {"size": 30}) or pr(KEY_LEFT): app["eng_idx"] = (app["eng_idx"] + n - 1) % n; eng_set()
	if UI.button(ctx, 524, 466, 56, 48, ">", {"size": 30}) or pr(KEY_RIGHT): app["eng_idx"] = (app["eng_idx"] + 1) % n; eng_set()
	car = Cfg.CARS[app["eng_idx"]]
	UI.text(ctx, car["name"], 335, 487, {"size": 28, "align": "center", "base": "middle"})
	UI.text(ctx, "%d / %d%s" % [app["eng_idx"] + 1, n, "" if (D["owned"] as Array).has(car["id"]) else "  ·  sin comprar"], 335, 506, {"size": 13, "align": "center", "base": "middle", "color": "#9aa0c8", "weight": 600})

	if eng_tunnel:
		var tg := ctx.create_linear_gradient(0, 0, 0, H)
		tg.add_stop(0, "rgba(0,0,0,.75)"); tg.add_stop(0.7, "rgba(0,0,0,.1)"); tg.add_stop(1, "rgba(0,0,0,.45)")
		ctx.fill_style = tg; ctx.fill_rect(0, 0, W, H)
		for k in range(6):
			var lx := fposmod(k * 260.0 - app["t"] * 120.0, 1560.0) - 140.0
			ctx.fill_style = "#fff0c4"; ctx.fill_rect(lx, 20, 70, 8)
			var lg := ctx.create_linear_gradient(0, 28, 0, 330)
			lg.add_stop(0, "rgba(255,214,140,.25)"); lg.add_stop(1, "rgba(255,214,140,0)")
			ctx.fill_style = lg; ctx.begin_path(); ctx.move_to(lx, 28); ctx.line_to(lx + 70, 28); ctx.line_to(lx + 150, 330); ctx.line_to(lx - 80, 330); ctx.fill()
	HUD.tach(ctx, 930, 330, 150, e.rpm, e.v * 3.6, e.gear, false, false)
	if UI.button(ctx, 700 if bike else 760, 500, 170 if bike else 200, 50, "PETARDEO", {"size": 18, "color": "#ff7a1a"}) or pr(KEY_P):
		var nb := 4 + randi() % 3
		Sfx.bang(0, nb, 1.2); eng_fire(nb)
	if bike: UI.button(ctx, 1060, 500, 170, 50, "PICAR · C", {"size": 18, "color": "#ffd400" if picar else "#ff3d6e"})
	if UI.button(ctx, 880 if bike else 980, 500, 170 if bike else 200, 50, "TÚNEL: " + ("SÍ" if eng_tunnel else "NO"), {"size": 18, "color": "#19d3ff"}) or pr(KEY_T):
		eng_tunnel = not eng_tunnel; Sfx.tunnel(1.0 if eng_tunnel else 0.0)
	UI.text(ctx, "ESPACIO arranca · SHIFT nitro · P petardeo · " + ("C picar (mantén) · " if bike else "") + "T túnel · ←→ cambiar de vehículo",
		640, 606, {"size": 17, "align": "center", "color": "#cfd3ff", "weight": 600})
	HUD.controls(ctx, e, gas, nit)
	if UI.button(ctx, 48, 100, 150, 44, "MENÚ", {"size": 18}) or pr(KEY_ESCAPE): go("menu")

# ======================= AJUSTES =======================
func settings(_dt: float) -> void:
	var x := 240.0; var y := 86.0; var w := 800.0
	garage_bg()
	UI.panel(ctx, x, y, w, 556)
	UI.text(ctx, "AJUSTES", 640, y + 58, {"size": 46, "align": "center", "italic": true, "glow": "#b266ff"})
	var st: Dictionary = D["set"]
	var rows := [
		["Sonido general", "master"], ["Música del menú", "music"], ["Efectos y motores", "sfx"],
		["Multitud", "crowd"], ["Motores reales", "real"],
	]
	var changed := false
	for i in range(rows.size()):
		var key: String = rows[i][1]
		var ry := y + 100 + i * 66
		var on: bool = (not Sfx.is_muted()) if key == "master" else bool(st[key])
		UI.text(ctx, rows[i][0], x + 40, ry + 32, {"size": 24, "color": "#e8eaff"})
		if UI.button(ctx, x + 300, ry, 120, 48, "SÍ" if on else "NO", {"size": 20, "color": "#3dff7a" if on else "#ff4d6d"}):
			if key != "master":
				st[key] = not st[key]; changed = true
			else:
				toggle_mute()
			Sfx.click()
		if key == "real":
			UI.text(ctx, "usa tus grabaciones de motor", x + 456, ry + 32, {"size": 17, "color": "#9aa0c8", "weight": 600})
			continue
		var v: float = st["vol"][key]
		if UI.button(ctx, x + 456, ry, 52, 48, "−", {"size": 28}):
			st["vol"][key] = maxf(0.0, roundf((v - 0.1) * 10.0) / 10.0); changed = true; Sfx.click()
		for k in range(10):
			ctx.fill_style = "#19d3ff" if k < int(roundf(v * 10.0)) else "rgba(255,255,255,.14)"
			ctx.fill_rect(x + 522 + k * 17, ry + 8, 12, 32)
		if UI.button(ctx, x + 700, ry, 52, 48, "+", {"size": 28}):
			st["vol"][key] = minf(1.0, roundf((v + 0.1) * 10.0) / 10.0); changed = true; Sfx.click()
	if changed:
		Sfx.apply_settings(st); SaveData.write()
	if UI.button(ctx, x + 40, y + 466, 340, 54, "PROBAR SONIDOS", {"size": 20, "color": "#ffd400"}):
		Sfx.cash(); Sfx.cheer(1.4, 0.5); Sfx.whistle(); Sfx.shot()
	if UI.button(ctx, x + 420, y + 466, 340, 54, "VOLVER", {"size": 22, "color": "#3dff7a"}) or pr(KEY_ESCAPE): go("menu")

# ======================= GARAJE =======================
func garage_bg() -> void:
	var g := ctx.create_linear_gradient(0, 0, 0, H)
	g.add_stop(0, "#0a0420"); g.add_stop(0.6, "#1b0b3a"); g.add_stop(1, "#07030f")
	ctx.fill_style = g; ctx.fill_rect(0, 0, W, H)
	ctx.stroke_style = "rgba(255,45,111,.16)"; ctx.line_width = 1.5
	for i in range(-8, 9):
		ctx.begin_path(); ctx.move_to(330 + i * 70, 440); ctx.line_to(330 + i * 260, H); ctx.stroke()
	for i in range(6):
		var yy := 440 + i * i * 9 + i * 14
		ctx.begin_path(); ctx.move_to(0, yy); ctx.line_to(W, yy); ctx.stroke()
	var sp := ctx.create_radial_gradient(330, 300, 20, 330, 300, 380)
	sp.add_stop(0, "rgba(255,255,255,.12)"); sp.add_stop(1, "rgba(255,255,255,0)")
	ctx.fill_style = sp; ctx.fill_rect(0, 0, 700, H)
	ctx.save()
	ctx.stroke_style = "#19d3ff"; ctx.line_width = 3; ctx.shadow_color = Ctx.color("#19d3ff"); ctx.shadow_blur = 18
	ctx.begin_path(); ctx.ellipse(330, 436, 240, 26, 0, 0, TAU); ctx.stroke()
	ctx.restore()

func garage(_dt: float) -> void:
	app["wheel"] += 0.04
	garage_bg()
	var gi: int = app["garage_idx"]
	var car: Dictionary = Cfg.CARS[gi]
	var owned: bool = (D["owned"] as Array).has(car["id"])
	var up := SaveData.ups(car["id"])

	UI.text(ctx, "GARAJE", 48, 76, {"size": 48, "italic": true, "glow": "#19d3ff"})
	UI.text(ctx, "$ " + HUD.money(D["money"]), 1232, 76, {"size": 40, "align": "right", "color": "#ffd400", "glow": "#ffa600"})

	var sh: Dictionary = car["shape"]
	var sc := 3.3 if sh.get("bike", false) else 3.0
	Draw.car(ctx, {"x": 330 + sh["len"] * PPM * sc / 2, "y": 430, "shape": sh, "color": D["color"], "scale": sc, "wheel": app["wheel"], "lights": false, "t": app["t"]})

	if UI.button(ctx, 90, 466, 56, 48, "<", {"size": 30}): app["garage_idx"] = (gi + Cfg.CARS.size() - 1) % Cfg.CARS.size()
	if UI.button(ctx, 524, 466, 56, 48, ">", {"size": 30}): app["garage_idx"] = (gi + 1) % Cfg.CARS.size()
	UI.text(ctx, car["name"], 335, 487, {"size": 28, "align": "center", "base": "middle"})
	UI.text(ctx, "%d / %d" % [gi + 1, Cfg.CARS.size()], 335, 506, {"size": 13, "align": "center", "base": "middle", "color": "#9aa0c8", "weight": 600})

	if not owned:
		if UI.button(ctx, 185, 524, 300, 52, "COMPRAR  $" + HUD.money(car["price"]), {"enabled": D["money"] >= car["price"], "color": "#ffd400", "size": 22}):
			D["money"] -= car["price"]; (D["owned"] as Array).append(car["id"]); D["car"] = car["id"]; SaveData.write(); Sfx.cash()
	elif D["car"] != car["id"]:
		if UI.button(ctx, 185, 524, 300, 52, "USAR ESTE AUTO", {"color": "#3dff7a", "size": 22}):
			D["car"] = car["id"]; SaveData.write()
	else:
		UI.text(ctx, "EN USO", 335, 551, {"size": 22, "align": "center", "base": "middle", "color": "#3dff7a"})

	UI.text(ctx, "COLOR", 335, 604, {"size": 14, "align": "center", "color": "#9aa0c8", "weight": 600})
	for i in range(Cfg.COLORS.size()):
		var c: String = Cfg.COLORS[i]
		var cx := 170 + i * 50; var cy := 640
		var rect := Rect2(cx - 20, cy - 20, 40, 40)
		ctx.save()
		ctx.fill_style = c; ctx.begin_path(); ctx.arc(cx, cy, 15, 0, TAU); ctx.fill()
		if D["color"] == c:
			ctx.stroke_style = "#fff"; ctx.line_width = 3; ctx.begin_path(); ctx.arc(cx, cy, 20, 0, TAU); ctx.stroke()
		ctx.restore()
		for k in range(GInput.taps.size() - 1, -1, -1):
			if rect.has_point(GInput.taps[k]):
				GInput.taps.remove_at(k); D["color"] = c; SaveData.write(); Sfx.click()

	for i in range(Cfg.UPGRADES.size()):
		var u: Dictionary = Cfg.UPGRADES[i]
		var x := 690; var y := 110 + i * 92; var lvl: int = int(up[u["id"]])
		UI.panel(ctx, x, y, 550, 82)
		UI.text(ctx, u["name"], x + 20, y + 36, {"size": 26})
		UI.text(ctx, u["desc"], x + 20, y + 62, {"size": 16, "color": "#9aa0c8", "weight": 600})
		for k in range(Cfg.MAX_UPGRADE):
			ctx.fill_style = "#19d3ff" if k < lvl else "rgba(255,255,255,.14)"
			ctx.fill_rect(x + 215 + k * 30, y + 30, 24, 22)
		var maxed := lvl >= Cfg.MAX_UPGRADE
		var cost: int = 0 if maxed else int(u["cost"][lvl])
		if UI.button(ctx, x + 385, y + 16, 150, 50, "MÁX" if maxed else "$" + HUD.money(cost),
			{"enabled": owned and not maxed and D["money"] >= cost, "color": "#ffd400", "size": 22}):
			D["money"] -= cost; up[u["id"]] = lvl + 1; SaveData.write(); Sfx.cash()

	var stt := Cfg.player_stats(car, up)
	var bars := [["ACELERACIÓN", stt["accel"] / 20.0], ["VEL. MÁXIMA", stt["vmax"] / 105.0], ["NITRO", stt["nitroCap"] / 6.5], ["AGARRE", stt["grip"] / 1.4]]
	for i in range(bars.size()):
		var yy := 500 + i * 26
		UI.text(ctx, bars[i][0], 690, yy + 12, {"size": 14, "color": "#cfd3ff", "weight": 600})
		ctx.fill_style = "rgba(255,255,255,.14)"; ctx.fill_rect(840, yy + 3, 400, 10)
		var g := ctx.create_linear_gradient(840, 0, 1240, 0)
		g.add_stop(0, "#19d3ff"); g.add_stop(1, "#ff2d6f")
		ctx.fill_style = g; ctx.fill_rect(840, yy + 3, 400 * minf(1.0, bars[i][1]), 10)

	if UI.button(ctx, 690, 628, 200, 56, "MENÚ", {"size": 24}) or pr(KEY_ESCAPE): go("menu")
	if UI.button(ctx, 960, 628, 280, 56, "CORRER", {"color": "#3dff7a", "size": 26}): app["mode"] = "duel"; go("race")

# ======================= CARRERA =======================
func start_race() -> void:
	var scene := scene_def()
	var base: Dictionary = Cfg.MODES[app["mode"]]
	var mode: Dictionary = base.duplicate()
	var mkey: String = base.get("key", base["id"])
	if scene.has("length") and (scene["length"] as Dictionary).has(mkey):
		mode["length"] = scene["length"][mkey]
	var car := Cfg.car_by_id(D["car"]); var up := SaveData.ups(car["id"])
	var env := Scenery.make_env(scene, mode)
	app["env"] = env

	var lanes: int = mode["lanes"].size(); var player_lane := lanes - 1
	app["flash_loot"] = 0.0
	var free: Array = []
	for i in range(lanes):
		if i != player_lane: free.append(i)
	free.shuffle()
	var names: Array = Cfg.RIVAL_NAMES.duplicate(); names.shuffle()
	var colors: Array = []
	for c in Cfg.COLORS:
		if c != D["color"]: colors.append(c)
	colors.shuffle()

	var rivals: Array = []
	var bikes: Array = []; var cars: Array = []
	for c in Cfg.CARS:
		if c["shape"].get("bike", false): bikes.append(c)
		else: cars.append(c)
	var level := int(D["level"])
	for i in range(int(mode["racers"]) - 1):
		var tier := int(floorf(level / 3.0 + randf() * 2.2))
		var rc: Dictionary
		if randf() < 0.4: rc = bikes[mini(bikes.size() - 1, tier / 4)]
		else: rc = cars[mini(cars.size() - 1, tier)]
		var r := Racer.new(Cfg.rival_stats(level), rc["shape"], colors[i], free[i])
		r.name = names[i]; r.sound = rc["id"]
		rivals.append(r)
	var p := Racer.new(Cfg.player_stats(car, up), car["shape"], D["color"], player_lane)
	p.name = "TÚ"; p.sound = car["id"]; p.is_player = true

	var R := Race.new({"mode": mode, "scene": scene, "player": p, "rivals": rivals, "level": level, "loot": Cfg.heist_loot(level)})
	app["race"] = R
	for i in range(R.all.size()): Sfx.set_engine(i, R.all[i].sound)
	app["shake"] = 0.0; app["fire_t"] = 0.0; app["alert"] = 0.0; app["zoom"] = 0.0
	Draw.clear_parts()
	start_cine(R)

const LAUNCH_TEXT := {
	"perfect": ["¡LANZAMIENTO PERFECTO!", "#3dff7a"],
	"good": ["BUEN LANZAMIENTO", "#ffd400"],
	"ok": ["LANZAMIENTO NORMAL", "#ffffff"],
	"slow": ["ARRANQUE LENTO", "#ff9a3d"],
	"spin": ["¡PATINAS!", "#ff2d4f"],
}

func on_race_event(e: Dictionary) -> void:
	var R: Race = app["race"]; var p: Racer = R.p
	match e["type"]:
		"amber": Sfx.amber()
		"green":
			Sfx.green(); Sfx.cheer(1.6, 0.45)
			if R.heist: HUD.toast("¡SAL DEL BANCO Y HUYE!", "#ffd400", 1.8)
			elif R.mode["id"] == "long": HUD.toast("RECOGE LAS BOTELLAS DE NITRO", "#19d3ff", 1.6)
		"launch":
			var lt: Array = LAUNCH_TEXT[e["grade"]]
			HUD.toast(lt[0], lt[1])
			app["shake"] += 7.0 if e["grade"] == "perfect" else 4.0
			if e["grade"] == "spin": Sfx.burst(0.6, 1200, 0.3)
		"shift":
			Sfx.pop(); Draw.pop(p)
			var pf := Sfx.prof(p.sound)
			if pf.has("blip"): Sfx.blip(pf["blip"], 0.4)
			if float(pf.get("crackle", 0)) >= 1.0: Sfx.bang(0, 1 + (1 if randf() < 0.5 else 0), 0.9)
		"downshift":
			var pf2 := Sfx.prof(p.sound)
			Sfx.pop(); Draw.pop(p); Sfx.bang(0, 2 + int(roundf(float(pf2.get("crackle", 0)))), 1.1)
			if float(pf2.get("pop", {}).get("vol", 0)) > 1.2:
				Draw.pop(p); app["shake"] += 2.0
		"nitro":
			Sfx.nitro(e["on"])
			if e["on"]:
				HUD.toast("¡NITRO!", "#19d3ff", 0.8); app["shake"] += 5.0
		"engineoff": Sfx.engine_off(0)
		"hit":
			if e["racer"].hits >= 2: Draw.big_crash(e["racer"])
			else: Draw.crash(e["racer"])
			Sfx.crash(); Sfx.cheer(0.8, 0.3)
			if e["player"]: Sfx.boo(0.7)
			app["shake"] += (12 + e["racer"].hits * 4) if e["player"] else 4
			if e["player"]:
				HUD.toast("¡CHOQUE! %d/3" % e["racer"].hits, "#ff9a3d", 1.1)
				if R.heist: app["flash_loot"] = 1.0
		"busted":
			Draw.big_crash(e["racer"]); Sfx.crash(); Sfx.whistle(); Sfx.boo(1)
			app["shake"] += 22 if e["player"] else 6
			HUD.toast("¡TE ATRAPARON!" if e["player"] else e["racer"].name + " ATRAPADO", "#ff2d4f" if e["player"] else "#ffd400", 1.6)
		"cuff": Sfx.cuff()
		"escape": HUD.toast("¡ESCAPA! LA POLICÍA SIGUE DETRÁS", "#ffd400", 2.0)
		"lost":
			Sfx.cheer(1.6, 0.5); HUD.toast("¡LOS DESPISTASTE!" if R.heist else "¡LA POLICÍA TE PERDIÓ!", "#3dff7a", 1.8)
		"hide": HUD.toast("¡ENTRA AL ESCONDITE!", "#3dff7a", 1.6)
		"blockhit":
			Draw.big_crash(e["racer"]); Sfx.crash(); Sfx.boo(0.5); app["shake"] += 14; app["flash_loot"] = 1.0
			HUD.toast("¡RETÉN! PERDISTE BOTÍN", "#ff2d4f", 1.4)
		"arrested":
			if e["player"]:
				Sfx.jail(); HUD.toast("¡ARRESTADO!", "#ff2d4f", 2.0)
		"shot":
			Sfx.shot()
			if e["hit"]:
				Sfx.ping()
				if e["player"]: app["shake"] += 3
		"pickup":
			if e["player"]:
				Sfx.pickup(); HUD.toast("+ NITRO", "#19d3ff", 0.9)
		"nearmiss": Sfx.pickup(); HUD.toast("¡RASPÓN! + NITRO", "#ffd400", 1.0)
		"finish": Sfx.cheer(2.2, 0.6 if e["who"] == "player" else 0.4)
		"result": payout(R)

func payout(R: Race) -> void:
	var res: Dictionary = R.result
	if res["mode"] == "heist":
		res["loot"] = int(roundf(res["lootBase"] * res["frac"] / 10.0)) * 10
		if res["busted"]: res["prize"] = -mini(int(D["money"]), Cfg.JAIL_FINE)
		elif res["win"]: res["prize"] = res["loot"]
		else: res["prize"] = 0
		D["money"] = maxi(0, int(D["money"]) + res["prize"])
		if res["win"]:
			D["heists"] = int(D.get("heists", 0)) + 1; Sfx.win(); Draw.confetti(); app["fire_t"] = 3.0
		SaveData.write(); Sfx.nitro(false)
		return
	var level := int(D["level"])
	if res["busted"]: res["prize"] = -mini(int(D["money"]), Cfg.JAIL_FINE)
	elif res["mode"] == "long": res["prize"] = int(roundf(Cfg.prize_long(res["pos"], level, res["grade"]) * R.length / 1600.0))
	else: res["prize"] = Cfg.prize_for(res["win"], level, res["grade"])
	D["money"] = maxi(0, int(D["money"]) + res["prize"])
	if res["win"]:
		D["level"] = level + 1; D["wins"] = int(D["wins"]) + 1
	if res["mode"] == "duel" and res["time"] != null and (float(D["best"]) <= 0.0 or res["time"] < float(D["best"])):
		res["record"] = true; D["best"] = res["time"]
	SaveData.write()
	Sfx.nitro(false)
	if res["busted"]: return
	if res["win"]:
		Sfx.win(); Draw.confetti(); app["fire_t"] = 4.0; HUD.toast("¡VICTORIA!", "#ffd400", 1.6)
	else:
		Sfx.lose(); HUD.toast(("POSICIÓN %dº" % res["pos"]) if res["mode"] == "long" else "DERROTA", "#ff2d4f", 1.6)

func draw_racer(R: Racer, player: Racer, o: Dictionary = {}) -> void:
	var rc: Race = app["race"]
	var x: float = ANCHOR + (R.dist - player.dist) * PPM + o.get("dx", 0.0)
	if x < -300 or x > W + 400: return
	var revving: float = R.rpm if (not R.launched and rc.phase == "countdown") else 0.0
	var fade := 1.0
	if R.hide: fade = clampf(1.0 - (R.dist - R.hide_start - 22.0) / 8.0, 0.0, 1.0)
	if fade <= 0.0: return
	ctx.save(); ctx.global_alpha = fade
	Draw.car(ctx, {"x": x, "y": R.lane, "shape": R.shape, "color": R.color, "scale": R.scale, "wheel": o.get("wheel", R.wheel),
		"squat": o.get("squat", R.squat), "flame": o.get("flame", R.nf), "jitter": o.get("jitter", revving),
		"brake": o.get("brake", R.finished or R.busted), "heat": o.get("heat", R.heat), "driver": not R.get("exited_flag"),
		"shift": R.shift_anim / 0.3, "tuck": o.get("tuck", R.v / R.stats["vmax"]),
		"wheelie": o.get("wheelie", R.wheelie if R.shape.get("bike", false) else 0.0), "hop": o.get("hop", 0.0),
		"bag": R.is_player and rc.heist, "damage": R.damage, "t": app["t"]})
	ctx.restore()
	if R.busted:
		UI.text(ctx, "ARRESTADO", x - R.shape["len"] * PPM * R.scale / 2, R.lane - 56 * R.scale,
			{"size": 14, "align": "center", "color": "#ff2040", "glow": "#ff2040"})

func draw_police(c: Police, player: Racer) -> void:
	var x: float = ANCHOR + (c.dist - player.dist) * PPM
	if x < -300 or x > W + 400: return
	var gun = {"flash": c.flash} if (c.state == "chase" or c.state == "retreat") else null
	Draw.car(ctx, {"x": x, "y": c.lane, "shape": Cfg.POLICE_SHAPE, "color": "#eef0f6", "scale": c.scale, "wheel": c.wheel,
		"squat": c.squat, "police": true, "t": app["t"],
		"driver": not (c.arrest != null and c.arrest["stage"] != "brake"), "gunner": gun})

func draw_arrest(c: Police, who, player: Racer) -> void:
	var a = c.arrest; var base: float = who.lane
	if a == null or a["stage"] == "brake": return
	var px := func(m): return ANCHOR + (m - player.dist) * PPM
	if a["stage"] != "done":
		var pose := "walk"
		if a["stage"] == "cuff": pose = "cuffing"
		elif a["stage"] == "exit": pose = "up"
		Draw.human(ctx, px.call(a["ox"]), base + 5, who.scale, {"shirt": "#2f5ba8", "pants": "#16264d", "cap": "#0b1530", "kind": "cop", "pose": pose, "t": app["t"], "dir": 1})
	if a["dx"] != null:
		who.set("exited_flag", true)
		Draw.human(ctx, px.call(a["dx"] + 0.4), base + 2, who.scale, {"shirt": "#ff8a1a", "pants": "#2a2a3a", "kind": "driver", "pose": "up" if a["stage"] == "out" else "cuffed", "t": app["t"]})

func draw_shot(s: Dictionary, player: Racer) -> void:
	var c: Police = s["cop"]; var t = s["target"]
	var ps: Dictionary = Cfg.POLICE_SHAPE
	var L: float = ps["len"] * PPM * c.scale
	var x0: float = ANCHOR + (c.dist - player.dist) * PPM - L + (ps["cabin"][0] + (ps["cabin"][1] - ps["cabin"][0]) * 0.6) * L + 1.0 * PPM * c.scale
	var y0: float = c.lane - ps["h"] * PPM * c.scale - 0.4 * PPM * c.scale
	var x1: float = ANCHOR + (t.dist - t.shape["len"] * 0.5 - player.dist) * PPM + (0.0 if s["hit"] else s["off"] * 4.0)
	var y1: float = t.lane - 0.55 * PPM * t.scale + (0.0 if s["hit"] else s["off"])
	Draw.tracer(ctx, x0, y0, x1, y1, s["hit"])

# ======================= CINEMÁTICA DE LLEGADA =======================
func start_cine(R: Race) -> void:
	var cars: Array = []
	for i in range(R.all.size()):
		var x: Racer = R.all[i]
		var trick = null
		if x.shape.get("bike", false): trick = "wheelie" if randf() < 0.5 else "stoppie"
		cars.append({"t0": 0.6 if i == 0 else 0.15 + 0.32 * (i - 1), "dur": 3.2, "x0": -(1500.0 + i * 60), "wheel": 0.0,
			"trick": trick, "lifted": false, "stopped": false, "blip": 0.4 + randf() * 0.8, "blip_t": 0.0})
	app["cine"] = {"t": 0.0, "cars": cars, "d": 0.0, "v": 0.0, "wheel": 0.0, "s1": false, "s2": false}
	Sfx.cheer(1.8, 0.6)
	if R.heist: app["cine"]["cars"] = []

func end_cine() -> void:
	var C: Dictionary = app["cine"]; var R: Race = app["race"]
	app["cine"] = null
	if R != null and R.heist:
		var p := R.p
		p.dist = C["d"]; p.v = C["v"] if C["v"] > 0.0 else 9.0; p.rpm = 0.6; p.launch(); p.launch_t = p.launch_dur
		HUD.toast("¡HUYE AL ESCONDITE!", "#ffd400", 1.8)
		return
	HUD.toast("PREPÁRATE", "#ffd400", 1.1)

func _sort_draw(items: Array) -> void:
	items.sort_custom(func(a, b): return a["y"] < b["y"])
	for it in items: (it["draw"] as Callable).call()

func heist_cine(dt: float) -> void:
	var C: Dictionary = app["cine"]; var R: Race = app["race"]; var p := R.p; var env: Dictionary = app["env"]
	C["t"] += dt
	var t: float = C["t"]
	if pr(KEY_ESCAPE): app["cine"] = null; go("menu"); return
	var T_GO := 2.2
	var v := minf(11.0, (t - T_GO) * 9.0) if t > T_GO else 0.0
	C["v"] = v; C["d"] += v * dt; C["wheel"] += (v / 0.34) * dt
	var cam_x: float = -ANCHOR + C["d"] * PPM
	var bank_y: float = R.mode["lanes"][0] - 50.0
	var door_x: float = ANCHOR - 330.0 - C["d"] * PPM
	var car_x := ANCHOR; var lane := p.lane; var sc := p.scale
	var run := clampf((t - 0.5) / 1.4, 0.0, 1.0)
	var tx: float = door_x + 10.0 + (car_x - p.shape["len"] * PPM * 0.55 - door_x) * run
	var in_car := t > 1.9
	if not C["s1"] and t > 0.5: C["s1"] = true; Sfx.whistle()
	if not C["s2"] and in_car: C["s2"] = true; Sfx.bang(0, 2, 1); app["shake"] += 3.0
	var rpm_h := (0.5 + 0.35 * clampf(v / 11.0, 0, 1)) if v > 0 else ((0.35 + 0.4 * absf(sin(t * 9))) if in_car else 0.25)
	Sfx.engine(0, rpm_h, 1.0 if v > 0 else 0.3, 1.0)
	Sfx.siren(0.05)
	Sfx.crowd(dt, 0.0, 0.0)
	Draw.update_parts(dt)
	app["shake"] *= pow(0.02, dt)

	ctx.save()
	var z := 1.04; var sh: float = app["shake"]
	ctx.translate(640, 520); ctx.scale(z, z)
	ctx.translate(-640 + (randf() - 0.5) * sh, -520 + (randf() - 0.5) * sh)
	Draw.world(ctx, cam_x, app["t"], env)
	var items: Array = [
		{"y": R.mode["lanes"][0] - 120.0, "draw": func(): Draw.bank(ctx, door_x, bank_y, app["t"], true)},
		{"y": lane, "draw": func(): Draw.car(ctx, {"x": car_x, "y": lane, "shape": p.shape, "color": p.color, "scale": sc, "wheel": C["wheel"],
			"squat": 0.6 if v > 0 else 0.0, "flame": 0.0, "jitter": 0.4 if (in_car and v == 0.0) else 0.0, "driver": in_car, "bag": in_car, "heat": 0.0, "t": app["t"], "brake": v == 0.0, "tuck": 0.3,
			"wheelie": (0.5 * clampf(1.0 - (t - T_GO) / 1.3, 0.0, 1.0)) if (p.shape.get("bike", false) and v > 0) else 0.0})},
	]
	if not in_car:
		items.append({"y": lane + 1, "draw": func():
			var hop := t >= 0.5
			Draw.human(ctx, tx if hop else door_x + 10.0, (bank_y + (lane + 4 - bank_y) * run) if hop else bank_y, sc if hop else sc * 0.9,
				{"shirt": "#26262e", "pants": "#14141c", "kind": "thief", "bag": true, "pose": "walk" if hop else "up", "t": app["t"] * 2.4, "dir": 1})})
	_sort_draw(items)
	Draw.draw_parts(ctx, cam_x)
	ctx.restore()
	Draw.vignette(ctx, 0)
	var pulse := 0.5 + 0.5 * sin(app["t"] * 10)
	ctx.fill_style = "rgba(255,20,50,%f)" % (0.05 + 0.07 * pulse); ctx.fill_rect(0, 0, W, H)

	var bar := 74.0 * minf(clampf(t / 0.5, 0, 1), clampf((HEIST_CINE - t) / 0.4, 0, 1))
	ctx.fill_style = "#000"; ctx.fill_rect(0, 0, W, bar); ctx.fill_rect(0, H - bar, W, bar)
	ctx.global_alpha = clampf((t - 0.3) / 0.4, 0, 1) * clampf((HEIST_CINE - 0.3 - t) / 0.4, 0, 1)
	UI.text(ctx, "¡ALARMA EN EL BANCO!", 640, H - bar + 44, {"size": 30, "align": "center", "italic": true, "color": "#fff", "glow": "#ff2040"})
	UI.text(ctx, "Botín: $ %s · llega al ESCONDITE" % HUD.money(R.loot_base), 640, H - bar + 64, {"size": 15, "align": "center", "color": "#ffd400", "weight": 600})
	ctx.global_alpha = 1.0
	if UI.button(ctx, 1090, 24, 160, 44, "SALTAR · ENTER", {"size": 14}) or enter_pressed():
		if C["d"] == 0.0:
			C["d"] = 6.0; C["v"] = 9.0
		end_cine(); return
	if t >= HEIST_CINE: end_cine()

func cinematic(dt: float) -> void:
	var C: Dictionary = app["cine"]; var R: Race = app["race"]; var p := R.p; var env: Dictionary = app["env"]
	C["t"] += dt
	var t: float = C["t"]; var cam_x := -ANCHOR
	if pr(KEY_ESCAPE): app["cine"] = null; go("menu"); return

	var drawn: Array = []
	for i in range(C["cars"].size()):
		var c: Dictionary = C["cars"][i]
		var x: Racer = R.all[i]
		var u := clampf((t - c["t0"]) / c["dur"], 0.0, 1.0); var e := 1.0 - pow(1.0 - u, 3.0)
		var dx: float = c["x0"] * (1.0 - e)
		var speed: float = 0.0 if t < c["t0"] else -c["x0"] * 3.0 * pow(1.0 - u, 2.0) / c["dur"]
		c["wheel"] += (speed / PPM / 0.34) * dt
		var rear_w: float = dx - x.shape["len"] * PPM * x.scale
		if t >= c["t0"] and u < 0.55:
			Draw.fire_at(rear_w, x.lane, x.scale, 0.4, speed)
		elif u >= 0.55 and u < 1.0:
			if not c["lifted"]:
				c["lifted"] = true; Draw.fire_at(rear_w, x.lane, x.scale, 2.6, speed); Sfx.bang(i, 4, 1.1)
				app["shake"] += 5.0 if i == 0 else 2.0
			if randf() < dt * 7.0:
				Draw.fire_at(rear_w, x.lane, x.scale, 1.2, speed); Sfx.bang(i, 1, 0.8)
		elif u >= 1.0:
			if not c["stopped"]:
				c["stopped"] = true
				if i == 0: Sfx.cheer(2.2, 0.7); Sfx.whistle()
			c["blip"] -= dt
			if c["blip"] <= 0.0:
				c["blip"] = 0.6 + randf() * 0.9; c["blip_t"] = 0.35; Draw.fire_at(rear_w, x.lane, x.scale, 1.8, 0.0); Sfx.bang(i, 2, 1)
				var pfb := Sfx.prof(x.sound)
				if pfb.has("blip"): Sfx.blip(pfb["blip"], 0.7)
			c["blip_t"] = maxf(0.0, c["blip_t"] - dt)
		var rpm_c := 0.3; var thr_c := 0.2
		if t >= c["t0"] and u < 0.55: rpm_c = 0.55 + 0.42 * (u / 0.55); thr_c = 1.0
		elif u >= 0.55 and u < 1.0: rpm_c = 0.6 - 0.25 * ((u - 0.55) / 0.45)
		elif u >= 1.0:
			rpm_c = 0.88 if c["blip_t"] > 0.0 else 0.3; thr_c = 1.0 if c["blip_t"] > 0.0 else 0.2
		Sfx.engine(i, rpm_c, thr_c, 1.0 if i == 0 else 0.65)
		var shift := 0.0
		for k in [0.15, 0.35]: shift = maxf(shift, clampf(1.0 - absf(u - k) / 0.07, 0.0, 1.0))
		var heat: float
		if u >= 1.0: heat = 0.5 if c["blip_t"] > 0.0 else 0.1
		else: heat = 0.8 if (t >= c["t0"] and u < 0.55) else 0.2
		var squat := 0.0
		if u > 0.5 and u < 1.0: squat = -0.7
		elif u > 0.0 and u < 0.4: squat = 0.7
		var wh := 0.0
		if c["trick"] == "wheelie": wh = 0.95 * clampf((u - 0.08) / 0.1, 0, 1) * clampf((0.6 - u) / 0.12, 0, 1)
		elif c["trick"] == "stoppie": wh = -0.95 * clampf((u - 0.58) / 0.08, 0, 1) * clampf((0.97 - u) / 0.07, 0, 1)
		drawn.append({"x": x, "o": {"shift": shift, "tuck": u * 0.6, "heat": heat, "dx": dx, "wheel": c["wheel"], "squat": squat,
			"flame": 0.5 if (t >= c["t0"] and u < 0.5) else 0.0, "brake": u > 0.5, "jitter": 0.35 if u >= 1.0 else 0.0, "wheelie": wh}})
	Draw.update_parts(dt)
	app["shake"] *= pow(0.02, dt)
	Sfx.crowd(dt, maxf(scene_def()["crowd"], 0.8), 1)

	ctx.save()
	var z := 1.06 - 0.05 * minf(1.0, t / CINE_TIME); var sh: float = app["shake"]
	ctx.translate(640, 520); ctx.scale(z, z)
	ctx.translate(-640 + (randf() - 0.5) * sh, -520 + (randf() - 0.5) * sh)
	Draw.world(ctx, cam_x, app["t"], env)
	var items: Array = []
	for d in drawn:
		var dd: Dictionary = d
		items.append({"y": dd["x"].lane, "draw": func(): draw_racer(dd["x"], p, dd["o"])})
	if env["start"] == "flagger":
		items.append({"y": env["flaggerY"], "draw": func(): Scenery.flagger(ctx, 7 * PPM - cam_x, env["flaggerY"], 0, 0.0, app["t"])})
	_sort_draw(items)
	Draw.draw_parts(ctx, cam_x)
	ctx.restore()
	Draw.vignette(ctx, 0)

	var bar := 74.0 * minf(clampf(t / 0.5, 0, 1), clampf((CINE_TIME - t) / 0.5, 0, 1))
	ctx.fill_style = "#000"; ctx.fill_rect(0, 0, W, bar); ctx.fill_rect(0, H - bar, W, bar)
	var fade := clampf((t - 0.6) / 0.6, 0, 1) * clampf((CINE_TIME - 0.4 - t) / 0.5, 0, 1)
	ctx.global_alpha = fade
	UI.text(ctx, String(scene_def()["name"]).to_upper(), 640, H - bar + 44, {"size": 30, "align": "center", "italic": true, "color": "#ffffff", "glow": "#ff2d6f"})
	UI.text(ctx, R.mode["name"] + ((" · %d m" % int(R.length)) if R.mode["id"] == "long" else ""), 640, H - bar + 64, {"size": 15, "align": "center", "color": "#19d3ff", "weight": 600})
	ctx.global_alpha = 1.0
	if UI.button(ctx, 1090, 24, 160, 44, "SALTAR · ENTER", {"size": 14}) or enter_pressed():
		end_cine(); return
	if t >= CINE_TIME: end_cine()

func flag_step(R: Race) -> int:
	if R.phase == "intro": return 0
	if R.phase == "countdown": return R.ambers
	if R.phase == "run": return 4
	return 5

func race(dt: float) -> void:
	if app["cine"] != null:
		if app["race"].heist: heist_cine(dt)
		else: cinematic(dt)
		return
	var R: Race = app["race"]; var p := R.p; var is_long: bool = R.mode["id"] != "duel"; var env: Dictionary = app["env"]
	var gas := GInput.gas(); var nitro := GInput.nitro()
	R.update(dt, {"gas": gas, "nitro": nitro, "lane": GInput.lane() if is_long else 0})
	var evs := R.events.duplicate(); R.events.clear()
	for e in evs: on_race_event(e)
	for x in R.all:
		Draw.emit_for(x, dt); Draw.smoke_for(x, dt)
	Draw.update_parts(dt)

	for i in range(R.all.size()):
		var x: Racer = R.all[i]
		var near := 1.0 if i == 0 else maxf(0.12, 0.5 * (1.0 - absf(x.dist - p.dist) / 90.0))
		Sfx.engine(i, x.rpm, x.thr, near)
	var sir := 0.0
	for c in R.police: sir = maxf(sir, 0.12 * maxf(0.0, 1.0 - absf(c.dist - p.dist) / 150.0))
	Sfx.siren(sir)
	var tn = env.get("tunnel")
	Sfx.tunnel(clampf((p.dist - tn[0]) / 12.0, 0, 1) * clampf((tn[1] - p.dist) / 12.0, 0, 1) if tn != null else 0.0)
	Sfx.crowd(dt, 0.0 if R.heist else float(scene_def()["crowd"]), clampf(0.35 + (p.v / p.stats["vmax"]) * 0.45 + (0.25 if app["alert"] > 0.4 else 0.0), 0, 1) if R.phase == "run" else 0.15)
	var chased := false
	for c in R.police:
		if c.target == p and c.state == "chase" and absf(c.dist - p.dist) < 90.0: chased = true
	app["alert"] += ((1.0 if (chased and not p.busted) else 0.0) - app["alert"]) * minf(1.0, dt * 4.0)

	app["shake"] *= pow(0.02, dt)
	var sh: float = app["shake"] + p.nf * 2.5
	var cam_x := p.dist * PPM - ANCHOR

	var arrest := false
	for c in R.police:
		if c.arrest != null and c.target == p and ["exit", "walk", "out", "cuff", "done"].has(c.arrest["stage"]): arrest = true
	app["zoom"] += ((1.0 if arrest else 0.0) - app["zoom"]) * minf(1.0, dt * 2.5)
	ctx.save()
	var z: float = 1.012 + 0.03 * p.nf + 0.8 * app["zoom"]
	var px: float = ANCHOR - 110.0 * app["zoom"]; var py: float = 500.0 + 150.0 * app["zoom"]
	ctx.translate(px, py); ctx.scale(z, z)
	ctx.translate(-px + (randf() - 0.5) * sh, -py + (randf() - 0.5) * sh)
	Draw.world(ctx, cam_x, app["t"], env)

	var items: Array = []
	for x in R.all:
		var xx: Racer = x
		items.append({"y": xx.lane, "draw": func(): draw_racer(xx, p)})
	for c in R.police:
		var cc: Police = c
		items.append({"y": cc.lane, "draw": func(): draw_police(cc, p)})
		if cc.arrest != null:
			items.append({"y": cc.lane + 1, "draw": func(): draw_arrest(cc, cc.target, p)})
	var ml: Dictionary = R.mode
	if R.heist:
		var gx := func(d): return ANCHOR + (d - p.dist) * PPM
		var bx: float = gx.call(0.0) - 330.0; var hx: float = gx.call(R.length) + 360.0; var gy: float = ml["lanes"][0] - 50.0
		if bx > -400 and bx < W + 400:
			items.append({"y": ml["lanes"][0] - 120.0, "draw": func(): Draw.bank(ctx, bx, gy, app["t"], R.clock < 6.0)})
		if hx > -400 and hx < W + 400:
			items.append({"y": ml["lanes"][0] - 120.0, "draw": func(): Draw.hideout(ctx, hx, gy, app["t"], 0.0 if R.hide_t < 0.0 else clampf(R.hide_t / 0.9, 0, 1))})
		for b in R.blocks:
			var bb: Dictionary = b
			var bxx: float = gx.call(bb["dist"])
			if bxx < -300 or bxx > W + 700: continue
			for i in bb["lanes"]:
				var li: int = i
				items.append({"y": ml["lanes"][li], "draw": func(): Draw.roadblock_lane(ctx, bxx, ml["lanes"][li], ml["scales"][li], app["t"], li * 0.37)})
			var gp: int = bb["gap"]
			items.append({"y": ml["lanes"][gp] - 0.5, "draw": func(): Draw.gap_arrows(ctx, bxx - 330, bxx - 40, ml["lanes"][gp], ml["scales"][gp], app["t"])})
	for k in R.pickups:
		var kk: Dictionary = k
		var bxp: float = ANCHOR + (kk["dist"] - p.dist) * PPM
		if not kk["taken"] and bxp > -60 and bxp < W + 60:
			var kl: int = kk["lane"]
			items.append({"y": ml["lanes"][kl] - 1, "draw": func(): Draw.bottle(ctx, bxp, ml["lanes"][kl], ml["scales"][kl], app["t"])})
	if env["start"] == "flagger" and not R.heist:
		items.append({"y": env["flaggerY"], "draw": func(): Scenery.flagger(ctx, 7 * PPM - cam_x, env["flaggerY"], flag_step(R), R.clock, app["t"])})
	_sort_draw(items)
	for s in R.shots: draw_shot(s, p)
	Draw.draw_parts(ctx, cam_x)
	ctx.restore()

	if R.phase == "run" or R.phase == "escape" or R.phase == "done":
		Draw.speed_lines(ctx, minf(1.0, (p.v / p.stats["vmax"]) * 0.6 + p.nf * 0.6), app["t"])
	Draw.vignette(ctx, p.nf)
	if app["alert"] > 0.02: Draw.police_alert(ctx, app["alert"], app["t"])

	if app["fire_t"] > 0.0:
		app["fire_t"] -= dt
		if randf() < dt * 2.2: Draw.firework(100 + randf() * 1080, 80 + randf() * 180)

	HUD.base(ctx)
	if not R.heist:
		var lst: Array = (R.others + [p]) if is_long else [R.r, p]
		HUD.progress(ctx, lst, R.length)
	HUD.timer(ctx, p.finish_time if p.finished else R.clock)
	app["flash_loot"] = maxf(0.0, app["flash_loot"] - dt * 1.5)
	if R.heist:
		HUD.heist_box(ctx, p.hits, R.loot_base * R.loot, R.loot, R.length - p.dist, app["flash_loot"])
		HUD.lane_buttons(ctx)
		if app["alert"] > 0.5: HUD.police_banner(ctx, app["t"])
	elif is_long:
		HUD.position(ctx, R.standings().find(p) + 1, R.all.size(), p.hits)
		HUD.lane_buttons(ctx)
		if app["alert"] > 0.5: HUD.police_banner(ctx, app["t"])
	HUD.tach(ctx, 640, 656, 66, p.rpm, p.v * 3.6, p.gear, R.phase == "countdown" and not p.launched, p.off)
	HUD.controls(ctx, p, gas and not p.finished, nitro)
	var lvl := int(D["level"])
	var head: String
	if R.heist: head = "ATRACO · NIVEL %d" % (lvl + 1)
	elif is_long: head = "PERSECUCIÓN · %d m" % int(R.length)
	else: head = "RIVAL NIVEL %d" % (lvl + (0 if (R.phase == "done" and R.result["win"]) else 1))
	UI.text(ctx, head, 1240, 62, {"size": 22, "align": "right", "color": "#cfd3ff"})

	if R.heist:
		pass
	elif env["start"] == "lights":
		if R.phase == "intro" or R.phase == "countdown" or (R.phase == "run" and R.clock < 0.9):
			HUD.lights(ctx, R.ambers, R.phase == "run")
	elif R.phase == "countdown" or R.phase == "run":
		HUD.count_number(ctx, R.ambers, R.phase == "run", R.clock)
	if R.phase == "countdown" and not p.launched:
		UI.text(ctx, "Mantén ACELERAR para subir las RPM · mantenlas en la zona verde y sal con la señal", 640, 196, {"size": 17, "align": "center", "color": "#cfd3ff", "weight": 600})
	HUD.draw_toast(ctx, dt)

	if R.phase == "done" and ((p.off and p.off_t > 0.9) or R.done_t > (1.4 if R.heist else 7.0)):
		result_overlay(R)
	if pr(KEY_ESCAPE): go("menu")

func _row_text(x: float, w: float, y: float, k: String, v: String) -> void:
	UI.text(ctx, k, x + 40, y, {"size": 20, "color": "#9aa0c8", "weight": 600})
	UI.text(ctx, v, x + w - 40, y, {"size": 22, "align": "right"})

func result_buttons(x: float, w: float, by2: float, label: String, color: String) -> void:
	if UI.button(ctx, x + 30, by2, w - 60, 56, label, {"color": color, "size": 24}) or enter_pressed(): start_race()
	if UI.button(ctx, x + 30, by2 + 64, (w - 80) / 2, 50, "GARAJE", {"size": 22}): go("garage")
	if UI.button(ctx, x + 50 + (w - 80) / 2, by2 + 64, (w - 80) / 2, 50, "MENÚ", {"size": 22}): go("menu")

func heist_result(R: Race) -> void:
	var res: Dictionary = R.result
	if res["busted"]: HUD.jail(ctx, app["t"])
	var x := 390.0; var y := 100.0; var w := 500.0
	UI.panel(ctx, x, y, w, 470)
	var ok: bool = res["win"] and not res["busted"]
	UI.text(ctx, "¡ARRESTADO!" if res["busted"] else ("¡ESCAPASTE!" if ok else "FALLASTE"), 640, y + 66, {"size": 54, "align": "center", "italic": true,
		"color": "#3dff7a" if ok else "#ff2d4f", "glow": "#3dff7a" if ok else "#ff2d4f"})
	UI.text(ctx, "La policía te quitó la mochila y te mandó a la cárcel" if res["busted"] else "Nadie te encontró en el escondite", 640, y + 96, {"size": 16, "align": "center", "color": "#cfd3ff", "weight": 600})
	var lost := int(roundf((1.0 - res["frac"]) * 100.0))
	var rows := [["Botín del banco", "$ " + HUD.money(res["lootBase"])], ["Botín perdido", "%d %%" % lost], ["Tiempo de huida", "%.1f s" % res["time"]], ["Velocidad máxima", "%d km/h" % int(roundf(res["top"]))]]
	for i in range(rows.size()): _row_text(x, w, y + 150 + i * 36, rows[i][0], rows[i][1])
	var py := y + 318
	var neg: bool = res["prize"] < 0
	UI.text(ctx, "Multa" if neg else "Ganancia", x + 40, py, {"size": 24, "color": "#cfd3ff"})
	UI.text(ctx, ("- $" if neg else "+ $") + HUD.money(absf(res["prize"])), x + w - 40, py + 2, {"size": 36, "align": "right", "color": "#ff2d4f" if neg else "#3dff7a", "glow": "#ff2d4f" if neg else "#3dff7a"})
	result_buttons(x, w, y + 346, "OTRO ATRACO", "#ffd400")

func result_overlay(R: Race) -> void:
	if R.result["mode"] == "heist":
		heist_result(R); return
	var res: Dictionary = R.result; var is_long: bool = res["mode"] == "long"
	if res["busted"]: HUD.jail(ctx, app["t"])
	var x := 370.0 if is_long else 390.0; var y := 56.0 if is_long else 100.0; var w := 540.0 if is_long else 500.0
	UI.panel(ctx, x, y, w, 548 if is_long else 470)
	var title: String
	if res["busted"]: title = "¡ARRESTADO!"
	elif is_long: title = "POSICIÓN %dº" % res["pos"]
	else: title = "¡VICTORIA!" if res["win"] else "DERROTA"
	var good: bool = res["win"] and not res["busted"]
	UI.text(ctx, title, 640, y + 66, {"size": 50 if is_long else 56, "align": "center", "italic": true, "color": "#ffd400" if good else "#ff2d4f", "glow": "#ffa600" if good else "#ff2d4f"})
	if res["busted"]: UI.text(ctx, "La policía te mandó a la cárcel", 640, y + 96, {"size": 18, "align": "center", "color": "#cfd3ff", "weight": 600})
	var grade: String = {"perfect": "Perfecto", "good": "Bueno", "ok": "Normal", "slow": "Lento", "spin": "Patinaste"}.get(res["grade"], "—")
	var rows: Array; var by: float
	if is_long:
		var st := R.standings()
		for i in range(st.size()):
			var r: Racer = st[i]
			var ry := y + 130 + i * 34
			ctx.fill_style = "#555a6a" if r.busted else r.color; ctx.begin_path(); ctx.arc(x + 44, ry - 7, 8, 0, TAU); ctx.fill()
			UI.text(ctx, "%dº  %s" % [i + 1, r.name], x + 64, ry, {"size": 20, "color": "#ffd400" if r.is_player else "#fff"})
			var rt := "ARRESTADO" if r.busted else (("%.2f s" % r.finish_time) if r.finished else "en pista")
			UI.text(ctx, rt, x + w - 40, ry, {"size": 20, "align": "right", "color": "#ff2d4f" if r.busted else "#cfd3ff"})
		rows = [["Velocidad máxima", "%d km/h" % int(roundf(res["top"]))], ["Lanzamiento", grade]]
		by = y + 290
	else:
		var tm := "No terminaste"
		if res["time"] != null: tm = "%.2f s" % res["time"] + ("  ¡RÉCORD!" if res.get("record", false) else "")
		rows = [["Tu tiempo", tm], ["Rival", ("%.2f s" % res["rivalTime"]) if res["rivalTime"] != null else "—"],
			["Velocidad máxima", "%d km/h" % int(roundf(res["top"]))], ["Lanzamiento", grade]]
		by = y + 130
	for i in range(rows.size()): _row_text(x, w, by + i * 36, rows[i][0], rows[i][1])
	var py := y + (392 if is_long else 310)
	var neg: bool = res["prize"] < 0
	UI.text(ctx, "Multa" if neg else "Premio", x + 40, py, {"size": 24, "color": "#cfd3ff"})
	UI.text(ctx, ("- $" if neg else "+ $") + HUD.money(absf(res["prize"])), x + w - 40, py + 2, {"size": 34, "align": "right", "color": "#ff2d4f" if neg else "#ffd400", "glow": "#ff2d4f" if neg else "#ffa600"})
	result_buttons(x, w, y + (418 if is_long else 340), "SIGUIENTE CARRERA", "#3dff7a")

# ======================= PRUEBAS POR CAPTURA =======================
var cap: AudioEffectCapture
var cap_peak := 0.0
var cap_sum := 0.0
var cap_n := 0
func _setup_shot() -> void:
	cap = AudioEffectCapture.new(); AudioServer.add_bus_effect(0, cap)
	var parts := shot_scene.split(",")
	match parts[0]:
		"menu": pass
		"garage": app["scene"] = "garage"; app["garage_idx"] = int(parts[1]) if parts.size() > 1 else 0
		"settings": app["scene"] = "settings"
		"engines": app["scene"] = "engines"; app["eng_idx"] = int(parts[1]) if parts.size() > 1 else 0
		"duel", "long", "heist":
			app["mode"] = parts[0]; app["scene"] = "race"; start_race()
			if parts.size() > 1: D["scene"] = parts[1]

func _shot_tick() -> void:
	shot_frames += 1
	while cap.get_frames_available() > 0:
		var fr := cap.get_buffer(mini(cap.get_frames_available(), 1024))
		for v in fr:
			cap_peak = maxf(cap_peak, absf(v.x)); cap_sum += v.x * v.x; cap_n += 1
	var parts := shot_scene.split(",")
	var last := 120
	if parts.size() > 2: last = int(parts[2])
	if app["scene"] == "race" and app["race"] != null:
		if shot_frames == 3: GInput.pressed[KEY_ENTER] = true      # salta la cinemática
		if shot_frames > 4:
			GInput.keys[KEY_SPACE] = true
			if shot_frames % 90 < 45: GInput.keys[KEY_SHIFT] = true
			else: GInput.keys.erase(KEY_SHIFT)
			if parts[0] != "duel" and shot_frames % 70 == 0: GInput.pressed[KEY_UP if (shot_frames / 70) % 2 == 0 else KEY_DOWN] = true
	if shot_frames == last:
		print("audio peak=", snappedf(cap_peak, 0.001), " rms=", snappedf(sqrt(cap_sum / maxf(1, cap_n)), 0.001))
		print("script ms/frame=", snappedf(_acc_us / 1000.0 / shot_frames, 0.01))
		print("T=", snappedf(app["t"], 0.01), " phase=", app["race"].phase if app["race"] != null else "-")
		get_viewport().get_texture().get_image().save_png("res://shot.png")
		get_tree().quit()
