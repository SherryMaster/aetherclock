extends CanvasLayer
## Autoload `Overlay` — toasts, modal dialogs, full-screen flashes and screen
## shake live on their own high canvas layer so every view can use them without
## knowing about the main shell.

var root: Control
var flash_rect: ColorRect
var toast_root: VBoxContainer
var modal_layer: Control
var modal_backdrop: ColorRect
var modal_center: CenterContainer
var modal_panel: PanelContainer
var modal_box: VBoxContainer
var shake_target: Control
var _shake: float = 0.0
var _shake_active: bool = false
var _modal_open: bool = false
var _modal_dismissible: bool = true
var _modal_on_close: Callable = Callable()
var _modal_busy: bool = false


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.name = "OverlayRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	flash_rect = ColorRect.new()
	flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash_rect)

	toast_root = VBoxContainer.new()
	toast_root.anchor_left = 1.0
	toast_root.anchor_right = 1.0
	toast_root.anchor_top = 0.0
	toast_root.anchor_bottom = 0.0
	toast_root.offset_left = -446.0
	toast_root.offset_right = -16.0
	toast_root.offset_top = 104.0
	toast_root.offset_bottom = 500.0
	toast_root.alignment = BoxContainer.ALIGNMENT_BEGIN
	toast_root.add_theme_constant_override("separation", 8)
	toast_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_root)

	modal_layer = Control.new()
	modal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_layer.visible = false
	modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(modal_layer)
	modal_backdrop = ColorRect.new()
	modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_backdrop.color = Color(0.02, 0.03, 0.06, 0.78)
	modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_layer.add_child(modal_backdrop)
	modal_center = CenterContainer.new()
	modal_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal_layer.add_child(modal_center)
	modal_panel = UIStyle.floating_panel(Color("0f1726fa"), UIStyle.BRASS_D, 12, 26, 22)
	modal_panel.add_child(UIStyle.spacer(580, 0))
	modal_center.add_child(modal_panel)
	modal_box = VBoxContainer.new()
	modal_box.add_theme_constant_override("separation", 14)
	modal_panel.add_child(modal_box)
	modal_layer.visible = false


func _process(delta: float) -> void:
	if _shake > 0.01 and shake_target != null and is_instance_valid(shake_target):
		_shake_active = true
		var s: float = _shake
		shake_target.position = Vector2(randf_range(-s, s), randf_range(-s, s) * 0.7)
		_shake = lerpf(_shake, 0.0, clampf(delta * 10.0, 0.0, 1.0))
	elif _shake_active:
		_shake_active = false
		_shake = 0.0
		if shake_target != null and is_instance_valid(shake_target):
			shake_target.position = Vector2.ZERO


func apply_text_scale(scale: float) -> void:
	UIStyle.apply_text_scale(root, scale)


func set_shake_target(ctrl: Control) -> void:
	shake_target = ctrl


func shake(amount: float) -> void:
	if bool(Game.settings.get("reduced_motion", false)) or not bool(Game.settings.get("screen_shake", true)):
		return
	_shake = minf(16.0, _shake + amount)


