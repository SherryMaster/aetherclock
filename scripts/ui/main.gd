extends Control
## Root shell for Aetherclock: header with currencies and navigation, the five
## screens, the comet catch button, signal-driven toasts / audio / music, the
## offline report and keyboard shortcuts.

const NAV_ITEMS: Array[Dictionary] = [
	{"id": "orrery", "title": "Orrery", "icon": "orrery"},
	{"id": "tree", "title": "Upgrade Tree", "icon": "flow"},
	{"id": "ascend", "title": "Ascend", "icon": "infinity"},
	{"id": "codex", "title": "Codex", "icon": "book"},
	{"id": "settings", "title": "Settings", "icon": "tools"},
]
const HEADER_H := 98.0
const COMET_NAMES := {"aether": "Aether bounty", "zenith": "Zenith surge", "insight": "Insight gift"}

var shake_root: Control
var content_wrap: Control
var header: PanelContainer
var starfield: Starfield
var view_host: Control

var chips: Dictionary = {}            # key -> {panel, value, sub}
var chip_order: Array[String] = ["aether", "insight", "stardust", "aeons", "level"]
var nav_buttons: Dictionary = {}      # id -> Button
var nav_dots: Dictionary = {}         # id -> PanelContainer
var _nav_active: String = ""
var sky_hint: Label
var comet_btn: Button
var music_btn: Button

var views: Dictionary = {}            # id -> Control
var current_screen: String = "orrery"
var _unseen_achievements: bool = false
var _last_guide_index: int = -1
var _accum: float = 0.0
var _time: float = 0.0
var _away_since: float = 0.0
var _comet_shown: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_background()
	_build_header()
	_build_views()
	_connect_signals()
	Overlay.set_shake_target(content_wrap)
	_last_guide_index = Game.guide_index
	var start_screen: String = "orrery"
	var start_subtab: int = -1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screen="):
			start_screen = arg.substr(9)
		elif arg.begins_with("--subtab="):
			start_subtab = int(arg.substr(9))
	navigate(start_screen, true)
	if start_subtab >= 0 and views.has(start_screen):
		var v0: Control = views[start_screen]
		if v0.has_method("show_tab"):
			v0.call("show_tab", start_subtab)
	_refresh_all_live()
	call_deferred("_startup")


func _startup() -> void:
	Audio.play_music("orrery")
	Audio.apply_volumes()
	if not Game.offline_pending.is_empty():
		if bool(Game.offline_pending.get("applied", false)):
			_show_offline(Game.offline_pending)
		else:
			Game.dismiss_offline()


# ---------------------------------------------------------------------------
#  Background
# ---------------------------------------------------------------------------

func _build_background() -> void:
	shake_root = Control.new()
	shake_root.name = "Background"
	shake_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shake_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shake_root)
	var bg := TextureRect.new()
	bg.texture = UIStyle.tex("res://assets/ui/bg_sky.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shake_root.add_child(bg)
	var tint := ColorRect.new()
	tint.color = Color(0.028, 0.039, 0.07, 0.28)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shake_root.add_child(tint)
	starfield = Starfield.new()
	starfield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shake_root.add_child(starfield)


# ---------------------------------------------------------------------------
#  Header
# ---------------------------------------------------------------------------

func _build_header() -> void:
	header = PanelContainer.new()
	header.name = "Header"
	header.anchor_left = 0.0
	header.anchor_right = 1.0
	header.anchor_top = 0.0
	header.anchor_bottom = 0.0
	header.offset_left = 0.0
	header.offset_right = 0.0
	header.offset_top = 0.0
	header.offset_bottom = HEADER_H
	var hsb := UIStyle.sb_full(Color(0.03, 0.045, 0.08, 0.94), Color(UIStyle.BRASS.r, UIStyle.BRASS.g, UIStyle.BRASS.b, 0.35), 0, 0, 0, 0, 0, 0)
	hsb.border_width_bottom = 1
	hsb.shadow_color = Color(0, 0, 0, 0.45)
	hsb.shadow_size = 12
	hsb.shadow_offset = Vector2(0, 3)
	header.add_theme_stylebox_override("panel", hsb)
	add_child(header)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	header.add_child(hv)
	hv.add_child(_build_row1())
	var sep := UIStyle.hline(Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.65), 1)
	hv.add_child(sep)
	hv.add_child(_build_row2())


