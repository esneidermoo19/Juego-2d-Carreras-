class_name Scenery
extends RefCounted
# Escenarios nocturnos: cielo, edificios con parallax, gente y objetos junto a la pista (puerto de scenes.js)

const PPM := Cfg.PPM
const SIDE := Cfg.ROAD_TOP - 14.0     # base de los edificios
const WALK := Cfg.ROAD_TOP - 3.0      # donde pisa la gente
const SIGNS := ["#19d3ff", "#ff2d6f", "#7cff4d", "#ffd400"]
const BOX_COLORS := ["#7a1f2b", "#1f4d7a", "#2b6b3a", "#8a5a1f", "#5a2b7a", "#1f6b6b"]
const JACKETS := ["#ff2d6f", "#19d3ff", "#ffd400", "#7cff4d", "#b266ff", "#ff7a1a", "#e8e8f0", "#2b2b3a"]
const SKIN := ["#e8c4a0", "#c68c63", "#8d5a3a", "#f1d0b5"]
const STALL_NAMES := ["TACOS", "AREPAS", "CAFÉ", "PIZZA", "EMPANADAS"]
const BANNER_TEXT := ["TURBO", "NEON", "NITRO", "DRAG", "GRIP", "SPEED"]

static func hash_n(n: float) -> float:
	var x := sin(n * 127.1 + 311.7) * 43758.5453
	return x - floorf(x)

static func pick(arr: Array, seed_v: float):
	return arr[int(floorf(hash_n(seed_v) * arr.size()))]

const STYLES := {
	"autopista": {
		"sky": ["#04010d", "#1a0838", "#5a1470", "#ff4f8b"], "moon": "#fdf4ff",
		"road": {"top": "#2d2c3d", "bot": "#15141f", "a": "#19d3ff", "b": "#ff2d6f", "walk": "#231a3a", "walkTop": "#352a52"},
		"layers": [
			{"f": 0.03, "kinds": [["tower", 1]], "col": "#1b1040", "seed": 11},
			{"f": 0.08, "kinds": [["tower", 1]], "col": "#150a33", "win": "#ffd27a", "seed": 23},
			{"f": 0.22, "kinds": [["tower", 1]], "col": "#0d0620", "win": "#ff62b0", "seed": 37, "neon": true},
		],
		"props": {"crowd": 4, "banner": 3, "flood": 2, "drone": 1, "tires": 2, "bikes": 2, "stall": 1},
	},
	"barrio": {
		"sky": ["#07040f", "#2a1030", "#7a2a55", "#ffa05a"], "moon": "#ffe9c8",
		"road": {"top": "#35303a", "bot": "#1a1720", "a": "#ffd400", "b": "#ff7a1a", "walk": "#2e2036", "walkTop": "#4a3550"},
		"layers": [
			{"f": 0.04, "kinds": [["tower", 1]], "col": "#2a1233", "win": "#ffb36b", "seed": 51},
			{"f": 0.10, "kinds": [["house", 1]], "col": "#2a1838", "win": "#ffb347", "seed": 61, "pal": ["#3a1b3f", "#2a2250", "#4a2230", "#1f3a4a"]},
			{"f": 0.22, "kinds": [["house", 1]], "col": "#1b0f28", "win": "#ffc766", "seed": 71, "pal": ["#4a2a3f", "#33305f", "#5a2d34", "#244a5a", "#4a3a24"]},
		],
		"props": {"crowd": 6, "stall": 4, "fire": 3, "bikes": 2, "banner": 1, "tires": 1, "drone": 1},
		"festoons": true,
	},
	"puerto": {
		"sky": ["#020812", "#0b1d3a", "#1f4a73", "#5ab4d8"], "moon": "#dff3ff",
		"road": {"top": "#2a3340", "bot": "#121820", "a": "#19d3ff", "b": "#7cff4d", "walk": "#1c2638", "walkTop": "#2d3d56"},
		"layers": [
			{"f": 0.04, "kinds": [["crane", 1], ["container", 2]], "col": "#0c1a30", "seed": 81},
			{"f": 0.10, "kinds": [["container", 3], ["crane", 1], ["tank", 1]], "col": "#10213a", "seed": 91},
			{"f": 0.22, "kinds": [["container", 4], ["tank", 1]], "col": "#0a1424", "seed": 101},
		],
		"props": {"crowd": 2, "container": 5, "flood": 3, "tires": 2, "banner": 2, "drone": 1, "fire": 1},
		"fog": "120,190,230",
	},
	"industrial": {
		"sky": ["#050308", "#1d0f1f", "#4a1a24", "#e8602a"],
		"road": {"top": "#322c2c", "bot": "#161214", "a": "#ff7a1a", "b": "#ff2d6f", "walk": "#2a1a1c", "walkTop": "#463030"},
		"layers": [
			{"f": 0.04, "kinds": [["chimney", 2], ["tank", 2], ["factory", 1]], "col": "#1b0c14", "seed": 111},
			{"f": 0.10, "kinds": [["factory", 3], ["chimney", 1], ["tank", 1]], "col": "#150a10", "win": "#ffb347", "seed": 121},
			{"f": 0.22, "kinds": [["tank", 2], ["factory", 2]], "col": "#0d060a", "win": "#ff7a3a", "seed": 131},
		],
		"props": {"crowd": 2, "fire": 4, "tires": 3, "flood": 3, "banner": 2, "container": 1, "drone": 1},
		"fog": "230,110,50",
	},
}

static var _built := {}     # capas de edificios por escenario
static var _envs := {}
static var _stars: Array = []

