class_name HUD
extends RefCounted
# Interfaz durante la carrera (puerto de hud.js)

static var toast_state = null

static func toast(text: String, color: String = "#fff", dur: float = 1.7) -> void:
	toast_state = {"text": text, "color": color, "dur": dur, "age": 0.0}

static func draw_toast(ctx: Ctx, dt: float) -> void:
	if toast_state == null: return
	var t: Dictionary = toast_state
	t["age"] += dt
	if t["age"] > t["dur"]:
		toast_state = null; return
	var pop := 1.0 + 0.35 * maxf(0.0, 1.0 - t["age"] * 5)
	ctx.save()
	ctx.global_alpha = minf(1.0, (t["dur"] - t["age"]) / 0.4)
	ctx.translate(Cfg.W / 2.0, 270); ctx.scale(pop, pop)
	UI.text(ctx, t["text"], 0, 0, {"size": 46, "align": "center", "color": t["color"], "glow": t["color"], "italic": true})
	ctx.restore()

static func base(ctx: Ctx) -> void:
	var g := ctx.create_linear_gradient(0, Cfg.ROAD_BOTTOM, 0, Cfg.H)
	g.add_stop(0, "#0e0820"); g.add_stop(1, "#05020c")
	ctx.fill_style = g
	ctx.fill_rect(0, Cfg.ROAD_BOTTOM, Cfg.W, Cfg.H - Cfg.ROAD_BOTTOM)

static func timer(ctx: Ctx, secs: float) -> void:
	UI.text(ctx, "%.2f s" % secs, 40, 62, {"size": 44, "glow": "#19d3ff", "italic": true})

static func progress(ctx: Ctx, list: Array, length: float) -> void:
	var x := 340.0; var y := 34.0; var w := 600.0
	var player = list[list.size() - 1]
	ctx.save()
	UI.rrect(ctx, x, y, w, 8, 4); ctx.fill_style = "rgba(255,255,255,.15)"; ctx.fill()
	UI.rrect(ctx, x, y, maxf(8.0, w * clampf(player.dist / length, 0, 1)), 8, 4)
	var g := ctx.create_linear_gradient(x, 0, x + w, 0)
	g.add_stop(0, "#19d3ff"); g.add_stop(1, "#ff2d6f")
	ctx.fill_style = g; ctx.fill()
	for i in range(4):
		ctx.fill_style = "#fff" if i % 2 == 1 else "#111"; ctx.fill_rect(x + w + 4, y - 4 + i * 4, 5, 4)
	for i in range(list.size()):
		var r = list[i]
		var last := i == list.size() - 1
		ctx.fill_style = "#555a6a" if r.busted else r.color
		ctx.stroke_style = "#fff"; ctx.line_width = 2
		ctx.begin_path(); ctx.arc(x + w * clampf(r.dist / length, 0, 1), y + 4, 9 if last else 7, 0, TAU); ctx.fill(); ctx.stroke()
	ctx.restore()
	UI.text(ctx, "0 m", x, y + 30, {"size": 13, "color": "#9aa0c8", "weight": 600})
	UI.text(ctx, "%d m" % int(length), x + w, y + 30, {"size": 13, "color": "#9aa0c8", "weight": 600, "align": "right"})

static func _hits(ctx: Ctx, bx: float, by: float, hits: int) -> void:
	for i in range(3):
		ctx.save()
		ctx.begin_path(); ctx.arc(bx + i * 22, by, 7, 0, TAU)
		if i < hits:
			ctx.fill_style = "#ff2040"; ctx.shadow_color = Ctx.color("#ff2040"); ctx.shadow_blur = 10; ctx.fill()
		else:
			ctx.stroke_style = "#6a6f88"; ctx.line_width = 2; ctx.stroke()
		ctx.restore()

static func position(ctx: Ctx, pos: int, total: int, hits: int) -> void:
	UI.panel(ctx, 40, 78, 190, 62)
	UI.text(ctx, "%dº" % pos, 58, 124, {"size": 40, "glow": "#ffd400", "color": "#ffd400", "italic": true})
	UI.text(ctx, "/ %d" % total, 112, 122, {"size": 18, "color": "#9aa0c8"})
	UI.text(ctx, "ARRESTO", 160, 104, {"size": 11, "align": "center", "color": "#9aa0c8", "weight": 600})
	_hits(ctx, 138, 122, hits)

static func _money(n: float) -> String:
	var s := str(int(roundf(n)))
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out; c += 1
		if c % 3 == 0 and i > 0: out = "." + out
	return out

static func money(n: float) -> String:
	return _money(n)

