class_name AscendView
extends Control
## The Atelier — Ascension, Attunements, Doctrines and the Continuum Loom.

const TAB_NAMES: Array[String] = ["Ascension", "Attunements", "Doctrines", "Continuum"]
const TAB_ICONS: Array[String] = ["infinity", "star", "shield", "hourglass"]
const WEIGHT_COLORS: Array[Color] = [UIStyle.TEAL, UIStyle.GOLD, UIStyle.EMBER, UIStyle.VERMILION]

var tab_index: int = 0
var tabs: Array = []
var tab_buttons: Array = []
var tab_bar: HBoxContainer
var chip_level: Label
var chip_stardust: Label
var chip_aeons: Label
var _built: bool = false
var _accum: float = 0.0
var _time: float = 0.0

# --- Ascension tab
var hero_tex: TextureRect
var hero_pulse_frame: PanelContainer
var hero_caption: Label
var hero_sub: Label
var asc_need_label: Label
var asc_progress: ProgressBar
var asc_progress_label: Label
var asc_level_label: Label
var asc_level_arrow: Label
var asc_bonus_label: Label
var asc_bonus_arrow: Label
var asc_req_next_label: Label
var asc_stardust_label: Label
var asc_formula_label: Label
var asc_budget_label: Label
var asc_btn: Button
var asc_btn_hint: Label

# --- Attunements tab
var att_cards: Array = []
var att_refund_btn: Button
var att_header_label: Label
var att_spent_label: Label

# --- Doctrines tab
var doc_cards: Array = []
var doc_weight_label: Label
var doc_weight_bar: ProgressBar
var doc_bonus_label: Label
var doc_ascetic_label: Label
var doc_budget_label: Label

# --- Continuum tab
var cont_locked: VBoxContainer
var cont_content: VBoxContainer
var cont_lock_bar: ProgressBar
var cont_lock_label: Label
var cont_level_label: Label
var cont_gain_label: Label
var cont_rewind_btn: Button
var cont_rewind_hint: Label
var cont_aeon_total: Label
var cont_aeon_chips: Label
var aeon_cards: Array = []
var cont_aeon_ranks_total: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	Game.state_changed.connect(func() -> void: _refresh())
	Game.prestiged.connect(func(_kind: String) -> void: _refresh())
	_switch_tab(0)
	_refresh()


func _process(delta: float) -> void:
	_time += delta
	if not is_visible_in_tree():
		return
	_accum += delta
	if _accum >= 0.15:
		_accum = 0.0
		_refresh()
	# Living hero art
	if hero_tex != null:
		var ready: bool = Game.can_ascend()
		var p: float = 0.5 + 0.5 * sin(_time * 2.4)
		if bool(Game.settings.get("reduced_motion", false)):
			p = 0.6
		if ready:
			hero_tex.modulate = Color(1.0, 0.97, 0.92, 1.0).lerp(Color(1.16, 1.1, 0.98, 1.0), p)
		else:
			hero_tex.modulate = Color(0.62, 0.68, 0.82, 1.0)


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

	# ---- Sub-tab bar ---------------------------------------------------------
	var bar := UIStyle.panel(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.86), UIStyle.LINE, 10, 12, 8)
	root.add_child(bar)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 6)
	bar.add_child(bh)
	for i in range(TAB_NAMES.size()):
		var tb := Button.new()
		tb.text = TAB_NAMES[i].to_upper()
		tb.focus_mode = Control.FOCUS_NONE
		tb.custom_minimum_size = Vector2(0, 38)
		var idx: int = i
		tb.pressed.connect(func() -> void:
			Audio.play("tab", -5.0)
			_switch_tab(idx)
		)
		bh.add_child(tb)
		tab_buttons.append(tb)
	bh.add_child(UIStyle.spacer(0, 0, true))
	chip_level = _header_chip(bh, "infinity", UIStyle.BRASS_L)
	chip_stardust = _header_chip(bh, "star", UIStyle.VIOLET)
	chip_aeons = _header_chip(bh, "hourglass", UIStyle.TEAL)

	# ---- Tab pages -----------------------------------------------------------
	tabs.append(_build_ascend_tab(root))
	tabs.append(_build_attune_tab(root))
	tabs.append(_build_doctrine_tab(root))
	tabs.append(_build_continuum_tab(root))


func _header_chip(parent: HBoxContainer, icon_name: String, color: Color) -> Label:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(color.r, color.g, color.b, 0.08), Color(color.r, color.g, color.b, 0.32), 1, 20, 12, 4, 14, 5))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 7)
	p.add_child(h)
	h.add_child(UIStyle.icon(icon_name, 15, color))
	var l := UIStyle.mono("0", 14, color.lerp(Color.WHITE, 0.25), 700)
	h.add_child(l)
	return l


func _style_tab(b: Button, active: bool) -> void:
	UIStyle.refresh_button_style(b, "primary_soft" if active else "quiet", "md", TAB_ICONS[tab_buttons.find(b)])
	b.add_theme_font_override("font", UIStyle.font("display", 700 if active else 600, 1))
	var pad_h: float = 18.0
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		var s: StyleBoxFlat = b.get_theme_stylebox(st)
		if s != null:
			s.content_margin_left = pad_h
			s.content_margin_right = pad_h
			s.content_margin_top = 10
			s.content_margin_bottom = 10
	if active:
		b.add_theme_stylebox_override("normal", b.get_theme_stylebox("hover"))


func _switch_tab(idx: int) -> void:
	tab_index = clampi(idx, 0, tabs.size() - 1)
	for i in range(tabs.size()):
		tabs[i].visible = i == tab_index
	for i in range(tab_buttons.size()):
		_style_tab(tab_buttons[i], i == tab_index)
		tab_buttons[i].set_meta("base_size", 13)
		tab_buttons[i].add_theme_font_size_override("font_size", UIStyle.scaled(13))
	_refresh()


