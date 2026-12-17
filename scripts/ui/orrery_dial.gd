class_name OrreryDial
extends Control
## The beating heart of Aetherclock: a custom-drawn, layered, rotating Orrery.
## Clicking (or pressing Space via the parent) winds it and produces immediate
## tactile feedback: spin surge, shockwave, sparks, floating damage-style numbers.

signal wound(result: Dictionary)

const RING_TEX := {
	"outer": "res://assets/ui/orrery_outer.png",
	"mid": "res://assets/ui/orrery_mid.png",
	"inner": "res://assets/ui/orrery_inner.png",
	"core": "res://assets/ui/orrery_core.png",
}

var angle_outer: float = 0.0
var angle_mid: float = 0.4
var angle_inner: float = 1.1
var core_pulse: float = 0.0
var spin_boost: float = 0.0
var flash: float = 0.0
var hover: bool = false
var pressing: bool = false
var time: float = 0.0
var particles: Array = []
var shockwaves: Array = []
var floats: Array = []
var zenith_glow: float = 0.0
var _last_amount: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(240, 240)
	set_process(true)
	mouse_entered.connect(func() -> void:
		hover = true
	)
	mouse_exited.connect(func() -> void:
		hover = false
		pressing = false
	)


func reduced_motion() -> bool:
	return bool(Game.settings.get("reduced_motion", false))


func _process(delta: float) -> void:
	time += delta
	var motion: float = 0.35 if reduced_motion() else 1.0
	angle_outer += delta * (0.055 + 0.02 * motion) * motion + spin_boost * 0.10 * delta
	angle_mid -= delta * (0.095 + 0.03 * motion) * motion + spin_boost * 0.17 * delta
	angle_inner += delta * (0.16 + 0.05 * motion) * motion + spin_boost * 0.30 * delta
	spin_boost = maxf(0.0, spin_boost - delta * 2.2)
	flash = maxf(0.0, flash - delta * 2.6)
	core_pulse += delta
	zenith_glow = lerpf(zenith_glow, 1.0 if Game.zenith_left > 0.0 else 0.0, clampf(delta * 4.0, 0.0, 1.0))
	# Particles
	var i: int = particles.size() - 1
	while i >= 0:
		var p: Dictionary = particles[i]
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			particles.remove_at(i)
		else:
			var pos: Vector2 = p["pos"]
			var vel: Vector2 = p["vel"]
			vel.y += 46.0 * delta
			vel *= 1.0 - 1.4 * delta
			p["vel"] = vel
			p["pos"] = pos + vel * delta
		i -= 1
	# Shockwaves
	i = shockwaves.size() - 1
	while i >= 0:
		var s: Dictionary = shockwaves[i]
		s["life"] = float(s["life"]) - delta
		if float(s["life"]) <= 0.0:
			shockwaves.remove_at(i)
		else:
			s["r"] = float(s["r"]) + float(s["speed"]) * delta
		i -= 1
	# Floating numbers
	i = floats.size() - 1
	while i >= 0:
		var f: Dictionary = floats[i]
		f["life"] = float(f["life"]) - delta
		if float(f["life"]) <= 0.0:
			floats.remove_at(i)
		else:
			var fpos: Vector2 = f["pos"]
			fpos.y -= float(f["rise"]) * delta
			f["pos"] = fpos
		i -= 1
	queue_redraw()


