class_name Ctx
extends RefCounted
# Capa de dibujo estilo "canvas 2D" sobre el RenderingServer de Godot.
# Permite portar el dibujo del juego web casi línea por línea (paths, gradientes, save/restore, etc.).

class Grad:
	var kind := "linear"          # linear | radial
	var p0 := Vector2.ZERO
	var p1 := Vector2.ZERO
	var r0 := 0.0
	var r1 := 0.0
	var stops: Array = []         # [[offset, Color], ...]
	func add_stop(off: float, col) -> void:
		stops.append([off, Ctx.color(col)])
	func key() -> String:
		var s := kind + str(snappedf(r0 / maxf(r1, 0.001), 0.01))
		for st in stops:
			s += "|" + str(snappedf(st[0], 0.001)) + st[1].to_html()
		return s

static var _ccache := {}
static var _gcache := {}

# ---------- Colores estilo CSS ----------
static func color(v) -> Color:
	if v is Color:
		return v
	var s: String = v
	if _ccache.has(s):
		return _ccache[s]
	var c := Color.BLACK
	if s.begins_with("#"):
		c = Color.html(s)
	elif s.begins_with("rgb"):
		var inner := s.substr(s.find("(") + 1, s.rfind(")") - s.find("(") - 1).split(",")
		var a := 1.0
		if inner.size() > 3:
			a = float(inner[3])
		c = Color(float(inner[0]) / 255.0, float(inner[1]) / 255.0, float(inner[2]) / 255.0, a)
	elif s == "transparent":
		c = Color(0, 0, 0, 0)
	else:
		c = Color.from_string(s, Color.BLACK)
	_ccache[s] = c
	return c

# ---------- Estado ----------
var node: Node2D
var rid_base: RID
var rid_glow: RID
var glow_mat: RID
var m := Transform2D.IDENTITY
var _stack: Array = []

var _fs = Color.BLACK
var _ss = Color.BLACK
var fill_style:
	get: return _fs
	set(v): _fs = v if v is Grad else color(v)
var stroke_style:
	get: return _ss
	set(v): _ss = v if v is Grad else color(v)
var line_width := 1.0
var global_alpha := 1.0
var comp := "source-over"
var global_composite_operation:
	get: return comp
	set(v): comp = v
var shadow_color := Color(0, 0, 0, 0)
var shadow_blur := 0.0
var font_size: float = 24.0
var line_cap := "butt"
var font_weight := 800
var font_italic := false
var text_align := "left"
var text_baseline := "alphabetic"
var _clip = null            # PackedVector2Array o null
var _path: Array = []
var _cur := PackedVector2Array()
var _cur_closed := false
var _dash: Array = []
var _dash_off := 0.0

var _fonts := {}

# Lote de triángulos de color sólido (0 = base, 1 = glow): se envía en una sola llamada al RenderingServer.
var _bp0 := PackedVector2Array(); var _bc0 := PackedColorArray(); var _bi0 := PackedInt32Array()
var _bp1 := PackedVector2Array(); var _bc1 := PackedColorArray(); var _bi1 := PackedInt32Array()

func _flush_batch(k: int) -> void:
	if _rec:
		if k == 0 and not _bi0.is_empty():
			_rec_cmds.append([0, _bp0.duplicate(), _bc0.duplicate(), _bi0.duplicate(), null, null])
			_bp0.clear(); _bc0.clear(); _bi0.clear()
		elif k == 1 and not _bi1.is_empty():
			_rec_cmds.append([1, _bp1.duplicate(), _bc1.duplicate(), _bi1.duplicate(), null, null])
			_bp1.clear(); _bc1.clear(); _bi1.clear()
		return
	if k == 0:
		if _bi0.is_empty(): return
		RenderingServer.canvas_item_add_triangle_array(rid_base, _bi0, _bp0, _bc0)
		_bp0.clear(); _bc0.clear(); _bi0.clear()
	else:
		if _bi1.is_empty(): return
		RenderingServer.canvas_item_add_triangle_array(rid_glow, _bi1, _bp1, _bc1)
		_bp1.clear(); _bc1.clear(); _bi1.clear()