# ===========================================================================
#  Tab 0 — Ascension
# ===========================================================================

func _build_ascend_tab(root: VBoxContainer) -> Control:
	var page := HBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 14)
	page.visible = false
	root.add_child(page)

	# ---- Hero: the Meridian Gate -------------------------------------------
	var hero_col := VBoxContainer.new()
	hero_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_col.size_flags_stretch_ratio = 0.92
	hero_col.add_theme_constant_override("separation", 10)
	page.add_child(hero_col)
	hero_pulse_frame = PanelContainer.new()
	hero_pulse_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_pulse_frame.custom_minimum_size = Vector2(0, 300)
	hero_pulse_frame.clip_contents = true
	hero_pulse_frame.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(UIStyle.DEEP.r, UIStyle.DEEP.g, UIStyle.DEEP.b, 0.9), Color(UIStyle.BRASS.r, UIStyle.BRASS.g, UIStyle.BRASS.b, 0.45), 1, 12, 0, 0, 0, 0))
	hero_col.add_child(hero_pulse_frame)
	var holder := Control.new()
	holder.clip_contents = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_pulse_frame.add_child(holder)
	hero_tex = TextureRect.new()
	hero_tex.texture = UIStyle.tex("res://assets/ui/gate.png")
	hero_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hero_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(hero_tex)
	# Gradient-style darkening strip behind the caption.
	var strip := ColorRect.new()
	strip.color = Color(0.03, 0.04, 0.08, 0.72)
	strip.anchor_left = 0.0
	strip.anchor_right = 1.0
	strip.anchor_top = 1.0
	strip.anchor_bottom = 1.0
	strip.offset_top = -84.0
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(strip)
	var cap := VBoxContainer.new()
	cap.anchor_left = 0.0
	cap.anchor_right = 1.0
	cap.anchor_top = 1.0
	cap.anchor_bottom = 1.0
	cap.offset_left = 22.0
	cap.offset_right = -22.0
	cap.offset_top = -78.0
	cap.offset_bottom = -12.0
	cap.alignment = BoxContainer.ALIGNMENT_CENTER
	cap.add_theme_constant_override("separation", 2)
	holder.add_child(cap)
	hero_caption = UIStyle.caps("The Meridian Gate", 17, UIStyle.BRASS_HI, 700, 3)
	hero_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_child(hero_caption)
	hero_sub = UIStyle.label("", 13, UIStyle.MUTED)
	hero_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_child(hero_sub)

	var note := PanelContainer.new()
	note.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(UIStyle.VERMILION.r, UIStyle.VERMILION.g, UIStyle.VERMILION.b, 0.07), Color(UIStyle.VERMILION.r, UIStyle.VERMILION.g, UIStyle.VERMILION.b, 0.32), 1, 8, 14, 10, 14, 10))
	hero_col.add_child(note)
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 4)
	note.add_child(nv)
	nv.add_child(UIStyle.caps("Before you cross", 10, Color("ff9a90"), 700, 2))
	var note_l := UIStyle.label("Ascending resets your cycle: Aether, Engines, Auto-Buy and cycle statistics return to zero. Awakening the gate permanently adds +20% Aether production per Ascension Level, +10% wind power per level, a larger Doctrine budget and more Stardust.", 13, UIStyle.MUTED)
	note_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nv.add_child(note_l)
	var keep_l := UIStyle.label("You keep: Orrery Tree, Insight, Stardust, Attunements, Doctrines, Observations, Achievements, Codex and Loadouts.", 12, UIStyle.TEAL)
	keep_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nv.add_child(keep_l)

	# ---- Right: gate console -----------------------------------------------
	var console := PanelContainer.new()
	console.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	console.size_flags_vertical = Control.SIZE_EXPAND_FILL
	console.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.9), UIStyle.LINE, 1, 10, 22, 18, 22, 18))
	page.add_child(console)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 12)
	console.add_child(cv)
	cv.add_child(UIStyle.caps("The Meridian Gate", 11, UIStyle.BRASS_L, 700, 2))
	var title := UIStyle.label("Ascend beyond the Meridian", 28, UIStyle.BONE, "display", 700)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(title)
	var intro := UIStyle.label("Trade everything this cycle has built for Stardust — the substance of permanent power. Each Ascension turns the Orrery a little further and makes the next cycle faster, richer and stranger.", 14, UIStyle.MUTED)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(intro)

	# Progress card
	var prog_card := UIStyle.panel(Color(0.04, 0.06, 0.11, 0.72), Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.75), 8, 14, 12)
	cv.add_child(prog_card)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 7)
	prog_card.add_child(pv)
	var ph := HBoxContainer.new()
	pv.add_child(ph)
	ph.add_child(UIStyle.caps("Cycle Aether", 10, UIStyle.MUTED, 700, 1))
	ph.add_child(UIStyle.spacer(0, 0, true))
	asc_need_label = UIStyle.mono("0 / 1.0M", 14, UIStyle.BRASS_L, 700)
	ph.add_child(asc_need_label)
	asc_progress = UIStyle.bar(0.0, UIStyle.BRASS, 8)
	pv.add_child(asc_progress)
	asc_progress_label = UIStyle.label("", 12, UIStyle.DIM)
	asc_progress_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(asc_progress_label)

	# Level and bonuses
	var stats_card := UIStyle.panel(Color(0.04, 0.06, 0.11, 0.72), Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.75), 8, 14, 12)
	cv.add_child(stats_card)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	stats_card.add_child(sv)
	var r1 := _stat_line(sv, "loop", "Ascension Level", UIStyle.BRASS_L)
	asc_level_label = r1["left"]
	asc_level_arrow = r1["right"]
	var r2 := _stat_line(sv, "gauge", "Aether production bonus", UIStyle.TEAL)
	asc_bonus_label = r2["left"]
	asc_bonus_arrow = r2["right"]
	var r3 := _stat_line(sv, "shield", "Doctrine weight budget", UIStyle.VIOLET)
	asc_budget_label = r3["left"]
	var r4 := _stat_line(sv, "flag", "Next Ascension requirement", UIStyle.MUTED)
	asc_req_next_label = r4["left"]

	# Stardust reward card
	var reward_card := PanelContainer.new()
	reward_card.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(UIStyle.VIOLET.r, UIStyle.VIOLET.g, UIStyle.VIOLET.b, 0.08), Color(UIStyle.VIOLET.r, UIStyle.VIOLET.g, UIStyle.VIOLET.b, 0.42), 1, 8, 14, 12, 14, 12))
	cv.add_child(reward_card)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	reward_card.add_child(rv)
	var rh := HBoxContainer.new()
	rv.add_child(rh)
	rh.add_child(UIStyle.caps("Stardust awaiting you", 10, UIStyle.VIOLET, 700, 1))
	rh.add_child(UIStyle.spacer(0, 0, true))
	asc_stardust_label = UIStyle.mono("+0", 26, Color("d6cbff"), 700)
	rh.add_child(asc_stardust_label)
	asc_formula_label = UIStyle.label("", 12, UIStyle.DIM)
	asc_formula_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(asc_formula_label)

	cv.add_child(UIStyle.spacer(0, 0, true))

	asc_btn = UIStyle.button("Ascend", "primary", "lg")
	asc_btn.pressed.connect(_on_ascend_pressed)
	cv.add_child(asc_btn)
	asc_btn_hint = UIStyle.label("", 12, UIStyle.DIM)
	asc_btn_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(asc_btn_hint)
	return page