# ---------- Cielo ----------
static func sky(ctx: Ctx, id: String) -> void:
	var st: Dictionary = STYLES[id]
	var h := Cfg.ROAD_TOP + 20.0
	var g := ctx.create_linear_gradient(0, 0, 0, h)
	var ps := [0.0, 0.45, 0.8, 1.0]
	for i in range(4):
		g.add_stop(ps[i], st["sky"][i])
	ctx.fill_style = g
	ctx.fill_rect(0, 0, Cfg.W, h)
	ctx.fill_style = "#fff"
	if _stars.is_empty():
		for i in range(110):
			var big := hash_n(i + 3) < 0.15
			_stars.append([hash_n(i) * Cfg.W, hash_n(i + 50) * h * 0.6, 2.0 if big else 1.0, 0.3 + hash_n(i + 9) * 0.7])
	ctx.cached("stars", Vector2.ZERO, func():
		for s in _stars:
			ctx.global_alpha = s[3]
			ctx.fill_rect(s[0], s[1], s[2], s[2])
		ctx.global_alpha = 1.0)
	if st.has("moon"):
		var mg := ctx.create_radial_gradient(990, 110, 10, 990, 110, 120)
		mg.add_stop(0, "rgba(255,240,255,.5)"); mg.add_stop(1, "rgba(255,240,255,0)")
		ctx.fill_style = mg; ctx.fill_rect(840, 0, 300, 260)
		ctx.fill_style = st["moon"]; ctx.begin_path(); ctx.arc(990, 110, 42, 0, TAU); ctx.fill()
		ctx.fill_style = "rgba(150,130,170,.35)"
		for c in [[975, 98, 9], [1004, 124, 7], [996, 92, 5]]:
			ctx.begin_path(); ctx.arc(c[0], c[1], c[2], 0, TAU); ctx.fill()

# ---------- Edificios en capas ----------
static func make_building(kind: String, L: Dictionary, i: int, x: float) -> Dictionary:
	var s: float = L["seed"] + i
	var b := {"kind": kind, "x": x, "w": 80 + hash_n(s + 1) * 70, "h": 70 + hash_n(s + 2) * 110, "wins": [], "col": L["col"]}
	var r1 := hash_n(s + 1); var r2 := hash_n(s + 2)
	match kind:
		"tower": b["w"] = 70 + r1 * 90; b["h"] = 80 + r2 * 200
		"house":
			b["w"] = 60 + r1 * 50; b["h"] = 55 + r2 * 45
			b["col"] = pick(L["pal"], s + 3) if L.has("pal") else L["col"]
		"container":
			b["w"] = 70 + r1 * 50; b["n"] = 1 + int(floorf(r2 * 3)); b["h"] = b["n"] * 20.0
			var cols := []
			for k in range(b["n"]):
				cols.append(pick(BOX_COLORS, s + k * 7))
			b["cols"] = cols
		"crane": b["w"] = 120 + r1 * 40; b["h"] = 190 + r2 * 100
		"tank": b["w"] = 70 + r1 * 40; b["h"] = 60 + r2 * 50
		"chimney": b["w"] = 22 + r1 * 12; b["h"] = 150 + r2 * 100
		"factory": b["w"] = 120 + r1 * 80; b["h"] = 70 + r2 * 40
	if L.has("win") and (kind == "tower" or kind == "house" or kind == "factory"):
		var cx := 8.0
		while cx < b["w"] - 14:
			var cy := 12.0
			while cy < b["h"] - 14:
				if hash_n(s * 31 + cx * 7 + cy) > 0.55:
					b["wins"].append(cx); b["wins"].append(cy)
				cy += 18
			cx += 14
	if L.get("neon", false) and kind == "tower" and hash_n(s + 9) > 0.6:
		b["sign"] = {"y": 18 + hash_n(s + 4) * b["h"] * 0.4, "c": SIGNS[i % 4]}
	return b

static func build_layers(sid: String) -> Array:
	if _built.has(sid):
		return _built[sid]
	var st: Dictionary = STYLES[sid]
	var res := []
	for L in st["layers"]:
		var out := {"f": L["f"], "col": L["col"], "win": L.get("win", ""), "b": [], "period": 0.0, "key": "%s/%d:" % [sid, res.size()]}
		var total := 0.0
		for k in L["kinds"]:
			total += k[1]
		var x := 0.0; var i := 0
		while x < 6000:
			var r: float = hash_n(L["seed"] + i + 77) * total
			var kind: String = L["kinds"][0][0]
			for k in L["kinds"]:
				if r < k[1]:
					kind = k[0]; break
				r -= k[1]
			var b := make_building(kind, L, i, x)
			out["b"].append(b)
			x += b["w"] + 4 + hash_n(L["seed"] + i + 200) * 14
			i += 1
		out["period"] = x
		res.append(out)
	_built[sid] = res
	return res

static func windows(ctx: Ctx, b: Dictionary, sx: float, L: Dictionary) -> void:
	var w: Array = b["wins"]
	if w.is_empty():
		return
	ctx.fill_style = L["win"]; ctx.global_alpha = 0.75
	for i in range(0, w.size(), 2):
		ctx.fill_rect(sx + w[i], SIDE - b["h"] + w[i + 1], 5, 7)
	ctx.global_alpha = 1.0