func _build_row1() -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 18)
	m.add_theme_constant_override("margin_right", 16)
	m.add_theme_constant_override("margin_top", 6)
	m.add_theme_constant_override("margin_bottom", 4)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	r.custom_minimum_size = Vector2(0, 38)
	m.add_child(r)

	# Brand
	var emblem := TextureRect.new()
	emblem.texture = UIStyle.tex("res://assets/ui/emblem.png")
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.custom_minimum_size = Vector2(34, 34)
	emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(emblem)
	var brand_v := VBoxContainer.new()
	brand_v.add_theme_constant_override("separation", -4)
	brand_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(brand_v)
	var title := UIStyle.label("AETHERCLOCK", 21, UIStyle.BRASS_L, "display", 700, 3)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand_v.add_child(title)
	r.add_child(UIStyle.spacer(10, 0))

	# Currency chips
	chips["aether"] = _make_chip(r, "aether", "AETHER / SEC", "spark", UIStyle.BRASS_L, "Aether in hand. Spent on Engines in the Orrery.")
	chips["insight"] = _make_chip(r, "insight", "INSIGHT", "book", UIStyle.VIOLET, "Insight. Spent on permanent ranks in the Orrery Tree. Earned from Observations, Comets and tricks.")
	chips["stardust"] = _make_chip(r, "stardust", "STARDUST", "star", Color("d6cbff"), "Stardust. Earned by Ascending and spent on permanent Attunements.")
	chips["aeons"] = _make_chip(r, "aeons", "AEONS", "hourglass", UIStyle.TEAL, "Aeons. Earned by rewinding the Continuum and spent on Loom upgrades.")
	chips["level"] = _make_chip(r, "level", "ASCENSION", "infinity", UIStyle.BRASS_L, "Ascension Level. Each level grants +20% Aether production, +10% wind power and +2 Doctrine weight.")

	r.add_child(UIStyle.spacer(0, 0, true))

	# Quick buttons
	var settings_btn := UIStyle.icon_button("tools", 34, "Settings  (5)", "ghost")
	settings_btn.pressed.connect(func() -> void: navigate("settings"))
	r.add_child(settings_btn)
	music_btn = UIStyle.icon_button("music", 34, "Switch soundtrack between the Orrery and the Atelier", "ghost")
	music_btn.pressed.connect(_cycle_music)
	r.add_child(music_btn)
	return m


func _make_chip(parent: HBoxContainer, key: String, sub_text: String, icon_name: String, color: Color, tip: String) -> Dictionary:
	var p := PanelContainer.new()
	p.tooltip_text = tip
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := UIStyle.sb_full(Color(color.r, color.g, color.b, 0.07), Color(color.r, color.g, color.b, 0.3), 1, 6, 9, 2, 11, 2)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var ic := UIStyle.icon(icon_name, 16, color)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var val := UIStyle.mono("0", 15, UIStyle.BONE, 700)
	val.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(val)
	var sub := UIStyle.caps(sub_text, 8, Color(color.r, color.g, color.b, 0.9), 700, 1)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sub)
	return {"panel": p, "value": val, "sub": sub, "style": sb, "color": color, "key": key}


