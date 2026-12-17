class_name OrreryView
extends Control
## The main play screen: engines on the left, the living Orrery in the centre,
## Guide + Observations on the right, and the Sky banner above the dial.

const LEFT_W := 438.0
const RIGHT_W := 388.0

var dial: OrreryDial
var cards: Array = []
var engine_scroll: ScrollContainer
var engine_count_label: Label
var obs_list: VBoxContainer
var obs_scroll: ScrollContainer
var obs_rows: Array = []
var obs_ready_label: Label
var obs_empty_label: Label
var obs_archived_label: Label
var _obs_order_sig: String = ""
var _obs_sig: String = ""

# Sky banner refs
var sky_panel: PanelContainer
var sky_style: StyleBoxFlat
var sky_icon_holder: PanelContainer
var sky_icon: TextureRect
var sky_title: Label
var sky_desc: Label
var sky_time: Label
var sky_bar: ProgressBar
var zenith_chip: PanelContainer
var zenith_label: Label
var _sky_sig: String = ""

# Guide refs
var guide_panel: PanelContainer
var guide_step: Label
var guide_title: Label
var guide_text: Label
var guide_bar: ProgressBar
var guide_cta: Button
var guide_skip: Button
var _guide_sig: String = ""

# Tiles
var tile_click: Label
var tile_click_sub: Label
var tile_crit: Label
var tile_crit_sub: Label
var tile_echo: Label
var tile_echo_sub: Label
var tile_mom: Label
var tile_mom_sub: Label
var tile_mom_bar: ProgressBar
var auto_label: Label
var aps_label: Label

var _refresh_accum: float = 0.0
var _engine_sig: String = ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	Game.state_changed.connect(_on_state_changed)
	Game.tree_changed.connect(_on_state_changed)
	Game.observation_claimed.connect(func(_id: String) -> void:
		_refresh_observations(true)
	)


func _on_state_changed() -> void:
	# Full refresh at a throttled pace; immediate bits handled in _process.
	_refresh_all()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_refresh_accum += delta
	if _refresh_accum >= 0.1:
		_refresh_accum = 0.0
		_refresh_sky()
		_refresh_tiles()
		_refresh_guide_live()
		_refresh_observations(false)
		for c in cards:
			if c != null:
				c.refresh()


# ---------------------------------------------------------------------------
#  Layout
# ---------------------------------------------------------------------------

