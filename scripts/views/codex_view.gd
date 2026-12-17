class_name CodexView
extends Control
## The Codex: lore entries, achievements and a full statistics ledger.

const TAB_NAMES: Array[String] = ["Lore", "Achievements", "Statistics"]
const TAB_ICONS: Array[String] = ["book", "trophy", "ledger"]

var tab_index: int = 0
var tab_buttons: Array = []
var pages: Array = []
var summary_label: Label
var _built: bool = false
var _accum: float = 0.0
var _dirty: bool = true

# --- Lore
var lore_order: Array = []
var lore_buttons: Dictionary = {}
var lore_index: int = 0
var lore_scroll: ScrollContainer
var lore_icon_frame: PanelContainer
var lore_icon: TextureRect
var lore_category: Label
var lore_title: Label
var lore_body: RichTextLabel
var lore_footer: Label
var lore_prev: Button
var lore_next: Button

# --- Achievements
var ach_grid: GridContainer
var ach_cards: Dictionary = {}
var ach_count_label: Label
var ach_bar: ProgressBar
var ach_next_label: Label
var ach_scroll: ScrollContainer

# --- Statistics
var stat_labels: Dictionary = {}
var stat_scroll: ScrollContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	Game.state_changed.connect(func() -> void: _dirty = true)
	Game.achievement_unlocked.connect(func(_id: String) -> void: _dirty = true)
	Game.observation_claimed.connect(func(_id: String) -> void: _dirty = true)
	_switch_tab(0)
	_refresh_all()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_accum += delta
	if _accum >= 0.2:
		_accum = 0.0
		_refresh_stats()
		if _dirty:
			_dirty = false
			_refresh_achievements()
			_refresh_summary()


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
	bh.add_theme_constant_override("separation", 8)
	bar.add_child(bh)
	bh.add_child(UIStyle.icon("book", 20, UIStyle.BRASS_L))
	bh.add_child(UIStyle.caps("Codex & Archive", 15, UIStyle.BONE, 700, 2))
	bh.add_child(UIStyle.spacer(14, 0))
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
	summary_label = UIStyle.mono("", 12, UIStyle.MUTED, 500)
	summary_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bh.add_child(summary_label)

	pages.append(_build_lore_page(root))
	pages.append(_build_achievements_page(root))
	pages.append(_build_statistics_page(root))


func _style_tab(b: Button, idx: int, active: bool) -> void:
	UIStyle.refresh_button_style(b, "primary_soft" if active else "quiet", "md", TAB_ICONS[idx])
	b.add_theme_font_override("font", UIStyle.font("display", 700 if active else 600, 1))
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		var s: StyleBoxFlat = b.get_theme_stylebox(st)
		if s != null:
			s.content_margin_left = 18
			s.content_margin_right = 18
			s.content_margin_top = 10
			s.content_margin_bottom = 10
	if active:
		b.add_theme_stylebox_override("normal", b.get_theme_stylebox("hover"))
	UIStyle.set_button_text_size(b, 13)


func _switch_tab(idx: int) -> void:
	tab_index = clampi(idx, 0, pages.size() - 1)
	for i in range(pages.size()):
		pages[i].visible = i == tab_index
	for i in range(tab_buttons.size()):
		_style_tab(tab_buttons[i], i, i == tab_index)
	_dirty = true
	_refresh_all()


# ===========================================================================
#  Lore
# ===========================================================================

