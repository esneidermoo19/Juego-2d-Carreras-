class_name Draw
extends RefCounted
# Autos, motos y efectos de pantalla (puerto de draw.js). El escenario vive en Scenery.

const PPM := Cfg.PPM

static func hash_n(n: float) -> float:
	var x := sin(n * 127.1 + 311.7) * 43758.5453
	return x - floorf(x)

# ---------- Color ----------
static func shade(hex, amt: float) -> Color:
	var c := Ctx.color(hex)
	var tg := 0.0 if amt < 0.0 else 1.0
	var p := absf(amt)
	return Color(c.r + (tg - c.r) * p, c.g + (tg - c.g) * p, c.b + (tg - c.b) * p, c.a)

static func alpha(hex, a: float) -> Color:
	var c := Ctx.color(hex)
	return Color(c.r, c.g, c.b, a)

# ---------- Efectos de pantalla ----------
static func speed_lines(ctx: Ctx, amt: float, t: float) -> void:
	if amt < 0.03:
		return
	ctx.save()
	ctx.stroke_style = "#fff"; ctx.line_width = 2
	for i in range(28):
		var sp := 1400 + hash_n(i) * 1600
		var ln := 80 + hash_n(i + 60) * 220
		var x := Cfg.W + ln - fposmod(t * sp + hash_n(i + 20) * Cfg.W * 2, Cfg.W + ln * 2)
		var y := Cfg.ROAD_TOP - 120 + hash_n(i + 90) * (Cfg.ROAD_BOTTOM - Cfg.ROAD_TOP + 160)
		ctx.global_alpha = amt * (0.1 + hash_n(i + 7) * 0.25)
		ctx.begin_path(); ctx.move_to(x, y); ctx.line_to(x + ln, y); ctx.stroke()
	ctx.restore()

static func vignette(ctx: Ctx, nitro: float) -> void:
	var W := float(Cfg.W); var H := float(Cfg.H)
	var g := ctx.create_radial_gradient(W / 2, H / 2, H * 0.4, W / 2, H / 2, H * 0.95)
	g.add_stop(0, "rgba(0,0,0,0)"); g.add_stop(1, "rgba(0,0,0,0.6)")
	ctx.fill_style = g; ctx.fill_rect(0, 0, W, H)
	if nitro > 0.02:
		var g2 := ctx.create_radial_gradient(W / 2, H / 2, H * 0.35, W / 2, H / 2, H * 0.9)
		g2.add_stop(0, "rgba(25,211,255,0)"); g2.add_stop(1, "rgba(25,211,255,%f)" % (0.35 * nitro))
		ctx.fill_style = g2; ctx.fill_rect(0, 0, W, H)

static func police_alert(ctx: Ctx, a: float, t: float) -> void:
	var flip := int(floorf(t * 6)) % 2
	var A := "255,32,64" if flip == 1 else "40,110,255"
	var B := "40,110,255" if flip == 1 else "255,32,64"
	var g := ctx.create_linear_gradient(0, 0, 280, 0)
	g.add_stop(0, "rgba(%s,%f)" % [A, 0.4 * a]); g.add_stop(1, "rgba(%s,0)" % A)
	ctx.fill_style = g; ctx.fill_rect(0, 0, 280, Cfg.H)
	var g2 := ctx.create_linear_gradient(Cfg.W, 0, Cfg.W - 280, 0)
	g2.add_stop(0, "rgba(%s,%f)" % [B, 0.4 * a]); g2.add_stop(1, "rgba(%s,0)" % B)
	ctx.fill_style = g2; ctx.fill_rect(Cfg.W - 280, 0, 280, Cfg.H)

# ---------- Rueda de auto ----------
static func wheel_at(ctx: Ctx, cx: float, cy: float, r: float, ang: float, color, sc: float) -> void:
	ctx.fill_style = "#0c0c12"
	ctx.begin_path(); ctx.arc(cx, cy, r, 0, TAU); ctx.fill()
	ctx.fill_style = "#c9cdd8"
	ctx.begin_path(); ctx.arc(cx, cy, r * 0.62, 0, TAU); ctx.fill()
	ctx.stroke_style = color; ctx.line_width = 1.5 * sc
	ctx.begin_path(); ctx.arc(cx, cy, r * 0.64, 0, TAU); ctx.stroke()
	ctx.stroke_style = "#5b6070"; ctx.line_width = 2 * sc
	for i in range(5):
		var a := ang + i * TAU / 5.0
		ctx.begin_path(); ctx.move_to(cx, cy); ctx.line_to(cx + cos(a) * r * 0.58, cy + sin(a) * r * 0.58); ctx.stroke()
	ctx.fill_style = "#2a2d38"
	ctx.begin_path(); ctx.arc(cx, cy, r * 0.16, 0, TAU); ctx.fill()

# ---------- Motos ----------
const BIKE_RIDE := {
	"naked": {"hip": [0.64, -0.93], "bar": [1.37, -1.17], "peg": [0.82, -0.40], "a0": 1.0, "a1": 0.78, "hump": 0.0},
	"sport": {"hip": [0.58, -0.98], "bar": [1.31, -1.07], "peg": [0.80, -0.42], "a0": 0.72, "a1": 0.30, "hump": 1.0},
	"super": {"hip": [0.55, -1.00], "bar": [1.29, -1.05], "peg": [0.78, -0.44], "a0": 0.58, "a1": 0.20, "hump": 1.3},
}

# Cinemática inversa de dos segmentos: devuelve la articulación (rodilla/codo); dir = +1 hacia abajo/adelante
static func ik2(p0: Array, p1: Array, l1: float, l2: float, dir: int) -> Array:
	var dx: float = p1[0] - p0[0]; var dy: float = p1[1] - p0[1]
	var dd := minf(sqrt(dx * dx + dy * dy), l1 + l2 - 0.001)
	if dd == 0.0: dd = 0.001
	var a := (l1 * l1 - l2 * l2 + dd * dd) / (2 * dd)
	var h := sqrt(maxf(0.0, l1 * l1 - a * a))
	var ux := dx / dd; var uy := dy / dd
	var mx: float = p0[0] + ux * a; var my: float = p0[1] + uy * a
	var c1 := [mx - uy * h, my + ux * h]
	var c2 := [mx + uy * h, my - ux * h]
	if dir > 0:
		return c1 if c1[1] > c2[1] else c2
	return c1 if c1[0] > c2[0] else c2

static func _line(ctx: Ctx, s: float, x1: float, y1: float, x2: float, y2: float, w: float, col) -> void:
	ctx.stroke_style = col; ctx.line_width = w; ctx.line_cap = "round"
	ctx.begin_path(); ctx.move_to(x1 * s, y1 * s); ctx.line_to(x2 * s, y2 * s); ctx.stroke()
	ctx.line_cap = "butt"

static func _poly(ctx: Ctx, s: float, pts: Array, fill) -> void:
	ctx.fill_style = fill; ctx.begin_path()
	for i in range(pts.size()):
		if i == 0: ctx.move_to(pts[i][0] * s, pts[i][1] * s)
		else: ctx.line_to(pts[i][0] * s, pts[i][1] * s)
	ctx.close_path(); ctx.fill()

static func _path_pts(ctx: Ctx, s: float, pts: Array) -> void:
	ctx.begin_path()
	for i in range(pts.size()):
		if i == 0: ctx.move_to(pts[i][0] * s, pts[i][1] * s)
		else: ctx.line_to(pts[i][0] * s, pts[i][1] * s)
	ctx.close_path()

