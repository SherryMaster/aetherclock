class_name TreeCanvas
extends Control
## Custom-drawn Orrery Tree: five branch lanes, four tier rows each, 70 nodes.
## Handles hover, selection, click, double-click (buy) and right-click (refund).

signal node_selected(id: String)
signal node_double_clicked(id: String)
signal node_refund_requested(id: String)

const LANE_W := 230.0
const LANE_GAP := 6.0
const NODE := 48.0
const NODE_GAP := 6.0
const HEADER_H := 78.0
const TOP_PAD := 2.0
const ROW_H := 100.0
const ROW_LABEL_H := 18.0
const TIER_NAMES: Array[String] = ["Foundations", "Currents", "Ascendance", "Apotheosis"]

var nodes: Array = []
var node_rects: Dictionary = {}
var _lane_styles: Dictionary = {}
var _hover: String = ""
var _selected: String = ""
var _origin: Vector2 = Vector2.ZERO
var _time: float = 0.0
var _click_pulse: Dictionary = {}
var content_w: float = 0.0
var content_h: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	content_w = float(Data.branches.size()) * LANE_W + float(maxi(0, Data.branches.size() - 1)) * LANE_GAP
	content_h = HEADER_H + TOP_PAD + 4.0 * ROW_H + 6.0 + 24.0
	custom_minimum_size = Vector2(content_w, content_h)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Build node list and local offsets (relative to lane origin).
	var content_inner: float = 4.0 * NODE + 3.0 * NODE_GAP
	var node_pad_x: float = (LANE_W - content_inner) * 0.5
	for li in range(Data.branches.size()):
		var b: Dictionary = Data.branches[li]
		var bid: String = str(b.get("id", ""))
		var col: Color = UIStyle.branch_color(bid)
		var st := UIStyle.sb_full(Color(col.r, col.g, col.b, 0.045), Color(col.r, col.g, col.b, 0.22), 1, 12, 0, 0, 0, 0)
		_lane_styles[bid] = st
		for n in Data.tree_by_branch.get(bid, []):
			var nid: String = str(n.get("id", ""))
			var tier: int = int(n.get("tier", 0))
			var c: int = clampi(int(n.get("col", 0)), 0, 3)
			var x: float = float(li) * (LANE_W + LANE_GAP) + node_pad_x + float(c) * (NODE + NODE_GAP)
			var y: float = HEADER_H + TOP_PAD + float(tier) * ROW_H + ROW_LABEL_H + 4.0
			node_rects[nid] = Rect2(x, y, NODE, NODE)
			nodes.append(n)
	resized.connect(_on_resized)
	_on_resized()
	set_process(true)


func _on_resized() -> void:
	_origin = Vector2(maxf(0.0, (size.x - content_w) * 0.5), maxf(0.0, (size.y - content_h) * 0.45))
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if is_visible_in_tree():
		queue_redraw()


func set_selected(id: String) -> void:
	if _selected != id:
		_selected = id
		queue_redraw()


func pulse_node(id: String) -> void:
	_click_pulse[id] = 1.0
	queue_redraw()


func _hit(pos: Vector2) -> String:
	var p: Vector2 = pos - _origin
	for id in node_rects.keys():
		var r: Rect2 = node_rects[id]
		if r.grow(3.0).has_point(p):
			return str(id)
	return ""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var id: String = _hit(event.position)
		if id != _hover:
			_hover = id
			_update_tooltip()
			queue_redraw()
	elif event is InputEventMouseButton:
		var id2: String = _hit(event.position)
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if id2 != "":
				if event.double_click:
					emit_signal("node_selected", id2)
					emit_signal("node_double_clicked", id2)
				else:
					emit_signal("node_selected", id2)
				Audio.play("click", -8.0)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if id2 != "":
				emit_signal("node_refund_requested", id2)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		if _hover != "":
			_hover = ""
			_update_tooltip()
			queue_redraw()


func _update_tooltip() -> void:
	if _hover == "":
		tooltip_text = ""
		return
	var n: Dictionary = Data.get_tree_node(_hover)
	var st: String = Game.node_state(_hover)
	var hint: String = ""
	match st:
		"maxed":
			hint = "Maxed"
		"affordable":
			hint = "Click to inspect · double-click to buy"
		"available":
			hint = "Click to inspect"
		"locked":
			hint = Game.node_locked_reason(_hover)
	tooltip_text = "%s\n%s\nCost: %s Insight   ·   %s" % [str(n.get("name", "")), str(n.get("desc", "")), Num.fmt(Game.tree_node_cost(_hover), str(Game.settings.get("notation", "named"))), hint]


# ---------------------------------------------------------------------------
#  Drawing
# ---------------------------------------------------------------------------