func _stat_line(parent: VBoxContainer, icon_name: String, title: String, color: Color) -> Dictionary:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	parent.add_child(h)
	h.add_child(UIStyle.icon(icon_name, 16, color))
	var t := UIStyle.label(title, 13, UIStyle.MUTED)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	var left := UIStyle.mono("", 13, UIStyle.BONE, 600)
	h.add_child(left)
	var right := UIStyle.mono("", 14, color.lerp(Color.WHITE, 0.25), 700)
	h.add_child(right)
	return {"left": left, "right": right}


func _refresh_ascend() -> void:
	var notation: String = str(Game.settings.get("notation", "named"))
	var lvl: int = Game.ascension_level
	var req: float = Game.ascend_req()
	var can: bool = Game.can_ascend()
	var cyc: float = Game.cycle_aether
	asc_need_label.text = "%s / %s" % [Num.fmt(cyc, notation), Num.fmt(req, notation)]
	asc_progress.value = clampf(cyc / maxf(req, 1.0), 0.0, 1.0)
	UIStyle.set_bar_color(asc_progress, UIStyle.GOLD if can else UIStyle.BRASS)
	if can:
		asc_progress_label.text = "The gate is open. The Meridian waits for your hand."
		asc_progress_label.add_theme_color_override("font_color", UIStyle.GOLD)
	else:
		asc_progress_label.text = "Earn %s more Aether this cycle to open the gate." % Num.fmt(req - cyc, notation)
		asc_progress_label.add_theme_color_override("font_color", UIStyle.DIM)
	asc_level_label.text = "Level %d" % lvl
	asc_level_arrow.text = "→  Level %d" % (lvl + 1)
	asc_bonus_label.text = "+%d%%" % int(round(0.20 * float(lvl) * 100.0))
	asc_bonus_arrow.text = "→  +%d%%" % int(round(0.20 * float(lvl + 1) * 100.0))
	asc_budget_label.text = "%d  →  %d weight" % [Game.doctrine_budget(), Game.doctrine_budget() + 2]
	var next_req: float = Game.ASCEND_BASE * pow(Game.ASCEND_GROWTH, float(lvl + 1)) * maxf(0.1, 1.0 - Game.stat("ascend_req_down")) / (1.0 + 0.06 * float(Game.loom_ranks_total()))
	asc_req_next_label.text = Num.fmt(next_req, notation)
	var gain: float = Game.stardust_gain()
	asc_stardust_label.text = "+%s" % Num.fmt(gain, notation)
	var base: float = 10.0 * pow(maxf(cyc, 0.0) / Game.ASCEND_BASE, 0.5)
	asc_formula_label.text = "10 × √(cycle Aether / 1M) = %s base   ·   × %s level bonus   ·   × %s Stardust bonuses   ·   × %s Doctrine weight" % [
		Num.fmt(base, notation), UIStyle.pct_value(1.0 + 0.10 * float(lvl)), UIStyle.pct_value(1.0 + Game.stat("stardust_add")), UIStyle.pct_value(1.0 + 0.12 * float(Game.doc_weight)),
	]
	if can:
		asc_btn.disabled = false
		asc_btn.text = "Ascend  ·  +%s Stardust" % Num.fmt(gain, notation)
		asc_btn_hint.text = "You will be asked to confirm. Nothing is lost that the Orrery cannot rebuild."
		asc_btn_hint.add_theme_color_override("font_color", UIStyle.DIM)
		hero_caption.text = "THE GATE IS OPEN"
		hero_caption.add_theme_color_override("font_color", UIStyle.BRASS_HI)
		hero_sub.text = "Cross the Meridian and claim +%s Stardust." % Num.fmt(gain, notation)
		hero_pulse_frame.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(UIStyle.DEEP.r, UIStyle.DEEP.g, UIStyle.DEEP.b, 0.9), Color(UIStyle.BRASS_L.r, UIStyle.BRASS_L.g, UIStyle.BRASS_L.b, 0.85), 2, 12, 0, 0, 0, 0))
	else:
		asc_btn.disabled = true
		asc_btn.text = "Ascend  ·  Need %s Aether" % Num.fmt(req, notation)
		asc_btn_hint.text = "At %s Aether/s this cycle will take about %s." % [Num.fmt(Game.aps(), notation), Num.time((req - cyc) / maxf(Game.aps(), 0.0001))]
		asc_btn_hint.add_theme_color_override("font_color", UIStyle.DIM)
		hero_caption.text = "THE GATE IS SEALED"
		hero_caption.add_theme_color_override("font_color", Color("c9bfae"))
		hero_sub.text = "Gather %s Aether this cycle to open it." % Num.fmt(req, notation)
		hero_pulse_frame.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(UIStyle.DEEP.r, UIStyle.DEEP.g, UIStyle.DEEP.b, 0.9), Color(UIStyle.BRASS.r, UIStyle.BRASS.g, UIStyle.BRASS.b, 0.4), 1, 12, 0, 0, 0, 0))