static func bike(ctx: Ctx, o: Dictionary) -> void:
	var x: float = o["x"]; var y: float = o["y"]; var sh: Dictionary = o["shape"]
	var scale: float = o.get("scale", 1.0); var wheel: float = o.get("wheel", 0.0); var squat: float = o.get("squat", 0.0)
	var flame: float = o.get("flame", 0.0); var jitter: float = o.get("jitter", 0.0); var lights: bool = o.get("lights", true)
	var brake: bool = o.get("brake", false); var t: float = o.get("t", 0.0); var heat: float = o.get("heat", 0.0)
	var driver: bool = o.get("driver", true); var shift: float = o.get("shift", 0.0); var tuck: float = o.get("tuck", 0.4)
	var wh: float = o.get("wheelie", 0.0); var hop: float = o.get("hop", 0.0); var bag: bool = o.get("bag", false)
	var k: float = sh["len"] / 2.1
	var s := PPM * scale * k
	var L := 2.1 * s
	var r: float = sh.get("wheel", 0.33) * s
	var R: Dictionary = sh["rider"]
	var st: String = sh.get("fairing", "sport")
	var G: Dictionary = BIKE_RIDE[st]
	var paint: String = sh.get("paint", "#c4161f")
	var rx := L * 0.17; var fx := L * 0.83
	var jy := sin(t * 70) * jitter * 0.9 * scale if jitter != 0.0 else 0.0
	var hop_y := absf(sin(t * 9)) * 0.06 * s * hop if hop != 0.0 else 0.0
	var hop_x := sin(t * 4.5) * 0.07 * s * hop if hop != 0.0 else 0.0
	var m := func(v): return v * s
	var line := func(x1, y1, x2, y2, w, col): _line(ctx, s, x1, y1, x2, y2, w, col)
	var poly := func(pts, fill): _poly(ctx, s, pts, fill)
	var pg := func(y0, y1):
		var g := ctx.create_linear_gradient(0, y0 * s, 0, y1 * s)
		g.add_stop(0, shade(paint, 0.4)); g.add_stop(0.5, paint); g.add_stop(1, shade(paint, -0.45))
		return g

	ctx.save()
	ctx.fill_style = "rgba(0,0,0,0.45)"
	ctx.begin_path(); ctx.ellipse(x - L / 2, y + 2, L * 0.55, 5 * scale, 0, 0, TAU); ctx.fill()
	ctx.save(); ctx.translate(x - L / 2, y); ctx.scale(1, 0.16)
	var ug := ctx.create_radial_gradient(0, 0, 0, 0, 0, L * 0.6)
	ug.add_stop(0, alpha(paint, 0.55)); ug.add_stop(1, alpha(paint, 0))
	ctx.fill_style = ug; ctx.begin_path(); ctx.arc(0, 0, L * 0.6, 0, TAU); ctx.fill(); ctx.restore()

	ctx.translate(x - L + hop_x, y + jy - hop_y)
	var ex_y := -0.46 * s
	if flame > 0.05:
		var ln := (0.9 + randf() * 0.5) * s * 1.8 * flame
		var fg := ctx.create_linear_gradient(0, 0, -ln, 0)
		fg.add_stop(0, "#ffffff"); fg.add_stop(0.4, "#5fd0ff"); fg.add_stop(1, "rgba(40,80,255,0)")
		ctx.global_composite_operation = "lighter"; ctx.fill_style = fg
		ctx.begin_path(); ctx.move_to(0, ex_y - 0.07 * s); ctx.line_to(-ln, ex_y); ctx.line_to(0, ex_y + 0.07 * s); ctx.fill()
		ctx.global_composite_operation = "source-over"
	if lights:
		var bg := ctx.create_linear_gradient(L, 0, L + 240 * scale, 0)
		bg.add_stop(0, "rgba(255,240,180,.26)"); bg.add_stop(1, "rgba(255,240,180,0)")
		ctx.fill_style = bg; ctx.begin_path(); ctx.move_to(L, -m.call(0.86)); ctx.line_to(L + 240 * scale, -m.call(0.95)); ctx.line_to(L + 240 * scale, -m.call(0.2)); ctx.line_to(L, -m.call(0.74)); ctx.fill()
	# caballito (wh > 0) o invertido (wh < 0: gira sobre la rueda delantera)
	var pitch := (wh * 0.40 if wh >= 0.0 else wh * 0.46) - minf(0.0, squat) * 0.04 + (sin(t * 9) * 0.05 * hop if hop != 0.0 else 0.0)
	var pv := fx if wh < 0.0 else rx
	ctx.translate(pv, 0); ctx.rotate(-pitch); ctx.translate(-pv, 0)

	var rim: String = sh.get("rim", "#c9cdd8")
	var tire := func(cx, cy, ang):
		ctx.fill_style = "#0a0a10"; ctx.begin_path(); ctx.arc(cx, cy, r, 0, TAU); ctx.fill()
		ctx.stroke_style = rim; ctx.line_width = 2.2 * scale; ctx.begin_path(); ctx.arc(cx, cy, r * 0.68, 0, TAU); ctx.stroke()
		ctx.stroke_style = shade(rim, -0.35); ctx.line_width = (1.1 if st == "naked" else 2.4) * scale
		var n := 10 if st == "naked" else 5
		for i in range(n):
			var a: float = ang + i * TAU / n
			ctx.begin_path(); ctx.move_to(cx, cy); ctx.line_to(cx + cos(a) * r * 0.66, cy + sin(a) * r * 0.66); ctx.stroke()
		ctx.fill_style = "#2a2d38"; ctx.begin_path(); ctx.arc(cx, cy, r * 0.14, 0, TAU); ctx.fill()
	tire.call(rx, -r, wheel)
	var hub_r := [rx / s, -r / s]; var hub_f := [fx / s, -r / s]

	var h := minf(1.0, heat)
	var can: Color
	if h > 0.05:
		can = Color8(int(round(120 + 135 * h)), int(round(70 + 20 * h - 40 * h * h)), int(round(50 - 40 * h)))
	else:
		can = Ctx.color("#b8bcc8" if st == "naked" else "#5a5f6e")
	if st == "naked":
		line.call(1.05, -0.38, 0.85, -0.30, m.call(0.06), "#9aa0b0"); line.call(0.85, -0.30, 0.45, -0.40, m.call(0.075), "#9aa0b0")
		line.call(0.45, -0.40, 0.04, -0.52, m.call(0.12), can)
	elif st == "sport":
		line.call(1.0, -0.32, 0.55, -0.34, m.call(0.08), "#9aa0b0"); line.call(0.55, -0.34, 0.03, -0.44, m.call(0.12), can)
	else:
		line.call(0.95, -0.34, 0.45, -0.52, m.call(0.07), "#9aa0b0"); line.call(0.45, -0.52, 0.02, -0.50, m.call(0.10), can); line.call(0.40, -0.44, 0.0, -0.42, m.call(0.07), can)
	if h > 0.05:
		ctx.global_composite_operation = "lighter"
		var gl := ctx.create_radial_gradient(m.call(0.06), ex_y, 0, m.call(0.06), ex_y, m.call(0.45))
		gl.add_stop(0, "rgba(255,90,20,%f)" % (0.55 * h)); gl.add_stop(1, "rgba(255,60,0,0)")
		ctx.fill_style = gl; ctx.begin_path(); ctx.arc(m.call(0.06), ex_y, m.call(0.45), 0, TAU); ctx.fill()
		ctx.global_composite_operation = "source-over"
	line.call(hub_r[0], hub_r[1], 0.92, -0.48, m.call(0.12 if st == "super" else 0.07), "#d8b04a" if st == "super" else "#3a3e4c")
	ctx.fill_style = "#2a2d38"; ctx.begin_path(); ctx.round_rect(m.call(0.68), -m.call(0.74), m.call(0.46), m.call(0.46), m.call(0.07)); ctx.fill()
	ctx.fill_style = "#4a4f60"; ctx.fill_rect(m.call(0.74), -m.call(0.70), m.call(0.34), m.call(0.07)); ctx.fill_rect(m.call(0.74), -m.call(0.60), m.call(0.34), m.call(0.06))
	ctx.fill_style = "#1a1c24"; ctx.begin_path(); ctx.arc(m.call(0.82), -m.call(0.45), m.call(0.12), 0, TAU); ctx.fill()
	if st == "naked":
		ctx.fill_style = "#3a3e4c"; ctx.fill_rect(m.call(1.14), -m.call(0.78), m.call(0.10), m.call(0.34))
		ctx.stroke_style = "#8a90a0"; ctx.line_width = 1 * scale
		for i in range(4):
			ctx.begin_path(); ctx.move_to(m.call(1.14), -m.call(0.76 - i * 0.08)); ctx.line_to(m.call(1.24), -m.call(0.76 - i * 0.08)); ctx.stroke()
		var fr: String = sh.get("frame", "#d9dde8")
		line.call(1.48, -1.0, 0.92, -0.62, m.call(0.045), fr); line.call(1.44, -0.92, 0.80, -0.56, m.call(0.04), fr)
		line.call(0.92, -0.62, 0.40, -0.88, m.call(0.04), fr); line.call(1.12, -0.80, 0.62, -0.86, m.call(0.035), fr)

	var head := [1.50, -1.00]
	tire.call(fx, -r, wheel)
	line.call(head[0], head[1], hub_f[0] + 0.02, hub_f[1], m.call(0.07 if st == "naked" else 0.06), "#e8c34a" if st == "naked" else "#c9cdd8")
	line.call(head[0] + 0.03, head[1] + 0.02, hub_f[0] + 0.05, hub_f[1] + 0.05, m.call(0.035), "#8a90a0")
	ctx.fill_style = shade(paint, -0.25); ctx.begin_path(); ctx.arc(fx, -r, r * 1.08, PI * 1.05, PI * 1.75); ctx.line_to(fx, -r); ctx.fill()
	line.call(hub_f[0] - 0.12, hub_f[1] + 0.10, hub_f[0] + 0.12, hub_f[1] + 0.10, m.call(0.03), "#c9cdd8")

	var body_pts: Array
	if st == "naked": body_pts = [[1.40, -1.02], [1.18, -1.13], [0.90, -1.10], [0.80, -0.96], [1.05, -0.88], [1.38, -0.90]]
	elif st == "sport": body_pts = [[1.66, -0.72], [1.62, -0.95], [1.40, -1.14], [1.18, -1.10], [0.96, -1.16], [0.72, -1.03], [0.60, -0.86], [0.92, -0.52], [1.50, -0.48], [1.64, -0.52]]
	else: body_pts = [[1.70, -0.70], [1.64, -0.92], [1.42, -1.12], [1.18, -1.08], [0.96, -1.18], [0.70, -1.05], [0.58, -0.86], [0.90, -0.46], [1.52, -0.44], [1.66, -0.50]]
	poly.call(body_pts, pg.call(-1.2, -0.45))
	ctx.save(); _path_pts(ctx, s, body_pts); ctx.clip()
	ctx.fill_style = R["accent"]; ctx.global_alpha = 0.95
	if st == "naked":
		ctx.fill_rect(m.call(0.8), -m.call(1.0), m.call(0.7), m.call(0.06))
	elif st == "sport":
		ctx.fill_rect(m.call(0.6), -m.call(0.98), m.call(1.1), m.call(0.06)); ctx.fill_style = "#fff"; ctx.fill_rect(m.call(0.6), -m.call(0.88), m.call(1.1), m.call(0.04)); ctx.fill_style = "#0b1424"; ctx.fill_rect(m.call(0.92), -m.call(0.62), m.call(0.7), m.call(0.2))
	else:
		ctx.fill_style = "#0c0c12"; ctx.fill_rect(m.call(0.8), -m.call(0.72), m.call(1.0), m.call(0.30)); ctx.fill_style = R["accent"]; ctx.fill_rect(m.call(0.6), -m.call(1.0), m.call(1.1), m.call(0.045)); ctx.fill_style = "#fff"; ctx.fill_rect(m.call(0.6), -m.call(0.92), m.call(1.1), m.call(0.03))
	ctx.global_alpha = 1.0; ctx.fill_style = "rgba(255,255,255,.35)"; ctx.fill_rect(m.call(0.75), -m.call(1.14), m.call(0.7), m.call(0.04)); ctx.restore()
	if st != "naked":
		ctx.fill_style = "rgba(160,210,255,.45)"; ctx.begin_path(); ctx.move_to(m.call(1.34), -m.call(1.12)); ctx.line_to(m.call(1.46), -m.call(1.30 if st == "super" else 1.24)); ctx.line_to(m.call(1.53), -m.call(1.0)); ctx.close_path(); ctx.fill()
		if st == "sport":
			poly.call([[1.56, -0.88], [1.67, -0.78], [1.56, -0.73]], "#fff7c2"); poly.call([[1.50, -0.96], [1.58, -0.90], [1.50, -0.88]], "#fff7c2")
		else:
			poly.call([[1.55, -0.90], [1.69, -0.76], [1.56, -0.72]], "#fff7c2")
		UI.text(ctx, "7" if st == "sport" else "1", m.call(1.20), -m.call(0.82), {"size": 0.15 * s, "align": "center", "base": "middle", "color": "#fff"})
		if st == "super":
			poly.call([[1.50, -0.72], [1.78, -0.84], [1.74, -0.76], [1.54, -0.66]], "#12121a"); poly.call([[1.30, -0.62], [1.58, -0.68], [1.52, -0.60], [1.30, -0.56]], R["accent"])
	else:
		ctx.fill_style = "#fff7c2"; ctx.begin_path(); ctx.arc(m.call(1.57), -m.call(0.98), m.call(0.10), 0, TAU); ctx.fill()
		ctx.stroke_style = "#d6d9e2"; ctx.line_width = 1.6 * scale; ctx.stroke()
		line.call(1.38, -1.12, 1.46, -1.24, m.call(0.03), "#c9cdd8"); ctx.fill_style = "#12121a"; ctx.begin_path(); ctx.ellipse(m.call(1.44), -m.call(1.28), m.call(0.06), m.call(0.04), 0, 0, TAU); ctx.fill()
	# colín y asiento
	if st == "naked":
		poly.call([[0.82, -0.94], [0.30, -0.98], [0.26, -0.92], [0.82, -0.87]], "#14141c")
		poly.call([[0.34, -0.98], [0.04, -1.10], [0.02, -1.02], [0.30, -0.90]], pg.call(-1.1, -0.9))
	else:
		poly.call([[0.62, -0.90], [0.14, -0.98 - (0.08 if st == "super" else 0.0)], [0.04, -0.90], [0.18, -0.78], [0.64, -0.70]], pg.call(-1.1, -0.7))
		poly.call([[0.68, -0.90], [0.30, -0.96], [0.30, -0.90], [0.68, -0.84]], "#12121a")
	ctx.fill_style = "#ff5060" if brake else "#ff2040"; ctx.fill_rect(m.call(0.0), -m.call(1.02 if st == "naked" else 0.94), m.call(0.06), m.call(0.07))
	if brake:
		ctx.global_composite_operation = "lighter"
		var rg := ctx.create_radial_gradient(0, -m.call(0.9), 1, 0, -m.call(0.9), m.call(0.5))
		rg.add_stop(0, "rgba(255,40,60,.6)"); rg.add_stop(1, "rgba(255,40,60,0)")
		ctx.fill_style = rg; ctx.fill_rect(-m.call(0.5), -m.call(1.4), m.call(1), m.call(1)); ctx.global_composite_operation = "source-over"

	# ----- piloto -----
	if driver:
		var pulse := sin(minf(1.0, shift) * PI) if shift > 0.0 else 0.0
		var ang: float = G["a0"] + (G["a1"] - G["a0"]) * minf(1.0, tuck) + wh * 0.35
		var hip: Array = G["hip"]
		var sho := [hip[0] + 0.52 * cos(ang) + pulse * 0.04, hip[1] - 0.52 * sin(ang)]
		var bar: Array = G["bar"]
		var foot := [G["peg"][0] + 0.05, G["peg"][1] - pulse * 0.11]
		var knee := ik2([hip[0] + 0.04, hip[1] + 0.05], foot, 0.42, 0.40, -1)
		var elbow := ik2(sho, bar, 0.31, 0.31, 1)
		var pants: String = R.get("pants", R["suit"])
		line.call(hip[0], hip[1] + 0.02, knee[0], knee[1], m.call(0.185), pants); line.call(knee[0], knee[1], foot[0], foot[1] + 0.03, m.call(0.14), pants)
		if st != "naked":
			ctx.fill_style = "#9aa0b0"; ctx.begin_path(); ctx.ellipse(m.call(knee[0] + 0.02), m.call(knee[1] + 0.05), m.call(0.06), m.call(0.035), 0.3, 0, TAU); ctx.fill()
		ctx.save(); ctx.translate(m.call(foot[0]), m.call(foot[1] + 0.03)); ctx.rotate(-pulse * 0.38)
		ctx.fill_style = "#14141c"; ctx.begin_path(); ctx.round_rect(-m.call(0.07), -m.call(0.045), m.call(0.25), m.call(0.095), m.call(0.04)); ctx.fill()
		ctx.fill_style = "#5a5f6e"; ctx.fill_rect(-m.call(0.07), m.call(0.035), m.call(0.25), m.call(0.018))
		ctx.fill_style = R["accent"]; ctx.fill_rect(-m.call(0.02), -m.call(0.04), m.call(0.05), m.call(0.03))
		ctx.restore()
		ctx.fill_style = "#9aa0b0"; ctx.begin_path(); ctx.arc(m.call(G["peg"][0] - 0.02), m.call(G["peg"][1] + 0.09), m.call(0.03), 0, TAU); ctx.fill()
		line.call(0.98, -0.33, foot[0] + 0.15, foot[1] + 0.07, m.call(0.022), "#c9cdd8")
		if bag:
			ctx.save(); ctx.translate(m.call(sho[0] - 0.30), m.call(sho[1] + 0.02)); ctx.rotate(-ang * 0.6)
			ctx.fill_style = "#2f7d4a"; ctx.begin_path(); ctx.round_rect(-m.call(0.22), -m.call(0.20), m.call(0.34), m.call(0.40), m.call(0.07)); ctx.fill()
			ctx.fill_style = "#1d5a33"; ctx.fill_rect(-m.call(0.22), -m.call(0.02), m.call(0.34), m.call(0.04))
			ctx.fill_style = "#e8f5c8"; ctx.fill_rect(-m.call(0.12), -m.call(0.25), m.call(0.1), m.call(0.07)); ctx.fill_style = "#9fd07a"; ctx.fill_rect(-m.call(0.02), -m.call(0.24), m.call(0.08), m.call(0.06))
			ctx.restore()
		line.call(hip[0], hip[1], sho[0], sho[1], m.call(0.30), R["suit"])
		if G["hump"] > 0.0:
			ctx.fill_style = R["suit"]; ctx.begin_path(); ctx.ellipse(m.call(sho[0] - 0.16), m.call(sho[1] - 0.05), m.call(0.17 * G["hump"]), m.call(0.12 * G["hump"]), -ang * 0.6, 0, TAU); ctx.fill()
		line.call(hip[0] + 0.01, hip[1] - 0.07, sho[0] - 0.02, sho[1] - 0.07, m.call(0.06), R["accent"])
		line.call(hip[0] - 0.02, hip[1] + 0.03, hip[0] + 0.10, hip[1] + 0.00, m.call(0.13), R.get("suit2", "#12121a"))
		line.call(sho[0], sho[1], elbow[0], elbow[1], m.call(0.125), R["suit"]); line.call(elbow[0], elbow[1], bar[0], bar[1], m.call(0.105), R["suit"])
		line.call(sho[0] + 0.01, sho[1] - 0.03, elbow[0], elbow[1] - 0.03, m.call(0.03), R["accent"])
		ctx.fill_style = R.get("glove", "#14141c"); ctx.begin_path(); ctx.arc(m.call(bar[0]), m.call(bar[1]), m.call(0.075), 0, TAU); ctx.fill()
		ctx.fill_style = R["accent"]; ctx.fill_rect(m.call(bar[0] - 0.12), m.call(bar[1] - 0.03), m.call(0.06), m.call(0.06))
		# casco integral
		var hx: float = sho[0] + 0.16; var hy: float = sho[1] - 0.15
		ctx.fill_style = "#e3b48a"; ctx.fill_rect(m.call(hx - 0.05), m.call(hy + 0.10), m.call(0.12), m.call(0.10))
		ctx.save(); ctx.translate(m.call(hx), m.call(hy)); ctx.rotate(0.12 - ang * 0.15)
		var hr: float = m.call(0.20)
		var white: bool = R["helmet"] == "#ffffff" or R["helmet"] == "#f4f4f8"
		if G["hump"] > 0.0:
			ctx.fill_style = R["helmet"]; ctx.begin_path(); ctx.move_to(-hr * 0.8, hr * 0.15); ctx.line_to(-hr * 1.55, -hr * 0.25); ctx.line_to(-hr * 1.35, hr * 0.5); ctx.close_path(); ctx.fill()
			ctx.fill_style = R["accent"]; ctx.begin_path(); ctx.move_to(-hr * 1.0, hr * 0.12); ctx.line_to(-hr * 1.55, -hr * 0.25); ctx.line_to(-hr * 1.45, hr * 0.05); ctx.close_path(); ctx.fill()
		var hg := ctx.create_radial_gradient(-hr * 0.3, -hr * 0.4, hr * 0.1, 0, 0, hr * 1.1)
		hg.add_stop(0, "#ffffff"); hg.add_stop(1, shade(R["helmet"], -0.3))
		ctx.fill_style = hg if white else R["helmet"]
		ctx.begin_path(); ctx.ellipse(0, 0, hr * 1.08, hr, 0, 0, TAU); ctx.fill()
		ctx.fill_style = "#e8eaf2" if white else shade(R["helmet"], -0.15)
		ctx.begin_path(); ctx.round_rect(hr * 0.35, hr * 0.12, hr * 0.78, hr * 0.62, hr * 0.2); ctx.fill()
		ctx.fill_style = R["accent"]; ctx.begin_path(); ctx.arc(0, 0, hr * 1.08, PI * 1.1, PI * 1.65); ctx.line_to(0, 0); ctx.fill()
		ctx.fill_style = hg if white else R["helmet"]
		ctx.begin_path(); ctx.arc(0, 0, hr * 0.7, PI * 1.05, PI * 1.6); ctx.line_to(0, 0); ctx.fill()
		var visor: String = R.get("visor", "#16203a")
		var vg := ctx.create_linear_gradient(0, -hr * 0.3, 0, hr * 0.4); vg.add_stop(0, visor); vg.add_stop(1, shade(visor, -0.5))
		ctx.fill_style = vg; ctx.begin_path(); ctx.move_to(hr * 0.12, -hr * 0.34); ctx.quad_to(hr * 1.1, -hr * 0.36, hr * 1.12, hr * 0.12); ctx.line_to(hr * 0.9, hr * 0.38); ctx.line_to(hr * 0.12, hr * 0.34); ctx.close_path(); ctx.fill()
		ctx.fill_style = "rgba(255,255,255,.55)"; ctx.begin_path(); ctx.move_to(hr * 0.3, -hr * 0.28); ctx.line_to(hr * 0.85, -hr * 0.27); ctx.line_to(hr * 0.78, -hr * 0.16); ctx.line_to(hr * 0.26, -hr * 0.2); ctx.fill()
		ctx.fill_style = "#12121a"; ctx.fill_rect(-hr * 0.05, -hr * 1.0, hr * 0.28, hr * 0.12)
		ctx.restore()
	ctx.restore()