static func draw_building(ctx: Ctx, b: Dictionary, sx: float, L: Dictionary, t: float, mode: int = 0) -> void:
	var top: float = SIDE - b["h"]
	if mode == 2:
		match b["kind"]:
			"crane":
				ctx.fill_style = "#ff2040" if sin(t * 3 + b["x"]) > 0 else "#601020"
				ctx.begin_path(); ctx.arc(sx - 38, top - 6, 3, 0, TAU); ctx.fill()
			"chimney":
				ctx.fill_style = "#ff2040" if sin(t * 2.4 + b["x"]) > 0 else "#601020"
				ctx.begin_path(); ctx.arc(sx + b["w"] / 2, top - 3, 3, 0, TAU); ctx.fill()
				var g2 := ctx.create_radial_gradient(sx + b["w"] / 2, top - 16, 2, sx + b["w"] / 2, top - 16, 60)
				g2.add_stop(0, "rgba(255,120,60,.3)"); g2.add_stop(1, "rgba(255,120,60,0)")
				ctx.global_composite_operation = "lighter"; ctx.fill_style = g2; ctx.fill_rect(sx - 60, top - 80, b["w"] + 120, 120)
				ctx.global_composite_operation = "source-over"
		return
	match b["kind"]:
		"tower":
			ctx.fill_style = L["col"]; ctx.fill_rect(sx, top, b["w"], b["h"])
			windows(ctx, b, sx, L)
			if b.has("sign"):
				var sg: Dictionary = b["sign"]
				ctx.fill_style = sg["c"]
				ctx.global_alpha = 0.25; ctx.fill_rect(sx + b["w"] * 0.15 - 3, top + sg["y"] - 3, b["w"] * 0.7 + 6, 20)
				ctx.global_alpha = 1.0; ctx.fill_rect(sx + b["w"] * 0.15, top + sg["y"], b["w"] * 0.7, 14)
		"house":
			ctx.fill_style = b["col"]; ctx.fill_rect(sx, top, b["w"], b["h"])
			ctx.fill_style = "#150b26"
			ctx.begin_path(); ctx.move_to(sx - 5, top); ctx.line_to(sx + b["w"] / 2, top - b["w"] * 0.3); ctx.line_to(sx + b["w"] + 5, top); ctx.close_path(); ctx.fill()
			windows(ctx, b, sx, L)
			ctx.fill_style = "rgba(255,190,90,.85)"; ctx.fill_rect(sx + b["w"] * 0.5 - 5, SIDE - 17, 10, 17)
		"container":
			for i in range(b["n"]):
				var y: float = SIDE - (i + 1) * 20.0
				ctx.fill_style = b["cols"][i]; ctx.fill_rect(sx, y, b["w"], 20)
				ctx.fill_style = "rgba(0,0,0,.28)"
				var x := sx + 6
				while x < sx + b["w"] - 3:
					ctx.fill_rect(x, y + 2, 2, 16); x += 8
				ctx.fill_style = "rgba(255,255,255,.12)"; ctx.fill_rect(sx, y, b["w"], 2)
		"crane":
			ctx.stroke_style = L["col"]; ctx.line_width = 5
			ctx.begin_path()
			ctx.move_to(sx + b["w"] * 0.35, SIDE); ctx.line_to(sx + b["w"] * 0.42, top)
			ctx.move_to(sx + b["w"] * 0.6, SIDE); ctx.line_to(sx + b["w"] * 0.52, top)
			ctx.stroke()
			ctx.line_width = 2
			for k in range(1, 6):
				var y2: float = SIDE - b["h"] * k / 6.0
				ctx.begin_path(); ctx.move_to(sx + b["w"] * 0.37, y2); ctx.line_to(sx + b["w"] * 0.56, y2 - b["h"] / 12.0); ctx.stroke()
			ctx.fill_style = L["col"]
			ctx.fill_rect(sx - 40, top - 4, b["w"] + 90, 8)
			ctx.fill_rect(sx + b["w"] * 0.38, top - 18, 22, 16)
			ctx.fill_rect(sx - 30, top + 4, 2, 50)
			if mode == 0: draw_building(ctx, b, sx, L, t, 2)
		"tank":
			ctx.fill_style = L["col"]; ctx.fill_rect(sx, top, b["w"], b["h"])
			ctx.begin_path(); ctx.ellipse(sx + b["w"] / 2, top, b["w"] / 2, b["w"] * 0.16, 0, PI, TAU); ctx.fill()
			ctx.fill_style = "rgba(255,255,255,.07)"
			ctx.fill_rect(sx, top + b["h"] * 0.3, b["w"], 3); ctx.fill_rect(sx, top + b["h"] * 0.65, b["w"], 3)
			ctx.fill_style = "#ffb347"
			var xx := sx + 8
			while xx < sx + b["w"] - 4:
				ctx.fill_rect(xx, top - 2, 3, 3); xx += 16
		"chimney":
			ctx.fill_style = L["col"]; ctx.fill_rect(sx, top, b["w"], b["h"])
			ctx.fill_style = "rgba(255,70,70,.45)"; ctx.fill_rect(sx, top + 10, b["w"], 8); ctx.fill_rect(sx, top + 32, b["w"], 8)
			if mode == 0: draw_building(ctx, b, sx, L, t, 2)
		"factory":
			ctx.fill_style = L["col"]; ctx.fill_rect(sx, top, b["w"], b["h"])
			var fx := sx
			while fx < sx + b["w"] - 10:
				ctx.begin_path(); ctx.move_to(fx, top); ctx.line_to(fx + 26, top); ctx.line_to(fx + 26, top - 14); ctx.close_path(); ctx.fill()
				fx += 26
			windows(ctx, b, sx, L)
			ctx.fill_style = "rgba(255,170,70,.7)"; ctx.fill_rect(sx + b["w"] * 0.5 - 14, SIDE - 22, 28, 22)

static func layer(ctx: Ctx, L: Dictionary, cam_x: float, t: float) -> void:
	var off := fposmod(cam_x * L["f"], L["period"])
	var lk: String = L["key"]
	for k in range(2):
		for bi in range(L["b"].size()):
			var b: Dictionary = L["b"][bi]
			var sx: float = b["x"] - off + k * L["period"]
			if sx > Cfg.W or sx + b["w"] + 40 < 0:
				continue
			# parte estática en caché (se dibuja en x=0 y se desplaza); luces animadas aparte
			ctx.cached(lk + str(bi), Vector2(sx, 0), func(): draw_building(ctx, b, 0.0, L, t, 1))
			if b["kind"] == "crane" or b["kind"] == "chimney":
				draw_building(ctx, b, sx, L, t, 2)

