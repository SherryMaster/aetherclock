class_name UIStyle
extends RefCounted
## Shared visual language for Aetherclock: palette, fonts, icons, styleboxes
## and small factory helpers so every screen speaks the same design language.
## One job per colour: brass = currency, cyan = time/selection, violet = aether,
## vermilion = irreversible actions only.

const INK := Color("0b1018")
const DEEP := Color("060910")
const PANEL := Color("131b2a")
const PANEL2 := Color("1b2537")
const PANEL3 := Color("243149")
const PANEL4 := Color("2f3f5e")
const LINE := Color("2c3a54")
const LINE_SOFT := Color("1f2a3e")
const BONE := Color("e9e0cb")
const MUTED := Color("9aa8be")
const DIM := Color("6b7a94")
const BRASS := Color("d9a24b")
const BRASS_L := Color("f2c879")
const BRASS_HI := Color("ffe8b8")
const BRASS_D := Color("8a6028")
const TEAL := Color("5fd6c8")
const TEAL_D := Color("1c6b70")
const VIOLET := Color("a58bff")
const VIOLET_D := Color("4f3a9c")
const ROSE := Color("ff7aa8")
const EMBER := Color("f0842c")
const VERMILION := Color("e2564a")
const VERMILION_D := Color("5a1f1c")
const GREEN := Color("7ed08a")
const GOLD := Color("ffd166")

const FONT_PATHS := {
	"body": "res://assets/fonts/Outfit.ttf",
	"display": "res://assets/fonts/Cinzel.ttf",
	"mono": "res://assets/fonts/JetBrainsMono.ttf",
}

static var _fonts: Dictionary = {}
static var _tex: Dictionary = {}
static var _sb_cache: Dictionary = {}
static var text_scale: float = 1.0


# ---------------------------------------------------------------------------
#  Fonts & text scale
# ---------------------------------------------------------------------------

static func font(kind: String = "body", weight: int = 400, spacing: int = 0) -> Font:
	var key: String = "%s:%d:%d" % [kind, weight, spacing]
	if _fonts.has(key):
		return _fonts[key]
	var path: String = FONT_PATHS.get(kind, FONT_PATHS["body"])
	var base: Font = load(path)
	var fv := FontVariation.new()
	fv.base_font = base
	var ts: TextServer = TextServerManager.get_primary_interface()
	if ts != null:
		fv.variation_opentype = {ts.name_to_tag("wght"): weight}
	if spacing != 0:
		fv.spacing_glyph = spacing
	_fonts[key] = fv
	return fv


static func scaled(size: int) -> int:
	return int(round(float(size) * text_scale))


static func label(text: String, size: int = 15, color: Color = BONE, kind: String = "body", weight: int = 400, spacing: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(kind, weight, spacing))
	l.add_theme_font_size_override("font_size", scaled(size))
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_meta("base_size", size)
	l.set_meta("font_kind", kind)
	l.set_meta("font_weight", weight)
	l.set_meta("font_spacing", spacing)
	return l


static func caps(text: String, size: int = 12, color: Color = BRASS_L, weight: int = 600, spacing: int = 2) -> Label:
	var l := label(text.to_upper(), size, color, "display", weight, spacing)
	l.set_meta("caps", true)
	return l


static func mono(text: String, size: int = 14, color: Color = BONE, weight: int = 500) -> Label:
	return label(text, size, color, "mono", weight)


static func rich(text: String, size: int = 14, color: Color = BONE, kind: String = "body", weight: int = 400) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", font(kind, weight))
	r.add_theme_font_override("bold_font", font(kind, 700))
	r.add_theme_font_override("italics_font", font(kind, weight))
	r.add_theme_font_size_override("normal_font_size", scaled(size))
	r.add_theme_font_size_override("bold_font_size", scaled(size))
	r.add_theme_color_override("default_color", color)
	r.text = text
	r.set_meta("base_size", size)
	return r


static func apply_text_scale(node: Node, scale: float) -> void:
	text_scale = scale
	if node is Control:
		var c: Control = node
		if c.has_meta("base_size"):
			var base: int = int(c.get_meta("base_size"))
			if c.has_meta("caps") and bool(c.get_meta("caps")):
				c.add_theme_font_size_override("font_size", int(round(float(base) * scale)))
			else:
				c.add_theme_font_size_override("font_size", scaled(base))
	for child in node.get_children():
		apply_text_scale(child, scale)


# ---------------------------------------------------------------------------
#  Textures
# ---------------------------------------------------------------------------

static func tex(path: String) -> Texture2D:
	if _tex.has(path):
		return _tex[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path)
	_tex[path] = t
	return t