func _on_ascend_pressed() -> void:
	if not Game.can_ascend():
		Audio.play("error", -8.0)
		return
	var notation: String = str(Game.settings.get("notation", "named"))
	var gain: float = Game.stardust_gain()
	var lvl: int = Game.ascension_level
	Overlay.confirm({
		"title": "Cross the Meridian?",
		"kicker": "Irreversible — this cycle ends",
		"icon": "infinity",
		"accent": UIStyle.VERMILION,
		"confirm_text": "Ascend now",
		"cancel_text": "Not yet",
		"body": "The gate opens onto Ascension Level [b]%d[/b].\n\n[color=#a58bff][b]+%s Stardust[/b][/color] will be yours.\n\n[color=#ffb3ab]Reset:[/color] Aether, Engines, Auto-Buy and cycle statistics.\n[color=#5fd6c8]Kept:[/color] Orrery Tree, Insight, Stardust, Attunements, Doctrines, Observations, Achievements and Loadouts.\n\nYour permanent bonuses become [color=#d9a24b]+%d%% Aether production[/color] and [color=#d9a24b]+%d%% wind power[/color]." % [lvl + 1, Num.fmt(gain, notation), int(round(0.20 * float(lvl + 1) * 100.0)), int(round(0.10 * float(lvl + 1) * 100.0))],
		"on_confirm": func() -> void:
			var g: float = Game.stardust_gain()
			if Game.ascend():
				Audio.play("ascend", 0.0)
				Overlay.flash(UIStyle.BRASS_HI, 0.9, 0.6)
				Overlay.shake(7.0)
				Overlay.toast("The Meridian is crossed. +%s Stardust." % Num.fmt(g, notation), "achievement", "infinity")
				_refresh(),
	})


# ===========================================================================
#  Tab 1 — Attunements
# ===========================================================================

func _build_attune_tab(root: VBoxContainer) -> Control:
	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)
	page.visible = false
	root.add_child(page)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	page.add_child(head)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 2)
	head.add_child(hv)
	hv.add_child(UIStyle.caps("Attunements", 14, Color("d6cbff"), 700, 2))
	att_header_label = UIStyle.label("Spend Stardust on permanent Attunements. They survive every Ascension and every Rewind.", 13, UIStyle.MUTED)
	hv.add_child(att_header_label)
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(right)
	att_spent_label = UIStyle.mono("0 Stardust invested", 12, UIStyle.DIM)
	att_spent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(att_spent_label)
	att_refund_btn = UIStyle.button("Refund all Attunements", "ghost", "sm", "reset")
	att_refund_btn.pressed.connect(_confirm_refund_attunements)
	right.add_child(att_refund_btn)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(grid)
	for a in Data.attunements:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var st := UIStyle.sb_full(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.88), Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.8), 1, 10, 14, 12, 14, 12)
		card.add_theme_stylebox_override("panel", st)
		grid.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 7)
		card.add_child(v)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		v.add_child(top)
		var frame := UIStyle.icon_frame(str(a.get("icon", "star")), UIStyle.VIOLET, 42, 24)
		top.add_child(frame)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 0)
		top.add_child(tv)
		tv.add_child(UIStyle.label(str(a.get("name", "")), 16, UIStyle.BONE, "body", 600))
		var rank_l := UIStyle.mono("", 11, Color("cfc2ff"), 600)
		tv.add_child(rank_l)
		var desc_l := UIStyle.label(str(a.get("desc", "")), 13, UIStyle.MUTED)
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(desc_l)
		var bar := UIStyle.bar(0.0, UIStyle.VIOLET, 4)
		v.add_child(bar)
		var bottom := HBoxContainer.new()
		bottom.add_theme_constant_override("separation", 6)
		v.add_child(bottom)
		var ci := UIStyle.icon("star", 15, UIStyle.BRASS_L)
		bottom.add_child(ci)
		var cost_l := UIStyle.mono("", 14, UIStyle.BRASS_L, 700)
		cost_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bottom.add_child(cost_l)
		var btn := UIStyle.button("Attune", "primary_soft", "sm")
		var aid: String = str(a.get("id", ""))
		btn.pressed.connect(func() -> void: _buy_attunement(aid))
		bottom.add_child(btn)
		var lore_tip: String = str(a.get("lore", ""))
		card.tooltip_text = lore_tip
		att_cards.append({"id": aid, "data": a, "card": card, "style": st, "rank": rank_l, "desc": desc_l, "bar": bar, "cost": cost_l, "cost_icon": ci, "btn": btn, "frame": frame})
	return page


func _buy_attunement(aid: String) -> void:
	if Game.buy_attunement(aid):
		Audio.play("buy_big", -4.0)
		_refresh()
	else:
		Audio.play("error", -8.0, 1.0, 0.15)


