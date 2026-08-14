class_name FlightState
extends RefCounted

var pos := Vector3.ZERO
var vel := Vector3.ZERO
var basis := Basis.IDENTITY
var omega := Vector3.ZERO ## 体轴角速度 rad/s
var time := 0.0
var path_length := 0.0
var max_alt := 0.0
var max_speed := 0.0
var flying := false
var landed := false
var origin := Vector3.ZERO
var last_alpha := 0.0
var last_beta := 0.0
var last_cl := 0.0
var last_cd := 0.0
var last_ld := 0.0
var last_q := 0.0
var last_airspeed := 0.0


func ground_distance() -> float:
	var d := pos - origin
	d.y = 0.0
	return d.length()


func clone_from(other: FlightState) -> void:
	pos = other.pos
	vel = other.vel
	basis = other.basis
	omega = other.omega
	time = other.time
	path_length = other.path_length
	max_alt = other.max_alt
	max_speed = other.max_speed
	flying = other.flying
	landed = other.landed
	origin = other.origin
	last_alpha = other.last_alpha
	last_beta = other.last_beta
	last_cl = other.last_cl
	last_cd = other.last_cd
	last_ld = other.last_ld
	last_q = other.last_q
	last_airspeed = other.last_airspeed