static func icon_tex(key: String) -> Texture2D:
	return tex("res://assets/icons/%s.png" % key)


static func icon(key: String, px: int = 24, color: Color = Color.WHITE) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = icon_tex(key)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(px, px)
	tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.modulate = color
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


# ---------------------------------------------------------------------------
#  Style boxes
# ---------------------------------------------------------------------------

static func sb(bg: Color, border: Color = Color(0, 0, 0, 0), bw: int = 1, radius: int = 6, pad_h: float = 0.0, pad_v: float = 0.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw if border.a > 0.0 else 0)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s


static func sb_full(bg: Color, border: Color, border_w: int, radius: int, l: float, t: float, r: float, b: float) -> StyleBoxFlat:
	var s := sb(bg, border, border_w, radius)
	s.content_margin_left = l
	s.content_margin_top = t
	s.content_margin_right = r
	s.content_margin_bottom = b
	return s


static func panel(bg: Color = Color("131b2ae6"), border: Color = LINE, radius: int = 8, pad_h: float = 16.0, pad_v: float = 14.0, border_w: int = 1) -> PanelContainer:
	var p := PanelContainer.new()
	var s := sb_full(bg, border, border_w, radius, pad_h, pad_v, pad_h, pad_v)
	p.add_theme_stylebox_override("panel", s)
	return p


static func floating_panel(bg: Color = Color("101826fa"), border: Color = BRASS_D, radius: int = 10, pad_h: float = 24.0, pad_v: float = 20.0) -> PanelContainer:
	var p := panel(bg, border, radius, pad_h, pad_v)
	var s: StyleBoxFlat = p.get_theme_stylebox("panel")
	s.shadow_color = Color(0, 0, 0, 0.55)
	s.shadow_size = 28
	s.shadow_offset = Vector2(0, 10)
	return p


static func hline(color: Color = LINE, thickness: int = 1) -> ColorRect:
	var cr := ColorRect.new()
	cr.color = color
	cr.custom_minimum_size = Vector2(0, thickness)
	cr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return cr


static func vline(color: Color = LINE, thickness: int = 1) -> ColorRect:
	var cr := ColorRect.new()
	cr.color = color
	cr.custom_minimum_size = Vector2(thickness, 0)
	cr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return cr


static func spacer(w: float = 0.0, h: float = 0.0, expand: bool = false) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func margin(child: Control, l: int = 0, t: int = 0, r: int = 0, b: int = 0) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_bottom", b)
	if child != null:
		m.add_child(child)
	return m


static func chip(text: String, color: Color = TEAL, size: int = 11) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb_full(Color(color.r, color.g, color.b, 0.13), Color(color.r, color.g, color.b, 0.45), 1, 20, 9.0, 2.0, 9.0, 3.0))
	var l := caps(text, size, color, 600, 1)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func bar(value: float, color: Color = BRASS, height: int = 5) -> ProgressBar:
	var b := ProgressBar.new()
	b.min_value = 0.0
	b.max_value = 1.0
	b.step = 0.0005
	b.value = clampf(value, 0.0, 1.0)
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, height)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := sb(Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), 0, height)
	var fg := sb(color, Color(0, 0, 0, 0), 0, height)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return b


static func set_bar_color(b: ProgressBar, color: Color) -> void:
	var height: int = int(b.custom_minimum_size.y)
	var fg := sb(color, Color(0, 0, 0, 0), 0, height)
	b.add_theme_stylebox_override("fill", fg)


# ---------------------------------------------------------------------------
#  Buttons
# ---------------------------------------------------------------------------

static func _btn_sb(bg: Color, border: Color, radius: int, bw: int = 1, pad_h: float = 14.0, pad_v: float = 8.0) -> StyleBoxFlat:
	return sb_full(bg, border, bw, radius, pad_h, pad_v, pad_h, pad_v)