func _build_lore_page(root: VBoxContainer) -> Control:
	var page := HBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 12)
	page.visible = false
	root.add_child(page)

	# Left: grouped entry list.
	var list_panel := UIStyle.panel(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.88), UIStyle.LINE, 10, 8, 8)
	list_panel.custom_minimum_size = Vector2(340, 0)
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(list_panel)
	var list_scroll := ScrollContainer.new()
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UIStyle.style_scroll(list_scroll, UIStyle.BRASS)
	list_panel.add_child(list_scroll)
	var list_v := VBoxContainer.new()
	list_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_v.add_theme_constant_override("separation", 2)
	list_scroll.add_child(list_v)

	var last_cat: String = ""
	for i in range(Data.codex.size()):
		var c: Dictionary = Data.codex[i]
		var cat: String = str(c.get("category", ""))
		if cat != last_cat:
			last_cat = cat
			var ch := HBoxContainer.new()
			ch.add_theme_constant_override("separation", 8)
			if i > 0:
				list_v.add_child(UIStyle.spacer(0, 6))
			list_v.add_child(ch)
			var cl := UIStyle.caps(cat, 10, UIStyle.BRASS_L, 700, 2)
			ch.add_child(cl)
			ch.add_child(UIStyle.hline(UIStyle.LINE_SOFT, 1))
			ch.get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ch.get_child(1).size_flags_vertical = Control.SIZE_SHRINK_CENTER
			list_v.add_child(UIStyle.spacer(0, 2))
		var btn := Button.new()
		btn.text = "  " + str(c.get("title", ""))
		btn.icon = UIStyle.icon_tex(str(c.get("icon", "book")))
		btn.expand_icon = true
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0, 38)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIStyle.style_button(btn, "quiet", "sm")
		btn.add_theme_constant_override("icon_max_width", 18)
		btn.add_theme_constant_override("h_separation", 8)
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			var s: StyleBoxFlat = btn.get_theme_stylebox(st)
			if s != null:
				s.content_margin_left = 10
				s.content_margin_right = 10
				s.content_margin_top = 8
				s.content_margin_bottom = 8
		var ci: int = i
		btn.pressed.connect(func() -> void:
			Audio.play("click", -6.0)
			_select_lore(ci)
		)
		list_v.add_child(btn)
		lore_order.append(i)
		lore_buttons[i] = btn

	# Right: reading pane.
	var read_panel := UIStyle.panel(Color(UIStyle.DEEP.r, UIStyle.DEEP.g, UIStyle.DEEP.b, 0.62), Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.85), 10, 0, 0)
	read_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	read_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(read_panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 0)
	read_panel.add_child(rv)
	lore_scroll = ScrollContainer.new()
	lore_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lore_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UIStyle.style_scroll(lore_scroll, UIStyle.BRASS)
	rv.add_child(lore_scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 34)
	margin.add_theme_constant_override("margin_bottom", 30)
	lore_scroll.add_child(margin)
	var rbody := VBoxContainer.new()
	rbody.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rbody.add_theme_constant_override("separation", 14)
	rbody.custom_minimum_size = Vector2(0, 0)
	margin.add_child(rbody)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	rbody.add_child(head)
	lore_icon_frame = UIStyle.icon_frame("book", UIStyle.BRASS_L, 68, 40)
	head.add_child(lore_icon_frame)
	lore_icon = lore_icon_frame.get_child(0)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 2)
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(hv)
	lore_category = UIStyle.caps("", 11, UIStyle.BRASS_L, 700, 2)
	hv.add_child(lore_category)
	lore_title = UIStyle.label("", 34, UIStyle.BONE, "display", 700)
	lore_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(lore_title)
	var div := TextureRect.new()
	div.texture = UIStyle.tex("res://assets/ui/divider.png")
	div.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	div.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	div.custom_minimum_size = Vector2(0, 14)
	div.modulate = Color(1, 1, 1, 0.75)
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rbody.add_child(div)
	lore_body = UIStyle.rich("", 16, Color("d9d2c2"), "body", 400)
	lore_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lore_body.custom_minimum_size = Vector2(0, 120)
	lore_body.add_theme_constant_override("line_separation", 7)
	lore_body.fit_content = true
	lore_body.scroll_active = false
	lore_body.meta_underlined = false
	rbody.add_child(lore_body)

	# Footer navigation
	var foot_panel := PanelContainer.new()
	foot_panel.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.9), Color(0, 0, 0, 0), 0, 0, 22, 10, 22, 10))
	var border := UIStyle.sb_full(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.9), Color(0, 0, 0, 0), 0, 0, 22, 10, 22, 10)
	border.border_width_top = 1
	border.border_color = UIStyle.LINE
	foot_panel.add_theme_stylebox_override("panel", border)
	rv.add_child(foot_panel)
	var fh := HBoxContainer.new()
	fh.add_theme_constant_override("separation", 10)
	foot_panel.add_child(fh)
	lore_prev = UIStyle.button("Previous", "ghost", "sm", "arrow_right")
	lore_prev.pressed.connect(func() -> void:
		Audio.play("click", -6.0)
		_step_lore(-1)
	)
	fh.add_child(lore_prev)
	lore_footer = UIStyle.mono("", 12, UIStyle.DIM, 500)
	lore_footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lore_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fh.add_child(lore_footer)
	lore_next = UIStyle.button("Next", "ghost", "sm", "arrow_right")
	lore_next.pressed.connect(func() -> void:
		Audio.play("click", -6.0)
		_step_lore(1)
	)
	fh.add_child(lore_next)
	return page


