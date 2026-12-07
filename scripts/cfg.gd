class_name Cfg
extends RefCounted
# Configuración del juego (puerto de config.js): tamaño, modos, escenarios, vehículos y fórmulas.

const W := 1280
const H := 720
const PPM := 26.0              # píxeles por metro
const ANCHOR_X := 520.0        # x en pantalla del frente del auto del jugador
const ROAD_TOP := 430.0
const ROAD_BOTTOM := 625.0

const MODES := {
	"duel": {"id": "duel", "name": "CARRERA", "length": 402, "lanes": [488.0, 580.0], "scales": [0.94, 1.0], "racers": 2},
	"long": {"id": "long", "name": "PERSECUCIÓN", "length": 1600, "lanes": [476.0, 516.0, 558.0, 600.0], "scales": [0.90, 0.94, 0.97, 1.0], "racers": 4},
	"heist": {"id": "heist", "key": "long", "name": "ATRACO", "length": 1500, "heist": true, "lanes": [476.0, 516.0, 558.0, 600.0], "scales": [0.90, 0.94, 0.97, 1.0], "racers": 1},
}

const SCENES := [
	{"id": "autopista", "crowd": 0.7, "name": "Autopista Neón", "start": "lights"},
	{"id": "barrio", "crowd": 1.0, "name": "Barrio Latino", "start": "flagger"},
	{"id": "puerto", "crowd": 0.5, "name": "Puerto Nocturno", "start": "lights"},
	{"id": "industrial", "crowd": 0.25, "name": "Zona Industrial", "start": "flagger"},
	{"id": "autotunel", "base": "autopista", "crowd": 0.4, "name": "Autopista del Túnel", "start": "lights", "length": {"long": 3000}, "tunnel": {"duel": [110, 320], "long": [1000, 1900]}},
	{"id": "puertotunel", "base": "puerto", "crowd": 0.3, "name": "Túnel del Puerto", "start": "flagger", "length": {"long": 2800}, "tunnel": {"duel": [110, 320], "long": [900, 1700]}},
	{"id": "industunel", "base": "industrial", "crowd": 0.15, "name": "Túnel Industrial", "start": "lights", "length": {"long": 2600}, "tunnel": {"duel": [110, 320], "long": [800, 1500]}},
]

const TOUCH := {
	"gas": Rect2(30, 636, 260, 70),
	"nitro": Rect2(990, 636, 260, 70),
	"laneUp": Rect2(312, 636, 84, 70),
	"laneDown": Rect2(404, 636, 84, 70),
}

const COLORS := ["#ff2d6f", "#19d3ff", "#ffd400", "#7cff4d", "#b266ff", "#ff7a1a", "#f2f2f2"]
const RIVAL_NAMES := ["RAYO", "VÍBORA", "FÉNIX", "SOMBRA", "TURBO", "COBRA", "LOBO", "TRUENO"]

