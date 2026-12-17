class_name SettingsView
extends Control
## Settings: audio, interface, accessibility, gameplay, save management and credits.

signal settings_changed(key: String)

const TEXT_SCALES: Array[float] = [1.0, 1.1, 1.2]
const TEXT_SCALE_NAMES: Array[String] = ["100%", "110%", "120%"]
const NOTATIONS: Array[String] = ["named", "scientific"]
const NOTATION_NAMES: Array[String] = ["Named", "Scientific"]

var _built: bool = false
var toggle_buttons: Dictionary = {}     # key -> Button
var slider_rows: Dictionary = {}        # key -> {slider, label}
var notation_buttons: Array = []
var scale_buttons: Array = []
var shake_row: Control
var text_scale_hint: Label
var save_info_label: Label
var _accum: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	Game.state_changed.connect(func() -> void:
		if is_visible_in_tree():
			_refresh_save_info()
	)
	_refresh_all()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_accum += delta
	if _accum >= 0.5:
		_accum = 0.0
		_refresh_save_info()


# ---------------------------------------------------------------------------
#  Layout
# ---------------------------------------------------------------------------

func _build() -> void:
	if _built:
		return
	_built = true
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	# Toolbar
	var bar := UIStyle.panel(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.86), UIStyle.LINE, 10, 14, 8)
	root.add_child(bar)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 10)
	bar.add_child(bh)
	bh.add_child(UIStyle.icon("tools", 20, UIStyle.BRASS_L))
	bh.add_child(UIStyle.caps("Settings", 15, UIStyle.BONE, 700, 2))
	bh.add_child(UIStyle.spacer(0, 0, true))
	save_info_label = UIStyle.mono("", 12, UIStyle.DIM, 500)
	save_info_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bh.add_child(save_info_label)

	# Scroll body
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UIStyle.style_scroll(scroll, UIStyle.BRASS)
	root.add_child(scroll)
	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	scroll.add_child(cols)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 14)
	cols.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 14)
	cols.add_child(right)

	_build_audio(left)
	_build_interface(left)
	_build_gameplay(left)
	_build_save(right)
	_build_about(right)
	_refresh_all()


func _section(parent: Control, icon_name: String, title: String, subtitle: String, color: Color) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.88), Color(color.r, color.g, color.b, 0.28), 1, 10, 20, 16, 20, 16))
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 11)
	p.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	head.add_child(UIStyle.icon(icon_name, 22, color))
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 1)
	head.add_child(hv)
	hv.add_child(UIStyle.caps(title, 13, color.lerp(Color.WHITE, 0.18), 700, 2))
	if subtitle != "":
		var sl := UIStyle.label(subtitle, 12, UIStyle.MUTED)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hv.add_child(sl)
	v.add_child(UIStyle.hline(Color(color.r, color.g, color.b, 0.18)))
	return v


func _row(parent: VBoxContainer, icon_name: String, title: String, desc: String, color: Color = UIStyle.MUTED) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	parent.add_child(h)
	var ic := UIStyle.icon(icon_name, 18, color)
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(ic)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 1)
	h.add_child(tv)
	tv.add_child(UIStyle.label(title, 14, UIStyle.BONE, "body", 500))
	if desc != "":
		var dl := UIStyle.label(desc, 12, UIStyle.DIM)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(dl)
	return h


func _toggle(parent: VBoxContainer, key: String, icon_name: String, title: String, desc: String, color: Color = UIStyle.TEAL, on_label: String = "ON", off_label: String = "OFF") -> Button:
	var h := _row(parent, icon_name, title, desc, color)
	var b := Button.new()
	b.toggle_mode = false
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(78, 32)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func() -> void:
		var now: bool = not bool(Game.settings.get(key, false))
		Game.set_setting(key, now)
		Audio.play("toggle", -4.0, 1.08 if now else 0.94)
		_apply_local(key)
		_refresh_toggles()
		settings_changed.emit(key)
	)
	b.set_meta("on_label", on_label)
	b.set_meta("off_label", off_label)
	h.add_child(b)
	toggle_buttons[key] = b
	return b