# ---------- Auto ----------
static func car(ctx: Ctx, o: Dictionary) -> void:
	var sh: Dictionary = o["shape"]
	if sh.get("bike", false):
		bike(ctx, o); return
	var x: float = o["x"]; var y: float = o["y"]; var color = o["color"]
	var scale: float = o.get("scale", 1.0); var wheel: float = o.get("wheel", 0.0); var squat: float = o.get("squat", 0.0)
	var flame: float = o.get("flame", 0.0); var jitter: float = o.get("jitter", 0.0)
	var lights: bool = o.get("lights", true); var brake: bool = o.get("brake", false); var police: bool = o.get("police", false)
	var damage: float = o.get("damage", 0); var gunner = o.get("gunner", null)
	var t: float = o.get("t", 0.0); var heat: float = o.get("heat", 0.0); var driver: bool = o.get("driver", true)
	var s := PPM * scale; var L: float = sh["len"] * s; var Ht: float = sh["h"] * s; var cabH: float = sh["cabinH"] * s
	var c := 0.20 * s; var belt := -(Ht - cabH); var r: float = sh.get("wheel", 0.34) * s
	var rearX := L * 0.20; var frontX := L * 0.80; var bottom := -c
	var c0: float = sh["cabin"][0]; var c1: float = sh["cabin"][1]
	var rake: float = sh.get("rake", 0.09); var wind: float = sh.get("wind", 0.10)
	var jy := sin(t * 70) * jitter * 1.1 * scale if jitter != 0.0 else 0.0
	var roofX0 := c0 + rake; var roofX1 := c1 - wind
	var nose: float = sh.get("nose", 0.1)

	var body := func():
		ctx.begin_path()
		ctx.move_to(0.03 * L, bottom)
		ctx.line_to(0, bottom - 0.42 * s)
		ctx.line_to(0, bottom - 0.42 * s)
		ctx.quad_to(0, belt + 0.05 * s, 0.05 * L, belt)
		ctx.line_to(c0 * L, belt)
		ctx.line_to(roofX0 * L, -Ht)
		ctx.line_to(roofX1 * L, -Ht)
		ctx.line_to((c1 + 0.03) * L, belt)
		ctx.line_to(0.94 * L, belt + nose * s)
		ctx.quad_to(L, belt + nose * s + 0.05 * s, L, bottom - 0.35 * s)
		ctx.line_to(0.97 * L, bottom)
		ctx.close_path()

	ctx.save()
	ctx.fill_style = "rgba(0,0,0,0.45)"
	ctx.begin_path(); ctx.ellipse(x - L / 2, y + 2, L * 0.58, 6 * scale, 0, 0, TAU); ctx.fill()
	ctx.save()
	ctx.translate(x - L / 2, y); ctx.scale(1, 0.16)
	var ug := ctx.create_radial_gradient(0, 0, 0, 0, 0, L * 0.62)
	var glow_col = "#2b6cff" if police else color
	ug.add_stop(0, alpha(glow_col, 0.55)); ug.add_stop(1, alpha(glow_col, 0))
	ctx.fill_style = ug; ctx.begin_path(); ctx.arc(0, 0, L * 0.62, 0, TAU); ctx.fill()
	ctx.restore()

	ctx.translate(x - L, y + jy)

	if flame > 0.05:
		var ln := (0.9 + randf() * 0.5) * s * 2.2 * flame; var fy := -0.42 * s
		var fg := ctx.create_linear_gradient(0, 0, -ln, 0)
		fg.add_stop(0, "#ffffff"); fg.add_stop(0.4, "#5fd0ff"); fg.add_stop(1, "rgba(40,80,255,0)")
		ctx.global_composite_operation = "lighter"; ctx.fill_style = fg
		ctx.begin_path(); ctx.move_to(0, fy - 0.1 * s); ctx.line_to(-ln, fy); ctx.line_to(0, fy + 0.1 * s); ctx.fill()
		ctx.global_composite_operation = "source-over"

	if heat > 0.05:
		var h := minf(1.0, heat); var py := -0.42 * s; var pw := 0.2 * s; var ph := 0.075 * s
		var tip := ctx.create_linear_gradient(-pw * 0.6, 0, pw, 0)
		tip.add_stop(0, "rgba(255,%d,%d,%f)" % [int(round(70 + 90 * h)), int(round(30 * h)), 0.35 + 0.65 * h]); tip.add_stop(1, "#2a2a30")
		ctx.fill_style = tip; ctx.fill_rect(-pw * 0.6, py - ph, pw * 1.6, ph * 2)
		ctx.global_composite_operation = "lighter"
		var gl := ctx.create_radial_gradient(-pw * 0.3, py, 0, -pw * 0.3, py, 0.5 * s)
		gl.add_stop(0, "rgba(255,90,20,%f)" % (0.55 * h)); gl.add_stop(1, "rgba(255,60,0,0)")
		ctx.fill_style = gl; ctx.begin_path(); ctx.arc(-pw * 0.3, py, 0.5 * s, 0, TAU); ctx.fill()
		ctx.global_composite_operation = "source-over"

	# carrocería
	ctx.save()
	ctx.translate(rearX, -r); ctx.rotate(-squat * 0.035); ctx.translate(-rearX, r)
	var mid := (roofX0 + roofX1) / 2 * L
	var ck := "car|%d|%s|%.3f|%d%d%d%d" % [sh.hash(), str(color), scale, int(lights), int(brake), int(driver), int(police)]
	ctx.cached(ck, Vector2.ZERO, func():

		if lights:
			var bg := ctx.create_linear_gradient(L, 0, L + 260 * scale, 0)
			bg.add_stop(0, "rgba(255,240,180,.28)"); bg.add_stop(1, "rgba(255,240,180,0)")
			ctx.fill_style = bg
			ctx.begin_path(); ctx.move_to(L, belt + 0.1 * s); ctx.line_to(L + 260 * scale, belt - 10 * scale)
			ctx.line_to(L + 260 * scale, -c + 14 * scale); ctx.line_to(L, belt + 0.28 * s); ctx.fill()

		var grad := ctx.create_linear_gradient(0, -Ht, 0, bottom)
		grad.add_stop(0, shade(color, 0.35)); grad.add_stop(0.5, color); grad.add_stop(1, shade(color, -0.5))
		ctx.fill_style = grad
		body.call(); ctx.fill()

		ctx.save()
		body.call(); ctx.clip()
		if police:
			ctx.fill_style = "#12161f"; ctx.fill_rect(0.10 * L, belt + 0.20 * s, 0.80 * L, Ht)
			ctx.fill_style = "#2b6cff"; ctx.fill_rect(0, belt + 0.15 * s, L, 0.045 * s)
			ctx.fill_style = "#ff2040"; ctx.fill_rect(0, belt + 0.195 * s, L, 0.02 * s)
			ctx.fill_style = "#fff"; ctx.font_size = 0.15 * s; ctx.font_weight = 800; ctx.text_align = "center"; ctx.text_baseline = "middle"
			ctx.fill_text("POLICÍA", 0.50 * L, belt + 0.36 * s)
			ctx.fill_style = "#ffd400"; ctx.begin_path(); ctx.arc(0.84 * L, belt + 0.34 * s, 0.05 * s, 0, TAU); ctx.fill()
		elif sh.has("stripe"):
			ctx.fill_style = sh["stripe"]; ctx.global_alpha = 0.9
			ctx.fill_rect(0, belt + 0.20 * s, L, 0.045 * s)
			ctx.fill_rect(0, belt + 0.28 * s, L, 0.02 * s)
			ctx.global_alpha = 1.0
		ctx.restore()

		var win := func():
			ctx.begin_path()
			ctx.move_to((c0 + 0.02) * L, belt - 0.02 * s)
			ctx.line_to((roofX0 + 0.01) * L, -Ht + 0.06 * s)
			ctx.line_to((roofX1 - 0.005) * L, -Ht + 0.06 * s)
			ctx.line_to((c1 - 0.005) * L, belt - 0.02 * s)
			ctx.close_path()
		var wg := ctx.create_linear_gradient(0, -Ht, 0, belt)
		wg.add_stop(0, "#2b4a7a"); wg.add_stop(1, "#0b1a33")
		ctx.fill_style = wg; win.call(); ctx.fill()
		ctx.save(); win.call(); ctx.clip()
		ctx.fill_style = "rgba(255,255,255,.13)"
		var gx := (c0 + 0.1) * L
		ctx.begin_path(); ctx.move_to(gx, belt); ctx.line_to(gx + 0.08 * L, belt); ctx.line_to(gx + 0.2 * L, -Ht); ctx.line_to(gx + 0.12 * L, -Ht); ctx.fill()
		ctx.restore()
		if driver:
			ctx.save(); win.call(); ctx.clip()
			var dx0 := (roofX0 + (roofX1 - roofX0) * 0.66) * L
			var hr := minf(0.13 * s, cabH * 0.28); var dy0 := belt - minf(0.2 * s, cabH * 0.5)
			ctx.fill_style = "#16264d" if police else "#1a1c28"; ctx.fill_rect(dx0 - 0.18 * s, dy0 + hr * 0.7, 0.34 * s, 0.4 * s)
			if police:
				ctx.fill_style = "#e3b48a"; ctx.begin_path(); ctx.arc(dx0, dy0, hr, 0, TAU); ctx.fill()
				ctx.fill_style = "#0b1530"; ctx.begin_path(); ctx.arc(dx0, dy0 - hr * 0.2, hr * 1.05, PI, TAU); ctx.fill()
				ctx.fill_rect(dx0 - hr * 1.05, dy0 - hr * 0.3, hr * 2.1, hr * 0.3); ctx.fill_rect(dx0, dy0 - hr * 0.1, hr * 1.7, hr * 0.22)
				ctx.fill_style = "#ffd400"; ctx.fill_rect(dx0 + hr * 0.2, dy0 - hr * 0.95, hr * 0.35, hr * 0.3)
			else:
				ctx.fill_style = "#f2f2f8"; ctx.begin_path(); ctx.arc(dx0, dy0, hr * 1.12, 0, TAU); ctx.fill()
				ctx.fill_style = color; ctx.fill_rect(dx0 - hr * 1.1, dy0 - hr * 0.7, hr * 2.2, hr * 0.3)
				ctx.fill_style = "#0a0d18"; ctx.fill_rect(dx0 + hr * 0.1, dy0 - hr * 0.3, hr * 1.1, hr * 0.7)
			ctx.restore()
		ctx.stroke_style = shade(color, -0.3); ctx.line_width = 2 * scale
		ctx.begin_path(); ctx.move_to(mid, belt - 0.02 * s); ctx.line_to(mid + 0.01 * L, -Ht + 0.06 * s); ctx.stroke()

		ctx.stroke_style = "rgba(0,0,0,.35)"; ctx.line_width = 1 * scale
		ctx.begin_path()
		ctx.move_to((c0 + 0.06) * L, belt + 0.02 * s); ctx.line_to((c0 + 0.06) * L, bottom - 0.05 * s)
		ctx.move_to((c1 - 0.04) * L, belt + 0.02 * s); ctx.line_to((c1 - 0.04) * L, bottom - 0.05 * s)
		ctx.stroke()
		ctx.fill_style = "rgba(255,255,255,.7)"; ctx.fill_rect((c1 - 0.13) * L, belt + 0.07 * s, 0.05 * L, 0.025 * s)
		ctx.fill_style = shade(color, -0.2)
		ctx.begin_path(); ctx.ellipse((c1 + 0.01) * L, belt - 0.03 * s, 0.035 * L, 0.03 * s, 0, 0, TAU); ctx.fill()

		ctx.stroke_style = "rgba(255,255,255,.35)"; ctx.line_width = 1.2 * scale
		ctx.begin_path(); ctx.move_to(0.06 * L, belt + 0.04 * s); ctx.line_to(0.92 * L, belt + 0.04 * s + nose * s * 0.9); ctx.stroke()
		ctx.stroke_style = "rgba(0,0,0,.35)"
		ctx.begin_path(); ctx.move_to(0.04 * L, bottom - 0.2 * s); ctx.line_to(0.96 * L, bottom - 0.2 * s); ctx.stroke()

		if sh.get("vents", false):
			ctx.fill_style = "#090610"
			ctx.begin_path(); ctx.move_to(0.22 * L, belt + 0.1 * s); ctx.line_to(0.36 * L, belt + 0.14 * s); ctx.line_to(0.36 * L, belt + 0.30 * s); ctx.line_to(0.22 * L, belt + 0.28 * s); ctx.fill()
			ctx.stroke_style = "rgba(255,255,255,.25)"; ctx.line_width = 1 * scale
			for i in range(3):
				var yy := belt + 0.15 * s + i * 0.045 * s
				ctx.begin_path(); ctx.move_to(0.23 * L, yy); ctx.line_to(0.35 * L, yy + 0.015 * s); ctx.stroke()
		if sh.get("scoop", false):
			var hy := belt + nose * s * 0.6
			ctx.fill_style = "#0c0814"
			ctx.begin_path(); ctx.move_to(0.76 * L, hy); ctx.line_to(0.79 * L, hy - 0.09 * s); ctx.line_to(0.88 * L, hy - 0.09 * s); ctx.line_to(0.90 * L, hy + 0.02 * s); ctx.fill()
		if sh.get("bed", false):
			ctx.stroke_style = "rgba(255,255,255,.4)"; ctx.line_width = 1.4 * scale
			ctx.begin_path(); ctx.move_to(0.03 * L, belt - 0.03 * s); ctx.line_to((c0 - 0.01) * L, belt - 0.03 * s); ctx.stroke()
			ctx.stroke_style = "rgba(0,0,0,.4)"
			ctx.begin_path(); ctx.move_to(0.07 * L, belt); ctx.line_to(0.07 * L, bottom - 0.05 * s); ctx.stroke()
		if sh.get("chrome", false):
			ctx.fill_style = "#cfd3dd"
			ctx.fill_rect(0.955 * L, bottom - 0.30 * s, 0.055 * L, 0.13 * s)
			ctx.fill_rect(-0.02 * L, bottom - 0.30 * s, 0.055 * L, 0.13 * s)
			ctx.fill_rect(0.05 * L, belt + 0.01 * s, (c0 - 0.05) * L, 0.02 * s)
		if sh.has("led"):
			ctx.global_composite_operation = "lighter"
			ctx.stroke_style = sh["led"]; ctx.line_width = 1.6 * scale; ctx.shadow_color = Ctx.color(sh["led"]); ctx.shadow_blur = 8 * scale
			ctx.begin_path(); ctx.move_to(0.10 * L, belt + 0.38 * s); ctx.line_to(0.92 * L, belt + 0.38 * s); ctx.stroke()
			ctx.shadow_blur = 0; ctx.global_composite_operation = "source-over"

		ctx.fill_style = shade(color, -0.55)
		var sp = sh.get("spoiler", "")
		if sp == "wing":
			ctx.fill_rect(0.04 * L, belt - 0.30 * s, 0.02 * L, 0.30 * s)
			ctx.fill_rect(0.12 * L, belt - 0.30 * s, 0.02 * L, 0.30 * s)
			ctx.fill_style = "#10131c"; ctx.fill_rect(-0.04 * L, belt - 0.38 * s, 0.22 * L, 0.07 * s)
			ctx.fill_style = shade(color, -0.2); ctx.fill_rect(-0.04 * L, belt - 0.46 * s, 0.015 * L, 0.2 * s)
		elif sp == "duck":
			ctx.fill_rect(-0.01 * L, belt - 0.13 * s, 0.08 * L, 0.05 * s)
		elif sp == "lip":
			ctx.fill_rect(0, belt - 0.05 * s, 0.06 * L, 0.04 * s)

		if police or sh.get("bar", false):
			var bw := (0.26 if police else 0.18) * L; var bx := mid - bw / 2; var bh := (0.10 if police else 0.07) * s; var by := -Ht - bh
			ctx.fill_style = "#0c0c12"; ctx.fill_rect(bx - 2, by + bh * 0.7, bw + 4, bh * 0.4)
			if police:
				var red := int(floorf(t * 7)) % 2 == 0; var lw := bw / 2 - 2
				ctx.fill_style = "#ff2040" if red else "#4a1020"; ctx.begin_path(); ctx.round_rect(bx, by, lw, bh, 3); ctx.fill()
				ctx.fill_style = "#10265a" if red else "#2b8cff"; ctx.begin_path(); ctx.round_rect(bx + lw + 4, by, lw, bh, 3); ctx.fill()
				ctx.fill_style = "rgba(255,255,255,.55)"; ctx.fill_rect(bx + 2, by + 1, lw - 4, bh * 0.25); ctx.fill_rect(bx + lw + 6, by + 1, lw - 4, bh * 0.25)
				ctx.global_composite_operation = "lighter"
				var gcx := bx + lw / 2 if red else bx + lw * 1.5 + 4
				var gg := ctx.create_radial_gradient(gcx, by + bh / 2, 1, gcx, by + bh / 2, 0.55 * s)
				gg.add_stop(0, "rgba(255,40,70,.75)" if red else "rgba(60,140,255,.75)"); gg.add_stop(1, "rgba(0,0,0,0)")
				ctx.fill_style = gg; ctx.fill_rect(gcx - 0.6 * s, by - 0.5 * s, 1.2 * s, 1.1 * s)
				ctx.global_composite_operation = "source-over"
			else:
				ctx.fill_style = "#fff3c4"; ctx.fill_rect(bx + 1, by + 1, bw - 2, bh - 2)
		if police:
			ctx.fill_style = "#0c0c12"; ctx.begin_path(); ctx.round_rect(0.975 * L, bottom - 0.38 * s, 0.05 * L, 0.34 * s, 3); ctx.fill()
			ctx.fill_style = "#3a3e4c"; ctx.fill_rect(0.99 * L, bottom - 0.34 * s, 0.02 * L, 0.26 * s)

		ctx.fill_style = "#fff7c2"
		var lamp = sh.get("lamp", "")
		if lamp == "slim":
			ctx.begin_path(); ctx.move_to(0.93 * L, belt + 0.05 * s); ctx.line_to(0.995 * L, belt + 0.10 * s)
			ctx.line_to(0.99 * L, belt + 0.17 * s); ctx.line_to(0.94 * L, belt + 0.13 * s); ctx.fill()
		elif lamp == "round":
			ctx.begin_path(); ctx.arc(0.955 * L, belt + 0.14 * s, 0.1 * s, 0, TAU); ctx.fill()
			ctx.stroke_style = "#cfd3dd"; ctx.line_width = 1.2 * scale; ctx.stroke()
		else:
			ctx.begin_path(); ctx.ellipse(0.965 * L, belt + 0.14 * s, 0.07 * s, 0.1 * s, 0, 0, TAU); ctx.fill()
		ctx.fill_style = "#ff5060" if brake else "#ff2040"
		ctx.fill_rect(0, belt + 0.06 * s, (0.09 if sh.has("led") else 0.05) * s, 0.14 * s)
		if brake:
			ctx.global_composite_operation = "lighter"
			var rg := ctx.create_radial_gradient(0, belt + 0.12 * s, 1, 0, belt + 0.12 * s, 0.7 * s)
			rg.add_stop(0, "rgba(255,40,60,.6)"); rg.add_stop(1, "rgba(255,40,60,0)")
			ctx.fill_style = rg; ctx.fill_rect(-0.7 * s, belt - 0.6 * s, 1.4 * s, 1.4 * s)
			ctx.global_composite_operation = "source-over"

		ctx.fill_style = "#12121a"
		var ex_y: Array = [bottom - 0.08 * s, bottom - 0.2 * s] if sh.get("twin", false) else [bottom - 0.1 * s]
		for ey in ex_y:
			ctx.begin_path(); ctx.ellipse(-0.005 * L, ey, 0.03 * s, 0.045 * s, 0, 0, TAU); ctx.fill())
	ctx.restore()

	# pasos de rueda y ruedas
	ctx.save()
	ctx.begin_path(); ctx.rect(-10, -Ht - 5, L + 20, Ht + 5 - c); ctx.clip()
	ctx.fill_style = "#07040f"
	for wx in [rearX, frontX]:
		ctx.begin_path(); ctx.arc(wx, -r, r + 3 * scale, 0, TAU); ctx.fill()
	ctx.restore()
	wheel_at(ctx, rearX, -r, r, wheel, color, scale)
	wheel_at(ctx, frontX, -r, r, wheel, color, scale)

	# daño
	if damage > 0:
		ctx.save(); body.call(); ctx.clip()
		for k in range(int(damage * 3)):
			var dx := (0.1 + hash_n(k * 3 + 1) * 0.8) * L; var dy := belt + (0.15 + hash_n(k * 3 + 2) * 0.35) * s; var dr := (0.1 + hash_n(k) * 0.1) * s
			var dg := ctx.create_radial_gradient(dx, dy, 1, dx, dy, dr * 2)
			dg.add_stop(0, "rgba(0,0,0,.5)"); dg.add_stop(1, "rgba(0,0,0,0)")
			ctx.fill_style = dg; ctx.fill_rect(dx - dr * 2, dy - dr * 2, dr * 4, dr * 4)
			ctx.stroke_style = "rgba(230,230,240,.55)"; ctx.line_width = 1
			ctx.begin_path(); ctx.move_to(dx - dr, dy - dr * 0.4); ctx.line_to(dx + dr, dy + dr * 0.5); ctx.stroke()
		if damage >= 2:
			ctx.fill_style = "rgba(10,8,12,.55)"; ctx.fill_rect(0.86 * L, belt - 0.05 * s, 0.2 * L, Ht)
			ctx.stroke_style = "rgba(255,255,255,.7)"; ctx.line_width = 1
			var wx2 := c1 * L - 0.04 * L; var wy2 := belt - 0.2 * s
			ctx.begin_path(); ctx.move_to(wx2 - 0.1 * L, wy2 + 0.15 * s); ctx.line_to(wx2, wy2 - 0.1 * s); ctx.line_to(wx2 - 0.05 * L, wy2 - 0.25 * s)
			ctx.move_to(wx2, wy2 - 0.1 * s); ctx.line_to(wx2 + 0.02 * L, wy2 + 0.1 * s); ctx.stroke()
		ctx.restore()

	# copiloto
	if gunner != null:
		var gx2 := (c0 + (c1 - c0) * 0.6) * L; var sy := -Ht - 0.34 * s
		ctx.fill_style = "#12203f"
		ctx.begin_path(); ctx.move_to(gx2 - 0.2 * s, belt); ctx.line_to(gx2 - 0.12 * s, sy); ctx.line_to(gx2 + 0.2 * s, sy + 0.04 * s); ctx.line_to(gx2 + 0.24 * s, belt); ctx.fill()
		ctx.stroke_style = "#12203f"; ctx.line_width = 0.12 * s; ctx.line_cap = "round"
		var hx := gx2 + 0.12 * s + 0.62 * s; var hy2 := sy - 0.04 * s
		ctx.begin_path(); ctx.move_to(gx2 + 0.16 * s, sy + 0.05 * s); ctx.line_to(hx, hy2); ctx.stroke()
		ctx.line_cap = "butt"
		ctx.fill_style = "#e3b48a"; ctx.begin_path(); ctx.arc(gx2 + 0.1 * s, sy - 0.2 * s, 0.14 * s, 0, TAU); ctx.fill()
		ctx.fill_style = "#0b1530"; ctx.fill_rect(gx2 - 0.05 * s, sy - 0.38 * s, 0.3 * s, 0.1 * s)
		ctx.fill_style = "#111"; ctx.fill_rect(hx, hy2 - 0.06 * s, 0.24 * s, 0.07 * s)
		if float(gunner.get("flash", 0)) > 0.0:
			var fx := hx + 0.26 * s
			var fg2 := ctx.create_radial_gradient(fx, hy2, 0, fx, hy2, 0.45 * s)
			fg2.add_stop(0, "rgba(255,250,200,1)"); fg2.add_stop(0.4, "rgba(255,170,40,.8)"); fg2.add_stop(1, "rgba(255,100,0,0)")
			ctx.global_composite_operation = "lighter"; ctx.fill_style = fg2
			ctx.fill_rect(fx - 0.5 * s, hy2 - 0.5 * s, s, s); ctx.global_composite_operation = "source-over"

	if police:
		var red2 := int(floorf(t * 7)) % 2 == 0
		var pg := ctx.create_radial_gradient(mid, -Ht, 2, mid, -Ht, 150 * scale)
		pg.add_stop(0, "rgba(255,32,64,.5)" if red2 else "rgba(40,110,255,.5)"); pg.add_stop(1, "rgba(0,0,0,0)")
		ctx.global_composite_operation = "lighter"; ctx.fill_style = pg
		ctx.fill_rect(mid - 160 * scale, -Ht - 160 * scale, 320 * scale, 330 * scale)
		ctx.global_composite_operation = "source-over"
	ctx.restore()