# Antes de cualquier comando que no va al lote (líneas, texto, degradados) para mantener el orden de dibujo
func _flush_cur() -> void:
	_flush_batch(1 if comp == "lighter" else 0)

func finish() -> void:
	_flush_batch(0); _flush_batch(1)

func _batch_add(pts: PackedVector2Array, idx: PackedInt32Array, c: Color) -> void:
	var n := pts.size()
	if comp == "lighter":
		if _bp1.size() + n > 60000: _flush_batch(1)
		var base := _bp1.size()
		_bp1.append_array(pts)
		_bc1.resize(base + n)
		for i in range(base, base + n): _bc1[i] = c
		var ib := _bi1.size(); _bi1.resize(ib + idx.size())
		for i in range(idx.size()): _bi1[ib + i] = idx[i] + base
	else:
		if _bp0.size() + n > 60000: _flush_batch(0)
		var base := _bp0.size()
		_bp0.append_array(pts)
		_bc0.resize(base + n)
		for i in range(base, base + n): _bc0[i] = c
		var ib := _bi0.size(); _bi0.resize(ib + idx.size())
		for i in range(idx.size()): _bi0[ib + i] = idx[i] + base

# Polilínea como franja de triángulos (uniones en inglete) para ir en el mismo lote.
func _batch_line(src: PackedVector2Array, w: float, c: Color) -> void:
	var pts := PackedVector2Array()
	var last := Vector2(INF, INF)
	for p in src:
		if p.distance_squared_to(last) > 0.0001:
			pts.append(p); last = p
	var n := pts.size()
	if n < 2:
		return
	var hw := w * 0.5
	var verts := PackedVector2Array(); verts.resize(n * 2)
	var prev_n := Vector2.ZERO
	for i in range(n):
		var nn: Vector2
		if i < n - 1:
			var d := (pts[i + 1] - pts[i]).normalized()
			nn = Vector2(-d.y, d.x)
		else:
			nn = prev_n
		var off: Vector2
		if i == 0:
			off = nn * hw
		else:
			var mt := prev_n + nn
			if mt.length_squared() < 0.0001:
				off = nn * hw
			else:
				mt = mt.normalized()
				off = mt * (hw / maxf(mt.dot(nn), 0.35))
		verts[i * 2] = pts[i] + off
		verts[i * 2 + 1] = pts[i] - off
		prev_n = nn
	var idx := PackedInt32Array(); idx.resize((n - 1) * 6)
	for i in range(n - 1):
		var a := i * 2
		var j := i * 6
		idx[j] = a; idx[j + 1] = a + 1; idx[j + 2] = a + 2
		idx[j + 3] = a + 1; idx[j + 4] = a + 3; idx[j + 5] = a + 2
	_batch_add(verts, idx, c)

# ---------- Caché de geometría ----------
# cached(key, offset, fn): la primera vez graba lo que dibuja fn() (triángulos sólidos, degradados y brillos),
# relativo a la transformación actual + offset; después lo reenvía tal cual con unas pocas llamadas al servidor.
# fn debe dibujar siempre lo mismo para la misma clave. Si usa texto no se guarda (se dibuja directo siempre).
static var _geo := {}
var _rec := false
var _rec_bad := false
var _rec_cmds: Array = []

func cached(key: String, offset: Vector2, fn: Callable) -> void:
	var t := m * Transform2D(0.0, offset)
	var e = _geo.get(key)
	if e != null:
		if e.is_empty():
			var sv := m; m = t; fn.call(); m = sv
			return
		_replay(e, t)
		return
	if _geo.size() > 4000:
		_geo.clear()
	finish()
	var saved := m
	m = t
	_rec = true; _rec_bad = false; _rec_cmds = []
	fn.call()
	_flush_batch(0); _flush_batch(1)
	_rec = false
	if _rec_bad:
		_geo[key] = []
		fn.call()          # no se pudo grabar: dibujar de verdad
		m = saved
		return
	m = saved
	var inv := t.affine_inverse()
	for c in _rec_cmds:
		c[1] = inv * c[1]
	_geo[key] = _rec_cmds
	_replay(_rec_cmds, t)

