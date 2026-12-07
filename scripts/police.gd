class_name Police
extends RefCounted
# Patrulla: persigue a un corredor y lo choca; al tercer choque lo arresta

var target
var dist := 0.0
var v := 0.0
var lane_f := 0.0
var lane_target := 0.0
var lane := 0.0
var scale := 1.0
var state := "chase"     # chase / retreat / lose / stop / leave
var cool := 0.0
var retreat_t := 0.0
var wheel := 0.0
var squat := 0.0
var shoot_cd := 0.0
var flash := 0.0
var arrest = null        # {stage, t, ox, ox0, dx}
var shape: Dictionary = Cfg.POLICE_SHAPE

func _init(p_target, p_dist: float, p_lane_f: float) -> void:
	target = p_target; dist = p_dist; v = maxf(36.0, p_target.v * 0.82 + 6.0)
	lane_f = p_lane_f; lane_target = roundf(p_lane_f)
	shoot_cd = 1.0 + randf()