# ---------- Partículas ----------
static var parts: Array = []

static func spawn(p: Dictionary) -> void:
	if parts.size() > 800:
		parts.pop_front()
	var q := {"life": 1.0, "vx": 0.0, "vy": 0.0, "g": 0.0, "size": 4.0, "grow": 0.0, "color": "#fff", "alpha": 1.0, "add": false, "screen": false}
	q.merge(p, true)
	q["max"] = q["life"]
	parts.append(q)

static func update_parts(dt: float) -> void:
	var i := parts.size() - 1
	while i >= 0:
		var p: Dictionary = parts[i]
		p["life"] -= dt
		if p["life"] <= 0.0:
			parts.remove_at(i)
		else:
			p["x"] += p["vx"] * dt; p["y"] += p["vy"] * dt; p["vy"] += p["g"] * dt
			p["size"] = maxf(0.5, p["size"] + p["grow"] * dt)
		i -= 1

static func draw_parts(ctx: Ctx, cam_x: float) -> void:
	for p in parts:
		ctx.global_alpha = (p["life"] / p["max"]) * p["alpha"]
		ctx.global_composite_operation = "lighter" if p["add"] else "source-over"
		ctx.fill_style = p["color"]
		var px: float = p["x"] if p["screen"] else p["x"] - cam_x
		ctx.begin_path(); ctx.arc(px, p["y"], p["size"], 0, TAU); ctx.fill()
	ctx.global_alpha = 1.0; ctx.global_composite_operation = "source-over"