func _build_row2() -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 12)
	m.add_theme_constant_override("margin_right", 16)
	m.add_theme_constant_override("margin_top", 3)
	m.add_theme_constant_override("margin_bottom", 3)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 6)
	r.custom_minimum_size = Vector2(0, 42)
	m.add_child(r)

	for i in range(NAV_ITEMS.size()):
		var item: Dictionary = NAV_ITEMS[i]
		var id: String = str(item["id"])
		var b := Button.new()
		b.text = str(item["title"]).to_upper()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 38)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.tooltip_text = "%s  (%s)" % [str(item["title"]), str(i + 1)]
		b.pressed.connect(func() -> void:
			Audio.play("tab", -5.0)
			navigate(id)
		)
		r.add_child(b)
		var dot := PanelContainer.new()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dsb := UIStyle.sb_full(UIStyle.GOLD, Color(0.05, 0.06, 0.09, 0.9), 1, 5, 0, 0, 0, 0)
		dsb.shadow_color = Color(UIStyle.GOLD.r, UIStyle.GOLD.g, UIStyle.GOLD.b, 0.6)
		dsb.shadow_size = 5
		dot.add_theme_stylebox_override("panel", dsb)
		dot.anchor_left = 1.0
		dot.anchor_right = 1.0
		dot.anchor_top = 0.0
		dot.anchor_bottom = 0.0
		dot.offset_left = -12.0
		dot.offset_right = -4.0
		dot.offset_top = 4.0
		dot.offset_bottom = 12.0
		dot.visible = false
		b.add_child(dot)
		nav_buttons[id] = b
		nav_dots[id] = dot

	r.add_child(UIStyle.spacer(0, 0, true))

	sky_hint = UIStyle.mono("", 11, UIStyle.DIM, 500)
	sky_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sky_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(sky_hint)
	r.add_child(UIStyle.spacer(8, 0))

	comet_btn = Button.new()
	comet_btn.focus_mode = Control.FOCUS_NONE
	comet_btn.custom_minimum_size = Vector2(0, 34)
	comet_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	comet_btn.visible = false
	comet_btn.clip_text = true
	comet_btn.add_theme_constant_override("icon_max_width", 17)
	comet_btn.add_theme_constant_override("h_separation", 7)
	comet_btn.pressed.connect(_catch_comet)
	UIStyle.style_button(comet_btn, "teal_solid", "sm", "comet")
	comet_btn.add_theme_font_override("font", UIStyle.font("display", 700, 1))
	UIStyle.set_button_text_size(comet_btn, 12)
	for st in ["normal", "hover", "pressed"]:
		var cs: StyleBoxFlat = comet_btn.get_theme_stylebox(st)
		if cs != null:
			cs.content_margin_left = 14
			cs.content_margin_right = 16
			cs.content_margin_top = 6
			cs.content_margin_bottom = 6
	r.add_child(comet_btn)
	return m


func _style_nav(b: Button, id: String, index: int, active: bool) -> void:
	UIStyle.refresh_button_style(b, "primary_soft" if active else "quiet", "md", str(NAV_ITEMS[index]["icon"]))
	b.add_theme_font_override("font", UIStyle.font("display", 700 if active else 600, 1))
	UIStyle.set_button_text_size(b, 13)
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		var s: StyleBoxFlat = b.get_theme_stylebox(st)
		if s != null:
			s.content_margin_left = 16
			s.content_margin_right = 16
			s.content_margin_top = 9
			s.content_margin_bottom = 9
	if active:
		b.add_theme_stylebox_override("normal", b.get_theme_stylebox("hover"))


# ---------------------------------------------------------------------------
#  Views
# ---------------------------------------------------------------------------

func _build_views() -> void:
	content_wrap = Control.new()
	content_wrap.name = "Content"
	content_wrap.anchor_left = 0.0
	content_wrap.anchor_right = 1.0
	content_wrap.anchor_top = 0.0
	content_wrap.anchor_bottom = 1.0
	content_wrap.offset_left = 0.0
	content_wrap.offset_right = 0.0
	content_wrap.offset_top = HEADER_H
	content_wrap.offset_bottom = 0.0
	content_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content_wrap)
	var margin := MarginContainer.new()
	margin.name = "Margins"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 12)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content_wrap.add_child(margin)
	view_host = Control.new()
	view_host.name = "ViewHost"
	view_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(view_host)

	var orrery := OrreryView.new()
	orrery.name = "OrreryView"
	var tree := TreeView.new()
	tree.name = "TreeView"
	var ascend := AscendView.new()
	ascend.name = "AscendView"
	var codex := CodexView.new()
	codex.name = "CodexView"
	var settings := SettingsView.new()
	settings.name = "SettingsView"
	views["orrery"] = orrery
	views["tree"] = tree
	views["ascend"] = ascend
	views["codex"] = codex
	views["settings"] = settings
	for id in NAV_ITEMS:
		var vid: String = str(id["id"])
		var v: Control = views[vid]
		v.visible = false
		view_host.add_child(v)
	settings.settings_changed.connect(_on_settings_changed)