func _build_audio(left: VBoxContainer) -> void:
	var v := _section(left, "music", "Sound & Music", "The Orrery hums when you listen closely. Audio is synthesised and rendered at 48 kHz.", UIStyle.TEAL)
	_slider_row(v, "music_vol", "music", "Music volume", "Ambient clockwork that swells when you Ascend.", UIStyle.TEAL, 0.05)
	_slider_row(v, "sfx_vol", "sound", "Effects volume", "Winds, inscriptions, comets and alignment chimes.", UIStyle.TEAL, 0.05)
	var test_row := HBoxContainer.new()
	test_row.add_theme_constant_override("separation", 8)
	v.add_child(test_row)
	test_row.add_child(UIStyle.spacer(0, 0, true))
	var b1 := UIStyle.button("Test Wind", "ghost", "sm", "hand")
	b1.pressed.connect(func() -> void:
		Audio.play_wind(false, false)
		_haptic_tap()
	)
	test_row.add_child(b1)
	var b2 := UIStyle.button("Test Crit", "ghost", "sm", "boom")
	b2.pressed.connect(func() -> void: Audio.play("crit", -2.0))
	test_row.add_child(b2)


func _slider_row(parent: VBoxContainer, key: String, icon_name: String, title: String, desc: String, color: Color, step: float) -> void:
	var h := _row(parent, icon_name, title, desc, color)
	var right := HBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(right)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = step
	sl.custom_minimum_size = Vector2(190, 28)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.focus_mode = Control.FOCUS_NONE
	_slider_style(sl, color)
	sl.value_changed.connect(func(val: float) -> void:
		Game.set_setting(key, val)
		_update_slider_label(key)
	)
	sl.drag_ended.connect(func(_changed: bool) -> void:
		if key == "sfx_vol":
			Audio.play("wind_2", -4.0)
		else:
			Audio.play_music("orrery" if Game.ascension_level <= 0 else "ascend")
	)
	right.add_child(sl)
	var val_l := UIStyle.mono("0%", 13, UIStyle.BONE, 600)
	val_l.custom_minimum_size = Vector2(44, 0)
	val_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(val_l)
	slider_rows[key] = {"slider": sl, "label": val_l}


func _slider_style(sl: HSlider, color: Color) -> void:
	var track := UIStyle.sb_full(Color(0.04, 0.06, 0.1, 0.9), Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.9), 1, 4, 0, 0, 0, 0)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	sl.add_theme_stylebox_override("slider", track)
	var fill := UIStyle.sb_full(Color(color.r, color.g, color.b, 0.85), Color(0, 0, 0, 0), 0, 4, 0, 0, 0, 0)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)
	var gt: Texture2D = UIStyle.tex("res://assets/ui/grabber.png")
	var gh: Texture2D = UIStyle.tex("res://assets/ui/grabber_hl.png")
	if gt != null:
		sl.add_theme_icon_override("grabber", gt)
		sl.add_theme_icon_override("grabber_disabled", gt)
	if gh != null:
		sl.add_theme_icon_override("grabber_highlight", gh)


func _update_slider_label(key: String) -> void:
	if not slider_rows.has(key):
		return
	var val: float = float(Game.settings.get(key, 0.0))
	slider_rows[key]["label"].text = "%d%%" % int(round(val * 100.0))


