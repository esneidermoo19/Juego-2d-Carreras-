class_name Sfx
extends RefCounted
# Sonido de Neon Drag (puerto de sfx.js). Los archivos de audio se generan con tools/build_audio.py.
# Motores: capas de muestras en bucle con el tono ligado a las rpm; efectos pregrabados; multitud, sirena, túnel y música.

static var _root: Node = null
static var muted := false
static var cfg := {"music": true, "sfx": true, "crowd": true, "real": true, "vol": {"master": 1.0, "music": 0.7, "sfx": 0.8, "crowd": 0.7}}
static var tunnel_amt := 0.0
static var _tunnel_prev := 0.0
static var _cache := {}
static var _pool_sfx: Array = []
static var _pool_crowd: Array = []
static var _rr := {"SFX": 0, "Crowd": 0}
static var _engines := {}          # slot -> {id, layers, bed, turbo, off, last_thr, ...}
static var _profiles := {}         # slot -> id de auto
static var _nitro: AudioStreamPlayer
static var _siren: AudioStreamPlayer
static var _murmur: Array = []
static var _boo: AudioStreamPlayer
static var _music: AudioStreamPlayer
static var _music_on := false
static var _track := 0
static var _crowd_t := 2.0
static var _chant_t := 8.0
static var _tunnel_fx := AudioEffectReverb.new()
static var _lpf: Array = []
static var _nitro_target := 0.0
static var _siren_target := 0.0
static var _ready := false

# ---------- Arranque ----------
static func init(root: Node) -> void:
	_root = root
	_add_bus("SFX", "Master"); _add_bus("Music", "Master"); _add_bus("Crowd", "Master")
	_tunnel_fx.room_size = 0.9; _tunnel_fx.damping = 0.55; _tunnel_fx.wet = 0.0; _tunnel_fx.dry = 1.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("SFX"), _tunnel_fx)
	var lim := AudioEffectLimiter.new(); lim.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, lim)
	for i in range(4):
		_add_bus("Eng%d" % i, "SFX")
		var f := AudioEffectLowPassFilter.new(); f.cutoff_hz = 8000.0
		AudioServer.add_bus_effect(AudioServer.get_bus_index("Eng%d" % i), f)
		_lpf.append(f)
	for i in range(28): _pool_sfx.append(_mk_player("SFX"))
	for i in range(10): _pool_crowd.append(_mk_player("Crowd"))
	_nitro = _mk_loop("fx/nitro_loop.wav", "SFX"); _siren = _mk_loop("fx/siren_loop.wav", "SFX")
	var ma := _mk_loop("fx/murmur_a.wav", "Crowd"); var mb := _mk_loop("fx/murmur_b.wav", "Crowd")
	ma.pitch_scale = 0.7; mb.pitch_scale = 0.75
	_murmur = [ma, mb]
	_boo = _mk_loop("fx/boo_loop.wav", "Crowd")
	_music = AudioStreamPlayer.new(); _music.bus = "Music"; root.add_child(_music)
	_music.finished.connect(_next_track)
	_ready = true
	apply_settings(cfg)

static func _add_bus(n: String, send: String) -> void:
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, n); AudioServer.set_bus_send(i, send)

static func _mk_player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); p.bus = bus; _root.add_child(p); return p

static func _mk_loop(path: String, bus: String) -> AudioStreamPlayer:
	var p := _mk_player(bus)
	p.stream = _load(path, true); p.volume_db = -80.0
	p.play(); return p

static func _load(path: String, loop := false) -> AudioStream:
	var key := path + ("#L" if loop else "")
	if _cache.has(key): return _cache[key]
	var s = load("res://audio/" + path)
	if s == null: return null
	if loop and s is AudioStreamWAV:
		s = s.duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	_cache[key] = s
	return s

static func _db(lin: float) -> float:
	return -80.0 if lin < 0.0001 else clampf(linear_to_db(lin), -80.0, 12.0)