func _select_lore(i: int) -> void:
	lore_index = clampi(i, 0, Data.codex.size() - 1)
	_refresh_lore()


func _step_lore(dir: int) -> void:
	_select_lore(posmod(lore_index + dir, Data.codex.size()))


func _refresh_lore() -> void:
	if Data.codex.is_empty():
		return
	lore_index = clampi(lore_index, 0, Data.codex.size() - 1)
	var c: Dictionary = Data.codex[lore_index]
	var col: Color = UIStyle.BRASS_L
	var cat: String = str(c.get("category", ""))
	match cat:
		"Currencies":
			col = UIStyle.TEAL
		"Prestige":
			col = UIStyle.VIOLET
		"The Sky":
			col = Color("8fb8ff")
		"Progression", "The Orrery":
			col = UIStyle.BRASS_L
		"Getting Started":
			col = UIStyle.BONE
		"System":
			col = UIStyle.MUTED
	lore_icon_frame.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(col.r, col.g, col.b, 0.12), Color(col.r, col.g, col.b, 0.55), 1, 10, 0, 0, 0, 0))
	lore_icon.texture = UIStyle.icon_tex(str(c.get("icon", "book")))
	lore_icon.modulate = col.lerp(Color.WHITE, 0.2)
	lore_category.text = cat.to_upper()
	lore_category.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.1))
	lore_title.text = str(c.get("title", ""))
	var raw: String = str(c.get("body", ""))
	var paras: Array = []
	for p in raw.split("\n\n", false):
		paras.append(str(p).strip_edges())
	lore_body.text = "\n\n".join(PackedStringArray(paras))
	lore_body.add_theme_color_override("default_color", Color("d9d2c2"))
	lore_scroll.scroll_vertical = 0
	lore_footer.text = "Entry %d of %d" % [lore_index + 1, Data.codex.size()]
	lore_prev.disabled = false
	lore_next.disabled = false
	for i in lore_buttons.keys():
		var b: Button = lore_buttons[i]
		var active: bool = int(i) == lore_index
		UIStyle.refresh_button_style(b, "primary_soft" if active else "quiet", "sm")
		b.text = "  " + str(Data.codex[int(i)].get("title", ""))
		b.icon = UIStyle.icon_tex(str(Data.codex[int(i)].get("icon", "book")))
		b.add_theme_constant_override("icon_max_width", 18)
		b.add_theme_constant_override("h_separation", 8)
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			var s: StyleBoxFlat = b.get_theme_stylebox(st)
			if s != null:
				s.content_margin_left = 10
				s.content_margin_right = 10
				s.content_margin_top = 7
				s.content_margin_bottom = 7
		UIStyle.set_button_text_size(b, 13)
		if active:
			b.add_theme_color_override("font_color", UIStyle.BONE)