func _build_interface(left: VBoxContainer) -> void:
	var v := _section(left, "eye", "Interface & Accessibility", "Tune how the Orrery presents itself. Every option is saved with your game.", UIStyle.BRASS_L)

	# Notation (segmented)
	var nr := _row(v, "abacus", "Number notation", "How very large numbers are written. Scientific is clearer past 10^66.", UIStyle.BRASS_L)
	var seg1 := HBoxContainer.new()
	seg1.add_theme_constant_override("separation", 4)
	seg1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nr.add_child(seg1)
	for i in range(NOTATIONS.size()):
		var b := Button.new()
		b.text = NOTATION_NAMES[i]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(92, 32)
		var idx: int = i
		b.pressed.connect(func() -> void:
			Game.set_setting("notation", NOTATIONS[idx])
			Audio.play("click", -5.0)
			_refresh_segments()
			settings_changed.emit("notation")
		)
		seg1.add_child(b)
		notation_buttons.append(b)

	# Text scale
	var tr := _row(v, "search", "Text scale", "Enlarge reading text across every screen.", UIStyle.BRASS_L)
	var seg2 := HBoxContainer.new()
	seg2.add_theme_constant_override("separation", 4)
	seg2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.add_child(seg2)
	for i in range(TEXT_SCALES.size()):
		var b2 := Button.new()
		b2.text = TEXT_SCALE_NAMES[i]
		b2.focus_mode = Control.FOCUS_NONE
		b2.custom_minimum_size = Vector2(62, 32)
		var idx2: int = i
		b2.pressed.connect(func() -> void:
			Game.set_setting("text_scale", TEXT_SCALES[idx2])
			Audio.play("click", -5.0)
			_refresh_segments()
			settings_changed.emit("text_scale")
		)
		seg2.add_child(b2)
		scale_buttons.append(b2)
	text_scale_hint = UIStyle.label("", 11, UIStyle.DIM)
	text_scale_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(text_scale_hint)

	_toggle(v, "colorblind", "eye", "High-contrast palette", "Shifts the five branch colours to a colour-blind-safe palette and adds stronger borders on states.", UIStyle.VIOLET)
	_toggle(v, "reduced_motion", "moon", "Reduced motion", "Stops screen shake, flashes, pulsing glows and fast dial rotation. Ambience continues gently.", UIStyle.VIOLET)
	var shake_btn: Button = _toggle(v, "screen_shake", "boom", "Screen shake", "A short rumble on critical winds, Ascension and Continuum rewinds.", UIStyle.VIOLET)
	shake_row = toggle_buttons["screen_shake"].get_parent()


func _build_gameplay(left: VBoxContainer) -> void:
	var v := _section(left, "gauge", "Gameplay", "Quality-of-life that changes how the clockwork is tended.", UIStyle.TEAL)
	_toggle(v, "autosave", "save", "Autosave", "Writes your Orrery to disk every 10 seconds and when you leave.", UIStyle.TEAL)
	_toggle(v, "tutorial", "book", "Guide & objectives", "Show the step-by-step guide on the Orrery. Turning this off completes the guide.", UIStyle.TEAL)
	_toggle(v, "haptics", "bolt", "Haptic feedback", "A soft pulse on supported mobile devices when you wind, buy or Ascend.", UIStyle.TEAL)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	h.add_child(UIStyle.spacer(0, 0, true))
	var restart := UIStyle.button("Replay the guide", "ghost", "sm", "reset")
	restart.pressed.connect(func() -> void:
		Game.set_setting("tutorial", true)
		Game.restart_guide()
		Audio.play("guide", -4.0)
		Overlay.toast("The guide starts again on the Orrery.", "info", "book")
		_refresh_toggles()
		settings_changed.emit("tutorial")
	)
	h.add_child(restart)
	var music_btn := UIStyle.button("Switch soundtrack", "ghost", "sm", "music")
	music_btn.tooltip_text = "The Orrery plays calm clockwork; the Atelier plays the Ascension theme. Press to toggle."
	music_btn.pressed.connect(func() -> void:
		if Audio.music_current == "ascend":
			Audio.play_music("orrery")
			Overlay.toast("Soundtrack: Winds of the Orrery", "info", "music")
		else:
			Audio.play_music("ascend")
			Overlay.toast("Soundtrack: Beyond the Meridian", "info", "music")
	)
	h.add_child(music_btn)