func _confirm_refund_attunements() -> void:
	var refund: float = Game.attune_spent
	if refund <= 0.0:
		return
	var notation: String = str(Game.settings.get("notation", "named"))
	Overlay.confirm({
		"title": "Refund all Attunements?",
		"kicker": "Full refund",
		"icon": "reset",
		"accent": UIStyle.VIOLET,
		"confirm_variant": "danger",
		"confirm_text": "Refund everything",
		"body": "Every Attunement rank is removed and [color=#d9a24b][b]%s Stardust[/b][/color] is returned to you. You can spend it again however you like." % Num.fmt(refund, notation),
		"on_confirm": func() -> void:
			var got: float = Game.refund_attunements()
			if got > 0.0:
				Audio.play("refund", -3.0)
				Overlay.toast("+%s Stardust refunded" % Num.fmt(got, notation), "violet", "star")
				_refresh(),
	})


func _refresh_attunements() -> void:
	var notation: String = str(Game.settings.get("notation", "named"))
	att_spent_label.text = "%s Stardust invested" % Num.fmt(Game.attune_spent, notation)
	att_refund_btn.disabled = Game.attune_spent <= 0.0
	att_refund_btn.text = "Refund all  +%s" % Num.fmt(Game.attune_spent, notation)
	for c in att_cards:
		var a: Dictionary = c["data"]
		var aid: String = c["id"]
		var rank: int = Game.attunement_rank(aid)
		var mx: int = int(a.get("max_rank", 1))
		var infinite: bool = mx == -1
		var maxed: bool = mx != -1 and rank >= mx
		var st: StyleBoxFlat = c["style"]
		var active: bool = rank > 0
		st.border_color = Color(UIStyle.VIOLET.r, UIStyle.VIOLET.g, UIStyle.VIOLET.b, 0.55) if active else Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.8)
		st.bg_color = Color(0.13, 0.11, 0.22, 0.9) if active else Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.88)
		if maxed:
			st.border_color = Color(UIStyle.GOLD.r, UIStyle.GOLD.g, UIStyle.GOLD.b, 0.6)
		c["rank"].text = ("INFINITE  ·  RANK %d" % rank) if infinite else ("RANK %d / %d" % [rank, mx] + ("  ·  MAX" if maxed else ""))
		var frame_sb: StyleBoxFlat = c["frame"].get_theme_stylebox("panel")
		frame_sb.bg_color = Color(UIStyle.VIOLET.r, UIStyle.VIOLET.g, UIStyle.VIOLET.b, 0.18 if active else 0.07)
		frame_sb.border_color = Color(UIStyle.VIOLET.r, UIStyle.VIOLET.g, UIStyle.VIOLET.b, 0.6 if active else 0.28)
		var bar: ProgressBar = c["bar"]
		bar.visible = not infinite
		if not infinite:
			bar.value = float(rank) / float(maxi(mx, 1))
		var cost: float = Game.attunement_cost(aid)
		var can: bool = not maxed and Game.stardust + 0.0001 >= cost
		if maxed:
			c["cost"].text = "Complete"
			c["cost"].add_theme_color_override("font_color", UIStyle.GOLD)
			c["btn"].text = "Maxed"
			c["btn"].disabled = true
			UIStyle.refresh_button_style(c["btn"], "ghost", "sm")
			c["btn"].text = "Maxed"
		else:
			c["cost"].text = Num.fmt(cost, notation)
			c["cost"].add_theme_color_override("font_color", UIStyle.BRASS_L if can else UIStyle.MUTED)
			var want_variant: String = "primary_soft" if can else "ghost"
			if c["btn"].get_meta("variant", "") != want_variant:
				UIStyle.refresh_button_style(c["btn"], want_variant, "sm")
			c["btn"].text = "Attune  ·  %s" % Num.fmt(cost, notation)
			c["btn"].disabled = not can


# ===========================================================================
#  Tab 2 — Doctrines
# ===========================================================================

func _build_doctrine_tab(root: VBoxContainer) -> Control:
	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)
	page.visible = false
	root.add_child(page)
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.88), UIStyle.LINE, 1, 10, 16, 10, 16, 10))
	page.add_child(top)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 12)
	top.add_child(th)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 2)
	th.add_child(tv)
	tv.add_child(UIStyle.caps("Doctrines", 14, UIStyle.BRASS_L, 700, 2))
	var dl := UIStyle.label("Wear optional burdens. Every point of active Doctrine weight grants +12% Stardust when you next Ascend.", 13, UIStyle.MUTED)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(dl)
	var meter := VBoxContainer.new()
	meter.custom_minimum_size = Vector2(300, 0)
	meter.add_theme_constant_override("separation", 4)
	th.add_child(meter)
	var mh := HBoxContainer.new()
	meter.add_child(mh)
	mh.add_child(UIStyle.caps("Weight", 10, UIStyle.MUTED, 700, 1))
	mh.add_child(UIStyle.spacer(0, 0, true))
	doc_weight_label = UIStyle.mono("0 / 4", 14, UIStyle.BRASS_L, 700)
	mh.add_child(doc_weight_label)
	doc_weight_bar = UIStyle.bar(0.0, UIStyle.BRASS_L, 7)
	meter.add_child(doc_weight_bar)
	var mh2 := HBoxContainer.new()
	meter.add_child(mh2)
	doc_bonus_label = UIStyle.mono("", 12, UIStyle.VIOLET, 600)
	doc_bonus_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mh2.add_child(doc_bonus_label)
	doc_budget_label = UIStyle.label("", 11, UIStyle.DIM)
	mh2.add_child(doc_budget_label)

	doc_ascetic_label = UIStyle.label("", 12, UIStyle.VERMILION)
	doc_ascetic_label.visible = false
	page.add_child(doc_ascetic_label)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(grid)
	for d in Data.doctrines:
		var did: String = str(d.get("id", ""))
		var weight: int = int(d.get("weight", 1))
		var wcol: Color = WEIGHT_COLORS[clampi(weight - 1, 0, 3)]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var st := UIStyle.sb_full(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.86), Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.8), 1, 10, 12, 10, 12, 10)
		card.add_theme_stylebox_override("panel", st)
		grid.add_child(card)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 11)
		card.add_child(h)
		var badge := PanelContainer.new()
		badge.custom_minimum_size = Vector2(46, 46)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var bsb := UIStyle.sb_full(Color(wcol.r, wcol.g, wcol.b, 0.10), Color(wcol.r, wcol.g, wcol.b, 0.5), 1, 8, 0, 0, 0, 0)
		badge.add_theme_stylebox_override("panel", bsb)
		var bv := VBoxContainer.new()
		bv.alignment = BoxContainer.ALIGNMENT_CENTER
		bv.add_theme_constant_override("separation", -3)
		badge.add_child(bv)
		var wl := UIStyle.mono(str(weight), 19, wcol.lerp(Color.WHITE, 0.2), 700)
		wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bv.add_child(wl)
		var wc := UIStyle.caps("wt", 8, wcol, 700, 1)
		wc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bv.add_child(wc)
		h.add_child(badge)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 1)
		h.add_child(v)
		v.add_child(UIStyle.label(str(d.get("name", "")), 15, UIStyle.BONE, "body", 600))
		var desc := UIStyle.label(str(d.get("desc", "")), 12, UIStyle.MUTED)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(desc)
		var flav := UIStyle.label("“%s”" % str(d.get("flavor", "")), 11, UIStyle.DIM)
		flav.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		flav.clip_text = true
		v.add_child(flav)
		var btn := UIStyle.button("Wear", "ghost", "sm")
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.custom_minimum_size = Vector2(88, 34)
		btn.pressed.connect(func() -> void: _toggle_doctrine(did))
		h.add_child(btn)
		doc_cards.append({"id": did, "data": d, "weight": weight, "wcol": wcol, "card": card, "style": st, "badge_style": bsb, "btn": btn})
	return page