func navigate(screen: String, instant: bool = false) -> void:
	if not views.has(screen):
		screen = "orrery"
	var prev: String = current_screen
	current_screen = screen
	for id in views.keys():
		var v: Control = views[id]
		v.visible = id == screen
	var shown: Control = views[screen]
	if not instant and prev != screen:
		shown.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(shown, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		shown.modulate.a = 1.0
	if screen == "tree":
		Game.mark_visited("tree")
	if screen == "codex":
		_unseen_achievements = false
	if shown.has_method("on_show"):
		shown.call("on_show")
	_refresh_nav()
	_update_music()
	_refresh_all_live()


func _update_music() -> void:
	var track: String = "ascend" if current_screen == "ascend" else "orrery"
	if Audio.music_current != track:
		Audio.play_music(track)


func _cycle_music() -> void:
	if Audio.music_current == "ascend":
		Audio.play_music("orrery")
		Overlay.toast("Soundtrack: Winds of the Orrery", "info", "music")
	else:
		Audio.play_music("ascend")
		Overlay.toast("Soundtrack: Beyond the Meridian", "info", "music")
	Audio.play("click", -5.0)


# ---------------------------------------------------------------------------
#  Signals
# ---------------------------------------------------------------------------

func _connect_signals() -> void:
	Game.wound.connect(_on_wound)
	Game.event_started.connect(_on_event_started)
	Game.event_ended.connect(_on_event_ended)
	Game.comet_spawned.connect(_on_comet_spawned)
	Game.comet_ended.connect(_on_comet_ended)
	Game.achievement_unlocked.connect(_on_achievement_unlocked)
	Game.observation_claimed.connect(_on_observation_claimed)
	Game.prestiged.connect(_on_prestiged)
	Game.navigate_requested.connect(func(screen: String) -> void: navigate(screen))
	Game.toast.connect(func(text: String, kind: String) -> void: Overlay.toast(text, kind))
	Game.state_changed.connect(_on_state_changed)
	Game.tree_changed.connect(func() -> void: _refresh_nav_dots())


func _on_wound(_amount: float, crit: bool, echo: bool) -> void:
	Audio.play_wind(crit, echo)
	if crit:
		Overlay.shake(2.2)
	_haptic_tap(8 if not crit else 18)


func _on_event_started(id: String) -> void:
	var ev: Dictionary = Data.events_by_id.get(id, {})
	Audio.play("alignment_start", -2.0)
	Overlay.flash(UIStyle.event_color(ev), 0.7, 0.18)
	Overlay.toast("Alignment begins: %s — %s" % [str(ev.get("name", "Unknown")), str(ev.get("desc", ""))], "brass", str(ev.get("icon", "sun")))


func _on_event_ended(id: String) -> void:
	var ev: Dictionary = Data.events_by_id.get(id, {})
	Audio.play("alignment_end", -4.0)
	Overlay.toast("The %s alignment fades." % str(ev.get("name", "celestial")), "info", "moon")


func _on_comet_spawned(kind: String) -> void:
	Audio.play("comet_spawn", -1.0)
	Overlay.toast("A Starfall Comet crosses the sky — catch it before it fades!", "info", "comet")
	_refresh_comet()


func _on_comet_ended() -> void:
	_refresh_comet()


func _on_achievement_unlocked(id: String) -> void:
	var a: Dictionary = {}
	for item in Data.achievements:
		if str(item.get("id", "")) == id:
			a = item
			break
	Audio.play("achievement", -1.0)
	Overlay.toast("Deed complete: %s — %s" % [str(a.get("name", "")), str(a.get("desc", ""))], "achievement", str(a.get("icon", "trophy")))
	_unseen_achievements = true
	_refresh_nav_dots()


func _on_observation_claimed(id: String) -> void:
	Audio.play("observation", -2.0)
	_refresh_nav_dots()


func _on_prestiged(kind: String) -> void:
	if kind == "ascend":
		Overlay.shake(6.0)
	else:
		Overlay.shake(6.0)
	_refresh_all_live()


func _on_state_changed() -> void:
	# Guide completion detection.
	if Game.guide_index != _last_guide_index:
		if _last_guide_index < Data.guide.size() and Game.guide_index >= Data.guide.size() and bool(Game.settings.get("tutorial", true)):
			Audio.play("guide", -2.0)
			Overlay.toast("Guide complete. The Orrery is yours to command.", "achievement", "book")
		_last_guide_index = Game.guide_index
	_refresh_nav_dots()


func _on_settings_changed(key: String) -> void:
	match key:
		"text_scale":
			_apply_text_scale()
		"reduced_motion", "colorblind", "notation", "screen_shake", "haptics":
			for id in views.keys():
				var v: Control = views[id]
				if v.has_method("on_settings_changed"):
					v.call("on_settings_changed")
		"tutorial", "reset", "import":
			for id in views.keys():
				var v2: Control = views[id]
				if v2.has_method("on_show"):
					v2.call("on_show")
	_refresh_all_live()


func _apply_text_scale() -> void:
	var sc: float = clampf(float(Game.settings.get("text_scale", 1.0)), 0.8, 1.5)
	UIStyle.apply_text_scale(self, sc)
	Overlay.apply_text_scale(sc)


# ---------------------------------------------------------------------------
#  Live refresh
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	_accum += delta
	if _accum >= 0.12:
		_accum = 0.0
		_refresh_all_live()
	# Comet button pulse
	if comet_btn != null and comet_btn.visible:
		if bool(Game.settings.get("reduced_motion", false)):
			comet_btn.modulate = Color(1, 1, 1, 1)
		else:
			var p: float = 0.5 + 0.5 * sin(_time * 5.2)
			comet_btn.modulate = Color(1.0 + 0.08 * p, 1.0 + 0.08 * p, 1.0 + 0.08 * p, 1.0)


func _refresh_all_live() -> void:
	_refresh_header()
	_refresh_nav_dots()
	_refresh_sky_hint()
	_refresh_comet()


func _refresh_header() -> void:
	var n: String = str(Game.settings.get("notation", "named"))
	var c_aether: Dictionary = chips["aether"]
	c_aether["value"].text = Num.fmt(Game.aether, n)
	c_aether["sub"].text = "+%s / SEC" % Num.fmt(Game.aps(), n)
	var c_insight: Dictionary = chips["insight"]
	c_insight["value"].text = Num.fmt(Game.insight, n)
	var show_insight: bool = Game.insight > 0.0 or Game.tree_ranks_total > 0 or Game.total_aether > 50.0
	c_insight["panel"].visible = show_insight
	var c_star: Dictionary = chips["stardust"]
	c_star["value"].text = Num.fmt(Game.stardust, n)
	c_star["panel"].visible = Game.stardust > 0.0 or Game.ascension_level > 0 or float(Game.stats.get("stardust_total", 0.0)) > 0.0
	var c_aeon: Dictionary = chips["aeons"]
	c_aeon["value"].text = Num.fmt(Game.aeons, n)
	c_aeon["panel"].visible = Game.aeons > 0.0 or Game.continuum_unlocked() or float(Game.stats.get("aeons_total", 0.0)) > 0.0
	var c_lvl: Dictionary = chips["level"]
	c_lvl["value"].text = "Level %d" % Game.ascension_level
	c_lvl["panel"].visible = Game.ascension_level > 0 or float(Game.stats.get("best_ascension_level", 0.0)) > 0.0
	# Chip highlight when currency can be spent.
	c_aether["value"].add_theme_color_override("font_color", UIStyle.BRASS_HI)


func _refresh_nav() -> void:
	if current_screen == _nav_active:
		return
	_nav_active = current_screen
	for i in range(NAV_ITEMS.size()):
		var id: String = str(NAV_ITEMS[i]["id"])
		if nav_buttons.has(id):
			_style_nav(nav_buttons[id], id, i, id == current_screen)


func _refresh_nav_dots() -> void:
	if nav_dots.is_empty():
		return
	nav_dots["orrery"].visible = _has_claimable_observation()
	nav_dots["tree"].visible = _has_affordable_tree_node()
	nav_dots["ascend"].visible = Game.can_ascend() or _has_affordable_attunement() or _has_affordable_aeon()
	nav_dots["codex"].visible = _unseen_achievements


func _has_claimable_observation() -> bool:
	for o in Data.observations:
		if Game.observation_can_claim(str(o.get("id", ""))):
			return true
	return false


func _has_affordable_tree_node() -> bool:
	if Game.insight < 1.0:
		return false
	for n in Data.tree_nodes:
		if Game.node_state(str(n.get("id", ""))) == "affordable":
			return true
	return false


func _has_affordable_attunement() -> bool:
	if Game.stardust < 1.0:
		return false
	for a in Data.attunements:
		var aid: String = str(a.get("id", ""))
		if Game.attunement_maxed(aid):
			continue
		if Game.stardust + 0.0001 >= Game.attunement_cost(aid):
			return true
	return false


func _has_affordable_aeon() -> bool:
	if Game.aeons < 1.0 or not Game.continuum_unlocked():
		return false
	for a in Data.aeons:
		var aid: String = str(a.get("id", ""))
		var mx: int = int(a.get("max_rank", 1))
		var rank: int = int(Game.aeon_ranks.get(aid, 0))
		if mx != -1 and rank >= mx:
			continue
		if Game.aeons + 0.0001 >= Game.aeon_cost(aid):
			return true
	return false


func _refresh_sky_hint() -> void:
	if sky_hint == null:
		return
	if not Game.alignment.is_empty():
		var ev: Dictionary = Game.alignment
		var col: Color = UIStyle.event_color(ev)
		sky_hint.text = "%s  %s" % [str(ev.get("name", "Alignment")).to_upper(), Num.time_clock(Game.alignment_left)]
		sky_hint.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.25))
	else:
		if Game.tree_ranks_total == 0 and Game.total_aether < 30.0:
			sky_hint.text = "WIND THE ORRERY"
			sky_hint.add_theme_color_override("font_color", UIStyle.DIM)
		else:
			sky_hint.text = "NEXT ALIGNMENT  %s" % Num.time_clock(maxf(0.0, Game.next_alignment_in))
			sky_hint.add_theme_color_override("font_color", UIStyle.DIM)