# ===========================================================================
#  Achievements
# ===========================================================================

func _build_achievements_page(root: VBoxContainer) -> Control:
	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)
	page.visible = false
	root.add_child(page)

	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.9), Color(UIStyle.GOLD.r, UIStyle.GOLD.g, UIStyle.GOLD.b, 0.3), 1, 10, 18, 12, 18, 12))
	page.add_child(top)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 16)
	top.add_child(th)
	th.add_child(UIStyle.icon("trophy", 34, UIStyle.GOLD))
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 4)
	th.add_child(tv)
	var cc := HBoxContainer.new()
	tv.add_child(cc)
	ach_count_label = UIStyle.label("0 of 0 unlocked", 20, UIStyle.BONE, "display", 700)
	cc.add_child(ach_count_label)
	cc.add_child(UIStyle.spacer(0, 0, true))
	var al := UIStyle.caps("Archive of Deeds", 10, UIStyle.GOLD, 700, 2)
	al.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cc.add_child(al)
	ach_bar = UIStyle.bar(0.0, UIStyle.GOLD, 8)
	tv.add_child(ach_bar)
	ach_next_label = UIStyle.label("", 12, UIStyle.MUTED)
	tv.add_child(ach_next_label)

	ach_scroll = ScrollContainer.new()
	ach_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ach_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UIStyle.style_scroll(ach_scroll, UIStyle.GOLD)
	page.add_child(ach_scroll)
	ach_grid = GridContainer.new()
	ach_grid.columns = 4
	ach_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ach_grid.add_theme_constant_override("h_separation", 10)
	ach_grid.add_theme_constant_override("v_separation", 10)
	ach_scroll.add_child(ach_grid)

	var notation: String = "named"
	for a in Data.achievements:
		var aid: String = str(a.get("id", ""))
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 112)
		var st := UIStyle.sb_full(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.86), Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.85), 1, 10, 12, 10, 12, 10)
		card.add_theme_stylebox_override("panel", st)
		ach_grid.add_child(card)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		card.add_child(h)
		var frame := UIStyle.icon_frame(str(a.get("icon", "trophy")), UIStyle.GOLD, 48, 28)
		frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(frame)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 2)
		h.add_child(v)
		var name_row := HBoxContainer.new()
		v.add_child(name_row)
		var nl := UIStyle.label(str(a.get("name", "")), 15, UIStyle.BONE, "body", 600)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.clip_text = true
		name_row.add_child(nl)
		var check := UIStyle.icon("check", 15, UIStyle.GOLD)
		check.visible = false
		name_row.add_child(check)
		var dl := UIStyle.label(str(a.get("desc", "")), 12, UIStyle.MUTED)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(dl)
		var bar := UIStyle.bar(0.0, UIStyle.GOLD, 4)
		v.add_child(bar)
		var pl := UIStyle.mono("", 11, UIStyle.DIM, 500)
		v.add_child(pl)
		var frame_sb: StyleBoxFlat = frame.get_theme_stylebox("panel")
		ach_cards[aid] = {
			"data": a, "card": card, "style": st, "frame": frame, "frame_style": frame_sb,
			"icon": frame.get_child(0), "name": nl, "desc": dl, "bar": bar, "prog": pl,
			"check": check, "unlocked": false,
		}
	_refresh_achievements()
	return page