func _build() -> void:
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 14)
	add_child(row)

	# ---------------- Left: Engines -------------------------------------------
	var left := UIStyle.panel(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.86), UIStyle.LINE, 10, 12, 12)
	left.custom_minimum_size = Vector2(LEFT_W, 0)
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var left_v := VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 8)
	left.add_child(left_v)
	var lh := HBoxContainer.new()
	left_v.add_child(lh)
	lh.add_child(UIStyle.icon("gear", 18, UIStyle.BRASS))
	lh.add_child(UIStyle.spacer(6, 0))
	lh.add_child(UIStyle.caps("Engines", 14, UIStyle.BRASS_L, 700, 2))
	lh.add_child(UIStyle.spacer(0, 0, true))
	engine_count_label = UIStyle.label("0 / 10 awake", 12, UIStyle.MUTED)
	engine_count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lh.add_child(engine_count_label)
	left_v.add_child(UIStyle.hline(UIStyle.LINE_SOFT))
	engine_scroll = ScrollContainer.new()
	engine_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	engine_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.style_scroll(engine_scroll, UIStyle.BRASS)
	left_v.add_child(engine_scroll)
	var card_box := VBoxContainer.new()
	card_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_box.add_theme_constant_override("separation", 8)
	engine_scroll.add_child(card_box)
	for g in Data.generators:
		var card := EngineCard.new()
		card_box.add_child(card)
		card.setup(g)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.purchased.connect(func(_id: String, _n: int) -> void:
			_refresh_engine_header()
		)
		cards.append(card)

	# ---------------- Centre: The Orrery -------------------------------------
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_theme_constant_override("separation", 10)
	row.add_child(center)

	sky_panel = UIStyle.panel(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.86), UIStyle.LINE, 10, 14, 10)
	sky_style = sky_panel.get_theme_stylebox("panel")
	center.add_child(sky_panel)
	var sky_row := HBoxContainer.new()
	sky_row.add_theme_constant_override("separation", 12)
	sky_panel.add_child(sky_row)
	sky_icon_holder = UIStyle.icon_frame("moon", UIStyle.DIM, 46, 26)
	sky_row.add_child(sky_icon_holder)
	sky_icon = sky_icon_holder.get_child(0) as TextureRect
	var sky_v := VBoxContainer.new()
	sky_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sky_v.add_theme_constant_override("separation", 2)
	sky_row.add_child(sky_v)
	sky_title = UIStyle.caps("The Sky Is Calm", 13, UIStyle.MUTED, 700, 2)
	sky_v.add_child(sky_title)
	sky_desc = UIStyle.label("", 13, UIStyle.MUTED)
	sky_desc.clip_text = true
	sky_v.add_child(sky_desc)
	sky_bar = UIStyle.bar(0.0, UIStyle.TEAL, 4)
	sky_v.add_child(sky_bar)
	var sky_r := VBoxContainer.new()
	sky_r.alignment = BoxContainer.ALIGNMENT_CENTER
	sky_r.add_theme_constant_override("separation", 4)
	sky_row.add_child(sky_r)
	sky_time = UIStyle.mono("0:00", 20, UIStyle.BONE, 600)
	sky_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sky_r.add_child(sky_time)
	zenith_chip = PanelContainer.new()
	zenith_chip.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(UIStyle.GOLD.r, UIStyle.GOLD.g, UIStyle.GOLD.b, 0.16), Color(UIStyle.GOLD.r, UIStyle.GOLD.g, UIStyle.GOLD.b, 0.6), 1, 20, 10, 2, 10, 3))
	zenith_label = UIStyle.caps("Zenith ×7 · 20s", 10, UIStyle.GOLD, 700, 1)
	zenith_chip.add_child(zenith_label)
	zenith_chip.visible = false
	sky_r.add_child(zenith_chip)

	var dial_area := AspectRatioContainer.new()
	dial_area.ratio = 1.0
	dial_area.stretch_mode = AspectRatioContainer.STRETCH_FIT
	dial_area.alignment_horizontal = AspectRatioContainer.ALIGNMENT_CENTER
	dial_area.alignment_vertical = AspectRatioContainer.ALIGNMENT_CENTER
	dial_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dial_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_child(dial_area)
	dial = OrreryDial.new()
	dial.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dial.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dial_area.add_child(dial)
	dial.wound.connect(func(_r: Dictionary) -> void:
		_refresh_tiles()
		_refresh_guide_live()
	)

	var hint_row := HBoxContainer.new()
	hint_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hint_row.add_theme_constant_override("separation", 10)
	center.add_child(hint_row)
	var keycap := PanelContainer.new()
	keycap.add_theme_stylebox_override("panel", UIStyle.sb_full(UIStyle.PANEL2, UIStyle.LINE, 1, 4, 8, 2, 8, 3))
	keycap.add_child(UIStyle.mono("SPACE", 10, UIStyle.MUTED, 600))
	hint_row.add_child(keycap)
	hint_row.add_child(UIStyle.label("or click the Orrery to wind", 13, UIStyle.MUTED))
	hint_row.add_child(UIStyle.label("·", 13, UIStyle.DIM))
	auto_label = UIStyle.label("", 13, UIStyle.TEAL)
	hint_row.add_child(auto_label)

	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 8)
	center.add_child(tiles)
	var t1: Dictionary = _make_tile(tiles, "hand", "Click Power", UIStyle.BRASS_L, "Aether per wind. Grows with Momentum, Insight upgrades and Ascension.")
	tile_click = t1["value"]
	tile_click_sub = t1["sub"]
	var t2: Dictionary = _make_tile(tiles, "bolt", "Critical Wind", UIStyle.ROSE, "Chance for a wind to multiply its yield.")
	tile_crit = t2["value"]
	tile_crit_sub = t2["sub"]
	var t3: Dictionary = _make_tile(tiles, "echo", "Echo", UIStyle.VIOLET, "Chance for a wind to ring twice and double its yield.")
	tile_echo = t3["value"]
	tile_echo_sub = t3["sub"]
	var t4: Dictionary = _make_tile(tiles, "gauge", "Momentum", UIStyle.TEAL, "Keep winding within 2.2s of your last wind to build Momentum, up to 25 stacks (+2% each, more with upgrades).")
	tile_mom = t4["value"]
	tile_mom_sub = t4["sub"]
	tile_mom_bar = t4["bar"]

	# ---------------- Right: Guide + Observations ----------------------------
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(RIGHT_W, 0)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 12)
	row.add_child(right)

	# Guide card
	guide_panel = PanelContainer.new()
	var guide_sb := UIStyle.sb_full(Color("1a2136f2"), Color(UIStyle.BRASS.r, UIStyle.BRASS.g, UIStyle.BRASS.b, 0.55), 1, 10, 14, 12, 14, 12)
	guide_sb.border_width_left = 3
	guide_panel.add_theme_stylebox_override("panel", guide_sb)
	right.add_child(guide_panel)
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 6)
	guide_panel.add_child(gv)
	var gh := HBoxContainer.new()
	gv.add_child(gh)
	gh.add_child(UIStyle.icon("star", 14, UIStyle.BRASS_L))
	gh.add_child(UIStyle.spacer(4, 0))
	guide_step = UIStyle.caps("The Guide", 10, UIStyle.BRASS_L, 700, 2)
	guide_step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gh.add_child(guide_step)
	guide_skip = UIStyle.button("Skip", "quiet", "xs")
	guide_skip.focus_mode = Control.FOCUS_NONE
	guide_skip.pressed.connect(func() -> void:
		Game.skip_guide()
		Audio.play("click", -6.0)
		_refresh_guide(true)
	)
	gh.add_child(guide_skip)
	guide_title = UIStyle.label("", 19, UIStyle.BONE, "display", 600)
	gv.add_child(guide_title)
	guide_text = UIStyle.label("", 13, UIStyle.MUTED)
	guide_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gv.add_child(guide_text)
	guide_bar = UIStyle.bar(0.0, UIStyle.BRASS, 4)
	gv.add_child(guide_bar)
	guide_cta = UIStyle.button("", "primary", "sm")
	guide_cta.pressed.connect(_on_guide_cta)
	gv.add_child(guide_cta)

	# Observations panel
	var obs_panel := UIStyle.panel(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.86), UIStyle.LINE, 10, 12, 12)
	obs_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(obs_panel)
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 8)
	obs_panel.add_child(ov)
	var oh := HBoxContainer.new()
	ov.add_child(oh)
	oh.add_child(UIStyle.icon("ledger", 18, UIStyle.TEAL))
	oh.add_child(UIStyle.spacer(6, 0))
	oh.add_child(UIStyle.caps("Observations", 14, UIStyle.BONE, 700, 2))
	oh.add_child(UIStyle.spacer(0, 0, true))
	obs_ready_label = UIStyle.caps("0 ready", 11, UIStyle.DIM, 700, 1)
	obs_ready_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	oh.add_child(obs_ready_label)
	ov.add_child(UIStyle.hline(UIStyle.LINE_SOFT))
	obs_scroll = ScrollContainer.new()
	obs_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	obs_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.style_scroll(obs_scroll, UIStyle.TEAL)
	ov.add_child(obs_scroll)
	obs_list = VBoxContainer.new()
	obs_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	obs_list.add_theme_constant_override("separation", 7)
	obs_scroll.add_child(obs_list)
	obs_empty_label = UIStyle.label("Every observation is complete for now. Repeatable studies will return as your Orrery grows.", 12, UIStyle.DIM)
	obs_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	obs_empty_label.visible = false
	obs_list.add_child(obs_empty_label)
	_build_observation_rows()
	obs_archived_label = UIStyle.label("", 11, UIStyle.DIM)
	obs_archived_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(obs_archived_label)

	_refresh_all()


