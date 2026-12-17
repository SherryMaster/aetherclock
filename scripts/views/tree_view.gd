class_name TreeView
extends Control
## The Orrery Tree screen: five branch lanes drawn on a custom canvas, with a
## full inspector (buy / max / refund), loadouts, share codes and respec.

const INSPECT_W := 344.0
const SLOT_NAMES: Array[String] = ["I", "II", "III"]

var canvas: TreeCanvas
var tree_scroll: ScrollContainer
var tb_insight: Label
var tb_ranks: Label
var tb_refund: Label
var slot_buttons: Array = []
var btn_share: Button
var btn_import: Button
var btn_respec: Button

var selected_id: String = ""
var _dirty: bool = true
var _accum: float = 0.0
var _built: bool = false

# Inspector nodes
var insp_scroll: ScrollContainer
var ins_empty: VBoxContainer
var ins_detail: VBoxContainer
var ins_icon: TextureRect
var ins_icon_frame: PanelContainer
var ins_branch: Label
var ins_name: Label
var ins_rank: Label
var ins_bar: ProgressBar
var ins_desc: Label
var ins_contrib: RichTextLabel
var ins_contrib_panel: PanelContainer
var ins_lore: Label
var ins_req: Label
var ins_cost: Label
var ins_cost_icon: TextureRect
var ins_buy: Button
var ins_buy_max: Button
var ins_refund: Button
var ins_tip: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	Game.state_changed.connect(func() -> void: _dirty = true)
	Game.tree_changed.connect(func() -> void: _dirty = true)
	_ensure_selection()
	_refresh_all()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_accum += delta
	if _accum >= 0.15:
		_accum = 0.0
		if _dirty:
			_dirty = false
			_refresh_all()