func _build_save(right: VBoxContainer) -> void:
	var v := _section(right, "save", "Save Data", "Your progress lives in this browser or device. Export a code to carry it anywhere, or keep it as a backup.", UIStyle.TEAL)
	var info := UIStyle.label("", 13, UIStyle.MUTED)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.name = "SaveInfo"
	v.add_child(info)
	var info2 := UIStyle.label("", 13, UIStyle.MUTED)
	info2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info2.name = "SaveInfo2"
	v.add_child(info2)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var exp_btn := UIStyle.button("Export save code", "teal", "sm", "share")
	exp_btn.pressed.connect(_on_export)
	row.add_child(exp_btn)
	var imp_btn := UIStyle.button("Import save code", "ghost", "sm", "arrow_down")
	imp_btn.pressed.connect(_on_import)
	row.add_child(imp_btn)
	var save_btn := UIStyle.button("Save now", "ghost", "sm", "save")
	save_btn.pressed.connect(func() -> void:
		if Game.save_game():
			Audio.play("click", -4.0)
			Overlay.toast("The Orrery is saved.", "good", "save")
		else:
			Overlay.toast("Could not write the save file.", "error")
		_refresh_save_info()
	)
	row.add_child(save_btn)
	v.add_child(UIStyle.hline(UIStyle.LINE_SOFT))
	var hr := HBoxContainer.new()
	hr.add_theme_constant_override("separation", 12)
	v.add_child(hr)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 1)
	hr.add_child(hv)
	hv.add_child(UIStyle.label("Begin anew", 14, UIStyle.BONE, "body", 500))
	var hd := UIStyle.label("Erases every rank, engine, Ascension, Codex entry and achievement. Two confirmations are required.", 12, UIStyle.DIM)
	hd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(hd)
	var reset_btn := UIStyle.button("Reset all progress", "danger", "sm", "reset")
	reset_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reset_btn.pressed.connect(_on_hard_reset)
	hr.add_child(reset_btn)


func _build_about(right: VBoxContainer) -> void:
	var v := _section(right, "info", "About Aetherclock", "An infinitely progressive astral-clockwork incremental game.", UIStyle.BRASS_L)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	v.add_child(head)
	var emblem := TextureRect.new()
	emblem.texture = UIStyle.tex("res://assets/ui/emblem.png")
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.custom_minimum_size = Vector2(72, 72)
	head.add_child(emblem)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hv.add_theme_constant_override("separation", 2)
	head.add_child(hv)
	hv.add_child(UIStyle.label("AETHERCLOCK", 22, UIStyle.BRASS_L, "display", 700, 3))
	var ver := UIStyle.mono("Version %s  ·  Godot %s" % [str(ProjectSettings.get_setting("application/config/version", "1.0.0")), str(Engine.get_version_info().get("string", ""))], 11, UIStyle.DIM, 500)
	hv.add_child(ver)
	var tag := UIStyle.label("Wind. Inscribe. Ascend. Forever.", 13, UIStyle.TEAL)
	hv.add_child(tag)
	var body := UIStyle.rich("Aetherclock is a complete incremental game with no fail states and no purchases: [color=#f2c879]10 engines[/color], a [color=#a58bff]70-node Orrery Tree[/color] with five capstones and five infinite nodes, [color=#5fd6c8]9 Attunements[/color], [color=#f2c879]12 Doctrines[/color], [color=#5fd6c8]6 Loom upgrades[/color], [color=#d9a24b]24 Observations[/color], [color=#d9a24b]26 achievements[/color], 14 lore entries, alignments that shift the sky, and Starfall Comets to catch.\n\nEverything you invest in the tree can be refunded in full. Every cycle makes the next one richer.", 13, UIStyle.MUTED)
	body.fit_content = true
	body.custom_minimum_size = Vector2(0, 0)
	v.add_child(body)
	v.add_child(UIStyle.hline(UIStyle.LINE_SOFT))
	var credits: Array = [
		["Design & code", "Aetherclock Atelier"],
		["Engine", "Godot Engine (MIT licence)"],
		["Typefaces", "Cinzel, Outfit, JetBrains Mono (SIL Open Font License)"],
		["Icons & illustrations", "Drawn in-house, rendered with Inkscape and ImageMagick"],
		["Engine sprites", "Aseprite pixel art"],
		["Music & sound", "Composed and rendered in REAPER"],
	]
	for cr in credits:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		v.add_child(row)
		var k := UIStyle.caps(str(cr[0]), 9, UIStyle.DIM, 700, 1)
		k.custom_minimum_size = Vector2(150, 0)
		row.add_child(k)
		var val := UIStyle.label(str(cr[1]), 12, UIStyle.MUTED)
		val.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(val)
	var thanks := UIStyle.label("\"The clock is not a cage. It is an invitation.\"", 13, UIStyle.BRASS_L, "display", 500)
	thanks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(UIStyle.spacer(0, 4))
	v.add_child(thanks)