func _draw() -> void:
	if nodes.is_empty():
		return
	var notation: String = str(Game.settings.get("notation", "named"))
	var ofs: Vector2 = _origin
	var reduce: bool = bool(Game.settings.get("reduced_motion", false))
	var pulse: float = 0.5 + 0.5 * sin(_time * (0.0 if reduce else 3.0))
	var crate: Color = UIStyle.colorblind_color(UIStyle.TEAL)
	# decay pulse values
	for k in _click_pulse.keys():
		_click_pulse[k] = maxf(0.0, float(_click_pulse[k]) - 0.04)

	# 1. Lanes and headers
	for li in range(Data.branches.size()):
		var b: Dictionary = Data.branches[li]
		var bid: String = str(b.get("id", ""))
		var bcol: Color = UIStyle.colorblind_color(UIStyle.branch_color(bid))
		var lx: float = ofs.x + float(li) * (LANE_W + LANE_GAP)
		var ly: float = ofs.y
		draw_style_box(_lane_styles[bid], Rect2(lx, ly, LANE_W, content_h - 24.0))
		# top accent strip
		var accent_sb := UIStyle.sb_full(Color(bcol.r, bcol.g, bcol.b, 0.9), Color(0, 0, 0, 0), 0, 2, 0, 0, 0, 0)
		draw_style_box(accent_sb, Rect2(lx + 14, ly, LANE_W - 28, 2))
		# icon + name
		var b_tex: Texture2D = UIStyle.icon_tex(str(b.get("icon", "flow")))
		if b_tex != null:
			draw_texture_rect(b_tex, Rect2(lx + 12, ly + 12, 24, 24), false, bcol)
		draw_string(UIStyle.font("display", 700, 1), Vector2(lx + 44, ly + 30), str(b.get("name", "")).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, LANE_W - 52, 15, UIStyle.BONE)
		draw_string(UIStyle.font("body", 400), Vector2(lx + 12, ly + 51), str(b.get("tagline", "")), HORIZONTAL_ALIGNMENT_LEFT, LANE_W - 20, 11, UIStyle.MUTED)
		var ranks: int = int(Game.branch_ranks.get(bid, 0))
		draw_string(UIStyle.font("mono", 700), Vector2(lx + 12, ly + 69), "RANKS %d" % ranks, HORIZONTAL_ALIGNMENT_LEFT, 110, 10, bcol)
		var next_gate: String = ""
		var next_req: int = 0
		for tr in [1, 2, 3]:
			if ranks < int(Data.TIER_REQ.get(tr, 0)):
				next_req = int(Data.TIER_REQ.get(tr, 0))
				next_gate = "Next tier at %d" % next_req
				break
		if next_gate == "":
			next_gate = "All tiers open"
		draw_string(UIStyle.font("mono", 500), Vector2(lx + LANE_W - 128, ly + 69), next_gate, HORIZONTAL_ALIGNMENT_RIGHT, 116, 10, Color(UIStyle.MUTED.r, UIStyle.MUTED.g, UIStyle.MUTED.b, 0.9))

	# 2. Tier separators + gate labels + connector buses
	for li in range(Data.branches.size()):
		var b2: Dictionary = Data.branches[li]
		var bid2: String = str(b2.get("id", ""))
		var bcol2: Color = UIStyle.colorblind_color(UIStyle.branch_color(bid2))
		var lx2: float = ofs.x + float(li) * (LANE_W + LANE_GAP)
		var ranks2: int = int(Game.branch_ranks.get(bid2, 0))
		for tier in range(4):
			var row_y: float = ofs.y + HEADER_H + TOP_PAD + float(tier) * ROW_H
			if tier > 0:
				draw_line(Vector2(lx2 + 12, row_y - 4), Vector2(lx2 + LANE_W - 12, row_y - 4), Color(bcol2.r, bcol2.g, bcol2.b, 0.12), 1.0)
			var req: int = int(Data.TIER_REQ.get(tier, 0))
			var tier_open: bool = ranks2 >= req
			var tcol: Color = bcol2 if tier_open else UIStyle.DIM
			var label: String = "TIER %d · %s" % [tier, TIER_NAMES[tier].to_upper()]
			draw_string(UIStyle.font("display", 600, 1), Vector2(lx2 + 12, row_y + 11), label, HORIZONTAL_ALIGNMENT_LEFT, LANE_W - 92, 9, Color(tcol.r, tcol.g, tcol.b, 0.95 if tier_open else 0.7))
			if not tier_open:
				var lock_txt: String = "LOCKED · %d" % req
				draw_string(UIStyle.font("mono", 700), Vector2(lx2 + LANE_W - 112, row_y + 11), lock_txt, HORIZONTAL_ALIGNMENT_RIGHT, 100, 9, UIStyle.DIM)
			# Bus lines connecting the previous tier to this tier.
			if tier > 0:
				var prev_y_bottom: float = ofs.y + HEADER_H + TOP_PAD + float(tier - 1) * ROW_H + ROW_LABEL_H + 4.0 + NODE
				var cur_nodes_top: float = row_y + ROW_LABEL_H + 4.0
				var bus_y: float = row_y + ROW_LABEL_H - 1.0
				var cx: float = lx2 + LANE_W * 0.5
				var lcol: Color = Color(bcol2.r, bcol2.g, bcol2.b, 0.26 if tier_open else 0.10)
				draw_line(Vector2(cx, prev_y_bottom + 2.0), Vector2(cx, bus_y), lcol, 1.5)
				var inner: float = 4.0 * NODE + 3.0 * NODE_GAP
				var padx: float = (LANE_W - inner) * 0.5
				var first_cx: float = lx2 + padx + NODE * 0.5 + 1.0
				var last_cx: float = lx2 + padx + 3.0 * (NODE + NODE_GAP) + NODE * 0.5
				draw_line(Vector2(first_cx, bus_y), Vector2(last_cx, bus_y), lcol, 1.5)
				for col_i in range(4):
					var nx_c: float = lx2 + padx + float(col_i) * (NODE + NODE_GAP) + NODE * 0.5
					draw_line(Vector2(nx_c, bus_y), Vector2(nx_c, cur_nodes_top), lcol, 1.5)
				draw_circle(Vector2(cx, bus_y), 2.2, Color(bcol2.r, bcol2.g, bcol2.b, 0.55 if tier_open else 0.2))

	# 3. Prerequisite links (capstones)
	for n in nodes:
		var nid: String = str(n.get("id", ""))
		for pre in n.get("prereq", []):
			var pid: String = str(pre)
			if not node_rects.has(pid):
				continue
			var pr: Rect2 = node_rects[pid]
			var cr: Rect2 = node_rects[nid]
			var a: Vector2 = ofs + pr.position + Vector2(NODE * 0.5, NODE)
			var bpt: Vector2 = ofs + cr.position + Vector2(NODE * 0.5, 0.0)
			var done: bool = int(Game.tree.get(pid, 0)) > 0
			var lc: Color = Color(UIStyle.GOLD.r, UIStyle.GOLD.g, UIStyle.GOLD.b, 0.7 if done else 0.28)
			var mid_y: float = (a.y + bpt.y) * 0.5
			draw_polyline(PackedVector2Array([a, Vector2(a.x, mid_y), Vector2(bpt.x, mid_y), bpt]), lc, 2.0 if done else 1.5, true)

	# 4. Nodes
	for n in nodes:
		var nid2: String = str(n.get("id", ""))
		var bid3: String = str(n.get("branch", ""))
		var bcol3: Color = UIStyle.colorblind_color(UIStyle.branch_color(bid3))
		var r: Rect2 = node_rects[nid2]
		r.position += ofs
		var state: String = Game.node_state(nid2)
		var rank: int = Game.node_ranks(nid2)
		var mx: int = Game.node_max_rank(nid2)
		var infinite: bool = mx == -1
		var capstone: bool = bool(n.get("capstone", false))
		var pulse_amt: float = float(_click_pulse.get(nid2, 0.0))
		var rect_grow: float = pulse_amt * 5.0
		var rr: Rect2 = r.grow(rect_grow)

		# Outer glow for affordable / selected / pulse.
		if state == "affordable":
			var ga: float = (0.14 + 0.12 * pulse) if capstone else (0.08 + 0.06 * pulse)
			draw_style_box(UIStyle.sb_full(Color(bcol3.r, bcol3.g, bcol3.b, ga), Color(0, 0, 0, 0), 0, 13, 0, 0, 0, 0), rr.grow(4.0 + 1.5 * pulse))
		if pulse_amt > 0.01:
			draw_style_box(UIStyle.sb_full(Color(bcol3.r, bcol3.g, bcol3.b, 0.22 * pulse_amt), Color(bcol3.r, bcol3.g, bcol3.b, 0.6 * pulse_amt), 2, 14, 0, 0, 0, 0), rr.grow(2.0 + 6.0 * (1.0 - pulse_amt)))

		# Body
		var bg: Color = Color(UIStyle.PANEL2.r, UIStyle.PANEL2.g, UIStyle.PANEL2.b, 0.96)
		var border: Color = Color(bcol3.r, bcol3.g, bcol3.b, 0.55)
		var icon_col: Color = UIStyle.BONE
		var badge_col: Color = UIStyle.MUTED
		match state:
			"locked":
				bg = Color(0.075, 0.105, 0.16, 0.88)
				border = Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.65)
				icon_col = Color(UIStyle.MUTED.r, UIStyle.MUTED.g, UIStyle.MUTED.b, 0.36)
				badge_col = Color(UIStyle.DIM.r, UIStyle.DIM.g, UIStyle.DIM.b, 0.7)
			"available":
				bg = Color(UIStyle.PANEL2.r, UIStyle.PANEL2.g, UIStyle.PANEL2.b, 0.98)
				border = Color(bcol3.r, bcol3.g, bcol3.b, 0.62)
				icon_col = bcol3.lerp(Color.WHITE, 0.25)
				badge_col = UIStyle.MUTED
			"affordable":
				bg = Color(bcol3.r * 0.16 + 0.06, bcol3.g * 0.16 + 0.08, bcol3.b * 0.16 + 0.11, 0.98)
				border = bcol3.lerp(Color.WHITE, 0.15)
				icon_col = Color.WHITE
				badge_col = UIStyle.BRASS_L
			"maxed":
				bg = Color(bcol3.r * 0.26 + 0.05, bcol3.g * 0.26 + 0.06, bcol3.b * 0.26 + 0.09, 0.98)
				border = bcol3.lerp(Color.WHITE, 0.35)
				icon_col = Color.WHITE
				badge_col = UIStyle.GOLD
		var radius: int = 8
		draw_style_box(UIStyle.sb_full(bg, border, 1, radius, 0, 0, 0, 0), rr)
		if capstone:
			# Gold outer frame marks capstones; complete capstones gleam.
			var gold: Color = UIStyle.GOLD.lerp(Color.WHITE, 0.2 + 0.2 * pulse) if state == "maxed" else Color(UIStyle.GOLD.r, UIStyle.GOLD.g, UIStyle.GOLD.b, 0.75 if state == "affordable" else 0.42)
			draw_style_box(UIStyle.sb_full(Color(0, 0, 0, 0), gold, 2 if state == "maxed" or state == "affordable" else 1, 11, 0, 0, 0, 0), rr.grow(2.5))

		# Selected ring
		if nid2 == _selected:
			draw_style_box(UIStyle.sb_full(Color(0, 0, 0, 0), Color(0.95, 0.93, 0.86, 0.95), 2, 11, 0, 0, 0, 0), rr.grow(3.5))
		elif nid2 == _hover:
			draw_style_box(UIStyle.sb_full(Color(1, 1, 1, 0.05), Color(0.95, 0.93, 0.86, 0.55), 1, 11, 0, 0, 0, 0), rr.grow(3.0))

		# Icon
		var itex: Texture2D = UIStyle.icon_tex(str(n.get("icon", "star")))
		if itex != null:
			var isz: float = 26.0 if not capstone else 28.0
			var ix: float = rr.position.x + (rr.size.x - isz) * 0.5
			var iy: float = rr.position.y + 6.0 + (2.0 if capstone else 0.0)
			draw_texture_rect(itex, Rect2(ix, iy, isz, isz), false, icon_col)

		# Infinite marker
		if infinite:
			draw_string(UIStyle.font("mono", 700), Vector2(rr.position.x + 5, rr.position.y + 13), "∞", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(UIStyle.VIOLET.r, UIStyle.VIOLET.g, UIStyle.VIOLET.b, 0.95 if state != "locked" else 0.5))

		# Rank badge
		var badge: String = ""
		if mx == 1:
			badge = "MAX" if rank >= 1 else "1"
		elif infinite:
			badge = str(rank) if rank > 0 else "0"
		else:
			badge = "MAX" if rank >= mx else "%d/%d" % [rank, mx]
		var bsize: int = 9
		var bfont: Font = UIStyle.font("mono", 700)
		var bw: float = bfont.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, bsize).x
		draw_string(bfont, Vector2(rr.position.x + (rr.size.x - bw) * 0.5, rr.position.y + rr.size.y - 5.0), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, bsize, badge_col)
		# small dot for maxed nodes
		if state == "maxed" and not capstone:
			draw_circle(rr.position + Vector2(rr.size.x - 7.0, 7.0), 2.2, UIStyle.GOLD)

	# 5. Legend strip hint (bottom-left inside canvas if room)
	var hint: String = "Click a node to inspect  ·  double-click to buy a rank  ·  right-click to refund"
	draw_string(UIStyle.font("body", 500), Vector2(ofs.x + 10, ofs.y + content_h - 3), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(UIStyle.DIM.r, UIStyle.DIM.g, UIStyle.DIM.b, 0.85))