func _replay(cmds: Array, t: Transform2D) -> void:
	finish()
	var last_rid := RID()
	for c in cmds:
		var rid: RID = rid_glow if c[0] == 1 else rid_base
		if rid != last_rid:
			RenderingServer.canvas_item_add_set_transform(rid, t)
			last_rid = rid
		if c[4] == null:
			RenderingServer.canvas_item_add_triangle_array(rid, c[3], c[1], c[2])
		else:
			RenderingServer.canvas_item_add_triangle_array(rid, c[3], c[1], c[2], c[4], PackedInt32Array(), PackedFloat32Array(), c[5])
	RenderingServer.canvas_item_add_set_transform(rid_base, Transform2D.IDENTITY)
	RenderingServer.canvas_item_add_set_transform(rid_glow, Transform2D.IDENTITY)

const QUAD_IDX := [0, 1, 2, 0, 2, 3]
var _quad_idx := PackedInt32Array(QUAD_IDX)

func _init(n: Node2D) -> void:
	node = n
	var cv := n.get_canvas_item()
	rid_base = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(rid_base, cv)
	rid_glow = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(rid_glow, cv)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow_mat_ref = mat
	RenderingServer.canvas_item_set_material(rid_glow, mat.get_rid())

var _glow_mat_ref: CanvasItemMaterial

func begin() -> void:
	_bp0.clear(); _bc0.clear(); _bi0.clear()
	_bp1.clear(); _bc1.clear(); _bi1.clear()
	RenderingServer.canvas_item_clear(rid_base)
	RenderingServer.canvas_item_clear(rid_glow)
	m = Transform2D.IDENTITY
	_stack.clear()
	_clip = null
	global_alpha = 1.0
	comp = "source-over"
	shadow_blur = 0.0
	shadow_color = Color(0, 0, 0, 0)
	line_width = 1.0
	_path.clear(); _cur = PackedVector2Array()
	_dash = []

# ---------- save / restore / transformaciones ----------
func save() -> void:
	_stack.append([m, _fs, _ss, line_width, global_alpha, comp, shadow_color, shadow_blur, font_size, font_weight, font_italic, text_align, text_baseline, _clip, _dash, _dash_off, line_cap])

func restore() -> void:
	if _stack.is_empty():
		return
	var s: Array = _stack.pop_back()
	m = s[0]; _fs = s[1]; _ss = s[2]; line_width = s[3]; global_alpha = s[4]; comp = s[5]
	shadow_color = s[6]; shadow_blur = s[7]; font_size = s[8]; font_weight = s[9]; font_italic = s[10]
	text_align = s[11]; text_baseline = s[12]; _clip = s[13]; _dash = s[14]; _dash_off = s[15]; line_cap = s[16]

func translate(x: float, y: float) -> void:
	m = m * Transform2D(0.0, Vector2(x, y))

func rotate(a: float) -> void:
	m = m * Transform2D(a, Vector2.ZERO)

func scale(sx: float, sy: float = NAN) -> void:
	if is_nan(sy):
		sy = sx
	m = m * Transform2D(Vector2(sx, 0), Vector2(0, sy), Vector2.ZERO)

func set_transform(a: float, b: float, c: float, d: float, e: float, f: float) -> void:
	m = Transform2D(Vector2(a, b), Vector2(c, d), Vector2(e, f))

func _sc() -> float:
	var s := m.get_scale()
	return (absf(s.x) + absf(s.y)) * 0.5

# ---------- paths ----------
func begin_path() -> void:
	_path.clear(); _cur = PackedVector2Array(); _cur_closed = false