# ---------------------------------------------------------------------------
#  Actions
# ---------------------------------------------------------------------------

func _haptic_tap() -> void:
	if bool(Game.settings.get("haptics", true)) and OS.has_feature("mobile"):
		Input.vibrate_handheld(15)


func _apply_local(key: String) -> void:
	if key == "reduced_motion" and bool(Game.settings.get("reduced_motion", false)):
		# Reduced motion also mutes screen shake visuals without changing the stored preference.
		pass


func _on_export() -> void:
	var code: String = Game.export_save()
	Overlay.code_dialog({
		"title": "Export save code",
		"kicker": "Portable Aetherclock save",
		"icon": "share",
		"accent": UIStyle.TEAL,
		"description": "Copy this code and keep it somewhere safe. Paste it into Import save code on any device to restore this exact Orrery.",
		"code": code,
		"editable": false,
	})


func _on_import() -> void:
	Overlay.code_dialog({
		"title": "Import save code",
		"kicker": "Portable Aetherclock save",
		"icon": "arrow_down",
		"accent": UIStyle.TEAL,
		"description": "Paste an exported save code below. This replaces your current progress (your settings are kept).",
		"code": "",
		"editable": true,
		"submit_text": "Import save",
		"on_submit": func(code: String) -> bool:
			if Game.import_save(code):
				Audio.play("node_max", -3.0)
				Overlay.flash(UIStyle.TEAL, 0.5, 0.3)
				Overlay.toast("Save imported. Welcome back, Clockkeeper.", "good", "check")
				_refresh_all()
				settings_changed.emit("import")
				return true
			Overlay.toast("That save code could not be read. Nothing was changed.", "error")
			Audio.play("error", -6.0)
			return false,
	})


func _on_hard_reset() -> void:
	Overlay.confirm({
		"title": "Erase everything?",
		"kicker": "Irreversible",
		"icon": "warning",
		"accent": UIStyle.VERMILION,
		"confirm_text": "Continue",
		"cancel_text": "Keep my Orrery",
		"body": "This will erase [b]every[/b] engine, tree rank, Observation, Achievement, Attunement, Doctrine, Aeon and Ascension Level. Your settings are kept.\n\nThere is no undo. Consider exporting a save code first.",
		"on_confirm": func() -> void:
			Overlay.confirm({
				"title": "Truly begin again?",
				"kicker": "Final confirmation",
				"icon": "warning",
				"accent": UIStyle.VERMILION,
				"confirm_text": "Reset everything",
				"cancel_text": "Cancel",
				"body": "The Great Orrery will fall silent and pristine, as on the first dawn. This cannot be undone.",
				"on_confirm": func() -> void:
					Game.reset_all()
					Audio.play("respec", -3.0, 0.8)
					Overlay.flash(UIStyle.VERMILION, 0.6, 0.35)
					Overlay.toast("A new dawn. The Orrery is silent once more.", "info", "orrery")
					_refresh_all()
					settings_changed.emit("reset"),
			}),
	})