# ---------- Pista ----------
static func road(ctx: Ctx, cam_x: float, rd: Dictionary, lanes: Array) -> void:
	var top := Cfg.ROAD_TOP; var bot := Cfg.ROAD_BOTTOM; var W := float(Cfg.W)
	ctx.fill_style = rd["walk"]; ctx.fill_rect(0, top - 14, W, 14)
	ctx.fill_style = rd["walkTop"]; ctx.fill_rect(0, top - 14, W, 2)
	var g := ctx.create_linear_gradient(0, top, 0, bot)
	g.add_stop(0, rd["top"]); g.add_stop(1, rd["bot"])
	ctx.fill_style = g; ctx.fill_rect(0, top, W, bot - top)
	ctx.fill_style = rd["a"]; ctx.fill_rect(0, top, W, 2)
	ctx.fill_style = rd["b"]; ctx.fill_rect(0, bot - 2, W, 2)
	# líneas discontinuas entre carriles (36 trazo, 28 hueco)
	ctx.fill_style = "rgba(255,255,255,.5)"
	var off := fposmod(cam_x, 64.0)
	for i in range(lanes.size() - 1):
		var y: float = (lanes[i] + lanes[i + 1]) / 2.0 - 4.0 - 1.5
		var x := -off
		while x < W:
			ctx.fill_rect(maxf(x, 0.0), y, minf(x + 36.0, W) - maxf(x, 0.0), 3)
			x += 64.0

static func fog(ctx: Ctx, rgb: String) -> void:
	var g := ctx.create_linear_gradient(0, SIDE - 130, 0, SIDE)
	g.add_stop(0, "rgba(%s,0)" % rgb); g.add_stop(1, "rgba(%s,0.28)" % rgb)
	ctx.fill_style = g; ctx.fill_rect(0, SIDE - 130, Cfg.W, 130)

static func pole(ctx: Ctx, x: float) -> void:
	var by := Cfg.ROAD_TOP - 8
	ctx.fill_style = "#2a2147"
	ctx.fill_rect(x - 3, by - 150, 6, 150)
	ctx.fill_rect(x - 3, by - 150, 34, 5)
	var gl := ctx.create_radial_gradient(x + 30, by - 142, 2, x + 30, by - 142, 110)
	gl.add_stop(0, "rgba(255,220,150,.5)"); gl.add_stop(1, "rgba(255,220,150,0)")
	ctx.fill_style = gl; ctx.fill_rect(x - 90, by - 250, 240, 260)
	ctx.fill_style = "#fff3c4"; ctx.fill_rect(x + 20, by - 146, 22, 5)
	ctx.save()
	ctx.translate(x + 30, Cfg.ROAD_TOP + 90); ctx.scale(1, 0.22)
	var pg := ctx.create_radial_gradient(0, 0, 0, 0, 0, 170)
	pg.add_stop(0, "rgba(255,225,160,.2)"); pg.add_stop(1, "rgba(255,225,160,0)")
	ctx.fill_style = pg; ctx.begin_path(); ctx.arc(0, 0, 170, 0, TAU); ctx.fill()
	ctx.restore()

static func festoons(ctx: Ctx, cam_x: float, gap: float) -> void:
	var y0 := Cfg.ROAD_TOP - 8 - 148
	var k := maxi(0, int(floorf((cam_x - 260) / gap)))
	while k <= int(ceilf((cam_x + Cfg.W) / gap)):
		var x0 := k * gap + 200 - cam_x
		ctx.stroke_style = "#120a1f"; ctx.line_width = 1.5
		ctx.begin_path()
		for i in range(13):
			var u := i / 12.0
			var px := x0 + u * gap; var py := y0 + 34 * 4 * u * (1 - u)
			if i == 0: ctx.move_to(px, py)
			else: ctx.line_to(px, py)
		ctx.stroke()
		for i in range(1, 12):
			var u2 := i / 12.0
			var px2 := x0 + u2 * gap; var py2 := y0 + 34 * 4 * u2 * (1 - u2)
			ctx.fill_style = SIGNS[(i + k) % 4]
			ctx.global_alpha = 0.28; ctx.begin_path(); ctx.arc(px2, py2 + 3, 7, 0, TAU); ctx.fill()
			ctx.global_alpha = 1.0; ctx.begin_path(); ctx.arc(px2, py2 + 3, 2.6, 0, TAU); ctx.fill()
		k += 1

static func marker(ctx: Ctx, x: float, label: String) -> void:
	var by := Cfg.ROAD_TOP - 8
	ctx.fill_style = "#3a2f5c"; ctx.fill_rect(x - 2, by - 60, 4, 60)
	ctx.fill_style = "#0c0720"; ctx.fill_rect(x - 34, by - 92, 68, 34)
	ctx.stroke_style = "#19d3ff"; ctx.line_width = 2; ctx.stroke_rect(x - 34, by - 92, 68, 34)
	UI.text(ctx, label, x, by - 75, {"size": 18, "align": "center", "base": "middle", "glow": "#19d3ff"})

static func gate(ctx: Ctx, x: float, label: String, col: String) -> void:
	if x < -160 or x > Cfg.W + 160:
		return
	var by := Cfg.ROAD_TOP - 8; var top := by - 185
	ctx.fill_style = "#2a2147"
	ctx.fill_rect(x - 100, top, 8, 185); ctx.fill_rect(x + 92, top, 8, 185)
	ctx.fill_style = "#0c0720"; ctx.fill_rect(x - 100, top, 200, 46)
	ctx.fill_style = col; ctx.fill_rect(x - 100, top, 200, 3); ctx.fill_rect(x - 100, top + 43, 200, 3)
	UI.text(ctx, label, x, top + 24, {"size": 26, "align": "center", "base": "middle", "italic": true, "glow": col})

static func checker_line(ctx: Ctx, x: float) -> void:
	if x < -30 or x > Cfg.W + 30:
		return
	var rows := int(ceilf((Cfg.ROAD_BOTTOM - Cfg.ROAD_TOP) / 10.0))
	for r in range(rows):
		for c in range(2):
			ctx.fill_style = "#fff" if (r + c) % 2 == 1 else "#111"
			ctx.fill_rect(x + c * 10, Cfg.ROAD_TOP + r * 10, 10, 10)