static func heist_box(ctx: Ctx, hits: int, amount: float, frac: float, left: float, flash: float) -> void:
	UI.panel(ctx, 40, 78, 300, 116)
	UI.text(ctx, "BOTÍN", 58, 100, {"size": 12, "color": "#9aa0c8", "weight": 600})
	UI.text(ctx, "$ " + _money(amount), 58, 138, {"size": 38, "italic": true, "color": "#ff7a7a" if flash > 0 else "#7cff9c", "glow": "#ff2040" if flash > 0 else "#3dff7a"})
	UI.rrect(ctx, 58, 150, 150, 8, 4); ctx.fill_style = "rgba(255,255,255,.15)"; ctx.fill()
	UI.rrect(ctx, 58, 150, maxf(6.0, 150 * frac), 8, 4)
	ctx.fill_style = "#3dff7a" if frac > 0.55 else ("#ffd400" if frac > 0.35 else "#ff4d6d"); ctx.fill()
	UI.text(ctx, "ARRESTO", 282, 100, {"size": 11, "align": "center", "color": "#9aa0c8", "weight": 600})
	_hits(ctx, 256, 126, hits)
	UI.text(ctx, "ESCONDITE a %d m" % maxi(0, int(roundf(left))), 58, 182, {"size": 15, "color": "#3dff7a", "weight": 700})

static func tach(ctx: Ctx, cx: float, cy: float, r: float, rpm: float, kmh: float, gear: int, zone: bool, off: bool) -> void:
	var a0 := PI * 0.75; var span := PI * 1.5
	var arc_f := func(v0: float, v1: float, rad: float, color, lw: float):
		ctx.stroke_style = color; ctx.line_width = lw
		ctx.begin_path(); ctx.arc(cx, cy, rad, a0 + span * v0, a0 + span * v1); ctx.stroke()
	ctx.save()
	var bg := ctx.create_radial_gradient(cx, cy, r * 0.2, cx, cy, r)
	bg.add_stop(0, "#1a1030"); bg.add_stop(1, "#08040f")
	ctx.fill_style = bg; ctx.begin_path(); ctx.arc(cx, cy, r, 0, TAU); ctx.fill()
	ctx.stroke_style = "#555a6a" if off else "#19d3ff"; ctx.line_width = 3; ctx.stroke()
	arc_f.call(0.88, 1.0, r - 8, "#ff2d4f", 5)
	if zone: arc_f.call(0.58, 0.88, r - 8, "#3dff7a", 5)
	ctx.stroke_style = "rgba(255,255,255,.55)"; ctx.line_width = 2
	for i in range(11):
		var a := a0 + span * (i / 10.0)
		ctx.begin_path()
		ctx.move_to(cx + cos(a) * (r - 24), cy + sin(a) * (r - 24))
		ctx.line_to(cx + cos(a) * (r - 16), cy + sin(a) * (r - 16))
		ctx.stroke()
	var na := a0 + span * clampf(rpm, 0, 1)
	ctx.stroke_style = "#ff5a8a"; ctx.line_width = 3; ctx.shadow_color = Ctx.color("#ff2d6f"); ctx.shadow_blur = 10
	ctx.begin_path(); ctx.move_to(cx, cy); ctx.line_to(cx + cos(na) * (r - 14), cy + sin(na) * (r - 14)); ctx.stroke()
	ctx.shadow_blur = 0
	ctx.fill_style = "#ff5a8a"; ctx.begin_path(); ctx.arc(cx, cy, 5, 0, TAU); ctx.fill()
	ctx.restore()
	UI.text(ctx, str(int(roundf(kmh))), cx, cy + 20, {"size": 26, "align": "center", "base": "middle"})
	UI.text(ctx, "km/h", cx, cy + 36, {"size": 11, "align": "center", "base": "middle", "color": "#9aa0c8", "weight": 600})
	UI.text(ctx, "OFF" if off else "D%d" % (gear + 1), cx, cy + 52, {"size": 15, "align": "center", "base": "middle", "color": "#ff2d4f" if off else "#ffd400"})

static func lights(ctx: Ctx, ambers: int, green: bool) -> void:
	var x := 640.0; var y := 100.0
	UI.panel(ctx, x - 150, y - 36, 300, 72)
	for i in range(4):
		var lx := x - 105 + i * 70
		var lit: bool = (i < ambers and not green) if i < 3 else green
		var col := "#ffb300" if i < 3 else "#2bff7a"
		ctx.save()
		ctx.begin_path(); ctx.arc(lx, y, 22, 0, TAU)
		ctx.fill_style = col if lit else "#241a33"
		if lit:
			ctx.shadow_color = Ctx.color(col); ctx.shadow_blur = 24
		ctx.fill()
		ctx.restore()

