class_name Race
extends RefCounted
# Reglas de la carrera (puerto de race.js): duelo, persecución y atraco

const HIDE_DIST := 30.0

var mode: Dictionary
var length: float
var start: String
var heist := false
var level := 0
var loot_base := 1000
var loot := 1.0
var blocks: Array = []
var hide_t := -1.0
var escape_t := -1.0
var escaped := false
var p: Racer
var others: Array = []
var all: Array = []
var r: Racer
var police: Array = []
var police_spawned := 0
var next_police := 0.0
var phase := "intro"
var t := 0.0
var clock := 0.0
var done_t := 0.0
var ambers := 0
var green_at := 0.0
var events: Array = []
var result = null
var shots: Array = []
var pickups: Array = []
var near_cd := {}

func _init(opts: Dictionary) -> void:
	mode = opts["mode"]; length = mode["length"]; start = opts["scene"]["start"]
	heist = mode.get("heist", false); level = opts["level"]; loot_base = opts.get("loot", 1000)
	p = opts["player"]; others = opts["rivals"]
	all = [p]; all.append_array(others); r = others[0] if others.size() > 0 else null
	next_police = 7.0 + randf() * 4.0
	green_at = 2.5 + randf() * 0.9
	var lanes: Array = mode["lanes"]
	if mode["id"] != "duel":
		var n := int(roundf((length - 260.0) / 130.0)); var span := (length - 260.0) / n
		for i in range(n):
			pickups.append({"dist": 110 + i * span + randf() * span * 0.6, "lane": randi() % lanes.size(), "taken": false})
	for x in others:
		x.ai = {
			"reaction": maxf(0.1, 0.34 - level * 0.012) + randf() * 0.12,
			"revTo": 0.97 if randf() < 0.15 else 0.62 + randf() * 0.22,
			"nitroAt": (length * 0.15) + randf() * length * 0.4,
			"dodgeT": 0.0,
		}
	for x in all:
		apply_lane(x)
	if heist:
		var n := 1 + mini(2, level / 6); var nl := lanes.size()
		for i in range(n):
			var gap := randi() % nl
			var ls: Array = []
			for k in range(nl):
				if k != gap: ls.append(k)
			blocks.append({"dist": length * 0.26 + (length * 0.6 / n) * i + randf() * 90, "gap": gap, "lanes": ls, "hit": false, "warned": false})
		ambers = 3; next_police = 9.0 + randf() * 4.0
		phase = "run"; t = 0.0

func go(ph: String) -> void:
	phase = ph; t = 0.0

func apply_lane(x) -> void:
	var ys: Array = mode["lanes"]; var sc: Array = mode["scales"]
	var f := clampf(x.lane_f, 0.0, ys.size() - 1.0)
	var i := mini(ys.size() - 2, int(floorf(f))); var u := f - i
	x.lane = ys[i] + (ys[i + 1] - ys[i]) * u
	x.scale = sc[i] + (sc[i + 1] - sc[i]) * u

func move_lane(x, dt: float) -> void:
	var d: float = x.lane_target - x.lane_f
	x.lane_f += signf(d) * minf(absf(d), (3.2 if x.get("is_player") else 2.6) * dt)
	apply_lane(x)

func rev(x: Racer, gas: bool, dt: float) -> void:
	x.rpm = minf(1.0, x.rpm + 0.55 * dt) if gas else maxf(0.2, x.rpm - 0.8 * dt)

func standings() -> Array:
	var fin := all.filter(func(x): return x.finished)
	fin.sort_custom(func(a, b): return a.finish_time < b.finish_time)
	var run := all.filter(func(x): return not x.finished and not x.busted)
	run.sort_custom(func(a, b): return a.dist > b.dist)
	var bu := all.filter(func(x): return x.busted)
	return fin + run + bu