static func _play(path: String, bus := "SFX", lin := 1.0, pitch := 1.0) -> void:
	if not _ready: return
	var st := _load(path)
	if st == null: return
	var pool: Array = _pool_sfx if bus == "SFX" else _pool_crowd
	var p: AudioStreamPlayer = null
	for q in pool:
		if not q.playing: p = q; break
	if p == null:
		_rr[bus] = (_rr[bus] + 1) % pool.size(); p = pool[_rr[bus]]
	p.stream = st; p.volume_db = _db(lin); p.pitch_scale = pitch; p.play()

static func _later(t: float, c: Callable) -> void:
	if _root == null: return
	_root.get_tree().create_timer(t).timeout.connect(c)

static func prof(id) -> Dictionary:
	if id == null or not AudioManifest.PROFILES.has(id): return {}
	return AudioManifest.PROFILES[id]

# ---------- Ajustes ----------
static func is_muted() -> bool: return muted
static func set_muted(m: bool) -> void:
	muted = m; apply_settings(cfg)

static func apply_settings(c) -> void:
	if c != null: cfg = c
	if not _ready: return
	var v: Dictionary = cfg["vol"]
	AudioServer.set_bus_volume_db(0, -80.0 if muted else _db(float(v["master"]) * 0.8))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), _db((float(v["sfx"]) if cfg["sfx"] else 0.0) * (1.0 + 0.45 * tunnel_amt)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), _db((float(v["music"]) * 0.55) if cfg["music"] else 0.0))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Crowd"), _db(float(v["crowd"]) if cfg["crowd"] else 0.0))

# ---------- Motores ----------
static func _mk_layers(set_name: String, slot: int) -> Array:
	var layers: Array = []
	for it in AudioManifest.DATA["sets"][set_name]:
		var pl := _mk_player("Eng%d" % slot)
		pl.stream = _load(it["file"], true); pl.volume_db = -80.0
		layers.append({"p": pl, "f": float(it["f"]), "cur": 0.0})
	return layers

static func _build_engine(slot: int) -> void:
	var id: String = _profiles[slot]
	var p := prof(id)
	if p.is_empty(): return
	var man: Dictionary = AudioManifest.DATA
	var r: Dictionary = p.get("real", {})
	var has_real: bool = not r.is_empty() and cfg["real"] and man["sets"].has(r["set"])
	var layers: Array = []
	var fa := 0.0; var fb := 0.0
	if has_real:
		layers = _mk_layers(r["set"], slot)
		fa = layers[0]["f"]; fb = layers[layers.size() - 1]["f"]
		if fb < fa * 1.5:
			fa *= 0.5; fb *= 1.05
	var e := {"id": id, "p": p, "r": r, "real": has_real, "layers": layers, "fa": fa, "fb": fb, "off": false, "last_thr": 0.2, "bed": null, "bed_cur": 0.0, "turbo": null, "turbo_cur": 0.0,
		"syn": _mk_layers("syn_" + id, slot), "noise": null, "noise_cur": 0.0, "lfo": randf() * 6.28, "synth_k": float(r["synth"]) if has_real else 1.0}
	if has_real and float(r.get("bed", 0.0)) > 0.0 and man["bed"] != null:
		var bp := _mk_player("Eng%d" % slot); bp.stream = _load(man["bed"], true); bp.volume_db = -80.0
		bp.play(); bp.seek(randf() * 2.0); e["bed"] = bp
	if float(p.get("noise", 0.0)) > 0.0:
		var np := _mk_player("Eng%d" % slot); np.stream = _load("fx/eng_noise.wav", true); np.volume_db = -80.0; np.play(); e["noise"] = np
	if float(p.get("turbo", 0.0)) > 0.0:
		var tp := _mk_player("Eng%d" % slot); tp.stream = _load("fx/turbo_loop.wav", true); tp.volume_db = -80.0; tp.play(); e["turbo"] = tp
	_engines[slot] = e