func _toggle_doctrine(did: String) -> void:
	if Game.toggle_doctrine(did):
		Audio.play("toggle", -4.0)
		_refresh()
	else:
		Audio.play("error", -8.0, 1.0, 0.15)
		Overlay.toast("Not enough Doctrine weight budget for that burden.", "warn")


func _refresh_doctrines() -> void:
	var budget: int = Game.doctrine_budget()
	var weight: int = Game.doc_weight
	doc_weight_label.text = "%d / %d" % [weight, budget]
	doc_weight_label.add_theme_color_override("font_color", UIStyle.GOLD if weight >= budget else UIStyle.BRASS_L)
	doc_weight_bar.value = clampf(float(weight) / float(maxi(budget, 1)), 0.0, 1.0)
	UIStyle.set_bar_color(doc_weight_bar, UIStyle.GOLD if weight >= budget else UIStyle.BRASS_L)
	doc_bonus_label.text = "+%d%% Stardust from Doctrines" % (weight * 12)
	doc_budget_label.text = "Budget 4 + 2 per Ascension Level"
	var ascetic: bool = Game.doctrine_is_active("doc_ascetic")
	doc_ascetic_label.visible = ascetic
	doc_ascetic_label.text = "Ascetic's Vow is active: Auto-Buy and Auto-Wind are disabled until you remove it."
	for c in doc_cards:
		var active: bool = Game.doctrine_is_active(c["id"])
		var can: bool = Game.can_toggle_doctrine(c["id"])
		var wcol: Color = c["wcol"]
		var st: StyleBoxFlat = c["style"]
		if active:
			st.border_color = Color(wcol.r, wcol.g, wcol.b, 0.85)
			st.bg_color = Color(wcol.r * 0.10 + 0.07, wcol.g * 0.10 + 0.07, wcol.b * 0.10 + 0.09, 0.92)
		else:
			st.border_color = Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.8)
			st.bg_color = Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.86)
		var bsb: StyleBoxFlat = c["badge_style"]
		bsb.bg_color = Color(wcol.r, wcol.g, wcol.b, 0.28 if active else 0.10)
		bsb.border_color = Color(wcol.r, wcol.g, wcol.b, 0.9 if active else 0.5)
		var b: Button = c["btn"]
		var want_variant: String = "teal" if active else ("ghost" if can else "ghost")
		if b.get_meta("variant", "") != want_variant:
			UIStyle.refresh_button_style(b, want_variant, "sm")
		b.text = "Active ●" if active else ("Wear" if can else "No room")
		b.disabled = not active and not can


# ===========================================================================
#  Tab 3 — Continuum Loom
# ===========================================================================