func _flush() -> void:
	if _cur.size() > 0:
		_path.append([_cur, _cur_closed])
	_cur = PackedVector2Array(); _cur_closed = false

func move_to(x: float, y: float) -> void:
	_flush()
	_cur.append(m * Vector2(x, y))

func line_to(x: float, y: float) -> void:
	if _cur.is_empty():
		_cur.append(m * Vector2(x, y))
	else:
		_cur.append(m * Vector2(x, y))

func close_path() -> void:
	_cur_closed = true
	if _cur.size() > 0:
		var first := _cur[0]
		_flush()
		_cur = PackedVector2Array([first])   # el siguiente lineTo continúa desde el inicio

func arc(cx: float, cy: float, r: float, a0: float, a1: float, ccw: bool = false) -> void:
	var da := a1 - a0
	if not ccw and da > TAU: da = TAU
	elif ccw and da < -TAU: da = -TAU
	if not ccw and da < 0: da = fposmod(da, TAU)
	elif ccw and da > 0: da = -fposmod(-da, TAU)
	var n := clampi(int(absf(da) * sqrt(maxf(r * _sc(), 1.0)) * 1.6) + 3, 4, 56)
	for i in range(n + 1):
		var a := a0 + da * float(i) / float(n)
		var p := m * Vector2(cx + cos(a) * r, cy + sin(a) * r)
		_cur.append(p)

func ellipse(cx: float, cy: float, rx: float, ry: float, rot: float, a0: float, a1: float, ccw: bool = false) -> void:
	var da := a1 - a0
	if not ccw and da > TAU: da = TAU
	elif ccw and da < -TAU: da = -TAU
	var n := clampi(int(absf(da) * sqrt(maxf(maxf(rx, ry) * _sc(), 1.0)) * 1.6) + 3, 4, 56)
	var cr := cos(rot); var sr := sin(rot)
	for i in range(n + 1):
		var a := a0 + da * float(i) / float(n)
		var ex := cos(a) * rx; var ey := sin(a) * ry
		_cur.append(m * Vector2(cx + ex * cr - ey * sr, cy + ex * sr + ey * cr))

func rect(x: float, y: float, w: float, h: float) -> void:
	_flush()
	_cur = PackedVector2Array([m * Vector2(x, y), m * Vector2(x + w, y), m * Vector2(x + w, y + h), m * Vector2(x, y + h)])
	_cur_closed = true
	_flush()

func round_rect(x: float, y: float, w: float, h: float, r = 0.0) -> void:
	var rr: Array = [r, r, r, r] if not (r is Array) else r
	if rr.size() == 1: rr = [rr[0], rr[0], rr[0], rr[0]]
	elif rr.size() == 2: rr = [rr[0], rr[1], rr[0], rr[1]]
	for i in range(4):
		rr[i] = minf(float(rr[i]), minf(absf(w), absf(h)) * 0.5)
	_flush()
	move_to(x + rr[0], y)
	line_to(x + w - rr[1], y)
	if rr[1] > 0: arc(x + w - rr[1], y + rr[1], rr[1], -PI / 2, 0)
	line_to(x + w, y + h - rr[2])
	if rr[2] > 0: arc(x + w - rr[2], y + h - rr[2], rr[2], 0, PI / 2)
	line_to(x + rr[3], y + h)
	if rr[3] > 0: arc(x + rr[3], y + h - rr[3], rr[3], PI / 2, PI)
	line_to(x, y + rr[0])
	if rr[0] > 0: arc(x + rr[0], y + rr[0], rr[0], PI, PI * 1.5)
	close_path()
	_cur = PackedVector2Array()

func quad_to(cx: float, cy: float, x: float, y: float) -> void:
	if _cur.is_empty():
		move_to(cx, cy)
	var p0: Vector2 = m.affine_inverse() * _cur[_cur.size() - 1]
	for i in range(1, 11):
		var t := i / 10.0
		var u := 1.0 - t
		line_to(u * u * p0.x + 2 * u * t * cx + t * t * x, u * u * p0.y + 2 * u * t * cy + t * t * y)