static func _blend(layers: Array, tt: float, wd: float, rmin: float, rmax: float, gain: float, k: float, mod: float = 1.0) -> void:
	var ws: Array = []; var sum := 0.0
	for L in layers:
		var d := log(tt / L["f"])
		var w := exp(-(d * d) / wd); ws.append(w); sum += w
	for i in range(layers.size()):
		var L: Dictionary = layers[i]
		var g := sqrt(ws[i] / sum) if sum > 0.0001 else (1.0 if i == 0 else 0.0)
		L["cur"] += (g - L["cur"]) * k
		var pl: AudioStreamPlayer = L["p"]
		if L["cur"] > 0.004:
			if not pl.playing: pl.play(); pl.seek(randf() * 0.3)
			pl.pitch_scale = clampf(tt / L["f"], rmin, rmax)
			pl.volume_db = _db(gain * L["cur"] * mod)
		elif pl.playing:
			pl.stop()

static func _kill_engine(slot: int) -> void:
	if not _engines.has(slot): return
	var e: Dictionary = _engines[slot]
	for L in e["layers"]: L["p"].queue_free()
	for L in e["syn"]: L["p"].queue_free()
	if e["noise"] != null: e["noise"].queue_free()
	if e["bed"] != null: e["bed"].queue_free()
	if e["turbo"] != null: e["turbo"].queue_free()
	_engines.erase(slot)

static func set_engine(slot: int, id) -> void:
	if not _ready: return
	_kill_engine(slot)
	if id == null or id == "": _profiles.erase(slot)
	else: _profiles[slot] = id

static func engine(slot: int, rpm: float, throttle: float, vol: float) -> void:
	if not _ready or slot > 3: return
	if _profiles.has(slot) and not _engines.has(slot): _build_engine(slot)
	if not _engines.has(slot): return
	var e: Dictionary = _engines[slot]
	if e["off"]: return
	var dt := minf(0.05, _root.get_process_delta_time())
	var k := minf(1.0, dt * 22.0)
	var p: Dictionary = e["p"]; var r: Dictionary = e["r"]
	var real: bool = e["real"]
	var hz: float = float(p["base"]) + rpm * float(p["range"])
	var ssum: float = vol * float(p["vol"]) * (0.08 + 0.14 * throttle) * float(e["synth_k"])
	e["lfo"] += dt * TAU * (3.0 + rpm * 13.0)
	var lope := 1.0 + float(p["lope"]) * sin(e["lfo"])
	_blend(e["syn"], hz, 0.18, 0.45, 2.4, ssum, k, lope)
	if real:
		var tt: float = (e["fa"] + rpm * (e["fb"] - e["fa"])) * float(r["mul"])
		_blend(e["layers"], tt, float(r.get("w", 0.18)), float(r.get("rmin", 0.45)), float(r.get("rmax", 2.4)), float(r["vol"]) * 0.6 * vol * (0.45 + 0.55 * throttle), k)
	var cutoff := (2500.0 + rpm * 5500.0 + throttle * 2500.0) * (1.0 + 0.6 * tunnel_amt) if real else 14000.0
	_lpf[slot].cutoff_hz = minf(cutoff, 20000.0)
	if e["noise"] != null:
		var nt: float = float(p["noise"]) * vol * (0.15 + 0.85 * throttle) * (0.3 + rpm) * 0.6
		e["noise_cur"] += (nt - e["noise_cur"]) * k
		e["noise"].pitch_scale = (350.0 + rpm * 1700.0) / 900.0; e["noise"].volume_db = _db(e["noise_cur"])
	if e["bed"] != null:
		var bt: float = float(r["bed"]) * 0.5 * vol * (0.2 + 0.8 * throttle) * (0.3 + rpm)
		e["bed_cur"] += (bt - e["bed_cur"]) * k
		e["bed"].pitch_scale = 0.7 + 0.8 * rpm; e["bed"].volume_db = _db(e["bed_cur"])
	if e["turbo"] != null:
		var tg: float = float(p["turbo"]) * vol * throttle * rpm * 0.25
		e["turbo_cur"] += (tg - e["turbo_cur"]) * k
		e["turbo"].pitch_scale = (1400.0 + rpm * 3000.0) / 1000.0; e["turbo"].volume_db = _db(e["turbo_cur"])
	var crackle := float(p.get("crackle", 0.0))
	if crackle > 0.0:
		if e["last_thr"] > 0.8 and throttle < 0.5 and rpm > 0.5:
			bang(slot, 2 + int(roundf(crackle * 2.5)), vol)
		elif throttle < 0.5 and rpm > 0.45 and randf() < 0.035 * crackle:
			bang(slot, 1 + (1 if randf() < 0.4 else 0), vol * 0.85)
	e["last_thr"] = throttle