func _make_tile(parent: HBoxContainer, icon_name: String, title: String, color: Color, tip: String) -> Dictionary:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.tooltip_text = tip
	p.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.84), Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.75), 1, 8, 9, 7, 9, 8))
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	v.add_child(h)
	h.add_child(UIStyle.icon(icon_name, 13, color))
	h.add_child(UIStyle.caps(title, 9, UIStyle.MUTED, 600, 1))
	var val := UIStyle.mono("—", 18, UIStyle.BONE, 700)
	v.add_child(val)
	var sub := UIStyle.label("", 11, UIStyle.DIM)
	sub.clip_text = true
	v.add_child(sub)
	var bar: ProgressBar = null
	if title == "Momentum":
		bar = UIStyle.bar(0.0, UIStyle.TEAL, 3)
		v.add_child(bar)
	return {"value": val, "sub": sub, "bar": bar, "panel": p}


# ---------------------------------------------------------------------------
#  Observations
# ---------------------------------------------------------------------------

func _build_observation_rows() -> void:
	for o in Data.observations:
		var oid: String = str(o.get("id", ""))
		var row := PanelContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var st := UIStyle.sb_full(Color(UIStyle.PANEL2.r, UIStyle.PANEL2.g, UIStyle.PANEL2.b, 0.62), Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.6), 1, 7, 8, 7, 8, 7)
		row.add_theme_stylebox_override("panel", st)
		obs_list.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 9)
		row.add_child(h)
		var ic_color: Color = UIStyle.TEAL
		var frame := UIStyle.icon_frame(str(o.get("icon", "star")), ic_color, 34, 19)
		h.add_child(frame)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 1)
		h.add_child(v)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 6)
		v.add_child(top)
		var name_l := UIStyle.label(str(o.get("name", "")), 13, UIStyle.BONE, "body", 600)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.clip_text = true
		top.add_child(name_l)
		var rep: bool = bool(o.get("repeatable", false))
		if rep:
			var rep_chip := UIStyle.chip("∞ repeat", UIStyle.VIOLET, 8)
			rep_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			top.add_child(rep_chip)
		var reward_l := UIStyle.mono("+0", 12, UIStyle.VIOLET, 700)
		reward_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(reward_l)
		var desc_l := UIStyle.label("", 12, UIStyle.MUTED)
		desc_l.clip_text = true
		desc_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(desc_l)
		var bar := UIStyle.bar(0.0, UIStyle.TEAL, 3)
		v.add_child(bar)
		var claim_btn := UIStyle.button("Claim", "teal", "xs")
		claim_btn.custom_minimum_size = Vector2(62, 28)
		claim_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		claim_btn.focus_mode = Control.FOCUS_NONE
		claim_btn.pressed.connect(func() -> void: _claim_observation(oid))
		h.add_child(claim_btn)
		var done_icon := UIStyle.icon("check", 20, UIStyle.DIM)
		done_icon.visible = false
		h.add_child(done_icon)
		obs_rows.append({
			"id": oid, "data": o, "row": row, "style": st, "name": name_l, "desc": desc_l,
			"reward": reward_l, "bar": bar, "claim": claim_btn, "done": done_icon, "frame": frame,
			"frame_style": frame.get_theme_stylebox("panel"), "icon": frame.get_child(0), "rep": rep,
		})