static func clear_parts() -> void:
	parts.clear()

static func emit_for(r, dt: float) -> void:
	var ln: float = r.shape["len"]
	if r.slip:
		r.emit["smoke"] += dt * 110
		while r.emit["smoke"] >= 1:
			r.emit["smoke"] -= 1
			spawn({"x": (r.dist - ln * 0.8) * PPM + randf() * 10, "y": r.lane - 4 - randf() * 8,
				"vx": r.v * PPM * 0.15 - randf() * 60, "vy": -10 - randf() * 40,
				"life": 0.6 + randf() * 0.5, "size": 6 + randf() * 6, "grow": 36, "color": "#d9d9e6", "alpha": 0.5})
	if r.nf > 0.3:
		r.emit["flame"] += dt * 140
		while r.emit["flame"] >= 1:
			r.emit["flame"] -= 1
			spawn({"x": (r.dist - ln) * PPM + 2, "y": r.lane - 0.42 * PPM * r.scale + (randf() - 0.5) * 6,
				"vx": r.v * PPM - 380 - randf() * 320, "vy": (randf() - 0.5) * 40,
				"life": 0.25 + randf() * 0.2, "size": 4 + randf() * 4, "grow": -14,
				"color": "#5fd0ff" if randf() < 0.5 else "#ffffff", "alpha": 0.9, "add": true})

