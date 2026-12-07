class_name GInput
extends RefCounted
# Teclado, ratón y táctil unificados (puerto de input.js). Coordenadas lógicas 1280x720.

static var keys := {}          # teclas mantenidas (keycode -> true)
static var pressed := {}       # teclas pulsadas en este cuadro
static var pointers := {}      # punteros mantenidos (índice -> Vector2)
static var taps: Array = []    # toques/clics de este cuadro
static var pointer := Vector2(-1, -1)

const GAS_KEYS := [KEY_SPACE, KEY_RIGHT]
const NITRO_KEYS := [KEY_SHIFT, KEY_N, KEY_X]

static func handle(e: InputEvent) -> void:
	if e is InputEventKey:
		if e.echo:
			return
		if e.pressed:
			pressed[e.keycode] = true
			keys[e.keycode] = true
		else:
			keys.erase(e.keycode)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		pointer = e.position
		if e.pressed:
			pointers[-1] = e.position
			taps.append(e.position)
		else:
			pointers.erase(-1)
	elif e is InputEventMouseMotion:
		pointer = e.position
		if pointers.has(-1):
			pointers[-1] = e.position
	elif e is InputEventScreenTouch:
		if e.pressed:
			pointers[e.index] = e.position
			pointer = e.position
			taps.append(e.position)
		else:
			pointers.erase(e.index)
	elif e is InputEventScreenDrag:
		pointers[e.index] = e.position
		pointer = e.position

static func in_rect(p: Vector2, r: Rect2) -> bool:
	return r.has_point(p)

static func held(codes: Array, zone: Rect2) -> bool:
	for k in codes:
		if keys.has(k):
			return true
	for p in pointers.values():
		if zone.has_point(p):
			return true
	return false

static func gas() -> bool:
	return held(GAS_KEYS, Cfg.TOUCH["gas"])

static func nitro() -> bool:
	return held(NITRO_KEYS, Cfg.TOUCH["nitro"])

static func was_pressed(key: int) -> bool:
	return pressed.has(key)

# Cambio de carril: -1 hacia arriba, +1 hacia abajo
static func lane() -> int:
	var d := 0
	if pressed.has(KEY_UP) or pressed.has(KEY_W): d -= 1
	if pressed.has(KEY_DOWN) or pressed.has(KEY_S): d += 1
	for i in range(taps.size() - 1, -1, -1):
		if Cfg.TOUCH["laneUp"].has_point(taps[i]):
			d -= 1; taps.remove_at(i)
		elif Cfg.TOUCH["laneDown"].has_point(taps[i]):
			d += 1; taps.remove_at(i)
	return clampi(d, -1, 1)

static func end_frame() -> void:
	taps.clear()
	pressed.clear()
