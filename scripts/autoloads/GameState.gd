extends Node

const _WX := preload("res://scripts/world/WeatherKit.gd")

signal plane_changed(id: String)
signal flight_ended(stats: Dictionary)
signal wind_changed(wind: Vector3)
signal venue_changed(indoor: bool)
signal weather_changed(kind: int)

const SAVE_PATH := "user://records.json"

var selected_id := "suzanne"
var wind := Vector3(0.22, 0.0, 0.0)
var trim_deg := 0.0
var best_distance: Dictionary = {} ## id -> meters
var last_stats: Dictionary = {}
var throws: int = 0
var venue_indoor := false
var weather := 0


func _ready() -> void:
	_sync_mean_wind()
	_load_records()
	if PlaneCatalog == null:
		push_error("PlaneCatalog 自动加载缺失，无法选择折法")
		return
	if PlaneCatalog.count() > 0 and not PlaneCatalog.by_id.has(selected_id):
		selected_id = str(PlaneCatalog.planes[0].get("id", "classic_dart"))


func select_plane(id: String) -> void:
	if not PlaneCatalog.by_id.has(id):
		push_warning("图鉴里没有这个折法，已忽略选择: %s" % id)
		return
	selected_id = id
	plane_changed.emit(id)


func select_index(i: int) -> void:
	var p := PlaneCatalog.get_at(i)
	if p.is_empty():
		return
	select_plane(str(p["id"]))


func current_plane() -> Dictionary:
	return PlaneCatalog.get_plane(selected_id)


func set_indoor(on: bool) -> void:
	if venue_indoor == on:
		return
	venue_indoor = on
	_sync_mean_wind()
	venue_changed.emit(venue_indoor)


func set_weather(kind: int) -> void:
	weather = clampi(kind, 0, _WX.count() - 1)
	_sync_mean_wind()
	weather_changed.emit(weather)


func cycle_weather() -> void:
	if venue_indoor:
		return
	set_weather((weather + 1) % _WX.count())


func _sync_mean_wind() -> void:
	wind = _WX.mean_wind(weather, venue_indoor)
	wind_changed.emit(wind)


func live_wind(pos: Vector3) -> Vector3:
	return _WX.sample_wind(weather, venue_indoor, pos, Time.get_ticks_msec() * 0.001)


func aero_mods() -> Dictionary:
	return _WX.aero(weather, venue_indoor)


func set_wind(v: Vector3) -> void:
	if venue_indoor:
		wind = Vector3.ZERO
	else:
		wind = v
		wind.y = 0.0
	wind_changed.emit(wind)


func bump_wind(delta: Vector3) -> void:
	set_wind(wind + delta)


func record_flight(stats: Dictionary) -> void:
	last_stats = stats
	throws += 1
	var id := str(stats.get("id", selected_id))
	var dist := float(stats.get("distance_m", 0.0))
	if dist > float(best_distance.get(id, 0.0)):
		best_distance[id] = dist
		_save_records()
	flight_ended.emit(stats)


func best_for(id: String) -> float:
	return float(best_distance.get(id, 0.0))


func _load_records() -> void:
	var data := JsonFile.read_dict(SAVE_PATH, false)
	if data.is_empty():
		return
	if data.has("best"):
		if typeof(data["best"]) == TYPE_DICTIONARY:
			best_distance = data["best"]
		else:
			push_error("成绩存档 best 字段应为字典，已丢弃: %s" % SAVE_PATH)
	throws = int(data.get("throws", 0))


func _save_records() -> void:
	JsonFile.write_dict(SAVE_PATH, { "best": best_distance, "throws": throws })