func bezier_to(c1x: float, c1y: float, c2x: float, c2y: float, x: float, y: float) -> void:
	var p0: Vector2 = m.affine_inverse() * _cur[_cur.size() - 1]
	for i in range(1, 13):
		var t := i / 12.0
		var u := 1.0 - t
		line_to(u * u * u * p0.x + 3 * u * u * t * c1x + 3 * u * t * t * c2x + t * t * t * x,
			u * u * u * p0.y + 3 * u * u * t * c1y + 3 * u * t * t * c2y + t * t * t * y)

func clip() -> void:
	_flush()
	if _path.is_empty():
		return
	var poly: PackedVector2Array = _path[0][0]
	if _clip != null:
		var res := Geometry2D.intersect_polygons(_clip, poly)
		_clip = res[0] if res.size() > 0 else PackedVector2Array()
	else:
		_clip = poly

func create_linear_gradient(x0: float, y0: float, x1: float, y1: float) -> Grad:
	var g := Grad.new()
	g.p0 = m * Vector2(x0, y0); g.p1 = m * Vector2(x1, y1)
	return g

func create_radial_gradient(x0: float, y0: float, r0: float, x1: float, y1: float, r1: float) -> Grad:
	var g := Grad.new()
	g.kind = "radial"
	g.p0 = m * Vector2(x1, y1); g.r0 = r0 * _sc(); g.r1 = r1 * _sc()
	return g

# ---------- rellenos ----------
func _rid() -> RID:
	return rid_glow if comp == "lighter" else rid_base

func _grad_tex(g: Grad) -> Texture2D:
	var k := g.key()
	if _gcache.has(k):
		return _gcache[k]
	var gr := Gradient.new()
	var offs := PackedFloat32Array(); var cols := PackedColorArray()
	if g.kind == "radial":
		var r0n := g.r0 / maxf(g.r1, 0.001)
		offs.append(0.0); cols.append(g.stops[0][1])
		for st in g.stops:
			offs.append(clampf(r0n + (1.0 - r0n) * st[0], 0.0, 1.0)); cols.append(st[1])
	else:
		for st in g.stops:
			offs.append(clampf(st[0], 0.0, 1.0)); cols.append(st[1])
	# Gradient exige offsets crecientes
	for i in range(1, offs.size()):
		if offs[i] <= offs[i - 1]:
			offs[i] = minf(1.0, offs[i - 1] + 0.0001)
	gr.offsets = offs; gr.colors = cols
	var tex
	if g.kind == "radial":
		var t2 := GradientTexture2D.new()
		t2.gradient = gr; t2.width = 128; t2.height = 128
		t2.fill = GradientTexture2D.FILL_RADIAL
		t2.fill_from = Vector2(0.5, 0.5); t2.fill_to = Vector2(1.0, 0.5)
		tex = t2
	else:
		var t1 := GradientTexture1D.new()
		t1.gradient = gr; t1.width = 256
		tex = t1
	_gcache[k] = tex
	return tex