func _ensure_selection() -> void:
	if selected_id != "" and Data.tree_by_id.has(selected_id):
		return
	# Prefer an affordable node, then any available node, else the first node.
	for n in Data.tree_nodes:
		var nid: String = str(n.get("id", ""))
		if Game.node_state(nid) == "affordable":
			selected_id = nid
			break
	if selected_id == "":
		for n in Data.tree_nodes:
			var nid2: String = str(n.get("id", ""))
			if Game.node_state(nid2) in ["available", "maxed"]:
				selected_id = nid2
				break
	if selected_id == "":
		selected_id = "flow_well"
	if canvas != null:
		canvas.set_selected(selected_id)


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

	# ---- Toolbar -------------------------------------------------------------
	var bar := UIStyle.panel(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.86), UIStyle.LINE, 10, 14, 8)
	root.add_child(bar)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 10)
	bar.add_child(bh)
	bh.add_child(UIStyle.icon("flow", 18, UIStyle.VIOLET))
	bh.add_child(UIStyle.caps("Orrery Tree", 15, UIStyle.BONE, 700, 2))
	bh.add_child(UIStyle.vline(UIStyle.LINE, 1))
	tb_insight = UIStyle.mono("0 Insight", 15, Color("d6cbff"), 700)
	tb_insight.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tb_insight.tooltip_text = "Insight is earned from Observations, comets and Insight tricks. It buys tree ranks."
	bh.add_child(UIStyle.icon("book", 16, UIStyle.VIOLET))
	bh.add_child(tb_insight)
	tb_ranks = UIStyle.mono("0 ranks", 12, UIStyle.MUTED)
	tb_ranks.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bh.add_child(UIStyle.spacer(4, 0))
	bh.add_child(tb_ranks)
	tb_refund = UIStyle.mono("+0 refundable", 12, UIStyle.BRASS_L)
	tb_refund.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tb_refund.tooltip_text = "Every rank can be refunded for exactly what you paid, at any time."
	bh.add_child(UIStyle.spacer(4, 0))
	bh.add_child(tb_refund)
	bh.add_child(UIStyle.spacer(0, 0, true))
	bh.add_child(UIStyle.caps("Loadouts", 9, UIStyle.DIM, 600, 1))
	for i in range(3):
		var sb := UIStyle.button(SLOT_NAMES[i], "ghost", "xs")
		sb.custom_minimum_size = Vector2(40, 30)
		sb.focus_mode = Control.FOCUS_NONE
		var slot: int = i
		sb.pressed.connect(func() -> void: _open_loadout_modal(slot))
		bh.add_child(sb)
		slot_buttons.append(sb)
	btn_share = UIStyle.button("Share", "ghost", "sm", "share")
	btn_share.tooltip_text = "Copy a code for your current build"
	btn_share.pressed.connect(_share_current)
	bh.add_child(btn_share)
	btn_import = UIStyle.button("Import", "ghost", "sm", "arrow_down")
	btn_import.tooltip_text = "Load a build from a share code"
	btn_import.pressed.connect(_import_build)
	bh.add_child(btn_import)
	btn_respec = UIStyle.button("Respec", "gold_outline", "sm", "reset")
	btn_respec.tooltip_text = "Refund every rank for full Insight"
	btn_respec.pressed.connect(_confirm_respec)
	bh.add_child(btn_respec)

	# ---- Body ----------------------------------------------------------------
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)

	var tree_panel := UIStyle.panel(Color(UIStyle.DEEP.r, UIStyle.DEEP.g, UIStyle.DEEP.b, 0.55), Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.8), 10, 6, 6)
	tree_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(tree_panel)
	tree_scroll = ScrollContainer.new()
	tree_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	tree_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	UIStyle.style_scroll(tree_scroll, UIStyle.VIOLET)
	tree_panel.add_child(tree_scroll)
	canvas = TreeCanvas.new()
	tree_scroll.add_child(canvas)
	canvas.node_selected.connect(_on_node_selected)
	canvas.node_double_clicked.connect(_buy_one)
	canvas.node_refund_requested.connect(_refund_selected)

	# ---- Inspector -----------------------------------------------------------
	var inspector := UIStyle.panel(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.9), UIStyle.LINE, 10, 14, 14)
	inspector.custom_minimum_size = Vector2(INSPECT_W, 0)
	inspector.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(inspector)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 10)
	inspector.add_child(iv)
	insp_scroll = ScrollContainer.new()
	insp_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIStyle.style_scroll(insp_scroll, UIStyle.BRASS)
	iv.add_child(insp_scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_scroll.add_child(inner)

	ins_empty = VBoxContainer.new()
	ins_empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ins_empty.add_theme_constant_override("separation", 10)
	inner.add_child(ins_empty)
	var empty_icon := UIStyle.icon("orrery", 46, UIStyle.DIM)
	ins_empty.add_child(empty_icon)
	var empty_title := UIStyle.label("Inspect a node", 19, UIStyle.BONE, "display", 600)
	empty_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ins_empty.add_child(empty_title)
	var empty_text := UIStyle.label("Select any node in the Orrery Tree to read its effects, preview the next rank and inscribe it with Insight.", 13, UIStyle.MUTED)
	empty_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ins_empty.add_child(empty_text)

	ins_detail = VBoxContainer.new()
	ins_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ins_detail.add_theme_constant_override("separation", 9)
	inner.add_child(ins_detail)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	ins_detail.add_child(head)
	ins_icon_frame = UIStyle.icon_frame("star", UIStyle.VIOLET, 56, 32)
	head.add_child(ins_icon_frame)
	ins_icon = ins_icon_frame.get_child(0)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 1)
	head.add_child(hv)
	ins_branch = UIStyle.caps("", 9, UIStyle.VIOLET, 700, 2)
	hv.add_child(ins_branch)
	ins_name = UIStyle.label("", 19, UIStyle.BONE, "display", 700)
	ins_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(ins_name)
	ins_rank = UIStyle.mono("", 11, UIStyle.MUTED, 600)
	hv.add_child(ins_rank)
	ins_bar = UIStyle.bar(0.0, UIStyle.VIOLET, 4)
	ins_detail.add_child(ins_bar)
	ins_detail.add_child(UIStyle.hline(UIStyle.LINE_SOFT))
	ins_desc = UIStyle.label("", 14, UIStyle.BONE)
	ins_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ins_detail.add_child(ins_desc)
	ins_req = UIStyle.label("", 12, UIStyle.GOLD)
	ins_req.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ins_detail.add_child(ins_req)
	ins_contrib_panel = UIStyle.panel(Color(0.04, 0.06, 0.11, 0.7), Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.7), 7, 10, 8)
	ins_detail.add_child(ins_contrib_panel)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 4)
	ins_contrib_panel.add_child(cv)
	cv.add_child(UIStyle.caps("Contribution", 9, UIStyle.MUTED, 700, 1))
	ins_contrib = UIStyle.rich("", 12, UIStyle.BONE)
	ins_contrib.custom_minimum_size = Vector2(INSPECT_W - 60, 0)
	cv.add_child(ins_contrib)
	ins_lore = UIStyle.label("", 12, UIStyle.DIM)
	ins_lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ins_detail.add_child(ins_lore)

	# ---- Inspector footer (always visible) ----------------------------------
	iv.add_child(UIStyle.hline(UIStyle.LINE_SOFT))
	var cost_row := HBoxContainer.new()
	cost_row.add_theme_constant_override("separation", 6)
	iv.add_child(cost_row)
	ins_cost_icon = UIStyle.icon("book", 15, UIStyle.VIOLET)
	cost_row.add_child(ins_cost_icon)
	ins_cost = UIStyle.mono("Next rank: —", 14, UIStyle.BONE, 600)
	ins_cost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cost_row.add_child(ins_cost)
	ins_tip = UIStyle.label("Full refund, always", 11, UIStyle.DIM)
	cost_row.add_child(ins_tip)
	ins_buy = UIStyle.button("Inscribe", "primary", "md")
	ins_buy.pressed.connect(func() -> void: _buy_one(selected_id))
	iv.add_child(ins_buy)
	ins_buy_max = UIStyle.button("Max", "gold_outline", "sm")
	ins_buy_max.pressed.connect(_buy_max)
	iv.add_child(ins_buy_max)
	ins_refund = UIStyle.button("Refund", "ghost", "sm", "reset")
	ins_refund.pressed.connect(func() -> void: _refund_selected(selected_id))
	iv.add_child(ins_refund)