# ---------- Gente ----------
static func person(ctx: Ctx, x: float, by: float, seed_v: float, t: float, cheer: bool) -> void:
	var h := 17 + hash_n(seed_v) * 7
	var bob := absf(sin(t * 6 + seed_v)) * 3 if cheer else 0.0
	var y := by - bob
	var jacket: String = pick(JACKETS, seed_v + 3)
	ctx.fill_style = "#1a1730"; ctx.fill_rect(x - 2.2, y - h * 0.42, 4.4, h * 0.42)
	ctx.fill_style = jacket; ctx.fill_rect(x - 3.6, y - h * 0.78, 7.2, h * 0.4)
	ctx.fill_style = pick(SKIN, seed_v + 5)
	ctx.begin_path(); ctx.arc(x, y - h * 0.88, 3.3, 0, TAU); ctx.fill()
	if cheer:
		ctx.stroke_style = jacket; ctx.line_width = 2.2
		var w := sin(t * 8 + seed_v) * 2
		ctx.begin_path()
		ctx.move_to(x - 3.5, y - h * 0.72); ctx.line_to(x - 7, y - h * 1.08 - w)
		ctx.move_to(x + 3.5, y - h * 0.72); ctx.line_to(x + 7, y - h * 1.08 + w)
		ctx.stroke()
	var o := hash_n(seed_v + 9)
	if o > 0.86:
		ctx.fill_style = "#fff"; ctx.fill_rect(x + 4, y - h * 1.1, 3, 5)
		ctx.global_composite_operation = "lighter"; ctx.fill_style = "rgba(180,220,255,.3)"
		ctx.begin_path(); ctx.arc(x + 5.5, y - h * 1.1, 6, 0, TAU); ctx.fill()
		ctx.global_composite_operation = "source-over"
	elif o > 0.74:
		ctx.global_composite_operation = "lighter"
		ctx.stroke_style = pick(SIGNS, seed_v + 4); ctx.line_width = 2.4
		ctx.begin_path(); ctx.move_to(x - 7, y - h * 1.08); ctx.line_to(x - 11, y - h * 1.3 + sin(t * 8 + seed_v) * 2); ctx.stroke()
		ctx.global_composite_operation = "source-over"

# ---------- Objetos junto a la pista ----------
static func bike_prop(ctx: Ctx, bx: float, y: float, seed_v: float) -> void:
	var col: String = pick(SIGNS, seed_v)
	ctx.global_composite_operation = "lighter"; ctx.fill_style = col; ctx.global_alpha = 0.35
	ctx.begin_path(); ctx.ellipse(bx + 11, y, 18, 3, 0, 0, TAU); ctx.fill()
	ctx.global_alpha = 1.0; ctx.global_composite_operation = "source-over"
	ctx.stroke_style = "#0c0c12"; ctx.line_width = 3
	for wx in [bx, bx + 22]:
		ctx.begin_path(); ctx.arc(wx, y - 6, 6, 0, TAU); ctx.stroke()
	ctx.stroke_style = "#8a8fa8"; ctx.line_width = 2
	ctx.begin_path(); ctx.move_to(bx, y - 6); ctx.line_to(bx + 10, y - 14); ctx.line_to(bx + 22, y - 6)
	ctx.move_to(bx + 19, y - 14); ctx.line_to(bx + 22, y - 21); ctx.stroke()
	ctx.fill_style = col; ctx.begin_path(); ctx.ellipse(bx + 12, y - 16, 7, 3.5, 0, 0, TAU); ctx.fill()
	ctx.fill_style = pick(JACKETS, seed_v + 2); ctx.fill_rect(bx + 5, y - 26, 6, 11)
	ctx.fill_style = "#e8e8f0"; ctx.begin_path(); ctx.arc(bx + 8, y - 30, 4, 0, TAU); ctx.fill()