func _claim_observation(oid: String) -> void:
	var gained: float = Game.claim_observation(oid)
	if gained > 0.0:
		Audio.play("observation", -3.0)
		# Little celebratory float on the dial.
		dial.floats.append({
			"text": "+%s" % Num.fmt(gained, str(Game.settings.get("notation", "named"))),
			"sub": "INSIGHT", "pos": dial.size * 0.5 + Vector2(0, -minf(dial.size.x, dial.size.y) * 0.12),
			"life": 1.2, "max": 1.2, "color": UIStyle.VIOLET, "size": 30, "rise": 60.0, "sub_size": 14,
		})
		_refresh_observations(true)
		_refresh_tiles()
	else:
		Audio.play("error", -8.0)


func _obs_placeholders(o: Dictionary, target: float, notation: String) -> String:
	var desc: String = str(o.get("desc", ""))
	var txt: String = Num.whole(target, notation)
	return desc.replace("{target}", txt)


func _refresh_observations(force: bool) -> void:
	var notation: String = str(Game.settings.get("notation", "named"))
	var ready: int = 0
	var archived: int = 0
	var sig_parts: Array = []
	for r in obs_rows:
		var oid: String = r["id"]
		var o: Dictionary = r["data"]
		var rep: bool = r["rep"]
		var times: int = Game.observation_times(oid)
		if not rep and times > 0:
			r["row"].visible = false
			archived += 1
			sig_parts.append(oid + ":h")
			continue
		r["row"].visible = true
		var target: float = Game.observation_target(o)
		var have: float = Game.metric(str(o.get("metric", "")))
		var can: bool = Game.observation_can_claim(oid)
		if can:
			ready += 1
		var frac: float = clampf(have / maxf(target, 0.0001), 0.0, 1.0)
		sig_parts.append("%s:%s" % [oid, "1" if can else "0"])
		r["claim"].visible = can
		r["done"].visible = false
		r["bar"].visible = not can
		r["bar"].value = frac
		r["name"].text = str(o.get("name", ""))
		r["desc"].text = _obs_placeholders(o, target, notation)
		var reward: float = Game.observation_reward(o)
		r["reward"].text = "+%s" % Num.fmt(reward, notation)
		r["desc"].add_theme_color_override("font_color", UIStyle.MUTED if not can else UIStyle.BONE)
		var st: StyleBoxFlat = r["style"]
		if can:
			st.border_color = Color(UIStyle.TEAL.r, UIStyle.TEAL.g, UIStyle.TEAL.b, 0.75)
			st.bg_color = Color(UIStyle.TEAL.r, UIStyle.TEAL.g, UIStyle.TEAL.b, 0.08)
			r["icon"].modulate = UIStyle.TEAL
			r["frame_style"].border_color = Color(UIStyle.TEAL.r, UIStyle.TEAL.g, UIStyle.TEAL.b, 0.5)
		else:
			st.border_color = Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.6)
			st.bg_color = Color(UIStyle.PANEL2.r, UIStyle.PANEL2.g, UIStyle.PANEL2.b, 0.5)
			r["icon"].modulate = Color(UIStyle.MUTED.r, UIStyle.MUTED.g, UIStyle.MUTED.b, 0.8)
			r["frame_style"].border_color = Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.5)
	if ready > 0:
		obs_ready_label.text = "%d ready" % ready
		obs_ready_label.add_theme_color_override("font_color", UIStyle.TEAL)
	else:
		obs_ready_label.text = "in progress"
		obs_ready_label.add_theme_color_override("font_color", UIStyle.DIM)
	obs_archived_label.text = "%d observations archived" % archived if archived > 0 else ""
	obs_empty_label.visible = ready == 0 and archived == obs_rows.size()
	# Re-order: claimable first, then by original index. Only move when changed.
	var sig: String = ",".join(sig_parts)
	if sig != _obs_order_sig or force:
		var changed_order: bool = sig != _obs_order_sig
		_obs_order_sig = sig
		if changed_order or force:
			var idx: int = 0
			for r in obs_rows:
				if r["claim"].visible:
					obs_list.move_child(r["row"], idx)
					idx += 1
			for r in obs_rows:
				if r["row"].visible and not r["claim"].visible:
					obs_list.move_child(r["row"], idx)
					idx += 1
			obs_list.move_child(obs_empty_label, idx)