static func count_number(ctx: Ctx, ambers: int, green: bool, clock: float) -> void:
	var s := ""; var col := "#ffd400"
	if green:
		if clock < 1.1:
			s = "¡YA!"; col = "#3dff7a"
	elif ambers > 0:
		s = str(4 - ambers)
	if s != "":
		UI.text(ctx, s, 640, 138, {"size": 96, "align": "center", "italic": true, "color": col, "glow": col})

static func _control_button(ctx: Ctx, z: Rect2, label: String, key: String, on: bool, color: String, fill) -> void:
	ctx.save()
	UI.rrect(ctx, z.position.x, z.position.y, z.size.x, z.size.y, 14)
	ctx.fill_style = Draw.alpha(color, 0.4) if on else Ctx.color("rgba(20,10,45,.85)")
	ctx.fill()
	if fill != null:
		ctx.clip()
		ctx.fill_style = Draw.alpha(color, 0.35)
		ctx.fill_rect(z.position.x, z.position.y, z.size.x * clampf(fill, 0, 1), z.size.y)
	ctx.restore()
	ctx.save()
	UI.rrect(ctx, z.position.x, z.position.y, z.size.x, z.size.y, 14)
	ctx.stroke_style = color; ctx.line_width = 4 if on else 2
	if on:
		ctx.shadow_color = Ctx.color(color); ctx.shadow_blur = 18
	ctx.stroke()
	ctx.restore()
	UI.text(ctx, label, z.position.x + 22, z.position.y + z.size.y / 2 + 1, {"size": 24, "base": "middle"})
	UI.text(ctx, key, z.position.x + z.size.x - 18, z.position.y + z.size.y / 2 + 1, {"size": 14, "base": "middle", "align": "right", "color": "#9aa0c8", "weight": 600})

static func controls(ctx: Ctx, p, gas_on: bool, nitro_on: bool) -> void:
	_control_button(ctx, Cfg.TOUCH["gas"], "ACELERAR", "ESPACIO", gas_on, "#3dff7a", null)
	_control_button(ctx, Cfg.TOUCH["nitro"], "NITRO", "SHIFT", nitro_on, "#19d3ff", p.nitro_left / p.stats["nitroCap"])

static func lane_buttons(ctx: Ctx) -> void:
	for pr in [[Cfg.TOUCH["laneUp"], -1], [Cfg.TOUCH["laneDown"], 1]]:
		var z: Rect2 = pr[0]; var d: int = pr[1]
		ctx.save()
		UI.rrect(ctx, z.position.x, z.position.y, z.size.x, z.size.y, 14)
		ctx.fill_style = "rgba(20,10,45,.85)"; ctx.fill()
		ctx.stroke_style = "#b266ff"; ctx.line_width = 2; ctx.stroke()
		var cx := z.position.x + z.size.x / 2; var cy := z.position.y + z.size.y / 2
		ctx.fill_style = "#fff"; ctx.begin_path()
		if d < 0:
			ctx.move_to(cx - 14, cy + 9); ctx.line_to(cx + 14, cy + 9); ctx.line_to(cx, cy - 11)
		else:
			ctx.move_to(cx - 14, cy - 9); ctx.line_to(cx + 14, cy - 9); ctx.line_to(cx, cy + 11)
		ctx.fill()
		ctx.restore()

static func police_banner(ctx: Ctx, t: float) -> void:
	var red := int(floorf(t * 6)) % 2 == 0
	UI.text(ctx, "¡POLICÍA!", 640, 205, {"size": 40, "align": "center", "italic": true, "color": "#ff2040" if red else "#4a8cff", "glow": "#ff2040" if red else "#4a8cff"})

static func jail(ctx: Ctx, t: float) -> void:
	ctx.save()
	ctx.fill_style = "rgba(0,0,0,.5)"; ctx.fill_rect(0, 0, Cfg.W, Cfg.H)
	var x := 40
	while x < Cfg.W:
		ctx.fill_style = "#15151f"; ctx.fill_rect(x, 0, 18, Cfg.H)
		ctx.fill_style = "#3a3a4a"; ctx.fill_rect(x + 3, 0, 4, Cfg.H)
		x += 88
	ctx.fill_style = "#15151f"; ctx.fill_rect(0, 150, Cfg.W, 16); ctx.fill_rect(0, 580, Cfg.W, 16)
	var flip := int(floorf(t * 4)) % 2
	var g := ctx.create_linear_gradient(0, 0, Cfg.W, 0)
	g.add_stop(0, "rgba(255,32,64,.3)" if flip == 1 else "rgba(40,110,255,.3)")
	g.add_stop(0.5, "rgba(0,0,0,0)")
	g.add_stop(1, "rgba(40,110,255,.3)" if flip == 1 else "rgba(255,32,64,.3)")
	ctx.fill_style = g; ctx.fill_rect(0, 0, Cfg.W, Cfg.H)
	ctx.restore()