func flash(color: Color = UIStyle.BRASS_HI, duration: float = 0.5, max_alpha: float = 0.45) -> void:
	if bool(Game.settings.get("reduced_motion", false)):
		return
	flash_rect.color = Color(color.r, color.g, color.b, max_alpha)
	var tw := create_tween()
	tw.tween_property(flash_rect, "color:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------------------
#  Toasts
# ---------------------------------------------------------------------------

func toast(text: String, kind: String = "info", icon_name: String = "") -> void:
	if toast_root == null:
		return
	while toast_root.get_child_count() >= 5:
		var old: Node = toast_root.get_child(0)
		toast_root.remove_child(old)
		old.queue_free()
	var col: Color = UIStyle.TEAL
	if kind == "good":
		col = UIStyle.GREEN
	elif kind == "warn":
		col = UIStyle.GOLD
	elif kind == "error":
		col = UIStyle.VERMILION
	elif kind == "achievement":
		col = UIStyle.GOLD
	elif kind == "brass":
		col = UIStyle.BRASS_L
	elif kind == "violet":
		col = UIStyle.VIOLET
	if icon_name == "":
		match kind:
			"error":
				icon_name = "warning"
			"achievement":
				icon_name = "trophy"
			"warn":
				icon_name = "warning"
			"good":
				icon_name = "check"
			_:
				icon_name = "info"
	var p := PanelContainer.new()
	var s := UIStyle.sb_full(Color("111a2bf2"), Color(col.r, col.g, col.b, 0.55), 1, 8, 12, 9, 14, 10)
	s.border_width_left = 3
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 10
	s.shadow_offset = Vector2(0, 4)
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.modulate.a = 0.0
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var ic := UIStyle.icon(icon_name, 18, col)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var l := UIStyle.label(text, 13, UIStyle.BONE, "body", 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size = Vector2(360, 0)
	h.add_child(l)
	toast_root.add_child(p)
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.16)
	tw.tween_interval(3.4 if kind != "achievement" else 4.4)
	tw.tween_property(p, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func() -> void:
		if is_instance_valid(p):
			p.queue_free()
	)


# ---------------------------------------------------------------------------
#  Modal dialogs
# ---------------------------------------------------------------------------

func is_modal_open() -> bool:
	return _modal_open


func _unhandled_input(event: InputEvent) -> void:
	if _modal_open and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if _modal_dismissible:
			close_modal()
			get_viewport().set_input_as_handled()


func show_modal(opts: Dictionary) -> void:
	# Replace any current dialog immediately.
	_modal_open = false
	for c in modal_box.get_children():
		modal_box.remove_child(c)
		c.queue_free()
	var accent: Color = opts.get("accent", UIStyle.BRASS)
	var title: String = str(opts.get("title", ""))
	var kicker: String = str(opts.get("kicker", ""))
	var icon_name: String = str(opts.get("icon", ""))
	var width: int = int(opts.get("width", 580))
	_modal_dismissible = bool(opts.get("dismissible", true))
	_modal_on_close = opts.get("on_close", Callable())
	modal_panel.add_theme_stylebox_override("panel", _modal_style(accent))
	modal_panel.get_child(0).custom_minimum_size = Vector2(width, 0)

	# Header
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	modal_box.add_child(head)
	if icon_name != "":
		var frame := UIStyle.icon_frame(icon_name, accent, 50, 28)
		head.add_child(frame)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 2)
	head.add_child(hv)
	if kicker != "":
		hv.add_child(UIStyle.caps(kicker, 10, accent, 700, 2))
	if title != "":
		var tl := UIStyle.label(title, 25, UIStyle.BONE, "display", 700)
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hv.add_child(tl)
	if _modal_dismissible:
		var xbtn := UIStyle.icon_button("close", 34, "Close", "quiet")
		xbtn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		xbtn.pressed.connect(func() -> void: close_modal())
		head.add_child(xbtn)
	modal_box.add_child(UIStyle.hline(Color(accent.r, accent.g, accent.b, 0.3)))
	if bool(opts.get("divider", false)):
		modal_box.add_child(UIStyle.hline(UIStyle.LINE_SOFT))

	# Body
	var body: Variant = opts.get("body", null)
	if body != null:
		if body is String:
			var r := UIStyle.rich(str(body), 14, UIStyle.MUTED)
			r.custom_minimum_size = Vector2(width - 20, 0)
			modal_box.add_child(r)
		elif body is Control:
			var ctrl: Control = body
			if bool(opts.get("scroll", false)):
				var sc := ScrollContainer.new()
				sc.custom_minimum_size = Vector2(0, float(opts.get("max_height", 420)))
				sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
				UIStyle.style_scroll(sc, accent)
				ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				sc.add_child(ctrl)
				modal_box.add_child(sc)
			else:
				modal_box.add_child(ctrl)

	# Footer buttons
	var buttons: Array = opts.get("buttons", [])
	if not buttons.is_empty():
		modal_box.add_child(UIStyle.hline(UIStyle.LINE_SOFT))
		var foot := HBoxContainer.new()
		foot.alignment = BoxContainer.ALIGNMENT_END
		foot.add_theme_constant_override("separation", 10)
		modal_box.add_child(foot)
		for bdef in buttons:
			var b: Button = UIStyle.button(str(bdef.get("text", "OK")), str(bdef.get("variant", "ghost")), str(bdef.get("size", "md")), str(bdef.get("icon", "")))
			b.disabled = bool(bdef.get("disabled", false))
			var action: Callable = bdef.get("action", Callable())
			var should_close: bool = bool(bdef.get("close", true))
			b.pressed.connect(func() -> void:
				Audio.play("click", -4.0)
				if should_close:
					close_modal()
				if action.is_valid():
					action.call()
			)
			foot.add_child(b)
			if bool(bdef.get("default", false)):
				b.call_deferred("grab_focus")

	modal_layer.visible = true
	modal_layer.modulate.a = 0.0
	modal_panel.scale = Vector2(0.96, 0.96)
	_modal_open = true
	_modal_busy = false
	await get_tree().process_frame
	if not _modal_open:
		return
	modal_panel.pivot_offset = modal_panel.size * 0.5
	var tw := create_tween().set_parallel(true)
	tw.tween_property(modal_layer, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(modal_panel, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _modal_style(accent: Color) -> StyleBoxFlat:
	var s := UIStyle.sb_full(Color("0f1726fb"), Color(accent.r, accent.g, accent.b, 0.55), 1, 12, 26, 20, 26, 22)
	s.border_width_top = 2
	s.shadow_color = Color(0, 0, 0, 0.6)
	s.shadow_size = 34
	s.shadow_offset = Vector2(0, 12)
	return s


func close_modal() -> void:
	if not _modal_open:
		return
	_modal_open = false
	modal_layer.visible = false
	var cb: Callable = _modal_on_close
	_modal_on_close = Callable()
	if cb.is_valid():
		cb.call()


func confirm(opts: Dictionary) -> void:
	# opts: title, kicker, body, confirm_text, cancel_text, accent, icon, on_confirm, width
	var accent: Color = opts.get("accent", UIStyle.VERMILION)
	var body_text: String = str(opts.get("body", ""))
	var confirm_text: String = str(opts.get("confirm_text", "Confirm"))
	var cancel_text: String = str(opts.get("cancel_text", "Cancel"))
	var on_confirm: Callable = opts.get("on_confirm", Callable())
	show_modal({
		"title": str(opts.get("title", "Are you sure?")),
		"kicker": str(opts.get("kicker", "")),
		"icon": str(opts.get("icon", "warning")),
		"accent": accent,
		"body": body_text,
		"width": int(opts.get("width", 560)),
		"dismissible": true,
		"buttons": [
			{"text": cancel_text, "variant": "ghost", "close": true, "default": true},
			{"text": confirm_text, "variant": str(opts.get("confirm_variant", "danger_solid")), "close": true, "action": on_confirm},
		],
	})


func info(title: String, body_text: String, kicker: String = "", icon_name: String = "info", accent: Color = UIStyle.BRASS, buttons: Array = []) -> void:
	var btns: Array = buttons if not buttons.is_empty() else [{"text": "Close", "variant": "ghost", "close": true, "default": true}]
	show_modal({
		"title": title, "kicker": kicker, "icon": icon_name, "accent": accent,
		"body": body_text, "buttons": btns,
	})


func copy_to_clipboard(text: String, what: String = "Copied to clipboard") -> void:
	DisplayServer.clipboard_set(text)
	toast(what, "good", "check")


## Shows a code dialog for sharing or importing. `on_submit(code)` returns true
## when the code was accepted (dialog closes), false to keep it open.
func code_dialog(opts: Dictionary) -> void:
	var width: int = int(opts.get("width", 640))
	var editable: bool = bool(opts.get("editable", false))
	var code: String = str(opts.get("code", ""))
	var accent: Color = opts.get("accent", UIStyle.TEAL)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	var desc: String = str(opts.get("description", ""))
	if desc != "":
		var dl := UIStyle.label(desc, 13, UIStyle.MUTED)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size = Vector2(width - 30, 0)
		v.add_child(dl)
	var te := TextEdit.new()
	te.text = code
	te.editable = editable
	te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	te.custom_minimum_size = Vector2(width - 30, 118)
	te.add_theme_font_override("font", UIStyle.font("mono", 500))
	te.add_theme_font_size_override("font_size", UIStyle.scaled(12))
	te.add_theme_color_override("font_color", UIStyle.BONE)
	te.add_theme_color_override("font_readonly_color", UIStyle.BRASS_L)
	te.add_theme_color_override("caret_color", accent)
	te.add_theme_color_override("selection_color", Color(accent.r, accent.g, accent.b, 0.35))
	te.add_theme_stylebox_override("normal", UIStyle.sb_full(Color(0.02, 0.03, 0.06, 0.9), Color(accent.r, accent.g, accent.b, 0.4), 1, 6, 12, 10, 12, 10))
	te.add_theme_stylebox_override("focus", UIStyle.sb_full(Color(0.02, 0.03, 0.06, 0.9), Color(accent.r, accent.g, accent.b, 0.8), 1, 6, 12, 10, 12, 10))
	v.add_child(te)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var copy_btn := UIStyle.button("Copy", "ghost", "md", "share")
	copy_btn.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(te.text)
		if editable:
			te.text = te.text  # keep focus
		toast("Copied to clipboard", "good", "check")
		Audio.play("click", -4.0)
	)
	row.add_child(copy_btn)
	var buttons: Array = []
	var submit_text: String = str(opts.get("submit_text", "Import"))
	if editable:
		buttons.append({"text": "Cancel", "variant": "ghost", "close": true})
		buttons.append({"text": submit_text, "variant": str(opts.get("submit_variant", "teal_solid")), "close": false, "default": true})
	else:
		buttons.append({"text": "Close", "variant": "ghost", "close": true, "default": true})
	if editable:
		# The footer submit button is handled specially through the modal buttons array.
		var wrapped_buttons: Array = []
		for b in buttons:
			if str(b.get("text", "")) == submit_text:
				wrapped_buttons.append({
					"text": submit_text, "variant": b["variant"], "close": false, "default": true,
					"action": func() -> void:
						var cb: Callable = opts.get("on_submit", Callable())
						if cb.is_valid() and bool(cb.call(te.text)):
							close_modal()
				})
			else:
				wrapped_buttons.append(b)
		buttons = wrapped_buttons
	show_modal({
		"title": str(opts.get("title", "Share")),
		"kicker": str(opts.get("kicker", "")),
		"icon": str(opts.get("icon", "share")),
		"accent": accent,
		"body": v,
		"buttons": buttons,
		"width": width,
	})
	# The footer buttons were appended after the body, so re-append the copy row
	# inside the body container (it is already a child of `v`).