# input: {"gas": bool, "nitro": bool, "lane": int}
func update(dt: float, input: Dictionary) -> void:
	t += dt
	if phase == "intro":
		if t > 1.0: go("countdown")
		return
	if phase == "countdown":
		while ambers < 3 and t >= ambers * 0.8:
			ambers += 1
			events.append({"type": "amber", "n": ambers})
		rev(p, input["gas"], dt)
		for x in others:
			rev(x, x.rpm < x.ai["revTo"], dt)
		if t >= green_at:
			go("run"); events.append({"type": "green"})
		return

	clock += dt
	var is_long: bool = mode["id"] != "duel"

	if phase == "run":
		if not p.launched and input["gas"]:
			p.launch(); events.append({"type": "launch", "grade": p.grade})
		for x in others:
			if not x.launched and clock >= x.ai["reaction"]:
				x.launch()
		if is_long and input["lane"] != 0 and not p.busted and not p.finished:
			p.lane_target = clampf(p.lane_target + input["lane"], 0, mode["lanes"].size() - 1)

	var was_off := p.off; var nitro_before := p.nitro_on
	for x in all:
		if x == p:
			x.step(dt, true if p.escape else input["gas"], true if p.escape else input["nitro"])
		else:
			x.step(dt, true, x.dist >= x.ai["nitroAt"])
		x.hit_clock += dt
		if x.hits > 0 and x.hit_clock > 12.0:
			x.hits = 0
		move_lane(x, dt)
	if p.nitro_on != nitro_before: events.append({"type": "nitro", "on": p.nitro_on})
	if p.shifted: events.append({"type": "shift"})
	if p.downshifted: events.append({"type": "downshift"})
	if p.off and not was_off: events.append({"type": "engineoff"})

	if is_long:
		update_police(dt); update_bonus(dt)
	if heist and phase == "run":
		update_blocks()

	for x in all:
		if not x.finished and not x.busted and x.dist >= length:
			if heist:
				if not x.hide:
					x.hide = true; x.hide_start = x.dist; phase = "hide"; hide_t = -1.0; events.append({"type": "hide"})
				continue
			x.finished = true
			x.finish_time = clock - (x.dist - length) / maxf(x.v, 1.0)
			events.append({"type": "finish", "who": "player" if x == p else "rival"})
	if phase == "run":
		var grace := 10.0 if is_long else 4.0
		var first = null
		for x in all:
			if x.finished and (first == null or x.finish_time < first): first = x.finish_time
		if is_long and p.finished and not p.busted:
			phase = "escape"; escape_t = 0.0; p.escape = true; events.append({"type": "escape"})
		elif p.finished or (first != null and clock - first > grace):
			finish()
	if phase == "escape":
		escape_t += dt
		if escape_t > 4.2:
			p.escape = false; escaped = true; events.append({"type": "lost"}); finish()
	if phase == "hide" and p.dist >= p.hide_start + HIDE_DIST - 0.01:
		hide_t = maxf(0.0, hide_t) + dt
		if hide_t > 0.95:
			escaped = true; events.append({"type": "lost"}); finish()
	if phase == "done":
		done_t += dt

func update_blocks() -> void:
	for b in blocks:
		if b["hit"] or p.busted: continue
		if p.dist > b["dist"] - 4.7 and p.dist - p.shape["len"] < b["dist"]:
			var hit_it := false
			for i in b["lanes"]:
				if absf(p.lane_f - i) < 0.62: hit_it = true
			if hit_it:
				b["hit"] = true; loot = maxf(0.2, loot - 0.12)
				p.v *= 0.35; p.stun = 0.7; p.damage = maxf(p.damage, 1.0)
				events.append({"type": "blockhit", "racer": p})

func update_bonus(dt: float) -> void:
	for k in pickups:
		if k["taken"]: continue
		for x in all:
			if x.busted or x.finished: continue
			if absf(x.dist - x.shape["len"] / 2.0 - k["dist"]) < 2.6 and absf(x.lane_f - k["lane"]) < 0.6:
				k["taken"] = true; x.refill(0.3)
				events.append({"type": "pickup", "racer": x, "player": x == p})
				break
	if not p.busted and not p.finished and absf(p.lane_f - p.lane_target) > 0.05:
		var lst: Array = others + police
		for o in lst:
			if o.busted if "busted" in o else false: continue
			if "state" in o and (o.state == "stop" or o.state == "leave"): continue
			var olen: float = o.shape["len"]
			var dx := absf((p.dist - p.shape["len"] / 2.0) - (o.dist - olen / 2.0)); var df := absf(p.lane_f - o.lane_f)
			if dx < 3.6 and df > 0.3 and df < 0.85 and clock - near_cd.get(o, -9.0) > 4.0:
				near_cd[o] = clock; p.refill(0.12)
				events.append({"type": "nearmiss"})
	shots = shots.filter(func(s): s["life"] -= dt; return s["life"] > 0.0)