func _refresh_achievements() -> void:
	if ach_cards.is_empty():
		return
	var notation: String = str(Game.settings.get("notation", "named"))
	var unlocked: int = 0
	var lock_icon: Texture2D = UIStyle.icon_tex("lock")
	for a in Data.achievements:
		var aid: String = str(a.get("id", ""))
		if not ach_cards.has(aid):
			continue
		var c: Dictionary = ach_cards[aid]
		var is_unlocked: bool = Game.achievements.has(aid)
		if is_unlocked:
			unlocked += 1
		var target: float = maxf(1.0, float(a.get("target", 1.0)))
		var value: float = Game.metric(str(a.get("metric", "")))
		var frac: float = clampf(value / target, 0.0, 1.0)
		var st: StyleBoxFlat = c["style"]
		var fst: StyleBoxFlat = c["frame_style"]
		var nl: Label = c["name"]
		var dl: Label = c["desc"]
		var bar: ProgressBar = c["bar"]
		var pl: Label = c["prog"]
		var ic: TextureRect = c["icon"]
		var ck: TextureRect = c["check"]
		c["unlocked"] = is_unlocked
		ck.visible = is_unlocked
		if is_unlocked:
			st.bg_color = Color(0.16, 0.14, 0.09, 0.9)
			st.border_color = Color(UIStyle.GOLD.r, UIStyle.GOLD.g, UIStyle.GOLD.b, 0.62)
			fst.bg_color = Color(UIStyle.GOLD.r, UIStyle.GOLD.g, UIStyle.GOLD.b, 0.18)
			fst.border_color = Color(UIStyle.GOLD.r, UIStyle.GOLD.g, UIStyle.GOLD.b, 0.7)
			ic.texture = UIStyle.icon_tex(str(a.get("icon", "trophy")))
			ic.modulate = UIStyle.GOLD.lerp(Color.WHITE, 0.25)
			nl.add_theme_color_override("font_color", UIStyle.BRASS_HI)
			dl.add_theme_color_override("font_color", Color("cfc5ad"))
			bar.visible = false
			pl.text = "Unlocked"
			pl.add_theme_color_override("font_color", UIStyle.GOLD)
		else:
			st.bg_color = Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.82)
			st.border_color = Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.85)
			fst.bg_color = Color(0.2, 0.25, 0.34, 0.55)
			fst.border_color = Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.9)
			ic.texture = lock_icon
			ic.modulate = UIStyle.DIM
			nl.add_theme_color_override("font_color", UIStyle.MUTED)
			dl.add_theme_color_override("font_color", UIStyle.DIM)
			bar.visible = value > 0.0
			bar.value = frac
			pl.text = "%s / %s" % [Num.fmt(minf(value, target), notation), Num.fmt(target, notation)]
			pl.add_theme_color_override("font_color", UIStyle.DIM)
		bar.tooltip_text = "%s / %s" % [Num.fmt(value, notation), Num.fmt(target, notation)]
	var total: int = Data.achievements.size()
	ach_count_label.text = "%d of %d unlocked" % [unlocked, total]
	ach_bar.value = float(unlocked) / float(maxi(total, 1))
	# Closest locked achievement
	var best: Dictionary = {}
	var best_frac: float = -1.0
	for a in Data.achievements:
		var aid2: String = str(a.get("id", ""))
		if Game.achievements.has(aid2):
			continue
		var tgt: float = maxf(1.0, float(a.get("target", 1.0)))
		var ratio: float = clampf(Game.metric(str(a.get("metric", ""))) / tgt, 0.0, 1.0)
		if ratio > best_frac:
			best_frac = ratio
			best = a
	if best.is_empty():
		ach_next_label.text = "Every deed in the archive is complete. The clockwork remembers you."
	else:
		var rem: float = maxf(0.0, float(best.get("target", 1.0)) - Game.metric(str(best.get("metric", ""))))
		ach_next_label.text = "Closest: %s — %s remaining (%s)" % [str(best.get("name", "")), Num.fmt(rem, notation), str(best.get("desc", ""))]


# ===========================================================================
#  Statistics
# ===========================================================================

func _stat_def(key: String, icon_name: String, title: String, color: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	row.add_child(UIStyle.icon(icon_name, 16, color))
	var t := UIStyle.label(title, 13, UIStyle.MUTED)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t)
	var v := UIStyle.mono("—", 14, UIStyle.BONE, 600)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
	stat_labels[key] = v
	return row