static func style_button(b: Button, variant: String = "ghost", size: String = "md", icon_name: String = "") -> void:
	var pad_h: float = 14.0
	var pad_v: float = 8.0
	var font_size: int = 15
	var radius: int = 5
	if size == "sm":
		pad_h = 10.0
		pad_v = 5.0
		font_size = 13
		radius = 4
	elif size == "lg":
		pad_h = 22.0
		pad_v = 12.0
		font_size = 18
		radius = 6
	elif size == "xs":
		pad_h = 7.0
		pad_v = 3.0
		font_size = 12
		radius = 4
	var bg := PANEL2
	var bg_hover := PANEL3
	var bg_press := PANEL4
	var border := LINE
	var border_hover := BRASS
	var fg := BONE
	var fg_hover := Color.WHITE
	var weight: int = 600
	var kind: String = "body"
	var spacing: int = 0
	match variant:
		"primary":
			bg = BRASS
			bg_hover = BRASS_L
			bg_press = Color("c08c3a")
			border = BRASS_HI
			border_hover = BRASS_HI
			fg = Color("1b1305")
			fg_hover = Color("120c03")
			weight = 700
		"primary_soft":
			bg = Color(BRASS.r, BRASS.g, BRASS.b, 0.16)
			bg_hover = Color(BRASS.r, BRASS.g, BRASS.b, 0.30)
			bg_press = Color(BRASS.r, BRASS.g, BRASS.b, 0.4)
			border = Color(BRASS.r, BRASS.g, BRASS.b, 0.55)
			border_hover = BRASS_L
			fg = BRASS_L
			fg_hover = BRASS_HI
			weight = 600
		"teal":
			bg = Color(TEAL.r, TEAL.g, TEAL.b, 0.14)
			bg_hover = Color(TEAL.r, TEAL.g, TEAL.b, 0.28)
			bg_press = Color(TEAL.r, TEAL.g, TEAL.b, 0.4)
			border = Color(TEAL.r, TEAL.g, TEAL.b, 0.5)
			border_hover = TEAL
			fg = TEAL
			fg_hover = Color("d6fffa")
			weight = 600
		"teal_solid":
			bg = TEAL
			bg_hover = Color("8be9df")
			bg_press = Color("43b3a8")
			border = Color("c9fff8")
			border_hover = Color("e8fffc")
			fg = Color("062024")
			fg_hover = Color("031214")
			weight = 700
		"gold_outline":
			bg = Color(BRASS.r, BRASS.g, BRASS.b, 0.04)
			bg_hover = Color(BRASS.r, BRASS.g, BRASS.b, 0.16)
			bg_press = Color(BRASS.r, BRASS.g, BRASS.b, 0.26)
			border = Color(BRASS.r, BRASS.g, BRASS.b, 0.6)
			border_hover = BRASS_L
			fg = BRASS_L
			fg_hover = BRASS_HI
			weight = 600
		"quiet":
			bg = Color(0, 0, 0, 0)
			bg_hover = Color(PANEL2.r, PANEL2.g, PANEL2.b, 0.9)
			bg_press = PANEL3
			border = Color(0, 0, 0, 0)
			border_hover = LINE
			fg = MUTED
			fg_hover = BONE
			weight = 500
		"danger":
			bg = Color(VERMILION.r, VERMILION.g, VERMILION.b, 0.16)
			bg_hover = Color(VERMILION.r, VERMILION.g, VERMILION.b, 0.34)
			bg_press = Color(VERMILION.r, VERMILION.g, VERMILION.b, 0.5)
			border = Color(VERMILION.r, VERMILION.g, VERMILION.b, 0.65)
			border_hover = Color("ff7a6e")
			fg = Color("ffb3ab")
			fg_hover = Color.WHITE
			weight = 700
		"danger_solid":
			bg = VERMILION
			bg_hover = Color("f06b60")
			bg_press = Color("c4453b")
			border = Color("ff9d94")
			border_hover = Color("ffc4be")
			fg = Color("230706")
			fg_hover = Color("160303")
			weight = 700
		"violet":
			bg = Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.14)
			bg_hover = Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.28)
			bg_press = Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.4)
			border = Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.5)
			border_hover = VIOLET
			fg = Color("cfc2ff")
			fg_hover = Color("f1ecff")
			weight = 600
		"nav":
			bg = Color(0, 0, 0, 0)
			bg_hover = Color(PANEL2.r, PANEL2.g, PANEL2.b, 0.7)
			bg_press = PANEL3
			border = Color(0, 0, 0, 0)
			border_hover = Color(0, 0, 0, 0)
			fg = MUTED
			fg_hover = BONE
			weight = 600
			kind = "display"
			spacing = 1
			pad_h = 16.0
			pad_v = 9.0
			font_size = 13
			radius = 4
		_:
			pass
	b.text = b.text.to_upper() if (variant == "nav" or variant == "primary" or variant == "danger_solid" or variant == "teal_solid") else b.text
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", _btn_sb(bg, border, radius, 1, pad_h, pad_v))
	b.add_theme_stylebox_override("hover", _btn_sb(bg_hover, border_hover, radius, 1, pad_h, pad_v))
	b.add_theme_stylebox_override("pressed", _btn_sb(bg_press, border_hover, radius, 1, pad_h, pad_v))
	b.add_theme_stylebox_override("disabled", _btn_sb(Color(PANEL.r, PANEL.g, PANEL.b, 0.6), Color(LINE.r, LINE.g, LINE.b, 0.5), radius, 1, pad_h, pad_v))
	var focus_sb := _btn_sb(Color(0, 0, 0, 0), BRASS_L, radius, 2, pad_h, pad_v)
	focus_sb.draw_center = false
	b.add_theme_stylebox_override("focus", focus_sb)
	b.add_theme_stylebox_override("hover_pressed", _btn_sb(bg_press, border_hover, radius, 1, pad_h, pad_v))
	b.add_theme_font_override("font", font(kind, weight, spacing))
	b.add_theme_font_size_override("font_size", scaled(font_size))
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg_hover)
	b.add_theme_color_override("font_pressed_color", fg_hover)
	b.add_theme_color_override("font_hover_pressed_color", fg_hover)
	b.add_theme_color_override("font_focus_color", fg_hover)
	b.add_theme_color_override("font_disabled_color", Color(DIM.r, DIM.g, DIM.b, 0.6))
	b.add_theme_color_override("icon_normal_color", fg)
	b.add_theme_color_override("icon_hover_color", fg_hover)
	b.add_theme_color_override("icon_pressed_color", fg_hover)
	b.add_theme_color_override("icon_focus_color", fg_hover)
	b.add_theme_color_override("icon_disabled_color", Color(DIM.r, DIM.g, DIM.b, 0.5))
	b.set_meta("variant", variant)
	b.set_meta("base_size", font_size)
	if icon_name != "":
		b.icon = icon_tex(icon_name)
		b.add_theme_constant_override("icon_max_width", 18 if size != "lg" else 22)
		b.add_theme_constant_override("h_separation", 8)


