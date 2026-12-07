class_name UI
extends RefCounted
# Utilidades de interfaz dibujadas con Ctx (puerto de ui.js)

static func rrect(ctx: Ctx, x: float, y: float, w: float, h: float, r: float) -> void:
	ctx.begin_path()
	ctx.round_rect(x, y, w, h, r)

# o: size, color, align, weight, italic, glow, base
static func text(ctx: Ctx, s: String, x: float, y: float, o: Dictionary = {}) -> void:
	ctx.save()
	ctx.font_size = o.get("size", 24)
	ctx.font_weight = o.get("weight", 800)
	ctx.font_italic = o.get("italic", false)
	ctx.text_align = o.get("align", "left")
	ctx.text_baseline = o.get("base", "alphabetic")
	ctx.fill_style = o.get("color", "#fff")
	var glow = o.get("glow", null)
	if glow != null:
		ctx.shadow_color = Ctx.color(glow)
		ctx.shadow_blur = 16
	ctx.fill_text(s, x, y)
	ctx.restore()

static func panel(ctx: Ctx, x: float, y: float, w: float, h: float) -> void:
	ctx.save()
	rrect(ctx, x, y, w, h, 14)
	ctx.fill_style = "rgba(12, 6, 30, 0.82)"
	ctx.fill()
	ctx.stroke_style = "rgba(255, 255, 255, 0.16)"
	ctx.line_width = 1.5
	ctx.stroke()
	ctx.restore()

# Botón inmediato: se dibuja y devuelve true si lo tocaron en este cuadro
static func button(ctx: Ctx, x: float, y: float, w: float, h: float, label: String, o: Dictionary = {}) -> bool:
	var enabled: bool = o.get("enabled", true)
	var color = o.get("color", "#19d3ff")
	var size: int = o.get("size", 26)
	var rect := Rect2(x, y, w, h)
	var hover := enabled and rect.has_point(GInput.pointer)

	ctx.save()
	rrect(ctx, x, y, w, h, 12)
	var g := ctx.create_linear_gradient(0, y, 0, y + h)
	g.add_stop(0, "rgba(70, 45, 120, 0.95)" if hover else "rgba(32, 18, 62, 0.92)")
	g.add_stop(1, "rgba(12, 6, 30, 0.95)")
	ctx.fill_style = g
	ctx.fill()
	ctx.global_alpha = 1.0 if enabled else 0.4
	ctx.stroke_style = color
	ctx.line_width = 3 if hover else 2
	if hover:
		ctx.shadow_color = Ctx.color(color)
		ctx.shadow_blur = 18
	ctx.stroke()
	ctx.restore()

	text(ctx, label, x + w / 2, y + h / 2 + 1, {"size": size, "align": "center", "base": "middle", "color": "#fff" if enabled else "#8a8aa0"})

	if not enabled:
		return false
	for i in range(GInput.taps.size() - 1, -1, -1):
		if rect.has_point(GInput.taps[i]):
			GInput.taps.remove_at(i)
			return true
	return false