static func engine_off(slot: int) -> void:
	if not _engines.has(slot): return
	var e: Dictionary = _engines[slot]
	if e["off"]: return
	e["off"] = true
	var tw := _root.create_tween().set_parallel(true)
	for L in e["layers"] + e["syn"]:
		var pl: AudioStreamPlayer = L["p"]
		tw.tween_property(pl, "pitch_scale", 0.35, 0.8)
		tw.tween_property(pl, "volume_db", -80.0, 0.9)
	if e["noise"] != null: tw.tween_property(e["noise"], "volume_db", -80.0, 0.3)
	if e["bed"] != null: tw.tween_property(e["bed"], "volume_db", -80.0, 0.6)
	if e["turbo"] != null: e["turbo"].volume_db = -80.0
	_play("fx/engine_off.wav", "SFX", 1.0)

static func silence() -> void:
	if not _ready: return
	for s in _engines.keys(): _kill_engine(s)
	_profiles.clear()
	_nitro_target = 0.0; _siren_target = 0.0
	_nitro.volume_db = -80.0; _siren.volume_db = -80.0

# ---------- Efectos sueltos ----------
static func bang(slot: int, n: int = 3, vol: float = 1.0) -> void:
	if not _ready: return
	var id = _profiles.get(slot, "compact")
	var pp: Dictionary = prof(id).get("pop", {})
	var count := maxi(1, int(roundf(n * float(pp.get("n", 1.0)))))
	var gap: Array = pp.get("gap", [0.04, 0.16])
	var t := 0.0
	var pv := float(pp.get("vol", 1.0))
	for i in range(count):
		if i > 0: t += float(gap[0]) + randf() * (float(gap[1]) - float(gap[0]))
		var file := "fx/bang_%s_%d.wav" % [id, randi() % 3]
		var lin := minf(1.5, vol * 0.85) * (1.0 if i == 0 else 0.7 + randf() * 0.5) * 0.55
		if t <= 0.001: _play(file, "SFX", lin)
		else: _later(t, _play.bind(file, "SFX", lin, 1.0))

static func blip(rate = 1.0, vol: float = 1.0) -> void:
	var l: Array = AudioManifest.DATA["blip"]
	_play(l[randi() % l.size()], "SFX", 0.38 * vol * 1.6, float(rate) * (0.96 + randf() * 0.08))

static func tunnel(a: float = 0.0) -> void:
	if not _ready: return
	tunnel_amt = a
	_tunnel_fx.wet = clampf(a * 0.45, 0.0, 1.0)
	apply_settings(null)
	if (_tunnel_prev < 0.5) != (a < 0.5):
		_play("fx/tunnel_in.wav" if a >= 0.5 else "fx/tunnel_out.wav", "SFX", 0.7)
	_tunnel_prev = a

static func nitro(on: bool = false) -> void:
	if not _ready: return
	_nitro_target = 0.16 if on else 0.0
	_nitro.volume_db = _db(_nitro_target)
	if on: _play("fx/nitro_start.wav", "SFX", 0.8)