func _emit_poly(pts: PackedVector2Array, style) -> void:
	if pts.size() < 3:
		return
	var idx := Geometry2D.triangulate_polygon(pts)
	if idx.is_empty():
		idx = PackedInt32Array()
		for i in range(1, pts.size() - 1):
			idx.append(0); idx.append(i); idx.append(i + 1)
	if not (style is Grad):
		var c0: Color = style
		c0.a *= global_alpha
		if c0.a > 0.0:
			_batch_add(pts, idx, c0)
		return
	_flush_cur()
	var rid := _rid()
	if style is Grad:
		var g: Grad = style
		if g.stops.is_empty():
			return
		var uvs := PackedVector2Array()
		if g.kind == "radial":
			var inv := 1.0 / (2.0 * maxf(g.r1, 0.001))
			for p in pts:
				uvs.append((p - g.p0) * inv + Vector2(0.5, 0.5))
		else:
			var d := g.p1 - g.p0
			var dd := maxf(d.length_squared(), 0.0001)
			for p in pts:
				uvs.append(Vector2((p - g.p0).dot(d) / dd, 0.5))
		var cols := PackedColorArray()
		cols.resize(pts.size()); cols.fill(Color(1, 1, 1, global_alpha))
		if _rec:
			_rec_cmds.append([1 if comp == "lighter" else 0, pts, cols, idx, uvs, _grad_tex(g).get_rid()])
			return
		RenderingServer.canvas_item_add_triangle_array(rid, idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), _grad_tex(g).get_rid())
	else:
		var c: Color = style
		c.a *= global_alpha
		if c.a <= 0.0:
			return
		var cols2 := PackedColorArray()
		cols2.resize(pts.size()); cols2.fill(c)
		RenderingServer.canvas_item_add_triangle_array(rid, idx, pts, cols2)

func _clipped_polys(pts: PackedVector2Array) -> Array:
	if _clip == null:
		return [pts]
	if _clip.size() < 3:
		return []
	return Geometry2D.intersect_polygons(pts, _clip)

func fill() -> void:
	_flush()
	if shadow_blur > 0.0 and shadow_color.a > 0.0:
		_halo(true)
	for sp in _path:
		var pts: PackedVector2Array = sp[0]
		for poly in _clipped_polys(pts):
			_emit_poly(poly, _fs)

func fill_rect(x: float, y: float, w: float, h: float) -> void:
	var pts := PackedVector2Array([m * Vector2(x, y), m * Vector2(x + w, y), m * Vector2(x + w, y + h), m * Vector2(x, y + h)])
	if _clip == null and _fs is Color:
		var c: Color = _fs
		c.a *= global_alpha
		if c.a > 0.0:
			_batch_add(pts, _quad_idx, c)
		return
	if (w < 0) != (h < 0):
		pts.reverse()
	for poly in _clipped_polys(pts):
		_emit_poly(poly, _fs)

func _emit_line(pts: PackedVector2Array, style, width: float) -> void:
	if pts.size() < 2:
		return
	var c: Color
	if style is Grad:
		c = style.stops[0][1] if style.stops.size() > 0 else Color.WHITE
	else:
		c = style
	c.a *= global_alpha
	if c.a <= 0.0:
		return
	var lines: Array = [pts]
	if _clip != null:
		lines = Geometry2D.intersect_polyline_with_polygon(pts, _clip) if _clip.size() >= 3 else []
	for ln in lines:
		if ln.size() >= 2:
			_batch_line(ln, maxf(width, 0.9), c)

func _dashed(pts: PackedVector2Array) -> Array:
	var out: Array = []
	var cur := PackedVector2Array()
	var di := 0; var on := true
	var rem: float = _dash[0] * _sc()
	var off := fposmod(_dash_off * _sc(), _dash_sum() * _sc())
	while off > 0.0:
		if off >= rem:
			off -= rem; di = (di + 1) % _dash.size(); on = not on; rem = _dash[di] * _sc()
		else:
			rem -= off; off = 0.0
	if on: cur.append(pts[0])
	for i in range(1, pts.size()):
		var a := pts[i - 1]; var b := pts[i]
		var len := a.distance_to(b)
		var pos := 0.0
		while len - pos > rem:
			pos += rem
			var p := a.lerp(b, pos / len)
			if on:
				cur.append(p); out.append(cur); cur = PackedVector2Array()
			else:
				cur = PackedVector2Array([p])
			on = not on; di = (di + 1) % _dash.size(); rem = _dash[di] * _sc()
		rem -= (len - pos)
		if on: cur.append(b)
	if on and cur.size() > 1: out.append(cur)
	return out

