class_name SaveData
extends RefCounted
# Progreso guardado en user://neon_drag.json (equivale al localStorage del juego web)

const PATH := "user://neon_drag.json"

static var data := {
	"money": 600, "level": 0, "wins": 0, "best": 0.0,
	"car": "compact", "owned": ["compact"], "color": "#ff2d6f", "scene": "autopista",
	"upgrades": {}, "muted": false, "heists": 0,
	"set": {"music": true, "sfx": true, "crowd": true, "real": true,
		"vol": {"master": 1.0, "music": 0.7, "sfx": 0.8, "crowd": 0.7}},
}

static func load_game() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		for k in parsed:
			data[k] = parsed[k]

static func write() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

# Mejoras de un auto (nivel 0 si no existen)
static func ups(car_id: String) -> Dictionary:
	var u: Dictionary = data["upgrades"]
	if not u.has(car_id):
		u[car_id] = {"engine": 0, "turbo": 0, "nitro": 0, "tires": 0}
	return u[car_id]