static func pop(r) -> void:
	for i in range(8):
		spawn({"x": (r.dist - r.shape["len"]) * PPM, "y": r.lane - 0.4 * PPM * r.scale,
			"vx": r.v * PPM - 150 - randf() * 300, "vy": (randf() - 0.5) * 160,
			"life": 0.3 + randf() * 0.2, "size": 2 + randf() * 2, "grow": -4, "color": "#ffb347", "add": true})

static func crash(r) -> void:
	for i in range(22):
		spawn({"x": (r.dist - r.shape["len"] * 0.5) * PPM, "y": r.lane - 14 * r.scale,
			"vx": r.v * PPM * 0.5 + (randf() - 0.5) * 500, "vy": -randf() * 260, "g": 500,
			"life": 0.4 + randf() * 0.4, "size": 2 + randf() * 2, "grow": -3,
			"color": "#ffe14d" if randf() < 0.5 else "#ffffff", "add": true})

static func big_crash(r) -> void:
	crash(r); crash(r)
	for i in range(10):
		spawn({"x": (r.dist - r.shape["len"] * 0.5) * PPM, "y": r.lane - 12 * r.scale, "vx": (randf() - 0.5) * 380, "vy": -80 - randf() * 160,
			"life": 0.9 + randf() * 0.5, "size": 5 + randf() * 4, "grow": 20, "color": "#555560", "alpha": 0.6})

