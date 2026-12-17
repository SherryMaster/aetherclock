class_name EngineCard
extends PanelContainer
## One engine row in the Orrery: sprite, name, rate, bulk costs and buy buttons.

signal purchased(id: String, count: int)

const SPRITE_SHEET := "res://assets/sprites/engines.png"
const SPRITE_SIZE := 64
const BULK: Array = [1, 10, 100]

var gen: Dictionary = {}
var gen_id: String = ""
var accent: Color = UIStyle.TEAL
var owned_label: Label
var rate_label: Label
var each_label: Label
var cost_icon: TextureRect
var cost_label: Label
var bulk_label: Label
var buy_buttons: Dictionary = {}
var auto_button: Button
var locked_box: VBoxContainer
var unlocked_box: VBoxContainer
var lock_label: Label
var lock_bar: ProgressBar
var sprite: TextureRect
var sprite_frame: PanelContainer
var name_label: Label
var tier_chip: PanelContainer
var card_style: StyleBoxFlat
var _was_unlocked: bool = false
var _first_refresh: bool = true
var _last_state: Dictionary = {}


func setup(g: Dictionary) -> void:
	gen = g
	gen_id = str(g.get("id", ""))
	var hex: String = str(g.get("color", "#5fd6c8"))
	accent = UIStyle.colorblind_color(Color(hex) if Color.html_is_valid(hex) else UIStyle.TEAL)
	custom_minimum_size = Vector2(0, 96)
	card_style = UIStyle.sb_full(Color(UIStyle.PANEL.r, UIStyle.PANEL.g, UIStyle.PANEL.b, 0.86), Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.8), 1, 8, 10, 9, 10, 10)
	add_theme_stylebox_override("panel", card_style)
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = str(g.get("desc", "")) + "\n" + str(g.get("lore", ""))

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 11)
	add_child(h)

	# --- Sprite frame ---------------------------------------------------------
	sprite_frame = PanelContainer.new()
	sprite_frame.custom_minimum_size = Vector2(72, 72)
	sprite_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var frame_sb := UIStyle.sb_full(Color(accent.r, accent.g, accent.b, 0.07), Color(accent.r, accent.g, accent.b, 0.30), 1, 8, 4, 4, 4, 4)
	sprite_frame.add_theme_stylebox_override("panel", frame_sb)
	h.add_child(sprite_frame)
	sprite = TextureRect.new()
	var sheet: Texture2D = UIStyle.tex(SPRITE_SHEET)
	if sheet != null:
		var at := AtlasTexture.new()
		at.atlas = sheet
		var idx: int = int(g.get("_idx", 0))
		at.region = Rect2(idx * SPRITE_SIZE, 0, SPRITE_SIZE, SPRITE_SIZE)
		sprite.texture = at
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sprite_frame.add_child(sprite)

	# --- Right column ---------------------------------------------------------
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 3)
	h.add_child(col)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	col.add_child(top)
	name_label = UIStyle.label(str(g.get("name", "")), 16, UIStyle.BONE, "body", 600)
	top.add_child(name_label)
	tier_chip = UIStyle.chip("T%d" % int(g.get("tier", 1)), accent, 9)
	tier_chip.tooltip_text = "Tier %d engine" % int(g.get("tier", 1))
	top.add_child(tier_chip)
	top.add_child(UIStyle.spacer(0, 0, true))
	owned_label = UIStyle.mono("×0", 17, UIStyle.BRASS_L, 700)
	owned_label.tooltip_text = "Owned"
	top.add_child(owned_label)

	var rate_row := HBoxContainer.new()
	rate_row.add_theme_constant_override("separation", 6)
	col.add_child(rate_row)
	rate_label = UIStyle.mono("+0/s", 13, UIStyle.TEAL, 600)
	rate_row.add_child(rate_label)
	each_label = UIStyle.label("", 12, UIStyle.DIM)
	each_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	each_label.clip_text = true
	rate_row.add_child(each_label)

	# --- Unlocked controls ----------------------------------------------------
	unlocked_box = VBoxContainer.new()
	unlocked_box.add_theme_constant_override("separation", 5)
	col.add_child(unlocked_box)

	var cost_row := HBoxContainer.new()
	cost_row.add_theme_constant_override("separation", 4)
	unlocked_box.add_child(cost_row)
	cost_icon = UIStyle.icon("spark", 12, UIStyle.BRASS)
	cost_row.add_child(cost_icon)
	cost_label = UIStyle.mono("0", 12, UIStyle.BRASS_L, 600)
	cost_row.add_child(cost_label)
	bulk_label = UIStyle.mono("", 11, UIStyle.DIM)
	bulk_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bulk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bulk_label.clip_text = true
	cost_row.add_child(bulk_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 4)
	unlocked_box.add_child(btn_row)
	for amt in BULK:
		var b := UIStyle.button("×%d" % int(amt), "primary_soft" if int(amt) == 1 else "ghost", "xs")
		b.custom_minimum_size = Vector2(0, 27)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		var a: int = int(amt)
		b.pressed.connect(func() -> void: _buy(a))
		btn_row.add_child(b)
		buy_buttons[a] = b
	var bmax := UIStyle.button("MAX", "ghost", "xs")
	bmax.custom_minimum_size = Vector2(0, 27)
	bmax.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bmax.focus_mode = Control.FOCUS_NONE
	bmax.pressed.connect(func() -> void: _buy(-1))
	btn_row.add_child(bmax)
	buy_buttons[-1] = bmax
	auto_button = UIStyle.button("AUTO", "ghost", "xs")
	auto_button.custom_minimum_size = Vector2(0, 27)
	auto_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto_button.focus_mode = Control.FOCUS_NONE
	auto_button.tooltip_text = "Auto-Buy: purchases this engine whenever affordable"
	auto_button.pressed.connect(func() -> void: _toggle_auto())
	btn_row.add_child(auto_button)

	# --- Locked placeholder ---------------------------------------------------
	locked_box = VBoxContainer.new()
	locked_box.add_theme_constant_override("separation", 5)
	locked_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_child(locked_box)
	var lock_row := HBoxContainer.new()
	lock_row.add_theme_constant_override("separation", 6)
	locked_box.add_child(lock_row)
	lock_row.add_child(UIStyle.icon("lock", 14, UIStyle.DIM))
	lock_label = UIStyle.label("", 13, UIStyle.MUTED)
	lock_label.clip_text = true
	lock_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lock_row.add_child(lock_label)
	lock_bar = UIStyle.bar(0.0, UIStyle.TEAL, 4)
	locked_box.add_child(lock_bar)

	mouse_entered.connect(func() -> void:
		card_style.border_color = Color(accent.r, accent.g, accent.b, 0.65)
	)
	mouse_exited.connect(func() -> void:
		card_style.border_color = Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.8)
	)
	refresh()