static func draw_prop(ctx: Ctx, type: String, x: float, seed_v: float, t: float) -> void:
	match type:
		"crowd":
			var n := 6 + int(floorf(hash_n(seed_v) * 6))
			for j in range(n):
				person(ctx, x + j * 12 + hash_n(seed_v + j) * 4, WALK - (j % 2) * 3, seed_v * 7 + j, t, hash_n(seed_v * 3 + j) > 0.45)
		"stall":
			var w := 44.0
			var awn: String = pick(["#ff2d6f", "#19d3ff", "#ffd400", "#7cff4d"], seed_v)
			person(ctx, x + w / 2, WALK - 14, seed_v + 5, t, false)
			ctx.fill_style = "#4a3a2a"; ctx.fill_rect(x, WALK - 14, w, 14)
			ctx.fill_style = "#2a1f14"; ctx.fill_rect(x, WALK - 14, w, 3)
			for i in range(6):
				ctx.fill_style = awn if i % 2 == 1 else "#f4f0ff"; ctx.fill_rect(x - 4 + i * 8, WALK - 42, 8, 10)
			ctx.fill_style = "#3a2f5c"; ctx.fill_rect(x - 3, WALK - 42, 2, 28); ctx.fill_rect(x + w + 1, WALK - 42, 2, 28)
			var g := ctx.create_radial_gradient(x + w / 2, WALK - 28, 1, x + w / 2, WALK - 28, 36)
			g.add_stop(0, "rgba(255,220,140,.55)"); g.add_stop(1, "rgba(255,220,140,0)")
			ctx.global_composite_operation = "lighter"; ctx.fill_style = g; ctx.fill_rect(x - 20, WALK - 66, w + 40, 66)
			ctx.global_composite_operation = "source-over"
			UI.text(ctx, pick(STALL_NAMES, seed_v + 2), x + w / 2, WALK - 52, {"size": 12, "align": "center", "base": "middle", "color": awn, "glow": awn})
			for k in range(3):
				var u := fposmod(t * 14 + k * 8, 22.0)
				ctx.fill_style = "rgba(255,255,255,%f)" % (0.35 * (1 - u / 22))
				ctx.begin_path(); ctx.arc(x + 14 + k * 8 + sin(u) * 2, WALK - 18 - u, 2.5, 0, TAU); ctx.fill()
		"fire":
			ctx.fill_style = "#3a2f4a"; ctx.fill_rect(x, WALK - 20, 14, 20)
			ctx.fill_style = "#6a5a7a"; ctx.fill_rect(x, WALK - 14, 14, 2); ctx.fill_rect(x, WALK - 6, 14, 2)
			ctx.global_composite_operation = "lighter"
			var f := sin(t * 11 + seed_v) * 3; var f2 := sin(t * 15 + seed_v * 2) * 2
			ctx.fill_style = "rgba(255,90,20,.85)"
			ctx.begin_path(); ctx.move_to(x + 1, WALK - 20); ctx.quad_to(x + 5 + f2, WALK - 34, x + 7 + f, WALK - 44 - f); ctx.quad_to(x + 10, WALK - 32, x + 13, WALK - 20); ctx.fill()
			ctx.fill_style = "rgba(255,200,60,.9)"
			ctx.begin_path(); ctx.move_to(x + 4, WALK - 20); ctx.quad_to(x + 6, WALK - 30, x + 7 + f2, WALK - 36); ctx.quad_to(x + 9, WALK - 28, x + 10, WALK - 20); ctx.fill()
			var g2 := ctx.create_radial_gradient(x + 7, WALK - 24, 2, x + 7, WALK - 24, 80)
			g2.add_stop(0, "rgba(255,140,50,.4)"); g2.add_stop(1, "rgba(255,140,50,0)")
			ctx.fill_style = g2; ctx.fill_rect(x - 80, WALK - 110, 170, 150)
			ctx.save(); ctx.translate(x + 7, Cfg.ROAD_TOP + 40); ctx.scale(1, 0.3)
			var rg := ctx.create_radial_gradient(0, 0, 0, 0, 0, 110)
			rg.add_stop(0, "rgba(255,130,40,.28)"); rg.add_stop(1, "rgba(255,130,40,0)")
			ctx.fill_style = rg; ctx.begin_path(); ctx.arc(0, 0, 110, 0, TAU); ctx.fill(); ctx.restore()
			ctx.global_composite_operation = "source-over"
		"tires":
			for i in range(3):
				ctx.fill_style = "#0d0d14"; ctx.fill_rect(x, WALK - 8 * (i + 1), 24, 8)
				ctx.fill_style = "#e8e8f0"; ctx.fill_rect(x + 2, WALK - 8 * (i + 1) + 3, 20, 2)
			ctx.fill_style = "#ff2040"; ctx.fill_rect(x + 20, WALK - 26, 3, 3)
		"flood":
			ctx.fill_style = "#2a2147"; ctx.fill_rect(x, WALK - 110, 4, 110)
			ctx.fill_style = "#15102a"; ctx.fill_rect(x - 14, WALK - 122, 32, 12)
			ctx.fill_style = "#fff"
			for i in range(4):
				ctx.fill_rect(x - 11 + i * 8, WALK - 120, 5, 6)
			ctx.global_composite_operation = "lighter"
			var g3 := ctx.create_radial_gradient(x + 2, WALK - 116, 2, x + 2, WALK - 116, 140)
			g3.add_stop(0, "rgba(255,255,255,.32)"); g3.add_stop(1, "rgba(255,255,255,0)")
			ctx.fill_style = g3; ctx.fill_rect(x - 140, WALK - 260, 290, 300)
			var cg := ctx.create_linear_gradient(0, WALK - 112, 0, Cfg.ROAD_TOP + 130)
			cg.add_stop(0, "rgba(255,255,255,.12)"); cg.add_stop(1, "rgba(255,255,255,0)")
			ctx.fill_style = cg
			ctx.begin_path(); ctx.move_to(x - 10, WALK - 112); ctx.line_to(x + 14, WALK - 112); ctx.line_to(x + 100, Cfg.ROAD_TOP + 130); ctx.line_to(x - 70, Cfg.ROAD_TOP + 130); ctx.fill()
			ctx.global_composite_operation = "source-over"
		"banner":
			var col: String = pick(SIGNS, seed_v + 1)
			for i in range(11):
				ctx.fill_style = "#ffd400" if i % 2 == 1 else "#14101f"; ctx.fill_rect(x + i * 10, WALK - 12, 10, 12)
			ctx.fill_style = "#3a2f5c"; ctx.fill_rect(x + 14, WALK - 40, 3, 28); ctx.fill_rect(x + 92, WALK - 40, 3, 28)
			ctx.fill_style = "#0c0720"; ctx.fill_rect(x + 6, WALK - 58, 98, 26)
			ctx.stroke_style = col; ctx.line_width = 2; ctx.stroke_rect(x + 6, WALK - 58, 98, 26)
			UI.text(ctx, pick(BANNER_TEXT, seed_v), x + 55, WALK - 45, {"size": 17, "align": "center", "base": "middle", "italic": true, "glow": col})
		"bikes":
			var n2 := 2 + int(floorf(hash_n(seed_v) * 2))
			for i in range(n2):
				bike_prop(ctx, x + i * 36, WALK, seed_v + i)
		"drone":
			var y := 215 + sin(t * 1.3 + seed_v) * 12; var dx := x + sin(t * 0.7 + seed_v) * 20
			ctx.fill_style = "#15102a"; ctx.fill_rect(dx - 10, y - 3, 20, 6)
			ctx.stroke_style = "#8a8fa8"; ctx.line_width = 2
			ctx.begin_path(); ctx.move_to(dx - 20, y - 6); ctx.line_to(dx - 4, y - 2); ctx.move_to(dx + 20, y - 6); ctx.line_to(dx + 4, y - 2); ctx.stroke()
			ctx.fill_style = "#ff2040" if sin(t * 8) > 0 else "#3dff7a"; ctx.fill_rect(dx - 2, y + 3, 4, 3)
			ctx.global_composite_operation = "lighter"
			var bg := ctx.create_linear_gradient(0, y, 0, Cfg.ROAD_TOP + 40)
			bg.add_stop(0, "rgba(180,220,255,.22)"); bg.add_stop(1, "rgba(180,220,255,0)")
			ctx.fill_style = bg
			ctx.begin_path(); ctx.move_to(dx - 3, y + 6); ctx.line_to(dx + 3, y + 6); ctx.line_to(dx + 60, Cfg.ROAD_TOP + 40); ctx.line_to(dx - 40, Cfg.ROAD_TOP + 40); ctx.fill()
			ctx.global_composite_operation = "source-over"
		"container":
			var n3 := 1 + int(floorf(hash_n(seed_v) * 3))
			for i in range(n3):
				var yy := WALK - (i + 1) * 20.0
				ctx.fill_style = pick(BOX_COLORS, seed_v * 5 + i); ctx.fill_rect(x, yy, 62, 20)
				ctx.fill_style = "rgba(0,0,0,.3)"
				var k2 := 4
				while k2 < 58:
					ctx.fill_rect(x + k2, yy + 2, 2, 16); k2 += 7
				ctx.fill_style = "rgba(255,255,255,.15)"; ctx.fill_rect(x, yy, 62, 2)