func _build_continuum_tab(root: VBoxContainer) -> Control:
	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)
	page.visible = false
	root.add_child(page)

	# Locked state
	cont_locked = VBoxContainer.new()
	cont_locked.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cont_locked.alignment = BoxContainer.ALIGNMENT_CENTER
	cont_locked.add_theme_constant_override("separation", 12)
	page.add_child(cont_locked)
	var lock_panel := UIStyle.panel(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.9), Color(UIStyle.TEAL.r, UIStyle.TEAL.g, UIStyle.TEAL.b, 0.3), 12, 32, 30)
	lock_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lock_panel.custom_minimum_size = Vector2(680, 0)
	cont_locked.add_child(lock_panel)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	lock_panel.add_child(lv)
	var lic := UIStyle.icon("hourglass", 58, UIStyle.TEAL)
	lic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lv.add_child(lic)
	var lt := UIStyle.label("The Continuum Loom is sealed", 26, UIStyle.BONE, "display", 700)
	lt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(lt)
	var lb := UIStyle.label("When you have crossed the Meridian three times, the Loom awakens. You will be able to rewind every Ascension you have ever made, trading Stardust and Ascension Levels for Aeons — permanent threads that rewrite the rules of every future run.", 14, UIStyle.MUTED)
	lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(lb)
	cont_lock_bar = UIStyle.bar(0.0, UIStyle.TEAL, 7)
	lv.add_child(cont_lock_bar)
	cont_lock_label = UIStyle.mono("Best Ascension Level: 0 / 3", 13, UIStyle.TEAL, 600)
	cont_lock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(cont_lock_label)
	var preview := UIStyle.label("Aeons you can earn there: Dawn Chorus · Recursive Engine · Second Sight · Gilded Fate · Folded Hours · Quickening", 12, UIStyle.DIM)
	preview.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lv.add_child(preview)

	# Unlocked content
	cont_content = VBoxContainer.new()
	cont_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cont_content.add_theme_constant_override("separation", 10)
	page.add_child(cont_content)

	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.9), Color(UIStyle.TEAL.r, UIStyle.TEAL.g, UIStyle.TEAL.b, 0.35), 1, 10, 16, 12, 16, 12))
	cont_content.add_child(top)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 16)
	top.add_child(th)
	var th_l := HBoxContainer.new()
	th_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th_l.add_theme_constant_override("separation", 14)
	th.add_child(th_l)
	th_l.add_child(UIStyle.icon("hourglass", 44, UIStyle.TEAL))
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 1)
	th_l.add_child(tv)
	tv.add_child(UIStyle.caps("The Continuum Loom", 14, UIStyle.TEAL, 700, 2))
	var tl := UIStyle.label("Rewind the whole cycle of Ascensions. Your Ascension Level, Stardust, Attunements and Doctrines return to zero; in exchange you weave Aeons that persist forever.", 13, UIStyle.MUTED)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(tl)
	var gain_row := HBoxContainer.new()
	gain_row.add_theme_constant_override("separation", 6)
	tv.add_child(gain_row)
	cont_gain_label = UIStyle.mono("", 14, UIStyle.TEAL, 700)
	gain_row.add_child(cont_gain_label)
	gain_row.add_child(UIStyle.spacer(0, 0, true))
	cont_rewind_hint = UIStyle.label("", 12, UIStyle.DIM)
	gain_row.add_child(cont_rewind_hint)
	var rw := VBoxContainer.new()
	rw.alignment = BoxContainer.ALIGNMENT_CENTER
	rw.add_theme_constant_override("separation", 4)
	th.add_child(rw)
	cont_rewind_btn = UIStyle.button("Rewind Continuum", "danger", "md", "hourglass")
	cont_rewind_btn.pressed.connect(_on_rewind_pressed)
	rw.add_child(cont_rewind_btn)
	var aeon_row := HBoxContainer.new()
	aeon_row.add_theme_constant_override("separation", 8)
	th.add_child(aeon_row)
	aeon_row.add_child(UIStyle.icon("infinity", 20, UIStyle.TEAL))
	cont_aeon_total = UIStyle.mono("0 Aeons", 18, UIStyle.TEAL, 700)
	aeon_row.add_child(cont_aeon_total)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cont_content.add_child(grid)
	for a in Data.aeons:
		var aid: String = str(a.get("id", ""))
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var st := UIStyle.sb_full(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.88), Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.8), 1, 10, 13, 10, 13, 10)
		card.add_theme_stylebox_override("panel", st)
		grid.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 5)
		card.add_child(v)
		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 9)
		v.add_child(top_r)
		var frame := UIStyle.icon_frame(str(a.get("icon", "star")), UIStyle.TEAL, 38, 22)
		top_r.add_child(frame)
		var tv2 := VBoxContainer.new()
		tv2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv2.add_theme_constant_override("separation", 0)
		top_r.add_child(tv2)
		tv2.add_child(UIStyle.label(str(a.get("name", "")), 15, UIStyle.BONE, "body", 600))
		var rank_l := UIStyle.mono("", 10, UIStyle.TEAL, 600)
		tv2.add_child(rank_l)
		var desc_l := UIStyle.label(str(a.get("desc", "")), 12, UIStyle.MUTED)
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(desc_l)
		var lore_l := UIStyle.label("“%s”" % str(a.get("lore", "")), 11, UIStyle.DIM)
		lore_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lore_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		lore_l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		v.add_child(lore_l)
		var bar := UIStyle.bar(0.0, UIStyle.TEAL, 3)
		v.add_child(bar)
		var bottom := HBoxContainer.new()
		bottom.add_theme_constant_override("separation", 5)
		v.add_child(bottom)
		bottom.add_child(UIStyle.icon("infinity", 14, UIStyle.TEAL))
		var cost_l := UIStyle.mono("", 13, UIStyle.TEAL, 700)
		cost_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bottom.add_child(cost_l)
		var btn := UIStyle.button("Weave", "teal", "xs")
		btn.pressed.connect(func() -> void: _buy_aeon(aid))
		bottom.add_child(btn)
		card.tooltip_text = str(a.get("lore", ""))
		aeon_cards.append({"id": aid, "data": a, "card": card, "style": st, "rank": rank_l, "bar": bar, "cost": cost_l, "btn": btn, "frame": frame})
	return page


func _buy_aeon(aid: String) -> void:
	if Game.buy_aeon(aid):
		Audio.play("buy_big", -3.0, 0.92)
		_refresh()
	else:
		Audio.play("error", -8.0, 1.0, 0.15)