func _refresh_comet() -> void:
	if comet_btn == null:
		return
	var active: bool = not Game.comet.is_empty()
	if comet_btn.visible != active:
		comet_btn.visible = active
		if active and not _comet_shown:
			_comet_shown = true
		elif not active:
			_comet_shown = false
	if not active:
		return
	var kind: String = str(Game.comet.get("kind", "aether"))
	var left: float = Game.comet_time_left()
	var max_life: float = maxf(0.1, float(Game.comet.get("max_life", 1.0)))
	var col: Color = UIStyle.TEAL
	var label: String = "STARFALL COMET"
	match kind:
		"aether":
			label = "CATCH THE COMET  ·  AETHER BOUNTY"
			col = UIStyle.TEAL
		"zenith":
			label = "CATCH THE COMET  ·  ZENITH ×%d" % int(Game.ZENITH_MULT)
			col = UIStyle.GOLD
		"insight":
			label = "CATCH THE COMET  ·  INSIGHT GIFT"
			col = Color("c9b6ff")
	comet_btn.text = "%s  ·  %ds" % [label, int(ceil(maxf(0.0, left)))]
	comet_btn.add_theme_color_override("font_color", Color(1, 1, 1).lerp(col, 0.25))
	comet_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	comet_btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	var frac: float = clampf(left / max_life, 0.0, 1.0)
	var border: Color = col.lerp(Color.WHITE, 0.25)
	comet_btn.add_theme_stylebox_override("normal", UIStyle.sb_full(Color(col.r * 0.26 + 0.04, col.g * 0.26 + 0.07, col.b * 0.26 + 0.09, 0.97), Color(border.r, border.g, border.b, 0.55 + 0.4 * frac), 1, 17, 16, 6, 18, 6))
	comet_btn.add_theme_stylebox_override("hover", UIStyle.sb_full(Color(col.r * 0.34 + 0.05, col.g * 0.34 + 0.08, col.b * 0.34 + 0.1, 0.99), border, 1, 17, 16, 6, 18, 6))
	comet_btn.tooltip_text = "A Starfall Comet is crossing the sky. Click to catch it (%s) before it fades — %ds left." % [str(COMET_NAMES.get(kind, "reward")), int(ceil(maxf(0.0, left)))]