# ---------------------------------------------------------------------------
#  Actions
# ---------------------------------------------------------------------------

func _on_node_selected(id: String) -> void:
	if id == "":
		return
	selected_id = id
	canvas.set_selected(id)
	_refresh_inspector()


func _select_default_if_needed() -> void:
	_ensure_selection()
	canvas.set_selected(selected_id)


func _buy_one(id: String) -> void:
	if id == "":
		return
	var bought: int = Game.buy_node(id, 1)
	if bought > 0:
		var n: Dictionary = Data.get_tree_node(id)
		var mx: int = Game.node_max_rank(id)
		var is_maxed: bool = mx != -1 and Game.node_ranks(id) >= mx
		Audio.play("node_max" if is_maxed else "node", -3.0)
		canvas.pulse_node(id)
		if is_maxed and bool(n.get("capstone", false)):
			Overlay.toast("Capstone inscribed: %s" % str(n.get("name", "")), "achievement", "key")
		_flash_inspector()
		_dirty = true
		_refresh_all()
	else:
		Audio.play("error", -8.0, 1.0, 0.1)


func _buy_max() -> void:
	if selected_id == "":
		return
	var count: int = Game.buy_node_max(selected_id)
	if count > 0:
		Audio.play("node_max", -3.0)
		canvas.pulse_node(selected_id)
		Overlay.toast("+%d rank%s inscribed" % [count, "s" if count != 1 else ""], "violet", "book")
		_flash_inspector()
		_dirty = true
		_refresh_all()
	else:
		Audio.play("error", -8.0, 1.0, 0.1)


func _refund_selected(id: String) -> void:
	if id == "":
		id = selected_id
	if id == "":
		return
	var rank: int = Game.node_ranks(id)
	if rank <= 0:
		Audio.play("error", -8.0, 1.0, 0.1)
		return
	var value: float = Game.refund_node(id)
	if value > 0.0:
		Audio.play("refund", -4.0)
		canvas.pulse_node(id)
		_dirty = true
		_refresh_all()