func _on_rewind_pressed() -> void:
	if not Game.continuum_unlocked() or Game.ascension_level < 3:
		Audio.play("error", -8.0)
		return
	var notation: String = str(Game.settings.get("notation", "named"))
	var gain: float = Game.aeons_gain()
	Overlay.confirm({
		"title": "Turn the Wheel Back?",
		"kicker": "Irreversible — the Continuum rewinds",
		"icon": "hourglass",
		"accent": UIStyle.VERMILION,
		"confirm_text": "Rewind and claim Aeons",
		"cancel_text": "Keep this turn",
		"body": "Time folds back to the first dawn.\n\n[color=#5fd6c8][b]+%s Aeons[/b][/color] will be woven into the Loom.\n\n[color=#ffb3ab]Reset:[/color] Ascension Level (to 0), Stardust, Attunements, Doctrines, Aether, Engines and cycle statistics.\n[color=#5fd6c8]Kept:[/color] Aeons and every Loom upgrade, Orrery Tree, Insight, Observations, Achievements, Codex and Loadouts.\n\nYou may climb the Meridian again — faster and richer than before." % Num.fmt(gain, notation),
		"on_confirm": func() -> void:
			var g: float = Game.aeons_gain()
			if Game.rewind():
				Audio.play("rewind", 0.0)
				Overlay.flash(UIStyle.TEAL, 1.1, 0.55)
				Overlay.shake(8.0)
				Overlay.toast("The Continuum rewinds. +%s Aeons." % Num.fmt(g, notation), "achievement", "hourglass")
				_refresh(),
	})


func _refresh_continuum() -> void:
	var notation: String = str(Game.settings.get("notation", "named"))
	var unlocked: bool = Game.continuum_unlocked()
	cont_locked.visible = not unlocked
	cont_content.visible = unlocked
	if not unlocked:
		var best: int = int(Game.stats.get("best_ascension_level", 0.0))
		cont_lock_bar.value = clampf(float(best) / 3.0, 0.0, 1.0)
		cont_lock_label.text = "Best Ascension Level: %d / 3" % best
		return
	var lvl: int = Game.ascension_level
	var gain: float = Game.aeons_gain()
	cont_aeon_total.text = "%s Aeons" % Num.fmt(Game.aeons, notation)
	if lvl >= 3:
		cont_gain_label.text = "Rewinding now grants +%s Aeons  ·  Ascension Level %d → 0" % [Num.fmt(gain, notation), lvl]
		cont_gain_label.add_theme_color_override("font_color", UIStyle.TEAL)
		cont_rewind_btn.disabled = false
		cont_rewind_hint.text = "(%d − 2) × 2 Aeons" % lvl
	else:
		cont_gain_label.text = "Reach Ascension Level 3 to rewind  ·  You are at Level %d" % lvl
		cont_gain_label.add_theme_color_override("font_color", UIStyle.GOLD)
		cont_rewind_btn.disabled = true
		cont_rewind_hint.text = ""
	for c in aeon_cards:
		var a: Dictionary = c["data"]
		var aid: String = c["id"]
		var rank: int = int(Game.aeon_ranks.get(aid, 0))
		var mx: int = int(a.get("max_rank", 1))
		var infinite: bool = mx == -1
		var maxed: bool = mx != -1 and rank >= mx
		var st: StyleBoxFlat = c["style"]
		st.border_color = Color(UIStyle.TEAL.r, UIStyle.TEAL.g, UIStyle.TEAL.b, 0.55) if rank > 0 else Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.8)
		st.bg_color = Color(0.08, 0.16, 0.19, 0.9) if rank > 0 else Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.88)
		if maxed:
			st.border_color = Color(UIStyle.GOLD.r, UIStyle.GOLD.g, UIStyle.GOLD.b, 0.6)
		c["rank"].text = ("INFINITE  ·  RANK %d" % rank) if infinite else ("RANK %d / %d" % [rank, mx] + ("  ·  MAX" if maxed else ""))
		var frame_sb: StyleBoxFlat = c["frame"].get_theme_stylebox("panel")
		frame_sb.bg_color = Color(UIStyle.TEAL.r, UIStyle.TEAL.g, UIStyle.TEAL.b, 0.18 if rank > 0 else 0.07)
		frame_sb.border_color = Color(UIStyle.TEAL.r, UIStyle.TEAL.g, UIStyle.TEAL.b, 0.6 if rank > 0 else 0.28)
		var bar: ProgressBar = c["bar"]
		bar.visible = not infinite
		if not infinite:
			bar.value = float(rank) / float(maxi(mx, 1))
		var cost: float = Game.aeon_cost(aid)
		var can: bool = not maxed and Game.aeons + 0.0001 >= cost
		var btn: Button = c["btn"]
		if maxed:
			c["cost"].text = "Complete"
			c["cost"].add_theme_color_override("font_color", UIStyle.GOLD)
			if btn.get_meta("variant", "") != "ghost":
				UIStyle.refresh_button_style(btn, "ghost", "xs")
			btn.text = "Maxed"
			btn.disabled = true
		else:
			c["cost"].text = Num.fmt(cost, notation)
			c["cost"].add_theme_color_override("font_color", UIStyle.TEAL.lerp(Color.WHITE, 0.2) if can else UIStyle.MUTED)
			var want_variant: String = "teal" if can else "ghost"
			if btn.get_meta("variant", "") != want_variant:
				UIStyle.refresh_button_style(btn, want_variant, "xs")
			btn.text = "Weave  ·  %s" % Num.fmt(cost, notation)
			btn.disabled = not can


# ===========================================================================
#  Header + refresh dispatch
# ===========================================================================

func _refresh() -> void:
	if not _built:
		return
	var notation: String = str(Game.settings.get("notation", "named"))
	chip_level.text = "LV %d" % Game.ascension_level
	chip_stardust.text = "%s" % Num.fmt(Game.stardust, notation)
	chip_aeons.text = "%s" % Num.fmt(Game.aeons, notation)
	# Keep the continuum tab visually discoverable once unlocked.
	_refresh_ascend()
	_refresh_attunements()
	_refresh_doctrines()
	_refresh_continuum()


func show_tab(idx: int) -> void:
	_switch_tab(idx)


func on_show() -> void:
	_refresh()


func on_settings_changed() -> void:
	_refresh()


func _stat_or_zero(name: String) -> float:
	return Game.stat(name)
