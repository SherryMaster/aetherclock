class_name Starfield
extends Control
## Ambient background layer drawn over the sky illustration: twinkling stars,
## slow rising motes and the occasional shooting star. Respects Reduced motion.

var _stars: Array = []
var _motes: Array = []
var _shooting: Array = []
var _time: float = 0.0
var _next_shoot: float = 4.0
var _rng := RandomNumberGenerator.new()
var _inited: bool = false
var _visible_rect: Rect2 = Rect2(0, 0, 1600, 900)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rng.seed = 90210
	_reseed()
	resized.connect(_on_resized)
	_on_resized()


func _on_resized() -> void:
	_visible_rect = Rect2(Vector2.ZERO, size)
	_reseed()


func _reseed() -> void:
	_stars.clear()
	_motes.clear()
	var w: float = maxf(size.x, 640.0)
	var h: float = maxf(size.y, 360.0)
	# Use a deterministic generator so resizing does not reshuffle the sky.
	var r := RandomNumberGenerator.new()
	r.seed = 90210
	for i in range(86):
		_stars.append({
			"x": r.randf() * w,
			"y": r.randf() * h,
			"r": r.randf_range(0.55, 1.7),
			"phase": r.randf() * TAU,
			"speed": r.randf_range(0.5, 1.7),
			"alpha": r.randf_range(0.25, 0.75),
			"tint": _star_tint(r.randf()),
		})
	for i in range(14):
		_motes.append({
			"x": r.randf() * w,
			"y": r.randf() * h,
			"r": r.randf_range(1.4, 3.2),
			"speed": r.randf_range(5.0, 14.0),
			"phase": r.randf() * TAU,
			"alpha": r.randf_range(0.05, 0.14),
			"tint": _mote_tint(r.randf()),
		})
	_inited = true
	queue_redraw()


func _star_tint(v: float) -> Color:
	if v < 0.55:
		return Color(0.93, 0.88, 0.78)
	if v < 0.78:
		return Color(0.74, 0.92, 0.98)
	if v < 0.92:
		return Color(0.85, 0.8, 1.0)
	return Color(1.0, 0.84, 0.62)


func _mote_tint(v: float) -> Color:
	if v < 0.4:
		return UIStyle.TEAL
	if v < 0.72:
		return UIStyle.BRASS_L
	return UIStyle.VIOLET


func _process(delta: float) -> void:
	if not _inited or not is_visible_in_tree():
		return
	var reduce: bool = bool(Game.settings.get("reduced_motion", false))
	_time += delta
	var h: float = maxf(size.y, 360.0)
	var w: float = maxf(size.x, 640.0)
	if not reduce:
		for m in _motes:
			m["y"] = float(m["y"]) - float(m["speed"]) * delta
			if float(m["y"]) < -10.0:
				m["y"] = h + 10.0
				m["x"] = _rng.randf() * w
		# Shooting stars
		_next_shoot -= delta
		if _next_shoot <= 0.0:
			_next_shoot = _rng.randf_range(6.0, 13.0)
			var sx: float = _rng.randf_range(w * 0.1, w * 0.75)
			var sy: float = _rng.randf_range(h * 0.04, h * 0.3)
			_shooting.append({"x": sx, "y": sy, "vx": _rng.randf_range(520.0, 760.0), "vy": _rng.randf_range(150.0, 230.0), "life": 0.0, "max": _rng.randf_range(0.7, 1.05)})
		var alive: Array = []
		for s in _shooting:
			s["life"] = float(s["life"]) + delta
			s["x"] = float(s["x"]) + float(s["vx"]) * delta
			s["y"] = float(s["y"]) + float(s["vy"]) * delta
			if float(s["life"]) < float(s["max"]):
				alive.append(s)
		_shooting = alive
	queue_redraw()


func _draw() -> void:
	if not _inited:
		return
	var reduce: bool = bool(Game.settings.get("reduced_motion", false))
	var t: float = 0.0 if reduce else _time
	# Motes first (behind stars).
	for m in _motes:
		var ma: float = float(m["alpha"]) * (0.75 + 0.25 * sin(t * 0.5 + float(m["phase"])))
		var mc: Color = m["tint"]
		draw_circle(Vector2(float(m["x"]), float(m["y"])), float(m["r"]) * 2.6, Color(mc.r, mc.g, mc.b, ma * 0.35))
		draw_circle(Vector2(float(m["x"]), float(m["y"])), float(m["r"]), Color(mc.r, mc.g, mc.b, ma))
	# Stars.
	for s in _stars:
		var tw: float = 0.62 + 0.38 * sin(t * float(s["speed"]) + float(s["phase"]))
		var a: float = float(s["alpha"]) * (0.72 if reduce else tw)
		var c: Color = s["tint"]
		var p := Vector2(float(s["x"]), float(s["y"]))
		var rad: float = float(s["r"])
		draw_circle(p, rad, Color(c.r, c.g, c.b, a))
		if rad > 1.3:
			draw_circle(p, rad * 2.4, Color(c.r, c.g, c.b, a * 0.16))
	# Shooting stars.
	for s in _shooting:
		var k: float = float(s["life"]) / float(s["max"])
		var a2: float = sin(k * PI)
		var v := Vector2(float(s["vx"]), float(s["vy"]))
		var head := Vector2(float(s["x"]), float(s["y"]))
		var tail: Vector2 = head - v.normalized() * 120.0
		draw_line(tail, head, Color(1.0, 0.92, 0.78, 0.55 * a2), 2.0, true)
		draw_line(tail.lerp(head, 0.6), head, Color(1.0, 0.98, 0.92, 0.85 * a2), 2.6, true)
		draw_circle(head, 4.0, Color(1.0, 0.95, 0.85, 0.35 * a2))
		draw_circle(head, 1.8, Color(1.0, 1.0, 0.96, 0.9 * a2))