func _catch_comet() -> void:
	var res: Dictionary = Game.catch_comet()
	if res.is_empty():
		return
	var kind: String = str(res.get("kind", "aether"))
	var amount: float = float(res.get("amount", 0.0))
	var n: String = str(Game.settings.get("notation", "named"))
	Audio.play("comet_catch", 0.0)
	_haptic_tap(24)
	Overlay.shake(3.5)
	match kind:
		"aether":
			Overlay.flash(UIStyle.TEAL, 0.6, 0.32)
			Overlay.toast("Starfall Comet caught: +%s Aether!" % Num.fmt(amount, n), "good", "comet")
		"zenith":
			Audio.play("zenith", -1.0)
			Overlay.flash(UIStyle.GOLD, 0.7, 0.4)
			Overlay.toast("Zenith Starfall! Aether production ×%d for %ds." % [int(Game.ZENITH_MULT), int(ceil(Game.zenith_left))], "achievement", "zenith")
		"insight":
			Overlay.flash(Color("c9b6ff"), 0.6, 0.32)
			Overlay.toast("Starfall Comet caught: +%s Insight!" % Num.fmt(amount, n), "violet", "book")
	_refresh_all_live()


# ---------------------------------------------------------------------------
#  Offline report
# ---------------------------------------------------------------------------