# ---------- Banderillero ----------
# step: 0 espera, 1..3 cuenta (3,2,1), 4 ¡ya!, 5 terminó. go_t: segundos desde la salida.
static func flagger(ctx: Ctx, x: float, y: float, step: int, go_t: float, t: float) -> void:
	var H := 46.0
	ctx.save()
	ctx.fill_style = "rgba(0,0,0,.35)"
	ctx.begin_path(); ctx.ellipse(x, y, 14, 3, 0, 0, TAU); ctx.fill()
	ctx.stroke_style = "#1d2238"; ctx.line_width = 4
	ctx.begin_path(); ctx.move_to(x - 3, y); ctx.line_to(x - 3, y - H * 0.42); ctx.move_to(x + 3, y); ctx.line_to(x + 3, y - H * 0.42); ctx.stroke()
	ctx.fill_style = "#ffb300"; ctx.fill_rect(x - 6, y - H * 0.78, 12, H * 0.38)
	ctx.fill_style = "#fff"; ctx.fill_rect(x - 6, y - H * 0.64, 12, 2); ctx.fill_rect(x - 6, y - H * 0.52, 12, 2)
	ctx.fill_style = "#c68c63"; ctx.begin_path(); ctx.arc(x, y - H * 0.88, 5, 0, TAU); ctx.fill()
	ctx.fill_style = "#e8e8f0"; ctx.begin_path(); ctx.arc(x, y - H * 0.9, 5.4, PI, TAU); ctx.fill()
	var up := PI * -0.42; var idle_r := PI * 0.38
	var aR := idle_r; var aL := PI - idle_r; var cR := "#ff2d4f"; var cL := "#ffd400"
	if step == 1: aR = up
	if step == 2: aR = up; aL = PI - up
	if step == 3: aR = PI * -0.56; aL = PI * -0.44
	if step == 4 and go_t < 1.4:
		var k := minf(1.0, go_t / 0.25)
		aR = PI * -0.45 + k * PI * 0.85; aL = PI - aR
		cR = "#3dff7a"; cL = "#3dff7a"
	_flag_arm(ctx, x + 6, y, H, aR, cR, t)
	_flag_arm(ctx, x - 6, y, H, aL, cL, t)
	ctx.restore()

static func _flag_arm(ctx: Ctx, sx: float, y: float, H: float, a: float, col: String, t: float) -> void:
	var ex := sx + cos(a) * 12; var ey := y - H * 0.72 + sin(a) * 12
	ctx.stroke_style = "#2a3150"; ctx.line_width = 3.5
	ctx.begin_path(); ctx.move_to(sx, y - H * 0.72); ctx.line_to(ex, ey); ctx.stroke()
	var px := ex + cos(a) * 18; var py := ey + sin(a) * 18
	ctx.stroke_style = "#ddd"; ctx.line_width = 1.5
	ctx.begin_path(); ctx.move_to(ex, ey); ctx.line_to(px, py); ctx.stroke()
	ctx.save(); ctx.translate(px, py); ctx.rotate(a)
	var w := sin(t * 14) * 2
	ctx.fill_style = col
	ctx.begin_path(); ctx.move_to(0, -2); ctx.line_to(15, -4 + w); ctx.line_to(15, 6 + w); ctx.line_to(0, 7); ctx.fill()
	ctx.restore()

# ---------- Armado de un escenario ----------
static func build_props(scene_id: String, length: float, heist: bool) -> Array:
	var st: Dictionary = STYLES[scene_id]
	var entries: Array = st["props"].keys()
	var total := 0.0
	for k in entries:
		total += st["props"][k]
	var salt := scene_id.length() * 7
	var out: Array = []
	var d := 14.0; var i := 0
	while d < length + 30:
		var r: float = hash_n(i * 13 + salt) * total
		var type: String = entries[0]
		for k in entries:
			if r < st["props"][k]:
				type = k; break
			r -= st["props"][k]
		out.append({"type": type, "x": d * PPM, "seed": i + salt})
		d += 9 + hash_n(i + 400 + salt) * 11
		i += 1
	if heist:
		return out.filter(func(o): return o["type"] != "crowd" and o["type"] != "bikes")
	for k in range(-3, 4):
		out.append({"type": "crowd", "x": (length + k * 7) * PPM - 40, "seed": 900 + k})
	out.append({"type": "crowd", "x": -9 * PPM, "seed": 950})
	out.append({"type": "crowd", "x": 19 * PPM, "seed": 951})
	out.sort_custom(func(a, b): return a["x"] < b["x"])
	return out

static func make_env(scene: Dictionary, mode: Dictionary) -> Dictionary:
	var key: String = "%s:%s:%s" % [scene["id"], mode["id"], mode["length"]]
	if _envs.has(key):
		return _envs[key]
	var mid: int = mode["lanes"].size() / 2
	var base: String = scene.get("base", scene["id"])
	var tun = null
	if scene.has("tunnel"):
		tun = scene["tunnel"].get(mode.get("key", mode["id"]), null)
	var e := {
		"sceneId": base, "style": STYLES[base], "start": scene["start"], "tunnel": tun, "heist": mode.get("heist", false),
		"length": mode["length"], "lanes": mode["lanes"], "markEvery": 200 if mode["length"] > 500 else 100,
		"flaggerY": (mode["lanes"][mid - 1] + mode["lanes"][mid]) / 2.0,
		"props": build_props(base, mode["length"], mode.get("heist", false)),
	}
	_envs[key] = e
	return e

