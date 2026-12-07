class_name Racer
extends RefCounted
# Corredor: física del auto/moto (puerto de race.js)

const HIDE_DIST := 30.0

var stats: Dictionary
var shape: Dictionary
var color
var name := ""
var sound = null
var is_player := false
var dist := 0.0
var v := 0.0
var top := 0.0
var rpm := 0.2
var gear := 0
var shift_t := 0.0
var shifted := false
var downshifted := false
var shift_anim := 0.0
var nitro_left := 0.0
var nitro_on := false
var nf := 0.0
var launched := false
var launch_mult := 1.0
var launch_dur := 1.0
var launch_t := 0.0
var grade := ""
var escape := false
var hide := false
var hide_start := 0.0
var slip := false
var wheelie := 0.0
var wh_t := -1.0
var wh_k := 1.0
var squat := 0.0
var wheel := 0.0
var thr := 0.2
var heat := 0.0
var finished := false
var finish_time = null
var busted := false
var off := false
var off_t := 0.0
var hits := 0
var hit_clock := 0.0
var stun := 0.0
var damage := 0.0
var lane_f := 0.0
var lane_target := 0.0
var lane := 0.0
var scale := 1.0
var emit := {"smoke": 0.0, "flame": 0.0}
var ai: Dictionary = {}

func _init(p_stats: Dictionary, p_shape: Dictionary, p_color, lane_idx: float) -> void:
	stats = p_stats; shape = p_shape; color = p_color
	nitro_left = stats["nitroCap"]
	lane_f = lane_idx; lane_target = lane_idx

func refill(frac: float) -> void:
	nitro_left = minf(stats["nitroCap"], nitro_left + stats["nitroCap"] * frac)

func launch() -> void:
	var grip: float = stats["grip"]
	launched = true; launch_t = 0.0; wh_t = 0.0
	if rpm > 0.92:
		grade = "spin"; launch_mult = minf(0.9, 0.68 + (grip - 1.0) * 1.2); launch_dur = 1.4
	elif rpm > 0.88:
		grade = "good"; launch_mult = 1.05; launch_dur = 1.2
	elif rpm >= 0.58:
		grade = "perfect"; launch_mult = 1.14; launch_dur = 1.6
	elif rpm >= 0.40:
		grade = "ok"; launch_mult = 1.0; launch_dur = 1.0
	else:
		grade = "slow"; launch_mult = 0.88; launch_dur = 1.0
	wh_k = {"perfect": 1.0, "good": 0.9, "spin": 0.8, "ok": 0.6, "slow": 0.3}[grade]

func step(dt: float, throttle_in: bool, want_nitro: bool) -> void:
	var throttle := throttle_in
	var s := stats
	if hide:
		thr = 0.2; shifted = false; downshifted = false; slip = false
		v += (7.0 - v) * minf(1.0, dt * 2.2); dist += v * dt
		rpm += (0.32 - rpm) * minf(1.0, dt * 6); nf = 0.0; nitro_on = false
		heat += (0.0 - heat) * dt * 0.3
		squat += (-0.5 - squat) * minf(1.0, dt * 6)
		wheel += minf(v / 0.34, 30.0) * dt
		if dist >= hide_start + HIDE_DIST:
			dist = hide_start + HIDE_DIST; v = 0.0
		return
	var out := (finished and not escape) or busted
	if out or stun > 0.0:
		throttle = false
	stun = maxf(0.0, stun - dt)
	thr = 0.0 if out else (1.0 if throttle else 0.2)
	shifted = false; downshifted = false; slip = false
	if wh_t >= 0.0:
		wh_t += dt
		var w: float
		if wh_t < 0.18: w = wh_t / 0.18
		elif wh_t < 0.75: w = 1.0
		else: w = maxf(0.0, 1.0 - (wh_t - 0.75) / 0.4)
		wheelie = w * wh_k
		if wh_t > 1.15:
			wh_t = -1.0; wheelie = 0.0
	var h_t := 0.0
	if thr > 0.5 and gear == 4:
		h_t = 0.4 + 0.6 * minf(1.0, maxf(0.0, (rpm - 0.7) / 0.18))
	heat += (h_t - heat) * dt * (0.7 if h_t > heat else 0.3)
	var a := 0.0

	if out:
		nitro_on = false
		a = -26.0 if busted else -16.0
	elif launched:
		launch_t += dt
		nitro_on = want_nitro and throttle and nitro_left > 0.0 and v > 2.0
		if nitro_on:
			nitro_left = maxf(0.0, nitro_left - dt)
		var k := minf(1.0, launch_t / launch_dur)
		var lm := launch_mult + (1.0 - launch_mult) * k
		if throttle:
			var vmax: float = s["vmax"] * (1.0 + 0.12 * nf)
			a = s["accel"] * (1.0 + s["nitroBoost"] * nf) * (1.0 - pow(v / vmax, 2.0)) * lm
			if shift_t > 0.0:
				a *= 0.35
			slip = launch_mult < 0.95 and k < 1.0
		else:
			a = -3.0 - 0.0015 * v * v
	nf += ((1.0 if nitro_on else 0.0) - nf) * minf(1.0, dt * 6)

	v = maxf(0.0, v + a * dt)
	dist += v * dt
	top = maxf(top, v)

	var frac: float = v / s["vmax"]
	var g := 0
	while g < 4 and frac >= Cfg.GEAR_EDGES[g + 1]:
		g += 1
	if g > gear:
		shift_t = 0.13; shifted = true; shift_anim = 0.3
	if g < gear and out and not off:
		downshifted = true
	if g < gear:
		shift_anim = 0.3
	gear = g
	shift_t = maxf(0.0, shift_t - dt); shift_anim = maxf(0.0, shift_anim - dt)

	if out and v < 0.6:
		off = true

	if off:
		rpm += (0.0 - rpm) * minf(1.0, dt * 6)
		off_t += dt
	elif launched:
		var lo: float = Cfg.GEAR_EDGES[g]; var hi: float = Cfg.GEAR_EDGES[g + 1]
		var target := 0.36 + 0.6 * clampf((frac - lo) / (hi - lo), 0.0, 1.0)
		if shift_t > 0.0:
			target -= 0.2
		if not throttle:
			target = maxf(0.2, target - 0.2)
		rpm += (target - rpm) * minf(1.0, dt * 9)

	squat += ((clampf(a / 8.0, -1.0, 1.0) if launched else 0.0) - squat) * minf(1.0, dt * 8)
	wheel += minf(v / 0.34, 30.0) * (1.8 if slip else 1.0) * dt