func _show_offline(data: Dictionary) -> void:
	var n: String = str(Game.settings.get("notation", "named"))
	var elapsed: float = float(data.get("elapsed", 0.0))
	var capped: float = float(data.get("capped", 0.0))
	var eff: float = float(data.get("efficiency", 0.0))
	var gain_aether: float = float(data.get("aether", 0.0))
	var gain_insight: float = float(data.get("insight", 0.0))
	var was_capped: bool = elapsed > capped + 1.0
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size = Vector2(520, 0)
	var intro: String = "The Orrery kept turning while you were away. You were gone for [color=#f2c879][b]%s[/b][/color]." % Num.time(elapsed)
	if was_capped:
		intro += "\n\nOffline progress is capped at [color=#f2c879]%s[/color] (your current cap), so [color=#f2c879]%s[/color] were counted." % [Num.time(capped), Num.time(capped)]
	var il := UIStyle.rich(intro, 14, UIStyle.BONE)
	il.fit_content = true
	il.custom_minimum_size = Vector2(520, 0)
	v.add_child(il)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(0.04, 0.06, 0.11, 0.75), Color(UIStyle.TEAL.r, UIStyle.TEAL.g, UIStyle.TEAL.b, 0.35), 1, 8, 16, 12, 16, 12))
	v.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 9)
	card.add_child(cv)
	var h1 := HBoxContainer.new()
	h1.add_theme_constant_override("separation", 9)
	cv.add_child(h1)
	h1.add_child(UIStyle.icon("spark", 19, UIStyle.BRASS_L))
	h1.add_child(UIStyle.label("Aether gathered", 14, UIStyle.MUTED))
	h1.get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v1 := UIStyle.mono("+%s" % Num.fmt(gain_aether, n), 17, UIStyle.BRASS_HI, 700)
	h1.add_child(v1)
	if gain_insight > 0.0:
		var h2 := HBoxContainer.new()
		h2.add_theme_constant_override("separation", 9)
		cv.add_child(h2)
		h2.add_child(UIStyle.icon("book", 19, UIStyle.VIOLET))
		h2.add_child(UIStyle.label("Insight gathered", 14, UIStyle.MUTED))
		h2.get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v2 := UIStyle.mono("+%s" % Num.fmt(gain_insight, n), 17, Color("d6cbff"), 700)
		h2.add_child(v2)
	var h3 := HBoxContainer.new()
	h3.add_theme_constant_override("separation", 9)
	cv.add_child(h3)
	h3.add_child(UIStyle.icon("gauge", 19, UIStyle.TEAL))
	h3.add_child(UIStyle.label("Offline efficiency", 14, UIStyle.MUTED))
	h3.get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h3.add_child(UIStyle.mono("%d%%" % int(round(eff * 100.0)), 15, UIStyle.TEAL, 700))
	var note := UIStyle.label("Offline efficiency and cap can be raised by Orrery Tree ranks and Doctrines.", 12, UIStyle.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	Audio.play("offline", -2.0)
	Overlay.show_modal({
		"title": "Welcome back, Clockkeeper",
		"kicker": "While you were away",
		"icon": "moon",
		"accent": UIStyle.TEAL,
		"body": v,
		"width": 600,
		"dismissible": true,
		"buttons": [
			{"text": "Claim and continue", "variant": "teal_solid", "icon": "check", "default": true, "close": true, "action": func() -> void:
				Game.dismiss_offline()
				Audio.play("click", -4.0)},
		],
		"on_close": func() -> void:
			if not Game.offline_pending.is_empty():
				Game.dismiss_offline(),
	})


# ---------------------------------------------------------------------------
#  Input
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke: InputEventKey = event
	if not ke.pressed or ke.echo:
		return
	if Overlay.is_modal_open():
		return
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	if ke.keycode == KEY_SPACE or ke.keycode == KEY_ENTER:
		if current_screen == "orrery":
			var ov: Control = views["orrery"]
			ov.call("wind_once")
			get_viewport().set_input_as_handled()
		return
	if ke.keycode == KEY_F11:
		_toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return
	var idx: int = -1
	match ke.keycode:
		KEY_1:
			idx = 0
		KEY_2:
			idx = 1
		KEY_3:
			idx = 2
		KEY_4:
			idx = 3
		KEY_5:
			idx = 4
	if idx >= 0 and idx < NAV_ITEMS.size():
		var target: String = str(NAV_ITEMS[idx]["id"])
		if target != current_screen:
			Audio.play("tab", -5.0)
			navigate(target)
		get_viewport().set_input_as_handled()


func _toggle_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if OS.has_feature("web"):
		return
	var mode: int = DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _haptic_tap(ms: int = 10) -> void:
	if bool(Game.settings.get("haptics", true)) and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


# ---------------------------------------------------------------------------
#  Lifecycle: save on focus loss, apply offline progress on return
# ---------------------------------------------------------------------------

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			if _away_since <= 0.0:
				_away_since = Time.get_unix_time_from_system()
			if Game.save_enabled:
				Game.save_game()
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			if _away_since > 0.0:
				var elapsed: float = maxf(0.0, Time.get_unix_time_from_system() - _away_since)
				_away_since = 0.0
				if elapsed > 45.0 and (Game.cycle_aether > 0.0 or Game.insight_per_second() > 0.0):
					var res: Dictionary = Game.apply_offline(elapsed)
					Game._cleanup_offline_timers()
					Game.offline_pending = res
					Game.check_achievements()
					Game.check_guide()
					if bool(res.get("applied", false)):
						_show_offline(res)
					else:
						Game.dismiss_offline()
		NOTIFICATION_WM_CLOSE_REQUEST:
			if Game.save_enabled:
				Game.save_game()