# Cada vehículo: estadísticas y forma para dibujarlo (len/h en metros; cabin = [inicio, fin] como fracción del largo)
const CARS := [
	{"id": "compact", "name": "Compacto", "price": 0, "accel": 7.8, "vmax": 55, "grip": 1.00, "nitro": 1.0,
		"shape": { "len": 4.0, "h": 1.32, "cabin": [0.28, 0.74], "cabinH": 0.52, "nose": 0.10, "rake": 0.09, "wind": 0.10, "spoiler": "lip" }},
	{"id": "jdm", "name": "Skyrunner R34", "price": 5000, "accel": 8.8, "vmax": 60, "grip": 1.12, "nitro": 1.0,
		"shape": { "len": 4.6, "h": 1.36, "cabin": [0.30, 0.74], "cabinH": 0.50, "nose": 0.09, "rake": 0.08, "wind": 0.12, "spoiler": "wing", "stripe": "#3a8bff", "vents": true, "lamp": "slim", "wheel": 0.36 }},
	{"id": "coupe", "name": "Bavaro M6", "price": 9000, "accel": 9.6, "vmax": 64, "grip": 1.05, "nitro": 1.0,
		"shape": { "len": 5.0, "h": 1.34, "cabin": [0.34, 0.76], "cabinH": 0.48, "nose": 0.11, "rake": 0.11, "wind": 0.14, "spoiler": "lip", "lamp": "slim", "led": "#ffffff", "twin": true, "vents": true }},
	{"id": "pickup", "name": "Pickup Turbo", "price": 12000, "accel": 9.4, "vmax": 62, "grip": 0.95, "nitro": 1.25,
		"shape": { "len": 5.1, "h": 1.62, "cabin": [0.40, 0.78], "cabinH": 0.62, "nose": 0.06, "rake": 0.01, "wind": 0.06, "bed": true, "bar": true, "chrome": true, "wheel": 0.40 }},
	{"id": "muscle", "name": "Mustag GT", "price": 16000, "accel": 11.2, "vmax": 70, "grip": 1.00, "nitro": 1.0,
		"shape": { "len": 4.8, "h": 1.30, "cabin": [0.36, 0.74], "cabinH": 0.44, "nose": 0.09, "rake": 0.13, "wind": 0.12, "spoiler": "lip", "stripe": "#ffffff", "scoop": true, "vents": true, "lamp": "slim" }},
	{"id": "classic", "name": "Clásico 69", "price": 24000, "accel": 12.0, "vmax": 72, "grip": 0.95, "nitro": 1.1,
		"shape": { "len": 5.1, "h": 1.34, "cabin": [0.40, 0.76], "cabinH": 0.50, "nose": 0.08, "rake": 0.06, "wind": 0.08, "chrome": true, "lamp": "round", "wheel": 0.36, "scoop": true }},
	{"id": "lfx", "name": "Lexor LFX", "price": 30000, "accel": 12.8, "vmax": 76, "grip": 1.08, "nitro": 1.0,
		"shape": { "len": 4.55, "h": 1.14, "cabin": [0.31, 0.70], "cabinH": 0.40, "nose": 0.16, "rake": 0.13, "wind": 0.17, "spoiler": "duck", "lamp": "slim", "led": "#ffffff", "vents": true, "twin": true }},
	{"id": "super", "name": "Audax R9 V10", "price": 38000, "accel": 13.6, "vmax": 80, "grip": 1.10, "nitro": 1.0,
		"shape": { "len": 4.43, "h": 1.24, "cabin": [0.30, 0.68], "cabinH": 0.44, "nose": 0.15, "rake": 0.10, "wind": 0.16, "spoiler": "lip", "vents": true, "lamp": "slim", "led": "#ffffff", "twin": true }},
	{"id": "v12", "name": "Ferrato 812 SV", "price": 50000, "accel": 14.4, "vmax": 84, "grip": 1.10, "nitro": 1.0,
		"shape": { "len": 4.9, "h": 1.13, "cabin": [0.38, 0.76], "cabinH": 0.38, "nose": 0.17, "rake": 0.13, "wind": 0.17, "spoiler": "lip", "lamp": "slim", "vents": true, "twin": true, "stripe": "#ffffff" }},
	{"id": "hyper", "name": "Aventor SVX", "price": 62000, "accel": 15.2, "vmax": 88, "grip": 1.15, "nitro": 1.2,
		"shape": { "len": 4.8, "h": 1.0, "cabin": [0.30, 0.66], "cabinH": 0.32, "nose": 0.22, "rake": 0.10, "wind": 0.20, "spoiler": "wing", "vents": true, "lamp": "slim", "led": "#ffd400", "stripe": "#ffd400", "twin": true }},
	{"id": "cx", "name": "Jaguara CX-57", "price": 80000, "accel": 16.0, "vmax": 92, "grip": 1.18, "nitro": 1.3,
		"shape": { "len": 4.9, "h": 1.05, "cabin": [0.32, 0.70], "cabinH": 0.34, "nose": 0.20, "rake": 0.14, "wind": 0.18, "spoiler": "lip", "lamp": "slim", "led": "#19d3ff", "stripe": "#19d3ff", "vents": true }},
	{"id": "nk", "name": "Zorro N650", "price": 45000, "accel": 15.6, "vmax": 86, "grip": 1.14, "nitro": 1.1,
		"shape": { "bike": true, "len": 2.7, "h": 1.3, "fairing": "naked", "paint": "#ff7a00", "frame": "#d9dde8", "rim": "#e8c34a", "wheel": 0.33, "rider": { "suit": "#1f2230", "pants": "#2c4a78", "suit2": "#12121a", "helmet": "#16161e", "accent": "#ff7a00", "visor": "#2a2e3a", "glove": "#3a2a1a" } }},
	{"id": "sp", "name": "Hayata RR600", "price": 70000, "accel": 16.8, "vmax": 94, "grip": 1.2, "nitro": 1.2,
		"shape": { "bike": true, "len": 2.75, "h": 1.3, "fairing": "sport", "paint": "#1b6dff", "rim": "#e6e9f2", "wheel": 0.33, "rider": { "suit": "#1b4fb4", "pants": "#1b4fb4", "suit2": "#0b1424", "helmet": "#ffffff", "accent": "#19d3ff", "visor": "#3a6cff", "glove": "#0b1424" } }},
	{"id": "sbk", "name": "Duccato V4 SBK", "price": 110000, "accel": 18.6, "vmax": 102, "grip": 1.3, "nitro": 1.35,
		"shape": { "bike": true, "len": 2.8, "h": 1.3, "fairing": "super", "paint": "#d4141c", "rim": "#d8b04a", "wheel": 0.34, "rider": { "suit": "#c4161f", "pants": "#14141c", "suit2": "#14141c", "helmet": "#f4f4f8", "accent": "#ffd400", "visor": "#c99a2a", "glove": "#14141c" } }},
]