# ---------------------------------------------------------------------------
#  Sky banner, tiles, guide
# ---------------------------------------------------------------------------

func _refresh_sky() -> void:
	var active: bool = not Game.alignment.is_empty()
	var zenith: bool = Game.zenith_left > 0.0
	var diff: float = clampf((Game.next_alignment_in - (Game.alignment_left if active else 0.0)), 0.0, 1.0)
	if active:
		var ev: Dictionary = Game.alignment
		var eid: String = str(ev.get("id", ""))
		var col: Color = UIStyle.event_color(ev)
		var sig: String = "ev:" + eid
		if sig != _sky_sig:
			_sky_sig = sig
			sky_icon.texture = UIStyle.icon_tex(str(ev.get("icon", "comet")))
			sky_icon.modulate = col
			sky_icon_holder.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(col.r, col.g, col.b, 0.12), Color(col.r, col.g, col.b, 0.5), 1, 8, 0, 0, 0, 0))
			sky_title.text = ("ALIGNMENT  ·  " + str(ev.get("name", ""))).to_upper()
			sky_title.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.25))
			sky_desc.text = str(ev.get("desc", ""))
			sky_desc.add_theme_color_override("font_color", UIStyle.BONE)
			sky_style.border_color = Color(col.r, col.g, col.b, 0.55)
			sky_style.bg_color = Color(col.r * 0.12 + 0.05, col.g * 0.12 + 0.07, col.b * 0.12 + 0.1, 0.92)
			UIStyle.set_bar_color(sky_bar, col)
		var dur: float = maxf(0.1, Game.alignment_duration())
		sky_bar.value = clampf(Game.alignment_left / dur, 0.0, 1.0)
		sky_time.text = Num.time_clock(Game.alignment_left)
		sky_time.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.35))
	else:
		if _sky_sig != "idle":
			_sky_sig = "idle"
			sky_icon.texture = UIStyle.icon_tex("moon")
			sky_icon.modulate = UIStyle.MUTED
			sky_icon_holder.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(UIStyle.MUTED.r, UIStyle.MUTED.g, UIStyle.MUTED.b, 0.06), Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.6), 1, 8, 0, 0, 0, 0))
			sky_title.text = "THE SKY IS CALM"
			sky_title.add_theme_color_override("font_color", UIStyle.MUTED)
			sky_desc.text = "A celestial alignment is gathering. Watch for Starfall Comets."
			sky_desc.add_theme_color_override("font_color", UIStyle.DIM)
			sky_style.border_color = UIStyle.LINE
			sky_style.bg_color = Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.86)
			UIStyle.set_bar_color(sky_bar, UIStyle.TEAL)
		sky_bar.value = clampf(1.0 - Game.next_alignment_in / Game.ALIGNMENT_FIRST_DELAY, 0.0, 1.0)
		sky_time.text = Num.time_clock(maxf(0.0, Game.next_alignment_in))
		sky_time.add_theme_color_override("font_color", UIStyle.BONE)
	sky_time.tooltip_text = "Time remaining"
	zenith_chip.visible = zenith
	if zenith:
		zenith_label.text = "ZENITH ×%d · %ds" % [int(Game.ZENITH_MULT), int(ceil(Game.zenith_left))]
	if diff >= 0.0:
		pass