func _draw() -> void:
	var d: float = minf(size.x, size.y)
	if d <= 4.0:
		return
	var c: Vector2 = size * 0.5
	var R: float = d * 0.5
	var motion_scale: float = 1.0 if not reduced_motion() else 0.0
	# --- Halo behind the dial -------------------------------------------------
	for k in range(5):
		var t: float = float(k) / 4.0
		draw_circle(c, R * (1.0 - 0.12 * float(k)), Color(0.36, 0.22, 0.10, 0.045 + 0.02 * zenith_glow))
	draw_circle(c, R * 0.50, Color(1.0, 0.80, 0.45, 0.035 + 0.05 * zenith_glow + 0.02 * sin(time * 1.4)))
	if zenith_glow > 0.01:
		# Rotating rays of the Zenith.
		for k in range(12):
			var a: float = time * 0.5 + float(k) * TAU / 12.0
			var p1: Vector2 = c + Vector2(cos(a), sin(a)) * R * 0.56
			var p2: Vector2 = c + Vector2(cos(a + 0.08), sin(a + 0.08)) * R * 1.02
			var p3: Vector2 = c + Vector2(cos(a - 0.08), sin(a - 0.08)) * R * 1.02
			draw_colored_polygon(PackedVector2Array([p1, p2, p3]), Color(1.0, 0.82, 0.42, 0.055 * zenith_glow * (0.5 + 0.5 * sin(time * 2.0 + float(k)))))
	# --- Ring layers ----------------------------------------------------------
	var tex_scale: float = (R * 2.0) / 1024.0
	var tint := Color(1, 1, 1, 1)
	if zenith_glow > 0.01:
		tint = tint.lerp(Color(1.25, 1.12, 0.9, 1), zenith_glow * 0.7)
	if flash > 0.01:
		tint = tint.lerp(Color(1.35, 1.3, 1.15, 1), flash * 0.5)
	_draw_layer("outer", c, angle_outer, tex_scale, tint)
	_draw_layer("mid", c, angle_mid, tex_scale, tint)
	# Orbit planets between mid and inner
	_draw_planets(c, R, motion_scale)
	_draw_layer("inner", c, angle_inner, tex_scale, tint)
	var pulse: float = 1.0 + 0.022 * sin(core_pulse * 2.2) + 0.05 * flash
	if pressing:
		pulse *= 0.94
	_draw_layer("core", c, 0.0, tex_scale * pulse, tint)
	# --- Shockwaves -----------------------------------------------------------
	for s in shockwaves:
		var life: float = float(s["life"]) / float(s["max"])
		var col: Color = s["color"]
		var w: float = float(s.get("width", 3.0))
		draw_arc(c, float(s["r"]), 0.0, TAU, 72, Color(col.r, col.g, col.b, col.a * life), maxf(0.5, w * (0.4 + life)), true)
	# --- Sparks ---------------------------------------------------------------
	for p in particles:
		var plife: float = float(p["life"]) / float(p["max"])
		var col: Color = p["color"]
		var ppos: Vector2 = p["pos"]
		var psz: float = float(p["size"]) * (0.4 + 0.6 * plife)
		draw_circle(ppos, psz, Color(col.r, col.g, col.b, col.a * plife))
		draw_circle(ppos, psz * 2.2, Color(col.r, col.g, col.b, col.a * 0.16 * plife))
	# --- Hover ring -----------------------------------------------------------
	if hover:
		var pad: float = 4.0 + 1.5 * sin(time * 3.0)
		draw_arc(c, R - 2.0 - pad, 0.0, TAU, 96, Color(0.37, 0.84, 0.78, 0.35), 1.5, true)
	# --- Floating numbers -----------------------------------------------------
	var ffont: Font = UIStyle.font("mono", 700)
	var sfont: Font = UIStyle.font("body", 700)
	for f in floats:
		var flife: float = float(f["life"]) / float(f["max"])
		var alpha: float = clampf(flife * 1.6, 0.0, 1.0)
		var col: Color = f["color"]
		var fpos: Vector2 = f["pos"]
		var fs: int = int(f.get("size", 26))
		var txt: String = str(f["text"])
		var tw: float = ffont.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var scale_pop: float = 1.0 + 0.25 * clampf((flife - 0.82) / 0.18, 0.0, 1.0)
		var draw_size: int = int(round(float(fs) * scale_pop))
		tw = ffont.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, draw_size).x
		var base: Vector2 = Vector2(fpos.x - tw * 0.5, fpos.y)
		draw_string_outline(ffont, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, draw_size, 6, Color(0.02, 0.03, 0.06, alpha * 0.9))
		draw_string(ffont, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, draw_size, Color(col.r, col.g, col.b, alpha))
		if f.has("sub"):
			var sub: String = str(f["sub"])
			var ssz: int = int(f.get("sub_size", 15))
			var sw: float = sfont.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, ssz).x
			draw_string_outline(sfont, base + Vector2(tw * 0.5 - sw * 0.5, 22.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, ssz, 5, Color(0.02, 0.03, 0.06, alpha * 0.9))
			draw_string(sfont, base + Vector2(tw * 0.5 - sw * 0.5, 22.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, ssz, Color(col.r, col.g, col.b, alpha))
	if Game.momentum >= 8 and not reduced_motion():
		# Heat rim as momentum approaches maximum.
		var heat: float = clampf(float(Game.momentum - 8) / 17.0, 0.0, 1.0)
		draw_arc(c, R * 0.985, -PI * 0.5, -PI * 0.5 + TAU * (float(Game.momentum) / 25.0), 96, Color(1.0, 0.72, 0.35, 0.25 + 0.5 * heat), 2.5, true)


func _draw_layer(key: String, c: Vector2, angle: float, s: float, tint: Color) -> void:
	var t: Texture2D = UIStyle.tex(RING_TEX[key])
	if t == null:
		return
	draw_set_transform(c, angle, Vector2(s, s))
	draw_texture_rect(t, Rect2(-512, -512, 1024, 1024), false, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_planets(c: Vector2, R: float, motion: float) -> void:
	var planets: Array = [
		{"r": 0.395, "speed": 0.42, "phase": 0.3, "color": UIStyle.TEAL, "sz": 4.5},
		{"r": 0.345, "speed": -0.58, "phase": 2.2, "color": UIStyle.VIOLET, "sz": 3.6},
		{"r": 0.445, "speed": 0.29, "phase": 4.1, "color": UIStyle.ROSE, "sz": 3.2},
	]
	for p in planets:
		var a: float = float(p["phase"]) + time * float(p["speed"]) * (0.35 + 0.65 * motion)
		var pos: Vector2 = c + Vector2(cos(a), sin(a)) * R * float(p["r"])
		var col: Color = p["color"]
		var sz: float = float(p["sz"])
		draw_circle(pos, sz * 2.6, Color(col.r, col.g, col.b, 0.10))
		draw_circle(pos, sz * 1.6, Color(col.r, col.g, col.b, 0.22))
		draw_circle(pos, sz, col)
		draw_circle(pos + Vector2(-sz * 0.3, -sz * 0.3), sz * 0.38, Color(1, 1, 1, 0.85))


# ---------------------------------------------------------------------------
#  Winding
# ---------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			pressing = true
			wind()
		else:
			pressing = false
	elif event is InputEventScreenTouch:
		if event.pressed:
			pressing = true
			wind()
		else:
			pressing = false


func wind() -> void:
	var res: Dictionary = Game.wind_manual()
	react(res)
	emit_signal("wound", res)


## Plays the visual feedback for a wind result (also used for auto-winds with a
## lighter treatment by passing `ambient = true`).
func react(res: Dictionary, ambient: bool = false) -> void:
	var amount: float = float(res.get("amount", 0.0))
	var crit: bool = bool(res.get("crit", false))
	var echo: bool = bool(res.get("echo", false))
	_last_amount = amount
	spin_boost = minf(6.0, spin_boost + (0.6 if ambient else (2.6 if crit else 1.4)))
	flash = maxf(flash, 0.35 if ambient else (1.0 if crit else 0.6))
	var c: Vector2 = size * 0.5
	var R: float = minf(size.x, size.y) * 0.5
	var motion: bool = not reduced_motion()
	if not ambient:
		var ring_col: Color = UIStyle.GOLD if crit else (UIStyle.TEAL if echo else UIStyle.BRASS_L)
		shockwaves.append({"r": R * 0.22, "speed": R * (1.5 if crit else 1.1), "life": 0.55, "max": 0.55, "color": Color(ring_col.r, ring_col.g, ring_col.b, 0.85), "width": 4.5 if crit else 3.0})
		if crit or echo:
			shockwaves.append({"r": R * 0.16, "speed": R * 0.8, "life": 0.75, "max": 0.75, "color": Color(UIStyle.ROSE.r, UIStyle.ROSE.g, UIStyle.ROSE.b, 0.6), "width": 2.5})
		var n: int = (22 if crit else 10) if motion else 3
		for i in range(n):
			var a: float = randf_range(0.0, TAU)
			var sp: float = randf_range(90.0, 260.0) * (R / 240.0) * (1.35 if crit else 1.0)
			var col: Color = UIStyle.GOLD if crit else (UIStyle.TEAL if (echo or i % 3 == 0) else UIStyle.BRASS_L)
			if i % 5 == 0:
				col = UIStyle.VIOLET
			particles.append({
				"pos": c + Vector2(cos(a), sin(a)) * R * randf_range(0.20, 0.34),
				"vel": Vector2(cos(a), sin(a)) * sp + Vector2(0, -40),
				"life": randf_range(0.45, 0.9), "max": 0.9, "color": col, "size": randf_range(1.6, 3.4),
			})
		var notation: String = str(Game.settings.get("notation", "named"))
		var txt: String = "+" + Num.fmt(amount, notation)
		var col_txt: Color = UIStyle.GOLD if crit else (UIStyle.BRASS_HI if not echo else UIStyle.TEAL)
		var sub: String = ""
		if crit:
			sub = "CRITICAL ×%d" % int(round(Game.crit_multiplier()))
		if echo:
			sub = (sub + "  ·  ECHO ×2") if sub != "" else "ECHO ×2"
		floats.append({
			"text": txt, "sub": sub, "pos": c + Vector2(randf_range(-34.0, 34.0), -R * 0.24 + randf_range(-12.0, 12.0) - float(floats.size()) * 6.0),
			"life": 1.05, "max": 1.05, "color": col_txt, "size": 36 if crit else 28, "rise": 78.0, "sub_size": 15,
		})
		if floats.size() > 9:
			floats.remove_at(0)
	elif motion and randf() < 0.6:
		var a2: float = randf_range(0.0, TAU)
		particles.append({
			"pos": c + Vector2(cos(a2), sin(a2)) * R * 0.42,
			"vel": Vector2(cos(a2), sin(a2)) * randf_range(20.0, 50.0) + Vector2(0, -30),
			"life": 0.5, "max": 0.5, "color": UIStyle.BRASS_L, "size": 1.8,
		})
	queue_redraw()