func update_police(dt: float) -> void:
	var police_max: int
	if heist: police_max = 2 + mini(2, level / 6)
	elif length > 2000: police_max = 5
	else: police_max = 3
	if phase == "run" and police_spawned < police_max and clock >= next_police:
		spawn_police()
	for c in police:
		if phase == "done": c.state = "leave"
		elif (phase == "escape" or phase == "hide") and c.state != "stop" and c.state != "leave": c.state = "lose"
		var tg = c.target
		if c.state != "stop" and c.state != "leave" and (tg.busted or tg.finished):
			var pool := all.filter(func(x): return not x.busted and not x.finished)
			if pool.size() > 0:
				tg = pool[randi() % pool.size()]; c.target = tg
		c.cool -= dt; c.flash = maxf(0.0, c.flash - dt); c.shoot_cd -= dt
		var gap: float = tg.dist - c.dist
		if (c.state == "chase" or c.state == "retreat") and gap > 3 and gap < 75 and c.shoot_cd <= 0 and clock > 3 and not tg.busted:
			c.shoot_cd = 0.3 + randf() * 0.35; c.flash = 0.09
			var hit_it := randf() < 0.3
			shots.append({"cop": c, "target": tg, "life": 0.1, "hit": hit_it, "off": (randf() - 0.5) * 16})
			if hit_it: tg.v *= 0.99
			events.append({"type": "shot", "hit": hit_it, "player": tg == p})
		var want := 0.0
		if c.state == "chase":
			c.lane_target = roundf(tg.lane_f)
			want = minf(tg.v * (0.86 if heist else 0.94) + clampf((gap - 1.0) * 0.6, -10.0, 8.0), 74.0)
			if gap > -4 and gap < 5 and absf(c.lane_f - tg.lane_f) < 0.55 and c.cool <= 0 and not tg.busted and not tg.finished:
				hit(c, tg)
		elif c.state == "retreat":
			want = tg.v * 0.8
			c.retreat_t -= dt
			if c.retreat_t <= 0: c.state = "chase"
		elif c.state == "lose":
			want = 34.0 if phase == "hide" else clampf(tg.v * 0.45, 16.0, 40.0)
		elif c.state == "stop":
			want = 0.0
			arrest_scene(c, tg, dt)
		else:
			want = 30.0
			if c.arrest != null:
				c.lane_target = clampf(roundf(tg.lane_f) + (1 if tg.lane_f < 1.5 else -1), 0, mode["lanes"].size() - 1)
		var dv := clampf(want - c.v, -30.0 * dt, 19.0 * dt)
		c.v = clampf(c.v + dv, 0.0, 100.0)
		c.dist += c.v * dt
		c.squat += (clampf(dv / (19.0 * dt if dt > 0 else 1.0), -1.0, 1.0) - c.squat) * minf(1.0, dt * 6)
		c.wheel += minf(c.v / 0.34, 30.0) * dt
		var d: float = c.lane_target - c.lane_f
		c.lane_f += signf(d) * minf(absf(d), 2.2 * dt)
		apply_lane(c)

	for x in others:
		if x.busted or x.finished: continue
		x.ai["dodgeT"] -= dt
		var cop = null
		for c in police:
			if c.target == x and c.state == "chase" and x.dist > c.dist and x.dist - c.dist < 22.0:
				cop = c; break
		if cop != null and x.ai["dodgeT"] <= 0:
			x.ai["dodgeT"] = 0.9 + randf() * 0.8
			if randf() < 0.45:
				x.lane_target = clampf(x.lane_target + (1 if cop.lane_f < x.lane_f else -1), 0, mode["lanes"].size() - 1)