const POLICE_SHAPE := {"len": 4.7, "h": 1.38, "cabin": [0.30, 0.72], "cabinH": 0.52, "nose": 0.10, "rake": 0.10, "wind": 0.12}

const UPGRADES := [
	{"id": "engine", "name": "Motor", "desc": "Más aceleración", "cost": [500, 900, 1500, 2400, 3800]},
	{"id": "turbo", "name": "Turbo", "desc": "Más velocidad máxima", "cost": [400, 800, 1300, 2000, 3200]},
	{"id": "nitro", "name": "Nitro", "desc": "Más carga y potencia", "cost": [300, 600, 1000, 1600, 2600]},
	{"id": "tires", "name": "Llantas", "desc": "Mejor agarre al salir", "cost": [300, 600, 1000, 1600, 2600]},
]
const MAX_UPGRADE := 5

# Límites de velocidad (fracción de vmax) para cada marcha automática
const GEAR_EDGES := [0.0, 0.18, 0.34, 0.52, 0.72, 1.05]
const JAIL_FINE := 300

static func car_by_id(id: String) -> Dictionary:
	for c in CARS:
		if c["id"] == id:
			return c
	return CARS[0]

static func player_stats(car: Dictionary, up: Dictionary) -> Dictionary:
	return {
		"accel": car["accel"] + up["engine"] * 0.95,
		"vmax": car["vmax"] + up["turbo"] * 3.2,
		"nitroCap": (2.0 + up["nitro"] * 0.55) * car["nitro"],
		"nitroBoost": 0.50 + up["nitro"] * 0.06,
		"grip": car["grip"] + up["tires"] * 0.05,
	}

static func rival_stats(level: int) -> Dictionary:
	var l := mini(level, 16)
	var j := func(): return 1.0 + (randf() - 0.5) * 0.06
	return {
		"accel": (7.0 + l * 0.5) * j.call(),
		"vmax": (52.0 + l * 1.8) * j.call(),
		"nitroCap": 0.6 + l * 0.2,
		"nitroBoost": 0.45 + l * 0.01,
		"grip": 1.1,
	}

static func prize_for(win: bool, level: int, grade: String) -> int:
	return (350 + level * 140 + (120 if grade == "perfect" else 0)) if win else 100

static func prize_long(pos: int, level: int, grade: String) -> int:
	var base: int = [900 + level * 200, 450, 200, 80][pos - 1] if pos >= 1 and pos <= 4 else 0
	return base + (150 if pos == 1 and grade == "perfect" else 0)

static func heist_loot(level: int) -> int:
	return mini(5000, 1000 + 250 * level)