func _stat_panel(parent: GridContainer, title: String, icon_name: String, color: Color, defs: Array) -> void:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.88), Color(color.r, color.g, color.b, 0.32), 1, 10, 18, 14, 18, 14))
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 9)
	p.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)
	head.add_child(UIStyle.icon(icon_name, 18, color))
	head.add_child(UIStyle.caps(title, 12, color.lerp(Color.WHITE, 0.15), 700, 2))
	v.add_child(UIStyle.hline(Color(color.r, color.g, color.b, 0.25)))
	for d in defs:
		v.add_child(_stat_def(str(d[0]), str(d[1]), str(d[2]), color))


func _build_statistics_page(root: VBoxContainer) -> Control:
	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.visible = false
	root.add_child(page)
	stat_scroll = ScrollContainer.new()
	stat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UIStyle.style_scroll(stat_scroll, UIStyle.TEAL)
	page.add_child(stat_scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	stat_scroll.add_child(grid)

	_stat_panel(grid, "This Cycle", "loop", UIStyle.TEAL, [
		["cycle_aether", "spark", "Aether this cycle"],
		["aether", "crystal", "Aether in hand"],
		["aps", "gauge", "Aether per second"],
		["wind_power", "hand", "Wind power"],
		["gen_owned", "gear", "Engines owned"],
		["winds_cycle", "bolt", "Winds this cycle"],
		["cycle_time", "clock", "Cycle time"],
		["cycle_insight", "book", "Insight rate"],
	])
	_stat_panel(grid, "Lifetime", "orrery", UIStyle.BRASS, [
		["total_aether", "spark", "Total Aether earned"],
		["total_winds", "hand", "Total winds"],
		["crits", "boom", "Critical winds"],
		["generators_bought", "wrench", "Engines purchased"],
		["play_time", "clock", "Time at the Orrery"],
		["insight_earned", "book", "Insight earned"],
		["observations_claimed", "ledger", "Observations claimed"],
		["gen_unlocked", "eye", "Engines discovered"],
	])
	_stat_panel(grid, "The Sky", "comet", Color("8fb8ff"), [
		["comets", "comet", "Starfall Comets caught"],
		["zenith_catches", "zenith", "Zenith Comets caught"],
		["events_seen", "sun", "Alignments witnessed"],
		["alignment", "moon", "Current alignment"],
		["alignment_next", "hourglass", "Next alignment"],
		["comet_next", "comet", "Next comet"],
		["momentum", "bolt", "Momentum"],
		["offline_cap", "moon", "Offline cap"],
	])
	_stat_panel(grid, "Ascension", "infinity", UIStyle.VIOLET, [
		["ascension_level", "infinity", "Ascension Level"],
		["best_ascension_level", "trophy", "Best Ascension Level"],
		["stardust", "star", "Stardust in hand"],
		["stardust_total", "star", "Total Stardust earned"],
		["aeons", "hourglass", "Aeons in hand"],
		["aeons_total", "hourglass", "Total Aeons earned"],
		["rewinds", "reset", "Continuum rewinds"],
		["attune_ranks", "star", "Attunement ranks"],
	])
	_stat_panel(grid, "Orrery Tree", "flow", UIStyle.GOLD, [
		["tree_ranks", "book", "Ranks inscribed"],
		["capstones", "key", "Capstones completed"],
		["tree_refund", "reset", "Refundable Insight"],
		["prod_total", "gauge", "Production multiplier"],
		["click_total", "hand", "Wind power"],
		["echo", "echo", "Echo chance"],
		["crit_chance", "boom", "Critical chance"],
		["crit_mult", "boom", "Critical multiplier"],
	])
	_stat_panel(grid, "Records & Rules", "key", UIStyle.MUTED, [
		["max_gen", "orrery", "Most engines of one kind"],
		["max_gen_name", "gear", "Leading engine"],
		["doctrines", "shield", "Active Doctrines"],
		["auto_buy", "auto", "Auto-Buy engines"],
		["auto_wind", "speed", "Auto-Wind rate"],
		["ascend_req", "flag", "Current Ascension requirement"],
		["version", "info", "Game version"],
		["save", "save", "Last saved"],
	])
	_refresh_stats()
	return page


func _refresh_stats() -> void:
	if stat_labels.is_empty() or not stat_labels.has("cycle_aether"):
		return
	var n: String = str(Game.settings.get("notation", "named"))
	var setv := func(key: String, text: String, color: Color = UIStyle.BONE) -> void:
		if not stat_labels.has(key):
			return
		var l: Label = stat_labels[key]
		if l.text != text:
			l.text = text
		l.add_theme_color_override("font_color", color)
	setv.call("cycle_aether", Num.fmt(Game.cycle_aether, n), UIStyle.BRASS_L)
	setv.call("aether", Num.fmt(Game.aether, n))
	setv.call("aps", "%s / s" % Num.fmt(Game.aps(), n), UIStyle.TEAL)
	setv.call("wind_power", Num.fmt(Game.click_power(), n), UIStyle.TEAL)
	var owned: int = 0
	for g in Data.generators:
		owned += int(Game.gens.get(g.id, 0))
	setv.call("gen_owned", str(owned))
	setv.call("winds_cycle", Num.whole(float(Game.stats.get("winds_cycle", 0.0))))
	setv.call("cycle_time", Num.time(Game.cycle_time))
	setv.call("cycle_insight", "%s / s" % Num.fmt(Game.insight_per_second(), n), Color("d6cbff"))
	setv.call("total_aether", Num.fmt(Game.total_aether, n), UIStyle.BRASS_L)
	setv.call("total_winds", Num.whole(float(Game.stats.get("total_winds", 0.0))))
	setv.call("crits", Num.whole(float(Game.stats.get("crits", 0.0))))
	setv.call("generators_bought", Num.whole(float(Game.stats.get("generators_bought", 0.0))))
	setv.call("play_time", Num.time(Game.play_time))
	setv.call("insight_earned", Num.fmt(float(Game.stats.get("insight_earned", 0.0)), n), Color("d6cbff"))
	setv.call("observations_claimed", Num.whole(float(Game.stats.get("observations_claimed", 0.0))))
	var unlocked: int = 0
	for g in Data.generators:
		if Game.gen_unlocked(g.id):
			unlocked += 1
	setv.call("gen_unlocked", "%d / %d" % [unlocked, Data.generators.size()])
	setv.call("comets", Num.whole(float(Game.stats.get("comets", 0.0))), Color("8fb8ff"))
	setv.call("zenith_catches", Num.whole(float(Game.stats.get("zenith_catches", 0.0))), UIStyle.GOLD)
	setv.call("events_seen", Num.whole(float(Game.stats.get("events_seen", 0.0))))
	if Game.alignment.is_empty():
		setv.call("alignment", "—", UIStyle.DIM)
	else:
		setv.call("alignment", str(Game.alignment.get("name", "")), UIStyle.event_color(Game.alignment))
	setv.call("alignment_next", Num.time(Game.next_alignment_in))
	setv.call("comet_next", Num.time(Game.comet_next_in) if Game.comet.is_empty() else "In the sky!", UIStyle.TEAL)
	setv.call("momentum", "%d / %d" % [Game.momentum, Game.WIND_MOMENTUM_MAX], UIStyle.BRASS_L)
	setv.call("offline_cap", "%s h" % UIStyle.number_trim(Game.offline_cap_seconds() / 3600.0, 1))
	setv.call("ascension_level", "Level %d" % Game.ascension_level, UIStyle.BRASS_L)
	setv.call("best_ascension_level", "Level %d" % int(Game.stats.get("best_ascension_level", 0.0)))
	setv.call("stardust", Num.fmt(Game.stardust, n), Color("d6cbff"))
	setv.call("stardust_total", Num.fmt(float(Game.stats.get("stardust_total", 0.0)), n))
	setv.call("aeons", Num.fmt(Game.aeons, n), UIStyle.TEAL)
	setv.call("aeons_total", Num.fmt(float(Game.stats.get("aeons_total", 0.0)), n))
	setv.call("rewinds", Num.whole(float(Game.stats.get("rewinds", 0.0))))
	setv.call("attune_ranks", str(Game.attune_ranks_total), Color("d6cbff"))
	setv.call("tree_ranks", str(Game.tree_ranks_total))
	setv.call("capstones", "%d / 5" % Game.capstone_count(), UIStyle.GOLD)
	setv.call("tree_refund", Num.fmt(Game.tree_total_refund(), n), UIStyle.BRASS_L)
	setv.call("prod_total", "%s×" % UIStyle.number_trim(Game.global_prod_mult(), 2), UIStyle.TEAL)
	setv.call("click_total", "%s / wind" % Num.fmt(Game.click_power(), n), UIStyle.TEAL)
	setv.call("echo", UIStyle.pct_value(Game.echo_chance()))
	setv.call("crit_chance", UIStyle.pct_value(Game.crit_chance()))
	setv.call("crit_mult", "%s×" % UIStyle.number_trim(Game.crit_multiplier(), 2), UIStyle.GOLD)
	var best_id: String = ""
	var best_n: int = 0
	for g in Data.generators:
		var c: int = int(Game.gens.get(g.id, 0))
		if c > best_n:
			best_n = c
			best_id = str(g.id)
	setv.call("max_gen", str(best_n))
	if best_id != "":
		var bg: Dictionary = Data.get_generator(best_id)
		setv.call("max_gen_name", str(bg.get("name", best_id)))
	else:
		setv.call("max_gen_name", "—", UIStyle.DIM)
	var active_docs: int = Game.doctrines_active.size()
	setv.call("doctrines", "%d active · %d weight" % [active_docs, Game.doc_weight], UIStyle.BRASS_L)
	setv.call("auto_buy", "%d engines" % Game.auto_enabled_count(), UIStyle.TEAL)
	setv.call("auto_wind", "%s / s" % UIStyle.number_trim(Game.auto_wind_rate(), 1) if Game.stat("auto_wind") > 0.0 and not Game.no_auto_blocked() else "Locked", UIStyle.TEAL)
	setv.call("ascend_req", Num.fmt(Game.ascend_req(), n), UIStyle.BRASS_L)
	setv.call("version", "v%s" % str(ProjectSettings.get_setting("application/config/version", "1.0.0")))
	var saved_txt: String = "Autosave off"
	if bool(Game.settings.get("autosave", true)):
		saved_txt = "Autosave in %s" % Num.time(maxf(0.0, float(Game.AUTOSAVE_INTERVAL) - float(Game.autosave_timer)))
	setv.call("save", saved_txt, UIStyle.MUTED)


# ===========================================================================
#  Shared refresh
# ===========================================================================

func _refresh_summary() -> void:
	var unlocked: int = 0
	for a in Data.achievements:
		if Game.achievements.has(str(a.get("id", ""))):
			unlocked += 1
	summary_label.text = "%d / %d lore   ·   %d / %d deeds   ·   %d ranks inscribed" % [
		Data.codex.size(), Data.codex.size(), unlocked, Data.achievements.size(), Game.tree_ranks_total,
	]


func _refresh_all() -> void:
	if not _built:
		return
	_refresh_lore()
	_refresh_achievements()
	_refresh_stats()
	_refresh_summary()
	_dirty = false


func show_tab(idx: int) -> void:
	_switch_tab(idx)


func on_show() -> void:
	_dirty = false
	_refresh_all()


func on_settings_changed() -> void:
	_dirty = true
	_refresh_all()