# ---------------------------------------------------------------------------
#  Refresh
# ---------------------------------------------------------------------------

func _refresh_segments() -> void:
	var notation: String = str(Game.settings.get("notation", "named"))
	for i in range(notation_buttons.size()):
		var active: bool = NOTATIONS[i] == notation
		var b: Button = notation_buttons[i]
		UIStyle.refresh_button_style(b, "primary_soft" if active else "ghost", "sm")
		UIStyle.set_button_text_size(b, 13)
	var sc: float = float(Game.settings.get("text_scale", 1.0))
	for i in range(scale_buttons.size()):
		var active2: bool = absf(TEXT_SCALES[i] - sc) < 0.001
		var b2: Button = scale_buttons[i]
		UIStyle.refresh_button_style(b2, "primary_soft" if active2 else "ghost", "sm")
		UIStyle.set_button_text_size(b2, 13)


func _refresh_toggles() -> void:
	for key in toggle_buttons.keys():
		var b: Button = toggle_buttons[key]
		var on: bool = bool(Game.settings.get(key, false))
		var txt: String = str(b.get_meta("on_label")) if on else str(b.get_meta("off_label"))
		UIStyle.refresh_button_style(b, "teal_solid" if on else "ghost", "sm")
		UIStyle.set_button_text_size(b, 12)
		b.text = txt
	# Screen shake is meaningless when reduced motion is on.
	if toggle_buttons.has("screen_shake"):
		var rm: bool = bool(Game.settings.get("reduced_motion", false))
		var sb: Button = toggle_buttons["screen_shake"]
		sb.disabled = rm
		sb.modulate.a = 0.45 if rm else 1.0
		sb.tooltip_text = "Disabled while Reduced motion is on." if rm else "A short rumble on critical winds, Ascension and Continuum rewinds."
	text_scale_hint.text = "Text scale affects reading text on every screen. If something no longer fits, return to 100%."
	if shake_row != null:
		shake_row.modulate.a = 0.55 if bool(Game.settings.get("reduced_motion", false)) else 1.0


func _refresh_sliders() -> void:
	for key in slider_rows.keys():
		var sl: HSlider = slider_rows[key]["slider"]
		var val: float = clampf(float(Game.settings.get(key, 0.0)), 0.0, 1.0)
		if absf(sl.value - val) > 0.001:
			sl.value = val
		_update_slider_label(key)


func _refresh_save_info() -> void:
	if save_info_label == null:
		return
	var n: String = str(Game.settings.get("notation", "named"))
	save_info_label.text = "Play time %s  ·  Total Aether %s  ·  %d / %d deeds" % [Num.time(Game.play_time), Num.fmt(Game.total_aether, n), Game.achievements.size(), Data.achievements.size()]
	var info: Label = find_child("SaveInfo", true, false) as Label
	if info != null:
		info.text = "Total Aether earned: %s   ·   Insight in hand: %s   ·   Ascension Level: %d" % [Num.fmt(Game.total_aether, n), Num.fmt(Game.insight, n), Game.ascension_level]
	var info2: Label = find_child("SaveInfo2", true, false) as Label
	if info2 != null:
		var last: String = "not yet"
		var ls: float = float(Game.meta.get("last_saved", 0.0))
		if ls > 0.0:
			var ago: float = maxf(0.0, Time.get_unix_time_from_system() - ls)
			last = "%s ago" % Num.time(ago) if ago >= 1.0 else "just now"
		info2.text = "Last saved: %s   ·   Autosave: %s" % [last, ("every 10 seconds" if bool(Game.settings.get("autosave", true)) else "off")]


func _refresh_all() -> void:
	if not _built:
		return
	_refresh_segments()
	_refresh_toggles()
	_refresh_sliders()
	_refresh_save_info()


func on_show() -> void:
	_refresh_all()


func on_settings_changed() -> void:
	_refresh_all()