func _confirm_respec() -> void:
	if Game.tree_ranks_total <= 0:
		return
	var total: float = Game.tree_total_refund()
	var notation: String = str(Game.settings.get("notation", "named"))
	Overlay.confirm({
		"title": "Respec the Orrery Tree?",
		"kicker": "Full refund",
		"icon": "reset",
		"accent": UIStyle.GOLD,
		"confirm_variant": "primary",
		"confirm_text": "Refund everything",
		"body": "This removes every inscribed rank ([b]%d[/b]) and returns [color=#d9a24b][b]%s Insight[/b][/color] to you. Loadouts you have saved are not touched.\n\nNothing is lost — you can spend the Insight again immediately." % [Game.tree_ranks_total, Num.fmt(total, notation)],
		"on_confirm": func() -> void:
			var got: float = Game.respec_tree()
			if got > 0.0:
				Audio.play("respec", -2.0)
				Overlay.flash(UIStyle.VIOLET, 0.4, 0.2)
				Overlay.toast("Tree respecced: +%s Insight refunded" % Num.fmt(got, notation), "violet", "book")
				_dirty = true
				_refresh_all(),
	})


func _share_current() -> void:
	if Game.tree_ranks_total <= 0:
		Overlay.toast("Inscribe at least one rank before sharing a build.", "warn")
		return
	Overlay.code_dialog({
		"title": "Share this build",
		"kicker": "Orrery Tree build code",
		"icon": "share",
		"accent": UIStyle.TEAL,
		"description": "Anyone can paste this code into Import Build and, if they have the Insight, inscribe the exact same tree.",
		"code": Game.encode_build(),
		"editable": false,
	})


func _import_build() -> void:
	Overlay.code_dialog({
		"title": "Import a build",
		"kicker": "Orrery Tree build code",
		"icon": "arrow_down",
		"accent": UIStyle.TEAL,
		"description": "Paste a build code below. Your current tree is refunded in full first, so you only need enough Insight to cover the difference. If the build cannot be placed, nothing changes.",
		"code": "",
		"editable": true,
		"submit_text": "Import build",
		"on_submit": func(code: String) -> bool:
			var ranks: Dictionary = Game.decode_build(code)
			if ranks.is_empty():
				Overlay.toast("That build code could not be read.", "error")
				Audio.play("error", -6.0)
				return false
			if Game.apply_tree_build(ranks):
				Audio.play("node_max", -3.0)
				Overlay.flash(UIStyle.TEAL, 0.35, 0.18)
				Overlay.toast("Build imported.", "good", "check")
				_dirty = true
				_refresh_all()
				return true
			Overlay.toast("Not enough Insight (or the build needs a prerequisite first). Nothing was changed.", "error")
			Audio.play("error", -6.0)
			return false,
	})