func _refresh_tiles() -> void:
	var notation: String = str(Game.settings.get("notation", "named"))
	tile_click.text = "+%s" % Num.fmt(Game.click_power(true), notation)
	var mom_bonus: float = Game.momentum_bonus() * 100.0
	tile_click_sub.text = "%.0f%% momentum" % mom_bonus if Game.momentum > 0 else "base wind"
	tile_crit.text = "%.1f%%" % (Game.crit_chance() * 100.0)
	tile_crit_sub.text = "×%d yield on crit" % int(round(Game.crit_multiplier()))
	tile_echo.text = "%.1f%%" % (Game.echo_chance() * 100.0)
	tile_echo_sub.text = "double yield" if Game.echo_chance() > 0.0 else "unlock in Astral"
	tile_mom.text = "%d / %d" % [Game.momentum, Game.WIND_MOMENTUM_MAX]
	tile_mom_sub.text = "+%.1f%% wind power" % mom_bonus
	tile_mom_bar.value = float(Game.momentum) / float(Game.WIND_MOMENTUM_MAX)
	UIStyle.set_bar_color(tile_mom_bar, UIStyle.GOLD if Game.momentum >= 18 else UIStyle.TEAL)
	var rate: float = Game.auto_wind_rate()
	if rate > 0.0:
		auto_label.text = "Auto-Wind %.1f/s" % rate
		auto_label.add_theme_color_override("font_color", UIStyle.TEAL)
	elif Game.no_auto_blocked():
		auto_label.text = "Auto-Wind blocked by Ascetic's Vow"
		auto_label.add_theme_color_override("font_color", UIStyle.VERMILION)
	else:
		auto_label.text = "Auto-Wind not yet unlocked"
		auto_label.add_theme_color_override("font_color", UIStyle.DIM)
	# Header count
	_refresh_engine_header()