func _buy(amount: int) -> void:
	var bought: int = Game.buy_generator(gen_id, amount)
	if bought > 0:
		Audio.play("buy_big" if bought >= 10 else "buy", -4.0)
		emit_signal("purchased", gen_id, bought)
	else:
		Audio.play("error", -8.0, 1.0, 0.2)
	refresh()


func _toggle_auto() -> void:
	if Game.toggle_auto(gen_id):
		Audio.play("toggle", -4.0)
	else:
		Audio.play("error", -8.0, 1.0, 0.2)
	refresh()


func refresh() -> void:
	if gen.is_empty():
		return
	var notation: String = str(Game.settings.get("notation", "named"))
	var unlocked: bool = Game.gen_unlocked(gen_id)
	var owned: int = int(Game.gens.get(gen_id, 0))
	if unlocked != _was_unlocked or _first_refresh:
		if not _first_refresh and unlocked:
			Audio.play("unlock", -4.0)
		_was_unlocked = unlocked
		unlocked_box.visible = unlocked
		locked_box.visible = not unlocked
		# Frame highlight for unlocked engines.
		var fsb: StyleBoxFlat = sprite_frame.get_theme_stylebox("panel")
		fsb.bg_color = Color(accent.r, accent.g, accent.b, 0.08 if unlocked else 0.03)
		fsb.border_color = Color(accent.r, accent.g, accent.b, 0.32 if unlocked else 0.14)
		sprite.modulate = Color(1, 1, 1, 1) if unlocked else Color(0.22, 0.27, 0.38, 0.85)
		name_label.add_theme_color_override("font_color", UIStyle.BONE if unlocked else UIStyle.DIM)
		owned_label.add_theme_color_override("font_color", UIStyle.BRASS_L if unlocked else UIStyle.DIM)
		tier_chip.modulate = Color(1, 1, 1, 1) if unlocked else Color(0.6, 0.65, 0.75, 0.7)
		rate_label.modulate = Color(1, 1, 1, 1) if unlocked else Color(0.55, 0.6, 0.7, 0.7)
		each_label.modulate = Color(1, 1, 1, 1) if unlocked else Color(0.55, 0.6, 0.7, 0.7)

	if not unlocked:
		var need: float = float(gen.get("unlock_at", 0.0))
		var have: float = Game.cycle_aether
		lock_label.text = "Unlocks at %s Aether earned this cycle" % Num.fmt(need, notation)
		lock_bar.value = clampf(have / maxf(need, 1.0), 0.0, 1.0)
		owned_label.text = "LOCKED" if need > 0.0 else "×0"
		owned_label.add_theme_font_size_override("font_size", UIStyle.scaled(11) if need > 0.0 else UIStyle.scaled(17))
		rate_label.text = "+%s/s" % Num.fmt(float(gen.get("base_rate", 1.0)) * Game.global_prod_mult(), notation)
		each_label.text = "base rate per engine"
		_first_refresh = false
		return

	# Unlocked state.
	if owned_label.text == "LOCKED":
		owned_label.add_theme_font_size_override("font_size", UIStyle.scaled(17))
	owned_label.text = "×%d" % owned
	var rate: float = Game.gen_rate(gen_id)
	rate_label.text = "+%s/s" % Num.fmt(rate, notation)
	var each: float = rate / float(owned) if owned > 0 else float(gen.get("base_rate", 1.0)) * Game.global_prod_mult()
	var ev_mult: float = Game.gen_event_mult(gen_id)
	if ev_mult > 1.001:
		each_label.text = "%s/s each  ·  ×%s surge" % [Num.fmt(each, notation), Num.fmt(ev_mult, notation)]
	elif owned > 0:
		each_label.text = "%s/s each  ·  %.1f%% of total" % [Num.fmt(each, notation), (rate / maxf(Game.aps(), 0.000001)) * 100.0]
	else:
		each_label.text = "%s/s each when built" % Num.fmt(each, notation)

	var c1: float = Game.generator_cost(gen_id, owned)
	var c10: float = Game.generator_bulk_cost(gen_id, 10)
	var c100: float = Game.generator_bulk_cost(gen_id, 100)
	var affordable: bool = c1 <= Game.aether + 0.0001
	cost_label.text = Num.fmt(c1, notation)
	cost_label.add_theme_color_override("font_color", UIStyle.BRASS_L if affordable else UIStyle.MUTED)
	cost_icon.modulate = Color(1, 1, 1, 1) if affordable else Color(1, 1, 1, 0.45)
	bulk_label.text = "×10 %s  ·  ×100 %s" % [Num.fmt(c10, notation), Num.fmt(c100, notation)]
	bulk_label.add_theme_color_override("font_color", UIStyle.DIM)

	var max_aff: int = Game.max_affordable(gen_id)
	for amt in BULK:
		var b: Button = buy_buttons[amt]
		var a: int = int(amt)
		var cost: float = Game.generator_bulk_cost(gen_id, a)
		b.disabled = Game.aether + 0.0001 < cost
		b.tooltip_text = "Buy %d × %s for %s Aether" % [a, str(gen.get("name", "")), Num.fmt(cost, notation)]
	var bm: Button = buy_buttons[-1]
	bm.disabled = max_aff < 1
	bm.text = "MAX" if max_aff < 2 else "MAX %d" % max_aff if max_aff < 1000 else "MAX"
	bm.tooltip_text = "Buy %d for %s Aether" % [max_aff, Num.fmt(Game.generator_bulk_cost(gen_id, max_aff), notation)] if max_aff >= 1 else "Not enough Aether"

	var blocked: bool = Game.no_auto_blocked()
	var auto_on: bool = bool(Game.auto_buy.get(gen_id, false)) and not blocked
	if auto_on:
		if auto_button.get_meta("variant", "") != "teal":
			UIStyle.refresh_button_style(auto_button, "teal", "xs")
			auto_button.text = "AUTO ●"
	elif auto_button.get_meta("variant", "") != "ghost" or auto_button.text != "AUTO":
		UIStyle.refresh_button_style(auto_button, "ghost", "xs")
		auto_button.text = "AUTO"
	auto_button.disabled = blocked
	auto_button.tooltip_text = "Auto-Buy is blocked by the Ascetic's Vow doctrine" if blocked else "Auto-Buy: purchases this engine whenever affordable"
	_first_refresh = false