# ---------- Túnel ----------
static func tunnel(ctx: Ctx, cam_x: float, t: float, a: float, b: float) -> void:
	var top := Cfg.ROAD_TOP; var bot := Cfg.ROAD_BOTTOM + 12; var W := float(Cfg.W)
	var x0 := a * PPM - cam_x; var x1 := b * PPM - cam_x
	var L := maxf(0.0, x0); var R := minf(W, x1)
	if R > L:
		ctx.save()
		ctx.begin_path(); ctx.rect(L, 0, R - L, bot); ctx.clip()
		var g := ctx.create_linear_gradient(0, 0, 0, top)
		g.add_stop(0, "#03030a"); g.add_stop(0.5, "#12121e"); g.add_stop(1, "#262636")
		ctx.fill_style = g; ctx.fill_rect(L, 0, R - L, top)
		var pan := 5 * PPM
		ctx.stroke_style = "rgba(0,0,0,.4)"; ctx.line_width = 2
		var k := int(floorf((cam_x + L) / pan))
		while k * pan - cam_x < R + pan:
			var x := k * pan - cam_x
			ctx.begin_path(); ctx.move_to(x, 70); ctx.line_to(x, top); ctx.stroke()
			k += 1
		ctx.fill_style = "#ff9a3d"; ctx.shadow_color = Ctx.color("#ff9a3d"); ctx.shadow_blur = 8
		ctx.fill_rect(L, top - 58, R - L, 4)
		ctx.shadow_blur = 0
		ctx.fill_style = "#0a0a12"; ctx.fill_rect(L, 0, R - L, 60)
		ctx.fill_style = "rgba(255,255,255,.06)"; ctx.fill_rect(L, 58, R - L, 3)
		var gp := 8 * PPM
		k = int(floorf((cam_x + L - 90) / gp))
		while k * gp - cam_x < R + 90:
			var x2 := k * gp - cam_x + gp / 2; var flick := 0.9 + 0.1 * sin(t * 9 + k * 3)
			ctx.fill_style = "#fff0c4"; ctx.fill_rect(x2 - 28, 52, 56, 7)
			ctx.global_composite_operation = "lighter"
			var cg := ctx.create_linear_gradient(0, 59, 0, top + 20)
			cg.add_stop(0, "rgba(255,214,140,%f)" % (0.30 * flick)); cg.add_stop(1, "rgba(255,214,140,0)")
			ctx.fill_style = cg
			ctx.begin_path(); ctx.move_to(x2 - 26, 59); ctx.line_to(x2 + 26, 59); ctx.line_to(x2 + 110, top + 20); ctx.line_to(x2 - 110, top + 20); ctx.fill()
			var pg := ctx.create_radial_gradient(x2, top + 90, 4, x2, top + 90, 150)
			pg.add_stop(0, "rgba(255,200,120,%f)" % (0.22 * flick)); pg.add_stop(1, "rgba(255,200,120,0)")
			ctx.fill_style = pg; ctx.fill_rect(x2 - 160, top + 20, 320, 200)
			ctx.global_composite_operation = "source-over"
			k += 1
		ctx.fill_style = "rgba(2,2,12,.34)"; ctx.fill_rect(L, top, R - L, bot - top)
		ctx.restore()
	_tunnel_frame(ctx, x0, true, top)
	_tunnel_frame(ctx, x1, false, top)

static func _tunnel_frame(ctx: Ctx, x: float, entry: bool, top: float) -> void:
	if x < -90 or x > Cfg.W + 90:
		return
	var fx := x - 46 if entry else x
	var fg := ctx.create_linear_gradient(fx, 0, fx + 46, 0)
	fg.add_stop(0, "#33333f" if entry else "#5a5a6c"); fg.add_stop(1, "#5a5a6c" if entry else "#33333f")
	ctx.fill_style = fg; ctx.fill_rect(fx, 0, 46, top + 6)
	ctx.fill_style = "#7a7a8c"; ctx.fill_rect(fx - (0 if entry else 4), 0, 50, 14)
	if entry:
		ctx.fill_style = "#071a2a"; ctx.fill_rect(x - 250, 96, 190, 52)
		ctx.stroke_style = "#19d3ff"; ctx.line_width = 2; ctx.stroke_rect(x - 250, 96, 190, 52)
		UI.text(ctx, "TÚNEL", x - 155, 123, {"size": 30, "align": "center", "base": "middle", "color": "#19d3ff", "glow": "#19d3ff"})

# ---------- Dibujo completo del fondo ----------
static func draw(ctx: Ctx, cam_x: float, t: float, e: Dictionary) -> void:
	var st: Dictionary = e["style"]
	var gap := 30 * PPM
	sky(ctx, e["sceneId"])
	for L in build_layers(e["sceneId"]):
		layer(ctx, L, cam_x, t)
	if st.has("fog"):
		fog(ctx, st["fog"])
	road(ctx, cam_x, st["road"], e["lanes"])
	if st.get("festoons", false):
		festoons(ctx, cam_x, gap)
	for p in e["props"]:
		var x: float = p["x"] - cam_x
		if x < -160 or x > Cfg.W + 160:
			continue
		draw_prop(ctx, p["type"], x, p["seed"], t)
	var k := maxi(0, int(floorf((cam_x - 260) / gap)))
	while k <= int(ceilf((cam_x + Cfg.W) / gap)):
		pole(ctx, k * gap + 200 - cam_x)
		k += 1
	if e["tunnel"] != null:
		tunnel(ctx, cam_x, t, e["tunnel"][0], e["tunnel"][1])
	var d: float = e["markEvery"]
	while d < e["length"]:
		var x2: float = d * PPM - cam_x
		if x2 > -60 and x2 < Cfg.W + 60:
			marker(ctx, x2, "%dm" % int(d))
		d += e["markEvery"]
	if not e["heist"]:
		checker_line(ctx, -cam_x - 10)
		checker_line(ctx, e["length"] * PPM - cam_x)
		gate(ctx, -cam_x, "SALIDA", "#7cff4d")
		gate(ctx, e["length"] * PPM - cam_x, "META", "#ffd400")