static func siren(vol: float = 0.0) -> void:
	if not _ready: return
	_siren.volume_db = _db(vol)

static func click() -> void: pass
static func pop() -> void: _play("fx/pop.wav", "SFX", 0.7)
static func amber() -> void: _play("fx/amber.wav", "SFX", 1.0)
static func green() -> void: _play("fx/green.wav", "SFX", 1.0)
static func cash() -> void: _play("fx/cash.wav", "SFX", 1.0)
static func win() -> void: _play("fx/win.wav", "SFX", 1.0)
static func lose() -> void: _play("fx/lose.wav", "SFX", 1.0)
static func crash() -> void: _play("fx/crash.wav", "SFX", 1.4)
static func jail() -> void: _play("fx/jail.wav", "SFX", 1.0)
static func shot() -> void: _play("fx/shot.wav", "SFX", 1.0)
static func ping() -> void: _play("fx/ping.wav", "SFX", 1.0)
static func pickup() -> void: _play("fx/pickup.wav", "SFX", 1.0)
static func cuff() -> void: _play("fx/cuff.wav", "SFX", 1.0)
static func burst(_a = 0.0, _b = 0.0, _c = 0.0) -> void: _play("fx/pop.wav", "SFX", 1.2, 0.8)

# ---------- Multitud ----------
static func whistle() -> void: _play("fx/whistle_%d.wav" % (randi() % 3), "Crowd", 1.0)
static func chant() -> void: _play("fx/chant.wav", "Crowd", 1.0)
static func cheer(ln: float = 1.6, vol: float = 0.5) -> void:
	var f := "fx/cheer_16.wav"
	if ln < 1.35: f = "fx/cheer_11.wav"
	elif ln > 1.9: f = "fx/cheer_22.wav"
	_play(f, "Crowd", vol * 1.6)
static func boo(vol: float = 1.0) -> void: _play(AudioManifest.DATA["boo"]["hit"], "Crowd", vol * 0.9)

static func crowd(dt: float = 0.0, level: float = 0.0, excite: float = 0.0) -> void:
	if not _ready: return
	var v := level * (0.035 + 0.11 * excite)
	_murmur[0].volume_db = _db(v * 0.55 * 2.0); _murmur[1].volume_db = _db(v * 0.6 * 0.55 * 2.0)
	_boo.volume_db = _db(level * (0.45 + 0.9 * excite) * 0.5)
	if level < 0.15: return
	_crowd_t -= dt; _chant_t -= dt
	if _crowd_t <= 0.0:
		_crowd_t = (2.2 + randf() * 3.5) / (0.4 + level)
		var r := randf()
		if r < 0.4: whistle()
		elif r < 0.75: cheer(1.1 + randf(), 0.25 * level)
		else:
			whistle(); _later(0.26, whistle)
	if _chant_t <= 0.0:
		_chant_t = 9.0 + randf() * 8.0
		if excite > 0.3: chant()

static func crowd_off() -> void:
	if not _ready: return
	for m in _murmur: m.volume_db = -80.0
	_boo.volume_db = -80.0

# ---------- Música ----------
static func music(on: bool) -> void:
	if not _ready or on == _music_on: return
	_music_on = on
	if on: _play_track()
	else:
		var tw := _root.create_tween()
		tw.tween_property(_music, "volume_db", -80.0, 0.4)
		tw.tween_callback(_music.stop)

static func _play_track() -> void:
	var l: Array = AudioManifest.DATA["music"]
	var st := _load(l[_track % l.size()])
	if st == null: return
	_music.stream = st; _music.volume_db = -60.0; _music.play()
	_root.create_tween().tween_property(_music, "volume_db", 0.0, 1.2)

static func _next_track() -> void:
	if not _music_on: return
	_track += 1; _play_track()