func _dash_sum() -> float:
	var s := 0.0
	for d in _dash: s += d
	return maxf(s, 0.001)

func stroke() -> void:
	_flush()
	var w := line_width * _sc()
	if shadow_blur > 0.0 and shadow_color.a > 0.0:
		_halo(false)
	for sp in _path:
		var pts: PackedVector2Array = sp[0].duplicate()
		if sp[1] and pts.size() > 2:
			pts.append(pts[0])
		if not _dash.is_empty():
			for seg in _dashed(pts):
				_emit_line(seg, _ss, w)
		else:
			_emit_line(pts, _ss, w)
			if line_cap == "round" and w > 2.0 and not (sp[1]):
				_cap(pts[0], w * 0.5)
				_cap(pts[pts.size() - 1], w * 0.5)

func _cap(p: Vector2, r: float) -> void:
	var c: Color = _ss if _ss is Color else Color.WHITE
	var pts := PackedVector2Array()
	var n := clampi(int(r * 1.4) + 6, 8, 20)
	for i in range(n):
		var a := TAU * i / n
		pts.append(p + Vector2(cos(a), sin(a)) * r)
	_emit_poly(pts, c)

func set_line_dash(a: Array) -> void:
	_dash = a if a.size() > 0 else []

func line_dash_offset(v: float) -> void:
	_dash_off = v

func stroke_rect(x: float, y: float, w: float, h: float) -> void:
	var pts := PackedVector2Array([m * Vector2(x, y), m * Vector2(x + w, y), m * Vector2(x + w, y + h), m * Vector2(x, y + h), m * Vector2(x, y)])
	_emit_line(pts, _ss, line_width * _sc())

# Resplandor aproximado (shadowBlur): trazos anchos y tenues del color de la sombra
func _halo(is_fill: bool) -> void:
	var sc := _sc()
	var c := shadow_color
	var passes := 3
	for k in range(passes):
		var wd := (shadow_blur * (0.35 + 0.3 * k) + line_width) * sc
		var col := Color(c.r, c.g, c.b, c.a * 0.13 * global_alpha)
		for sp in _path:
			var pts: PackedVector2Array = sp[0].duplicate()
			if (sp[1] or is_fill) and pts.size() > 2:
				pts.append(pts[0])
			if pts.size() >= 2:
				_batch_line(pts, wd, col)

# ---------- texto ----------
func _font() -> Font:
	var k := str(font_weight) + str(font_italic)
	if _fonts.has(k):
		return _fonts[k]
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Segoe UI", "Inter", "Roboto", "Arial", "DejaVu Sans"])
	f.font_weight = font_weight
	f.font_italic = font_italic
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_fonts[k] = f
	return f

func fill_text(s: String, x: float, y: float) -> void:
	if _rec:
		_rec_bad = true
		return
	var f := _font()
	var fs := maxi(1, int(round(font_size * _sc())))
	var size := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var p := m * Vector2(x, y)
	if text_align == "center": p.x -= size.x * 0.5
	elif text_align == "right": p.x -= size.x
	var asc := f.get_ascent(fs); var desc := f.get_descent(fs)
	match text_baseline:
		"middle": p.y += (asc - desc) * 0.5
		"top": p.y += asc
		"bottom": p.y -= desc
	var c: Color = _fs if _fs is Color else Color.WHITE
	c.a *= global_alpha
	_flush_cur()
	if shadow_blur > 0.0 and shadow_color.a > 0.0:
		# Resplandor con 2 contornos de la fuente (antes 16 copias del texto: muy caro en la web)
		var sc := _sc()
		var ga := shadow_color.a * global_alpha
		f.draw_string_outline(_rid(), p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(round(13.0 * sc))), Color(shadow_color, ga * 0.2))
		f.draw_string_outline(_rid(), p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(1, int(round(6.0 * sc))), Color(shadow_color, ga * 0.4))
	f.draw_string(_rid(), p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)

func measure_text(s: String) -> float:
	return _font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