static func confetti() -> void:
	var cols := ["#ff2d6f", "#19d3ff", "#ffd400", "#7cff4d", "#b266ff", "#fff"]
	for i in range(90):
		spawn({"x": randf() * Cfg.W, "y": -10 - randf() * 120, "vx": (randf() - 0.5) * 160,
			"vy": 120 + randf() * 160, "g": 60, "life": 3 + randf(), "size": 3 + randf() * 3,
			"color": cols[i % cols.size()], "screen": true})

static func firework(x: float, y: float) -> void:
	var cols := ["#ff2d6f", "#19d3ff", "#ffd400", "#7cff4d", "#b266ff"]
	var col: String = cols[randi() % cols.size()]
	for i in range(36):
		var a := float(i) / 36.0 * TAU; var sp := 120 + randf() * 140
		spawn({"x": x, "y": y, "vx": cos(a) * sp, "vy": sin(a) * sp, "g": 120, "life": 1.1,
			"size": 2.6, "grow": -1, "color": col, "add": true, "screen": true})

static func smoke_for(r, dt: float) -> void:
	if r.damage < 1:
		return
	r.emit["dmg"] = r.emit.get("dmg", 0.0) + dt * (45.0 if r.damage >= 2 else 18.0)
	while r.emit["dmg"] >= 1:
		r.emit["dmg"] -= 1
		spawn({"x": (r.dist - r.shape["len"] * 0.2) * PPM, "y": r.lane - 0.8 * PPM * r.scale,
			"vx": -30 - randf() * 50 + r.v * PPM * 0.2, "vy": -40 - randf() * 40,
			"life": 0.9 + randf() * 0.6, "size": 4 + randf() * 3, "grow": 22,
			"color": "#2a2a30" if r.damage >= 2 else "#8a8a96", "alpha": 0.55})
	if r.damage >= 2 and randf() < dt * 5:
		spawn({"x": (r.dist - r.shape["len"] * 0.15) * PPM, "y": r.lane - 0.6 * PPM * r.scale, "vx": 80 + randf() * 80, "vy": -90 - randf() * 90, "g": 500,
			"life": 0.35, "size": 2, "grow": -3, "color": "#ffc040", "add": true})

static func fire_at(xw: float, y: float, sc: float, amt: float = 1.0, vel: float = 0.0, o: Dictionary = {}) -> void:
	var cols := ["#ffb020", "#ff6a00", "#ffe9a0", "#5fd0ff", "#ff3d00"]
	var k: float = o.get("k", 0.6); var scr: bool = o.get("screen", false)
	for i in range(int(round(6 * amt))):
		spawn({"x": xw, "y": y - 0.42 * PPM * sc + (randf() - 0.5) * 6 * k, "screen": scr,
			"vx": vel * 0.55 - 220 * k - randf() * 380 * k, "vy": (randf() - 0.5) * 70 * k - 8,
			"life": 0.2 + randf() * 0.28, "size": (4 + randf() * 6) * k * (1.6 if scr else 1.0), "grow": -12 * k,
			"color": cols[randi() % cols.size()], "alpha": 0.9, "add": true})
	if amt >= 2:
		for i in range(int(amt * 1.5)):
			spawn({"x": xw, "y": y - 0.4 * PPM * sc, "screen": scr, "vx": vel * 0.4 - 80 - randf() * 260 * k, "vy": -40 - randf() * 120, "g": 420,
				"life": 0.35 + randf() * 0.35, "size": 2, "grow": -2, "color": "#ffd27a", "add": true})

# ---------- Persona ----------
static func human(ctx: Ctx, x: float, y: float, scale: float, o: Dictionary) -> void:
	var shirt = o.get("shirt", "#12203f"); var pants = o.get("pants", "#0b1530"); var cap = o.get("cap", null)
	var pose: String = o.get("pose", "walk"); var t: float = o.get("t", 0.0); var dir: float = o.get("dir", 1)
	var kind: String = o.get("kind", "cop"); var bag: bool = o.get("bag", false)
	var H := 1.75 * PPM * scale; var u := H / 8.0
	var sw := sin(t * 9) if pose == "walk" else 0.0
	var skin := "#e3b48a"
	ctx.save(); ctx.translate(x, y); ctx.scale(dir, 1)
	ctx.fill_style = "rgba(0,0,0,.4)"; ctx.begin_path(); ctx.ellipse(0, 1, u * 2.4, u * 0.5, 0, 0, TAU); ctx.fill()
	ctx.line_cap = "round"
	for pr in [[1.0, sw], [-1.0, -sw]]:
		var sv: float = pr[1]
		ctx.stroke_style = pants; ctx.line_width = u * 1.15
		ctx.begin_path(); ctx.move_to(0, -u * 3.6); ctx.line_to(sv * u * 1.1, -u * 0.5); ctx.stroke()
		ctx.stroke_style = "#0a0a10"; ctx.line_width = u * 1.25
		ctx.begin_path(); ctx.move_to(sv * u * 1.1, -u * 0.5); ctx.line_to(sv * u * 1.1 + u * 0.5, -u * 0.35); ctx.stroke()
	if bag:
		ctx.fill_style = "#2f7d4a"; ctx.begin_path(); ctx.round_rect(-u * 2.3, -u * 6.2, u * 1.4, u * 2.6, u * 0.4); ctx.fill()
		ctx.fill_style = "#1d5a33"; ctx.fill_rect(-u * 2.3, -u * 5.0, u * 1.4, u * 0.25)
		ctx.fill_style = "#e8f5c8"; ctx.fill_rect(-u * 2.0, -u * 6.5, u * 0.5, u * 0.45); ctx.fill_style = "#9fd07a"; ctx.fill_rect(-u * 1.5, -u * 6.45, u * 0.4, u * 0.4)
	ctx.fill_style = shirt; ctx.begin_path(); ctx.round_rect(-u * 1.2, -u * 6.3, u * 2.4, u * 2.9, u * 0.5); ctx.fill()
	if kind == "cop":
		ctx.fill_style = "#10182e"; ctx.fill_rect(-u * 0.9, -u * 6.1, u * 1.8, u * 2.1)
		ctx.fill_style = "#ffd400"; ctx.begin_path(); ctx.arc(u * 0.5, -u * 5.4, u * 0.28, 0, TAU); ctx.fill()
		ctx.fill_style = "#05070f"; ctx.fill_rect(-u * 1.25, -u * 3.9, u * 2.5, u * 0.38)
		ctx.fill_style = "#c9cdd8"; ctx.fill_rect(-u * 0.2, -u * 3.9, u * 0.4, u * 0.38)
	else:
		ctx.fill_style = "#fff"; ctx.fill_rect(-u * 1.2, -u * 5.2, u * 2.4, u * 0.3)
		ctx.fill_style = "#10131c"; ctx.fill_rect(-u * 1.2, -u * 4.7, u * 2.4, u * 0.2)
	ctx.fill_style = skin; ctx.fill_rect(-u * 0.35, -u * 6.6, u * 0.7, u * 0.5)
	ctx.begin_path(); ctx.arc(0, -u * 7.2, u * 0.95, 0, TAU); ctx.fill()
	if kind == "thief":
		ctx.fill_style = "#15151d"; ctx.begin_path(); ctx.arc(0, -u * 7.2, u * 1.0, 0, TAU); ctx.fill()
		ctx.fill_style = skin; ctx.fill_rect(u * 0.1, -u * 7.45, u * 0.85, u * 0.35)
		ctx.fill_style = "#fff"; ctx.fill_rect(u * 0.5, -u * 7.4, u * 0.3, u * 0.2)
	else:
		ctx.fill_style = "#1a1210"; ctx.fill_rect(u * 0.35, -u * 7.35, u * 0.4, u * 0.2)
	if kind == "thief":
		ctx.fill_style = "#15151d"; ctx.begin_path(); ctx.arc(0, -u * 7.45, u * 1.05, PI, TAU); ctx.fill()
	elif cap != null:
		ctx.fill_style = cap; ctx.begin_path(); ctx.arc(0, -u * 7.45, u * 1.05, PI, TAU); ctx.fill()
		ctx.fill_rect(-u * 1.05, -u * 7.5, u * 2.1, u * 0.35); ctx.fill_rect(0, -u * 7.25, u * 1.6, u * 0.26)
		ctx.fill_style = "#ffd400"; ctx.fill_rect(u * 0.3, -u * 8.0, u * 0.35, u * 0.3)
	else:
		ctx.fill_style = "#2a1a12"; ctx.begin_path(); ctx.arc(-u * 0.1, -u * 7.5, u * 1.0, PI * 0.95, PI * 2.05); ctx.fill()
	ctx.stroke_style = shirt; ctx.line_width = u * 0.85
	ctx.begin_path()
	var hands: Array
	if pose == "up":
		ctx.move_to(-u, -u * 5.8); ctx.line_to(-u * 1.7, -u * 8.4); ctx.move_to(u, -u * 5.8); ctx.line_to(u * 1.7, -u * 8.4)
		hands = [[-u * 1.7, -u * 8.5], [u * 1.7, -u * 8.5]]
	elif pose == "cuffed":
		ctx.move_to(-u, -u * 5.8); ctx.line_to(-u * 0.5, -u * 3.9); ctx.move_to(u, -u * 5.8); ctx.line_to(-u * 0.2, -u * 3.9)
		hands = [[-u * 0.4, -u * 3.8]]
	elif pose == "cuffing":
		ctx.move_to(-u, -u * 5.8); ctx.line_to(u * 1.8, -u * 5); ctx.move_to(u, -u * 5.8); ctx.line_to(u * 2.4, -u * 4.6)
		hands = [[u * 1.9, -u * 5], [u * 2.5, -u * 4.6]]
	else:
		var a := -sw * u * 1.2 - u * 0.4; var b := sw * u * 1.2 + u * 0.4
		ctx.move_to(-u, -u * 5.8); ctx.line_to(a, -u * 3.7); ctx.move_to(u, -u * 5.8); ctx.line_to(b, -u * 3.7)
		hands = [[a, -u * 3.6], [b, -u * 3.6]]
	ctx.stroke()
	ctx.fill_style = skin
	for hd in hands:
		ctx.begin_path(); ctx.arc(hd[0], hd[1], u * 0.45, 0, TAU); ctx.fill()
	if pose == "cuffed" or pose == "cuffing":
		ctx.fill_style = "#d8dbe6"; ctx.fill_rect(u * 1.6, -u * 4.9, u * 0.9, u * 0.5)
	ctx.restore()