func _open_loadout_modal(slot: int) -> void:
	var ranks: Dictionary = Game.loadouts[slot] if slot < Game.loadouts.size() else {}
	var notation: String = str(Game.settings.get("notation", "named"))
	var slot_name: String = SLOT_NAMES[slot]
	var count: int = 0
	var lines: Array = []
	for b in Data.branches:
		var bid: String = str(b.get("id", ""))
		var br: int = 0
		for nid in ranks.keys():
			var n: Dictionary = Data.get_tree_node(str(nid))
			if str(n.get("branch", "")) == bid:
				br += int(ranks[nid])
		if br > 0:
			count += br
			var col: Color = UIStyle.branch_color(bid)
			lines.append("[color=#%s]%s[/color] — %d ranks" % [col.to_html(false), str(b.get("name", bid)), br])
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.custom_minimum_size = Vector2(500, 0)
	var buttons: Array = []
	if ranks.is_empty():
		var empty := UIStyle.label("No build is saved in this slot yet. Save your current tree here to switch back to it with one click.", 14, UIStyle.MUTED)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(empty)
	else:
		var cost: float = Game.loadout_cost(ranks)
		var refund: float = Game.tree_total_refund()
		var budget: float = Game.insight + refund
		var feasible: bool = cost <= budget + 0.001
		var summary := UIStyle.rich("[b]%d ranks[/b] across the Orrery Tree\n%s\n\nBuild value: [color=#d9a24b]%s Insight[/color]\nYour Insight + current tree refund: [color=#d9a24b]%s Insight[/color]" % [count, "\n".join(PackedStringArray(lines)), Num.fmt(cost, notation), Num.fmt(budget, notation)], 14, UIStyle.BONE)
		body.add_child(summary)
		if not feasible:
			var warn := UIStyle.label("You need %s more Insight to run this build." % Num.fmt(cost - budget, notation), 13, UIStyle.GOLD)
			warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body.add_child(warn)
		buttons.append({
			"text": "Apply build", "variant": "teal_solid", "icon": "check", "disabled": not feasible, "default": true,
			"action": func() -> void:
				if Game.apply_loadout(slot):
					Audio.play("node_max", -3.0)
					Overlay.flash(UIStyle.TEAL, 0.35, 0.18)
					Overlay.toast("Loadout %s applied." % slot_name, "good", "check")
					_dirty = true
					_refresh_all()
				else:
					Overlay.toast("That loadout could not be applied with your current Insight.", "error")
					Audio.play("error", -6.0),
		})
		buttons.append({
			"text": "Share code", "variant": "ghost", "icon": "share",
			"action": func() -> void:
				var code: String = Game.share_loadout(slot)
				Overlay.code_dialog({
					"title": "Share Loadout %s" % slot_name, "kicker": "Orrery Tree build code", "icon": "share", "accent": UIStyle.TEAL,
					"description": "Paste this into Import Build to recreate the loadout.", "code": code, "editable": false,
				}),
		})
		buttons.append({
			"text": "Clear slot", "variant": "danger",
			"action": func() -> void:
				Overlay.confirm({
					"title": "Clear Loadout %s?" % slot_name, "icon": "warning", "accent": UIStyle.VERMILION,
					"confirm_text": "Clear slot", "body": "The saved build in this slot will be removed. Your active tree is not affected.",
					"on_confirm": func() -> void:
						Game.clear_loadout(slot)
						Audio.play("refund", -4.0)
						_dirty = true
						_refresh_all(),
				}),
		})
	buttons.append({
		"text": "Overwrite with current tree" if not ranks.is_empty() else "Save current tree here",
		"variant": "primary" if ranks.is_empty() else "ghost", "icon": "save", "close": true,
		"action": func() -> void:
			if Game.tree_ranks_total <= 0:
				Overlay.toast("Your tree is empty — inscribe some ranks first.", "warn")
				return
			Game.save_loadout(slot)
			Audio.play("node", -4.0)
			Overlay.toast("Saved current tree to Loadout %s." % slot_name, "good", "save")
			_dirty = true
			_refresh_all(),
	})
	buttons.append({"text": "Close", "variant": "quiet", "close": true})
	Overlay.show_modal({
		"title": "Loadout %s" % slot_name,
		"kicker": "Saved tree build",
		"icon": "save",
		"accent": UIStyle.TEAL,
		"body": body,
		"buttons": buttons,
		"width": 600,
	})