func spawn_police() -> void:
	var pool := all.filter(func(x): return not x.busted and not x.finished)
	if pool.is_empty(): return
	var target = p if (randf() < 0.5 and pool.has(p)) else pool[randi() % pool.size()]
	var d: float = target.dist - 70.0 - randf() * 30.0
	if d > p.dist - 26.0 and d < p.dist + 40.0: d = p.dist - 45.0
	var lane_f := clampf(roundf(target.lane_f) + (-1 if randf() < 0.5 else 1), 0, mode["lanes"].size() - 1)
	var c := Police.new(target, maxf(-15.0, d), lane_f)
	apply_lane(c)
	police.append(c)
	police_spawned += 1
	next_police = clock + ((11.0 + randf() * 5.0) if heist else (12.0 + randf() * 6.0))
	events.append({"type": "police"})

func hit(c: Police, tg) -> void:
	c.cool = 4.6; c.state = "retreat"; c.retreat_t = 3.0
	tg.hits += 1; tg.hit_clock = 0.0; tg.damage = maxf(tg.damage, tg.hits)
	if heist and tg == p: loot = maxf(0.2, loot - 0.1)
	tg.v *= 0.6; tg.stun = 0.45
	var dir := signf(tg.lane_f - c.lane_f)
	if dir == 0.0: dir = 1.0
	tg.lane_target = clampf(tg.lane_target + dir, 0, mode["lanes"].size() - 1)
	events.append({"type": "hit", "racer": tg, "player": tg == p})
	if tg.hits >= 3:
		tg.busted = true
		c.state = "stop"; c.arrest = {"stage": "brake", "t": 0.0, "ox": c.dist - Cfg.POLICE_SHAPE["len"] * 0.5, "ox0": 0.0, "dx": null}
		events.append({"type": "busted", "racer": tg, "player": tg == p})

func arrest_scene(c: Police, tg, dt: float) -> void:
	var a = c.arrest
	if a == null: return
	var limit: float = tg.dist - tg.shape["len"] - 0.7
	if c.dist > limit: c.dist += (limit - c.dist) * minf(1.0, dt * 4)
	c.lane_target = roundf(tg.lane_f)
	a["t"] += dt
	var door: float = tg.dist - tg.shape["len"] * 0.5
	if a["stage"] == "brake" and c.v < 0.8 and tg.v < 0.8:
		a["stage"] = "exit"; a["t"] = 0.0
	elif a["stage"] == "exit":
		a["ox"] = c.dist - Cfg.POLICE_SHAPE["len"] * 0.45
		if a["t"] > 0.7:
			a["stage"] = "walk"; a["t"] = 0.0; a["ox0"] = a["ox"]
	elif a["stage"] == "walk":
		a["ox"] = a["ox0"] + (door - 1.0 - a["ox0"]) * minf(1.0, a["t"] / 2.0)
		if a["t"] >= 2.0:
			a["stage"] = "out"; a["t"] = 0.0; a["dx"] = door
	elif a["stage"] == "out":
		if a["t"] > 1.0:
			a["stage"] = "cuff"; a["t"] = 0.0; events.append({"type": "cuff"})
	elif a["stage"] == "cuff" and a["t"] > 1.8:
		a["stage"] = "done"; a["t"] = 0.0
		events.append({"type": "arrested", "racer": tg, "player": tg == p})
		if tg == p: finish()
		c.state = "leave"

func finish() -> void:
	phase = "done"
	var pt = p.finish_time
	if heist:
		var win := escaped and not p.busted
		result = {"mode": "heist", "win": win, "pos": 1, "time": clock, "top": p.top * 3.6, "grade": p.grade, "busted": p.busted, "lootBase": loot_base, "frac": loot}
	elif mode["id"] == "duel":
		var rt = r.finish_time
		var win: bool = pt != null and (rt == null or pt <= rt)
		result = {"mode": "duel", "win": win, "pos": 1 if win else 2, "time": pt, "rivalTime": rt, "top": p.top * 3.6, "grade": p.grade, "busted": false}
	else:
		var pos := standings().find(p) + 1
		result = {"mode": "long", "win": not p.busted and pos == 1, "pos": pos, "time": pt, "top": p.top * 3.6, "grade": p.grade, "busted": p.busted}
	events.append({"type": "result"})