static func button(text: String, variant: String = "ghost", size: String = "md", icon_name: String = "") -> Button:
	var b := Button.new()
	b.text = text
	style_button(b, variant, size, icon_name)
	return b


static func icon_button(icon_name: String, px: int = 36, tooltip: String = "", variant: String = "quiet") -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(px, px)
	b.tooltip_text = tooltip
	style_button(b, variant, "xs")
	b.icon = icon_tex(icon_name)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", px - 16)
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		var s: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
		if st == "focus":
			s.draw_center = false
		s.content_margin_left = 4
		s.content_margin_right = 4
		s.content_margin_top = 4
		s.content_margin_bottom = 4
		b.add_theme_stylebox_override(st, s)
	return b


static func refresh_button_style(b: Button, variant: String, size: String = "md", icon_name: String = "") -> void:
	var t: String = b.text
	style_button(b, variant, size, icon_name)
	b.text = t


static func set_button_text_size(b: Button, base: int) -> void:
	b.set_meta("base_size", base)
	b.add_theme_font_size_override("font_size", scaled(base))


## Adds a subtle animated hover tilt/scale to a button without blocking layout.
static func lively(b: Control, hover_scale: float = 1.03) -> void:
	b.mouse_entered.connect(func() -> void:
		if not b.is_inside_tree():
			return
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(hover_scale, hover_scale), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)
	b.mouse_exited.connect(func() -> void:
		if not b.is_inside_tree():
			return
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)


# ---------------------------------------------------------------------------
#  Small composite widgets
# ---------------------------------------------------------------------------

static func stat_row(icon_name: String, icon_color: Color, title: String, value: String, sub: String = "", value_color: Color = BONE) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var ic := icon(icon_name, 22, icon_color)
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	v.add_child(caps(title, 10, MUTED, 600, 1))
	if sub != "":
		var s := label(sub, 12, DIM)
		v.add_child(s)
	h.add_child(v)
	var val := mono(value, 16, value_color, 600)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(val)
	return h


static func icon_frame(icon_name: String, color: Color, px: int = 44, icon_px: int = 26) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(px, px)
	p.add_theme_stylebox_override("panel", sb_full(Color(color.r, color.g, color.b, 0.10), Color(color.r, color.g, color.b, 0.36), 1, 8, 0, 0, 0, 0))
	p.add_child(icon(icon_name, icon_px, color))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


static func branch_color(branch_id: String) -> Color:
	match branch_id:
		"flow":
			return Color("5fd6c8")
		"gear":
			return Color("f2c879")
		"astral":
			return Color("a58bff")
		"chrono":
			return Color("ff9b6a")
		"nova":
			return Color("ff7aa8")
	return TEAL


static func event_color(ev: Dictionary) -> Color:
	var hex: String = str(ev.get("color", "#ff9b6a"))
	return Color(hex) if Color.html_is_valid(hex) else EMBER