static func bottle(ctx: Ctx, x: float, y: float, scale: float, t: float) -> void:
	var s := PPM * scale; var by := y - 0.5 * s - sin(t * 3 + x * 0.01) * 5
	var g := ctx.create_radial_gradient(x, by, 2, x, by, 1.1 * s)
	g.add_stop(0, "rgba(80,210,255,.7)"); g.add_stop(1, "rgba(80,210,255,0)")
	ctx.global_composite_operation = "lighter"; ctx.fill_style = g; ctx.fill_rect(x - 1.2 * s, by - 1.2 * s, 2.4 * s, 2.4 * s)
	ctx.global_composite_operation = "source-over"
	ctx.fill_style = "#0a2c4a"; ctx.stroke_style = "#4fd8ff"; ctx.line_width = 2
	ctx.begin_path(); ctx.round_rect(x - 0.22 * s, by - 0.5 * s, 0.44 * s, 0.9 * s, 0.12 * s); ctx.fill(); ctx.stroke()
	ctx.fill_style = "#4fd8ff"; ctx.fill_rect(x - 0.1 * s, by - 0.68 * s, 0.2 * s, 0.2 * s)
	UI.text(ctx, "N", x, by - 0.05 * s, {"size": 0.34 * s, "align": "center", "base": "middle", "color": "#fff"})

static func tracer(ctx: Ctx, x1: float, y1: float, x2: float, y2: float, hit: bool) -> void:
	ctx.save(); ctx.global_composite_operation = "lighter"
	ctx.stroke_style = "rgba(255,230,140,.9)"; ctx.line_width = 2; ctx.shadow_color = Ctx.color("#ffb020"); ctx.shadow_blur = 10
	ctx.begin_path(); ctx.move_to(x1, y1); ctx.line_to(x2, y2); ctx.stroke()
	if hit:
		ctx.fill_style = "#fff"; ctx.begin_path(); ctx.arc(x2, y2, 5, 0, TAU); ctx.fill()
	ctx.restore()

# ---------- Atraco ----------
static func bank(ctx: Ctx, x: float, y: float, t: float, alarm: bool) -> void:
	var w := 330.0; var h := 190.0; var x0 := x - w / 2; var top := y - h
	ctx.fill_style = "#d9d2c2"; ctx.fill_rect(x0, top, w, h)
	ctx.fill_style = "#b9b2a2"; ctx.fill_rect(x0 - 10, top - 14, w + 20, 16)
	ctx.fill_style = "#a49d8d"; ctx.begin_path(); ctx.move_to(x0 - 10, top - 14); ctx.line_to(x, top - 54); ctx.line_to(x0 + w + 10, top - 14); ctx.fill()
	ctx.fill_style = "#0c0720"; ctx.fill_rect(x - 80, top - 12, 160, 30)
	UI.text(ctx, "BANCO", x, top + 4, {"size": 24, "align": "center", "base": "middle", "italic": true, "color": "#ffd400", "glow": "#ffa600"})
	for i in range(4):
		var cx := x0 + 22 + i * 90
		ctx.fill_style = "#efe9db"; ctx.fill_rect(cx, top + 26, 16, h - 32); ctx.fill_style = "rgba(0,0,0,.18)"; ctx.fill_rect(cx + 12, top + 26, 4, h - 32)
	ctx.fill_style = "#1b2a44"; ctx.fill_rect(x - 40, y - 100, 80, 100)
	ctx.fill_style = "rgba(160,210,255,.25)"; ctx.fill_rect(x - 36, y - 96, 32, 92); ctx.fill_rect(x + 4, y - 96, 32, 92)
	ctx.fill_style = "#0b1424"; ctx.fill_rect(x - 2, y - 100, 4, 100)
	for wx in [x0 + 62, x0 + 218]:
		ctx.fill_style = "#233656"; ctx.fill_rect(wx, y - 120, 50, 64); ctx.fill_style = "rgba(255,214,120,.5)"; ctx.fill_rect(wx + 3, y - 117, 44, 58)
	ctx.fill_style = "#b9b2a2"; ctx.fill_rect(x0 - 6, y - 8, w + 12, 8); ctx.fill_rect(x0 + 6, y - 4, w - 12, 4)
	if alarm:
		var on := int(floorf(t * 6)) % 2 == 0
		ctx.fill_style = "#ff2040" if on else "#5a1020"; ctx.begin_path(); ctx.arc(x0 + 20, top - 24, 9, 0, TAU); ctx.fill()
		if on:
			ctx.global_composite_operation = "lighter"
			var g := ctx.create_radial_gradient(x0 + 20, top - 24, 2, x0 + 20, top - 24, 160)
			g.add_stop(0, "rgba(255,32,64,.55)"); g.add_stop(1, "rgba(255,32,64,0)")
			ctx.fill_style = g; ctx.fill_rect(x0 - 140, top - 180, 320, 320); ctx.global_composite_operation = "source-over"

static func hideout(ctx: Ctx, x: float, y: float, t: float, close: float) -> void:
	var w := 300.0; var h := 170.0; var x0 := x - w / 2; var top := y - h
	ctx.fill_style = "#2b2f40"; ctx.fill_rect(x0, top, w, h)
	ctx.fill_style = "#3a3f55"; ctx.fill_rect(x0, top, w, 12)
	ctx.fill_style = "#1d2030"
	for i in range(1, 6): ctx.fill_rect(x0 + i * 50, top + 12, 3, h - 12)
	ctx.fill_style = "#0c0720"; ctx.fill_rect(x - 100, top + 26, 200, 34)
	ctx.fill_style = "#3dff7a"; ctx.fill_rect(x - 100, top + 26, 200, 3); ctx.fill_rect(x - 100, top + 57, 200, 3)
	UI.text(ctx, "ESCONDITE", x, top + 43, {"size": 24, "align": "center", "base": "middle", "italic": true, "glow": "#3dff7a", "color": "#caffd9"})
	var dw := 150.0; var dh := 92.0
	ctx.fill_style = "#05050a"; ctx.fill_rect(x - dw / 2, y - dh, dw, dh)
	var shh := dh * clampf(close, 0, 1)
	if shh > 0:
		ctx.fill_style = "#6a7084"; ctx.fill_rect(x - dw / 2, y - dh, dw, shh)
		ctx.stroke_style = "#4a4f62"; ctx.line_width = 2
		var yy := y - dh + 8
		while yy < y - dh + shh:
			ctx.begin_path(); ctx.move_to(x - dw / 2, yy); ctx.line_to(x + dw / 2, yy); ctx.stroke(); yy += 9
	ctx.fill_style = "#ffd400"
	for i in range(6): ctx.fill_rect(x - dw / 2 - 8, y - dh + i * 16, 8, 8)
	for i in range(6): ctx.fill_rect(x + dw / 2, y - dh + i * 16, 8, 8)
	var on := int(floorf(t * 2)) % 2 == 0
	ctx.global_composite_operation = "lighter"; ctx.fill_style = "rgba(61,255,122,.35)" if on else "rgba(61,255,122,.12)"
	ctx.begin_path(); ctx.move_to(x - 90, y - dh - 4); ctx.line_to(x + 90, y - dh - 4); ctx.line_to(x + 150, y + 30); ctx.line_to(x - 150, y + 30); ctx.fill()
	ctx.global_composite_operation = "source-over"

static func roadblock_lane(ctx: Ctx, x: float, y: float, scale: float, t: float, seed_v: float) -> void:
	var s := PPM * scale
	for i in range(3):
		var cx := x - 4.7 * s - (1.4 + i * 1.5) * s
		ctx.fill_style = "rgba(0,0,0,.4)"; ctx.begin_path(); ctx.ellipse(cx, y + 2, 0.22 * s, 0.05 * s, 0, 0, TAU); ctx.fill()
		ctx.fill_style = "#ff7a1a"; ctx.begin_path(); ctx.move_to(cx - 0.2 * s, y); ctx.line_to(cx, y - 0.62 * s); ctx.line_to(cx + 0.2 * s, y); ctx.fill()
		ctx.fill_style = "#fff"; ctx.fill_rect(cx - 0.1 * s, y - 0.33 * s, 0.2 * s, 0.1 * s)
	car(ctx, {"x": x, "y": y, "shape": Cfg.POLICE_SHAPE, "color": "#eef0f6", "scale": scale, "wheel": 0, "police": true, "t": t + seed_v, "lights": false, "driver": true})

static func gap_arrows(ctx: Ctx, x0: float, x1: float, y: float, scale: float, t: float) -> void:
	ctx.save(); ctx.global_composite_operation = "lighter"
	var x := x0
	while x < x1:
		var a := 0.25 + 0.5 * maxf(0.0, sin(t * 6 - x * 0.03))
		ctx.fill_style = "rgba(61,255,122,%f)" % a
		ctx.begin_path(); ctx.move_to(x, y - 18 * scale); ctx.line_to(x + 18, y - 9 * scale); ctx.line_to(x, y); ctx.line_to(x + 5, y - 9 * scale); ctx.fill()
		x += 46
	ctx.restore()

static func world(ctx: Ctx, cam_x: float, t: float, env: Dictionary) -> void:
	Scenery.draw(ctx, cam_x, t, env)