func _refresh_engine_header() -> void:
	var n: int = 0
	for g in Data.generators:
		if Game.gen_unlocked(str(g.get("id", ""))):
			n += 1
	if engine_count_label != null:
		engine_count_label.text = "%d / %d awake" % [n, Data.generators.size()]


func _refresh_guide_live() -> void:
	if not guide_panel.visible:
		return
	guide_bar.value = Game.guide_progress()


func _refresh_guide(force: bool = false) -> void:
	var on: bool = bool(Game.settings.get("tutorial", true))
	var g: Dictionary = Game.current_guide()
	guide_panel.visible = on and not g.is_empty()
	if not guide_panel.visible:
		_guide_sig = ""
		return
	var sig: String = str(Game.guide_index) + ":" + str(g.get("id", ""))
	if sig == _guide_sig and not force:
		guide_bar.value = Game.guide_progress()
		return
	_guide_sig = sig
	guide_step.text = "The Guide  ·  %d / %d" % [Game.guide_index + 1, Data.guide.size()]
	guide_title.text = str(g.get("title", ""))
	guide_text.text = str(g.get("text", ""))
	guide_cta.text = str(g.get("cta", "Continue"))
	guide_bar.value = Game.guide_progress()


func _on_guide_cta() -> void:
	var g: Dictionary = Game.current_guide()
	if g.is_empty():
		return
	var screen: String = str(g.get("screen", "orrery"))
	Audio.play("click", -3.0)
	if screen != "" and screen != "orrery":
		Game.navigate_requested.emit(screen)
	else:
		# Give a nudge toward the relevant element.
		if str(g.get("metric", "")) in ["winds_cycle", "total_winds"]:
			dial.wind()
	_refresh_guide(true)


# ---------------------------------------------------------------------------
#  Refresh entry points
# ---------------------------------------------------------------------------

func _refresh_all() -> void:
	if cards.is_empty():
		return
	_refresh_sky()
	_refresh_tiles()
	_refresh_guide()
	_refresh_observations(false)
	for c in cards:
		if c != null:
			c.refresh()


func on_show() -> void:
	_refresh_all()


func on_settings_changed() -> void:
	_refresh_all()


func wind_once() -> void:
	if dial != null:
		dial.wind()