static func colorblind_color(c: Color) -> Color:
	if not bool(Game.settings.get("colorblind", false)):
		return c
	# Shift red/green confusable hues toward blue/orange while keeping luminance.
	var lum: float = c.get_luminance()
	if c.r > c.b + 0.25 and c.g > 0.45 and lum > 0.35:
		return Color("6fb7ff").lerp(c, 0.25)
	if c.g > c.r + 0.15 and c.b > c.r:
		return Color("ffb35c").lerp(c, 0.25)
	return c


static func hex_plain(c: Color) -> String:
	return "#" + c.to_html(false)


static func style_scroll(sc: ScrollContainer, accent: Color = BRASS) -> void:
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.follow_focus = true
	if sc.get_v_scroll_bar() == null:
		return
	var vb: ScrollBar = sc.get_v_scroll_bar()
	vb.custom_minimum_size = Vector2(9, 0)
	var track := sb(Color(0.0, 0.0, 0.0, 0.0), Color(0, 0, 0, 0), 0, 4)
	track.content_margin_left = 3
	track.content_margin_right = 3
	var grab := sb(Color(LINE.r, LINE.g, LINE.b, 0.9), Color(0, 0, 0, 0), 0, 4)
	grab.content_margin_left = 3
	grab.content_margin_right = 3
	var grab_h := sb(Color(accent.r, accent.g, accent.b, 0.75), Color(0, 0, 0, 0), 0, 4)
	grab_h.content_margin_left = 3
	grab_h.content_margin_right = 3
	vb.add_theme_stylebox_override("scroll", track)
	vb.add_theme_stylebox_override("grabber", grab)
	vb.add_theme_stylebox_override("grabber_highlight", grab_h)
	vb.add_theme_stylebox_override("grabber_pressed", sb(accent, Color(0, 0, 0, 0), 0, 4))


static func number_trim(v: float, decimals: int = 1) -> String:
	var s: String = ("%." + str(decimals) + "f") % v
	if s.contains("."):
		s = s.rstrip("0").rstrip(".")
	return s


static func pct_value(v: float) -> String:
	var p: float = v * 100.0
	var s: String = number_trim(p, 2)
	return s + "%"


static func describe_stat(stat: String, value: float) -> String:
	if stat.begins_with("gen_"):
		var g: Dictionary = Data.get_generator(stat.substr(4))
		return "+%s %s output" % [pct_value(value), str(g.get("name", stat.substr(4)))]
	match stat:
		"prod_add":
			return "+%s Aether production" % pct_value(value)
		"click_pct":
			return "+%s wind power" % pct_value(value)
		"cost_down":
			return "−%s generator costs" % pct_value(value)
		"momentum_effect":
			return "+%s stronger Momentum" % pct_value(value)
		"crit_chance":
			return "+%s critical chance" % pct_value(value)
		"crit_mult_add":
			return "+%s× critical multiplier" % number_trim(value, 2)
		"echo_chance":
			return "+%s Echo chance" % pct_value(value)
		"insight_gain_add":
			return "+%s Insight from all sources" % pct_value(value)
		"obs_insight_add":
			return "+%s Insight from Observations" % pct_value(value)
		"insight_trickle":
			return "+%s Insight per second" % number_trim(value, 2)
		"insight_from_aps_pct":
			return "+%s of Aether/s as Insight" % pct_value(value)
		"click_from_aps_add":
			return "+%s of Aether/s added to wind power" % pct_value(value)
		"stardust_add":
			return "+%s Stardust from Ascension" % pct_value(value)
		"ascend_req_down":
			return "−%s Ascension requirement" % pct_value(value)
		"start_insight":
			return "+%s Insight when you Ascend" % number_trim(value, 1)
		"offline_eff_add":
			return "+%s offline efficiency" % pct_value(value)
		"offline_cap_add":
			return "+%s h offline cap" % number_trim(value, 1)
		"comet_reward":
			return "+%s Starfall Comet rewards" % pct_value(value)
		"event_duration":
			return "+%s Alignment and Comet duration" % pct_value(value)
		"auto_active_prod":
			return "+%s production per auto-buy engine" % pct_value(value)
		"auto_wind":
			return "Unlocks Auto-Wind (2.5/s)"
		"auto_wind_rate_add":
			return "+%s Auto-Wind per second" % number_trim(value, 1)
		"auto_claim":
			return "Auto-claims finished Observations"
		"autobuy_fast":
			return "Auto-Buy twice as fast"
		"special_dawn":
			return "Starts each cycle with 2 Wells + 1 Gearmill"
	return stat