func _flash_inspector() -> void:
	# Small module highlight on the inspector icon frame.
	if ins_icon_frame == null:
		return
	ins_icon_frame.pivot_offset = ins_icon_frame.size * 0.5
	var tw := create_tween()
	tw.tween_property(ins_icon_frame, "scale", Vector2(1.12, 1.12), 0.08)
	tw.tween_property(ins_icon_frame, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------------------
#  Refresh
# ---------------------------------------------------------------------------

func _refresh_all() -> void:
	if not _built:
		return
	if selected_id == "" or not Data.tree_by_id.has(selected_id):
		_ensure_selection()
	_refresh_toolbar()
	_refresh_inspector()


func _refresh_toolbar() -> void:
	var notation: String = str(Game.settings.get("notation", "named"))
	tb_insight.text = "%s Insight" % Num.fmt(Game.insight, notation)
	tb_insight.add_theme_color_override("font_color", Color("d6cbff") if Game.insight >= 1.0 else UIStyle.MUTED)
	tb_ranks.text = "%d rank%s" % [Game.tree_ranks_total, "" if Game.tree_ranks_total == 1 else "s"]
	tb_refund.text = "+%s refundable" % Num.fmt(Game.tree_total_refund(), notation)
	btn_respec.disabled = Game.tree_ranks_total <= 0
	for i in range(slot_buttons.size()):
		var b: Button = slot_buttons[i]
		var ranks: Dictionary = Game.loadouts[i]
		var has: bool = not ranks.is_empty()
		var want_text: String = SLOT_NAMES[i] + (" ●" if has else "")
		var want_variant: String = "primary_soft" if has else "ghost"
		if b.get_meta("variant", "") != want_variant or b.text != want_text:
			UIStyle.refresh_button_style(b, want_variant, "xs")
			b.text = want_text
		var n: int = 0
		for k in ranks.keys():
			n += int(ranks[k])
		b.tooltip_text = ("Loadout %s: %d ranks saved" % [SLOT_NAMES[i], n]) if has else ("Loadout %s: empty — click to save your current tree" % SLOT_NAMES[i])


func _refresh_inspector() -> void:
	var has_sel: bool = selected_id != "" and Data.tree_by_id.has(selected_id)
	ins_empty.visible = not has_sel
	ins_detail.visible = has_sel
	ins_buy.visible = has_sel
	ins_buy_max.visible = has_sel
	ins_refund.visible = has_sel
	ins_cost.visible = has_sel
	ins_cost_icon.visible = has_sel
	ins_tip.visible = has_sel
	if not has_sel:
		return
	var notation: String = str(Game.settings.get("notation", "named"))
	var n: Dictionary = Data.get_tree_node(selected_id)
	var bid: String = str(n.get("branch", ""))
	var b: Dictionary = Data.get_branch(bid)
	var color: Color = UIStyle.colorblind_color(UIStyle.branch_color(bid))
	var state: String = Game.node_state(selected_id)
	var rank: int = Game.node_ranks(selected_id)
	var mx: int = Game.node_max_rank(selected_id)
	var infinite: bool = mx == -1
	var capstone: bool = bool(n.get("capstone", false))

	ins_icon.texture = UIStyle.icon_tex(str(n.get("icon", "star")))
	ins_icon.modulate = color.lerp(Color.WHITE, 0.15)
	ins_icon_frame.add_theme_stylebox_override("panel", UIStyle.sb_full(Color(color.r, color.g, color.b, 0.12), Color(color.r, color.g, color.b, 0.5), 1, 9, 0, 0, 0, 0))
	var tier: int = int(n.get("tier", 0))
	var kind_txt: String = "Capstone" if capstone else ("Infinite" if infinite else "Tier %d" % tier)
	ins_branch.text = "%s  ·  %s" % [str(b.get("name", bid)).to_upper(), kind_txt.to_upper()]
	ins_branch.add_theme_color_override("font_color", color.lerp(Color.WHITE, 0.15))
	ins_name.text = str(n.get("name", ""))
	if infinite:
		ins_rank.text = "Infinite rank  ·  currently %d" % rank
		ins_bar.value = 1.0
	else:
		ins_rank.text = "Rank %d of %d%s" % [rank, mx, "  ·  Fully inscribed" if state == "maxed" else ""]
		ins_bar.value = float(rank) / float(maxi(mx, 1))
	UIStyle.set_bar_color(ins_bar, UIStyle.GOLD if state == "maxed" else color)
	ins_desc.text = str(n.get("desc", ""))
	ins_lore.text = "“%s”" % str(n.get("lore", "")) if str(n.get("lore", "")) != "" else ""

	# Prerequisites
	var req_txt: String = ""
	if state == "locked":
		var reason: String = Game.node_locked_reason(selected_id)
		req_txt = "Locked — %s." % reason
		for pre in n.get("prereq", []):
			var pn: Dictionary = Data.get_tree_node(str(pre))
			req_txt += "\nRequires: %s" % str(pn.get("name", str(pre)))
		ins_req.visible = true
		ins_req.text = req_txt
		ins_req.add_theme_color_override("font_color", UIStyle.GOLD)
	else:
		ins_req.visible = false

	# Contribution preview
	var lines: Array = []
	for ef in n.get("effects", []):
		var stat: String = str(ef.get("stat", ""))
		var val: float = float(ef.get("value", 0.0))
		var cur: float = 0.0
		if stat.begins_with("gen_"):
			cur = float(Game.gen_bonus.get(stat.substr(4), 0.0))
		else:
			cur = float(Game.bonuses.get(stat, 0.0))
		if stat in ["auto_wind", "auto_claim", "autobuy_fast"]:
			if cur + val > 0.0:
				lines.append("[color=#5fd6c8]Next[/color] %s" % UIStyle.describe_stat(stat, cur + val))
			else:
				lines.append("[color=#6b7a94]Inactive[/color]")
			continue
		var nxt: float = cur + (val if state != "maxed" else 0.0)
		if state == "maxed":
			lines.append("[color=#9aa8be]Now[/color] %s" % UIStyle.describe_stat(stat, cur))
		elif rank == 0:
			lines.append("[color=#9aa8be]Next rank[/color] %s" % UIStyle.describe_stat(stat, cur + val))
		else:
			lines.append("[color=#9aa8be]Now[/color] %s\n[color=#5fd6c8]Next[/color] %s" % [UIStyle.describe_stat(stat, cur), UIStyle.describe_stat(stat, nxt)])
	ins_contrib.text = "\n".join(PackedStringArray(lines))

	# Cost + buttons
	var cost: float = Game.tree_node_cost(selected_id)
	var maxed: bool = state == "maxed"
	if maxed:
		if capstone:
			ins_cost.text = "Capstone complete"
		elif infinite:
			ins_cost.text = "Next rank: %s Insight" % Num.fmt(cost, notation)
		else:
			ins_cost.text = "Fully inscribed"
		ins_buy.text = "Complete"
		ins_buy.disabled = true
		ins_cost.add_theme_color_override("font_color", UIStyle.GOLD)
	else:
		ins_cost.text = "Next rank: %s Insight" % Num.fmt(cost, notation)
		ins_cost.add_theme_color_override("font_color", UIStyle.BRASS_L if Game.insight >= cost else UIStyle.MUTED)
		ins_buy.text = "Inscribe  ·  %s" % Num.fmt(cost, notation)
		ins_buy.disabled = state != "affordable" or Game.insight < cost
	# Max button
	var can_max: int = Game.max_affordable_node_ranks(selected_id)
	if can_max <= 0 or maxed:
		ins_buy_max.disabled = true
		if maxed and not infinite:
			ins_buy_max.text = "Maxed"
		else:
			ins_buy_max.text = "Max affordable"
	else:
		ins_buy_max.disabled = false
		var cost_max: float = 0.0
		var r0: int = rank
		for k in range(can_max):
			cost_max += ceilf(float(n.get("base_cost", 1.0)) * pow(float(n.get("cost_growth", 1.3)), float(r0 + k)))
		ins_buy_max.text = "Inscribe ×%d  ·  %s" % [can_max, Num.fmt(cost_max, notation)]
	ins_refund.disabled = rank <= 0
	ins_refund.text = "Refund  +%s Insight" % Num.fmt(Game.tree_refund_value(selected_id), notation) if rank > 0 else "Nothing to refund"


func on_show() -> void:
	_ensure_selection()
	if canvas != null:
		canvas.set_selected(selected_id)
	_dirty = false
	# Rebuild if the text scale changed fonts on dynamically-created labels.
	_refresh_all()


func on_settings_changed() -> void:
	_dirty = true
	_refresh_all()
