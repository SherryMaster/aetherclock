extends Node
## Autoload `Game` — the complete rules engine and save system.
## UI code never mutates numbers directly; it calls methods here and listens to
## the signals below. All rules are deterministic given a fixed tick delta, so
## the whole economy is unit-testable headlessly.

signal state_changed
signal tree_changed
signal wound(amount: float, crit: bool, echo: bool)
signal toast(text: String, kind: String)
signal event_started(id: String)
signal event_ended(id: String)
signal comet_spawned(kind: String)
signal comet_ended
signal achievement_unlocked(id: String)
signal observation_claimed(id: String)
signal prestiged(kind: String)
signal notice(kind: String, payload: Dictionary)
signal navigate_requested(screen: String)

const SAVE_PATH := "user://aetherclock_save.json"
const SAVE_VERSION := 3
const ASCEND_BASE := 1000000.0
const ASCEND_GROWTH := 5.0
const WIND_MOMENTUM_MAX := 25
const MOMENTUM_WINDOW := 2.2
const ALIGNMENT_FIRST_DELAY := 95.0
const ALIGNMENT_INTERVAL := 150.0
const ALIGNMENT_BASE_DURATION := 30.0
const COMET_FIRST_DELAY := 75.0
const COMET_INTERVAL_MIN := 65.0
const COMET_INTERVAL_MAX := 125.0
const COMET_BASE_LIFE := 13.0
const ZENITH_MULT := 7.0
const ZENITH_BASE_TIME := 20.0
const ATTUNE_GROWTH := 1.12
const AUTOSAVE_INTERVAL := 10.0
const OFFLINE_BASE_CAP_HOURS := 4.0
const OFFLINE_BASE_EFF := 0.5
const DEFAULT_SETTINGS := {
	"notation": "named",
	"music_vol": 0.55,
	"sfx_vol": 0.75,
	"reduced_motion": false,
	"screen_shake": true,
	"text_scale": 1.0,
	"autosave": true,
	"tutorial": true,
	"haptics": true,
	"colorblind": false,
}

# --- Persistent state -------------------------------------------------------
var aether: float = 0.0
var total_aether: float = 0.0
var cycle_aether: float = 0.0
var insight: float = 0.0
var stardust: float = 0.0
var aeons: float = 0.0
var ascension_level: int = 0

var gens: Dictionary = {}          # id -> owned int
var auto_buy: Dictionary = {}      # id -> bool
var tree: Dictionary = {}          # node id -> rank int
var attunements: Dictionary = {}   # id -> rank int
var aeon_ranks: Dictionary = {}    # id -> rank int
var doctrines_active: Array = []   # active doctrine ids
var observations: Dictionary = {}  # id -> times claimed int
var achievements: Dictionary = {}  # id -> true
var loadouts: Array = [{}, {}, {}]
var settings: Dictionary = DEFAULT_SETTINGS.duplicate(true)
var stats: Dictionary = {}
var meta: Dictionary = {}
var guide_index: int = 0

# --- Runtime-only state -----------------------------------------------------
var bonuses: Dictionary = {}
var gen_bonus: Dictionary = {}
var branch_ranks: Dictionary = {}
var tree_ranks_total: int = 0
var attune_ranks_total: int = 0
var attune_spent: float = 0.0
var doc_mods: Dictionary = {}
var doc_weight: int = 0
var momentum: int = 0
var last_wind_at: float = -999.0
var alignment: Dictionary = {}
var alignment_left: float = 0.0
var next_alignment_in: float = ALIGNMENT_FIRST_DELAY
var zenith_left: float = 0.0
var comet: Dictionary = {}
var comet_next_in: float = COMET_FIRST_DELAY
var game_time: float = 0.0
var cycle_time: float = 0.0
var play_time: float = 0.0
var auto_timers: Dictionary = {}
var auto_wind_timer: float = 0.0
var autosave_timer: float = 0.0
var check_timer: float = 0.0
var rng := RandomNumberGenerator.new()
var save_enabled: bool = true
var offline_pending: Dictionary = {}
var _dirty_since_save: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	_init_new_state()
	if save_enabled and not _load_from_disk():
		_recalc()


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	tick(minf(delta, 1.0))
	autosave_timer += delta
	if settings.get("autosave", true) and autosave_timer >= AUTOSAVE_INTERVAL and _dirty_since_save:
		autosave_timer = 0.0
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if save_enabled:
			save_game()


# ---------------------------------------------------------------------------
#  State initialisation
# ---------------------------------------------------------------------------

func _default_stats() -> Dictionary:
	return {
		"total_winds": 0.0,
		"winds_cycle": 0.0,
		"generators_bought": 0.0,
		"insight_earned": 0.0,
		"observations_claimed": 0.0,
		"comets": 0.0,
		"stardust_total": 0.0,
		"aeons_total": 0.0,
		"rewinds": 0.0,
		"best_ascension_level": 0.0,
		"crits": 0.0,
		"events_seen": 0.0,
		"manual_winds": 0.0,
	}


func _init_new_state() -> void:
	aether = 0.0
	total_aether = 0.0
	cycle_aether = 0.0
	insight = 0.0
	stardust = 0.0
	aeons = 0.0
	ascension_level = 0
	gens = {}
	auto_buy = {}
	for g in Data.generators:
		gens[g.id] = 0
		auto_buy[g.id] = false
	tree = {}
	attunements = {}
	aeon_ranks = {}
	doctrines_active = []
	observations = {}
	achievements = {}
	loadouts = [{}, {}, {}]
	stats = _default_stats()
	meta = {"created_at": Time.get_unix_time_from_system(), "last_saved": Time.get_unix_time_from_system()}
	guide_index = 0
	momentum = 0
	last_wind_at = -999.0
	alignment = {}
	alignment_left = 0.0
	next_alignment_in = ALIGNMENT_FIRST_DELAY
	zenith_left = 0.0
	comet = {}
	comet_next_in = COMET_FIRST_DELAY
	game_time = 0.0
	cycle_time = 0.0
	play_time = 0.0
	auto_timers = {}
	auto_wind_timer = 0.0
	autosave_timer = 0.0
	check_timer = 0.0
	attune_spent = 0.0
	offline_pending = {}
	_recalc()


func new_game() -> void:
	var keep_settings: Dictionary = settings.duplicate(true)
	_init_new_state()
	settings = keep_settings
	offline_pending = {}
	autosave_timer = 0.0
	_dirty_since_save = true
	if save_enabled:
		save_game()
	emit_signal("state_changed")
	emit_signal("tree_changed")


# ---------------------------------------------------------------------------
#  Bonus aggregation
# ---------------------------------------------------------------------------

func _apply_effects(effects: Array, times: float, stat_target: Dictionary, gen_target: Dictionary) -> void:
	for ef in effects:
		var stat: String = str(ef.get("stat", ""))
		var val: float = float(ef.get("value", 0.0)) * times
		if stat.begins_with("gen_"):
			var gid: String = stat.substr(4)
			gen_target[gid] = float(gen_target.get(gid, 0.0)) + val
		else:
			stat_target[stat] = float(stat_target.get(stat, 0.0)) + val


func _recalc() -> void:
	bonuses = {}
	gen_bonus = {}
	branch_ranks = {}
	tree_ranks_total = 0
	for b in Data.branches:
		branch_ranks[b.id] = 0
	for id in tree.keys():
		var rank: int = int(tree[id])
		if rank <= 0:
			continue
		var node: Dictionary = Data.tree_by_id.get(id, {})
		if node.is_empty():
			continue
		tree_ranks_total += rank
		var br: String = str(node.get("branch", ""))
		branch_ranks[br] = int(branch_ranks.get(br, 0)) + rank
		_apply_effects(node.get("effects", []), float(rank), bonuses, gen_bonus)
	attune_ranks_total = 0
	for id in attunements.keys():
		var rank: int = int(attunements[id])
		if rank <= 0:
			continue
		attune_ranks_total += rank
		var a: Dictionary = Data.attunements_by_id.get(id, {})
		if not a.is_empty():
			_apply_effects(a.get("effects", []), float(rank), bonuses, gen_bonus)
	for id in aeon_ranks.keys():
		var rank: int = int(aeon_ranks[id])
		if rank <= 0:
			continue
		var a: Dictionary = Data.aeons_by_id.get(id, {})
		if not a.is_empty():
			_apply_effects(a.get("effects", []), float(rank), bonuses, gen_bonus)
	# Doctrine modifiers (products for multipliers, sums for flat additions).
	doc_mods = {
		"prod_mult": 1.0, "cost_mult": 1.0, "click_mult": 1.0, "momentum_mult": 1.0,
		"insight_mult": 1.0, "offline_eff_flat": 0.0, "comet_interval_mult": 1.0,
		"event_duration_mult": 1.0, "cost_scale_add": 0.0, "no_auto": 0.0,
	}
	doc_weight = 0
	for did in doctrines_active:
		var d: Dictionary = Data.doctrines_by_id.get(did, {})
		if d.is_empty():
			continue
		doc_weight += int(d.get("weight", 0))
		var mods: Dictionary = d.get("mods", {})
		for key in ["prod_mult", "cost_mult", "click_mult", "momentum_mult", "insight_mult", "comet_interval_mult", "event_duration_mult"]:
			if mods.has(key):
				doc_mods[key] = float(doc_mods[key]) * float(mods[key])
		for key in ["offline_eff_flat", "cost_scale_add", "no_auto"]:
			if mods.has(key):
				doc_mods[key] = float(doc_mods[key]) + float(mods[key])
	# Keep only valid active doctrines (after load / rewind).
	var valid_active: Array = []
	for did in doctrines_active:
		if Data.doctrines_by_id.has(did):
			valid_active.append(did)
	doctrines_active = valid_active


func stat(name: String, default_value: float = 0.0) -> float:
	return float(bonuses.get(name, default_value))


func gen_bonus_for(id: String) -> float:
	return float(gen_bonus.get(id, 0.0))


func _doc(key: String, default_value: float = 0.0) -> float:
	return float(doc_mods.get(key, default_value))


func no_auto_blocked() -> bool:
	return _doc("no_auto", 0.0) > 0.0


# ---------------------------------------------------------------------------
#  Economy — currencies, costs, production
# ---------------------------------------------------------------------------

func add_aether(amount: float) -> void:
	if amount <= 0.0 or is_nan(amount) or is_inf(amount):
		return
	aether = clampf(aether + amount, 0.0, 1.0e300)
	total_aether = clampf(total_aether + amount, 0.0, 1.0e300)
	cycle_aether = clampf(cycle_aether + amount, 0.0, 1.0e300)
	_dirty_since_save = true


func add_insight_raw(amount: float) -> void:
	if amount <= 0.0 or is_nan(amount) or is_inf(amount):
		return
	insight = clampf(insight + amount, 0.0, 1.0e300)
	stats["insight_earned"] = float(stats.get("insight_earned", 0.0)) + amount
	_dirty_since_save = true


func insight_multiplier() -> float:
	var m: float = 1.0 + stat("insight_gain_add")
	m *= _doc("insight_mult", 1.0)
	if not alignment.is_empty():
		var ef: Dictionary = alignment.get("effects", {})
		m *= float(ef.get("insight_mult", 1.0))
	return maxf(0.05, m)


func grant_insight(amount: float, use_obs_boost: bool = false) -> float:
	if amount <= 0.0:
		return 0.0
	var amt: float = amount * insight_multiplier()
	if use_obs_boost:
		amt *= 1.0 + stat("obs_insight_add")
	add_insight_raw(amt)
	return amt


func cost_multiplier() -> float:
	var down: float = clampf(stat("cost_down"), 0.0, 0.85)
	return maxf(0.15, 1.0 - down) * _doc("cost_mult", 1.0)


func effective_cost_scale(id: String) -> float:
	var g: Dictionary = Data.get_generator(id)
	return float(g.get("cost_scale", 1.15)) + _doc("cost_scale_add", 0.0)


func generator_cost(id: String, owned_override: int = -1) -> float:
	var g: Dictionary = Data.get_generator(id)
	if g.is_empty():
		return INF
	var owned: int = int(gens.get(id, 0)) if owned_override < 0 else owned_override
	return float(g.base_cost) * cost_multiplier() * pow(effective_cost_scale(id), float(owned))


func generator_bulk_cost(id: String, count: int) -> float:
	if count <= 0:
		return 0.0
	var g: Dictionary = Data.get_generator(id)
	if g.is_empty():
		return INF
	var owned: int = int(gens.get(id, 0))
	var r: float = effective_cost_scale(id)
	var base: float = float(g.base_cost) * cost_multiplier() * pow(r, float(owned))
	if absf(r - 1.0) < 0.00001:
		return base * float(count)
	return base * (pow(r, float(count)) - 1.0) / (r - 1.0)


func max_affordable(id: String) -> int:
	var g: Dictionary = Data.get_generator(id)
	if g.is_empty():
		return 0
	var r: float = effective_cost_scale(id)
	if r <= 1.0:
		return 0
	var owned: int = int(gens.get(id, 0))
	var base: float = float(g.base_cost) * cost_multiplier() * pow(r, float(owned))
	if aether < base:
		return 0
	var inner: float = 1.0 + aether * (r - 1.0) / (base * r)
	var n: int = int(floor(log(inner) / log(r)))
	if n < 0:
		n = 0
	# Guard against floating-point edge cases.
	var guard: int = 0
	while n > 0 and generator_bulk_cost(id, n) > aether * 1.0000001 and guard < 8:
		n -= 1
		guard += 1
	while generator_bulk_cost(id, n + 1) <= aether * 1.0000001 and guard < 16:
		n += 1
		guard += 1
	return maxi(0, n)


func gen_unlocked(id: String) -> bool:
	var g: Dictionary = Data.get_generator(id)
	if g.is_empty():
		return false
	return cycle_aether >= float(g.get("unlock_at", 0.0))


func global_prod_mult() -> float:
	var m: float = 1.0 + stat("prod_add")
	# Ascension mastery: +20% per Ascension Level.
	m *= 1.0 + 0.20 * float(ascension_level)
	# Perpetual Motion capstone: +3% per auto-buy enabled engine, capped at +30%.
	var aap: float = stat("auto_active_prod")
	if aap > 0.0:
		m *= 1.0 + minf(aap * float(auto_enabled_count()), 0.30)
	m *= _doc("prod_mult", 1.0)
	if not alignment.is_empty():
		var ef: Dictionary = alignment.get("effects", {})
		m *= float(ef.get("prod_mult", 1.0))
	if zenith_left > 0.0:
		m *= ZENITH_MULT
	return maxf(0.01, m)


func gen_event_mult(id: String) -> float:
	if alignment.is_empty():
		return 1.0
	var ef: Dictionary = alignment.get("effects", {})
	var spec: Dictionary = ef.get("spec_mult", {})
	return float(spec.get(id, 1.0))


func gen_rate(id: String) -> float:
	var owned: int = int(gens.get(id, 0))
	if owned <= 0:
		return 0.0
	var g: Dictionary = Data.get_generator(id)
	if g.is_empty():
		return 0.0
	var rate: float = float(g.base_rate) * float(owned)
	rate *= 1.0 + gen_bonus_for(id)
	rate *= global_prod_mult()
	rate *= gen_event_mult(id)
	return rate


func aps() -> float:
	var total: float = 0.0
	for g in Data.generators:
		total += gen_rate(g.id)
	return total


func insight_per_second() -> float:
	var trickle: float = stat("insight_trickle") + stat("insight_from_aps_pct") * aps()
	return trickle * insight_multiplier() * (1.0 + stat("obs_insight_add") * 0.0)


func crit_chance() -> float:
	var c: float = 0.05 + stat("crit_chance")
	if not alignment.is_empty():
		c += float(alignment.get("effects", {}).get("crit_add", 0.0))
	return clampf(c, 0.0, 0.75)


func crit_multiplier() -> float:
	return 5.0 + stat("crit_mult_add")


func echo_chance() -> float:
	return clampf(stat("echo_chance"), 0.0, 0.6)


func momentum_bonus() -> float:
	if momentum <= 0:
		return 0.0
	return 0.02 * float(momentum) * (1.0 + stat("momentum_effect"))


func click_power(include_momentum: bool = true) -> float:
	var base: float = 1.0 + stat("click_pct")
	base *= 1.0 + 0.10 * float(ascension_level)
	if include_momentum:
		base *= 1.0 + momentum_bonus()
	base += stat("click_from_aps_add") * aps()
	base *= _doc("click_mult", 1.0)
	if not alignment.is_empty():
		base *= float(alignment.get("effects", {}).get("click_mult", 1.0))
	return maxf(0.01, base)


func offline_cap_seconds() -> float:
	return maxf(0.5, OFFLINE_BASE_CAP_HOURS + stat("offline_cap_add")) * 3600.0


func offline_efficiency() -> float:
	return clampf(OFFLINE_BASE_EFF + stat("offline_eff_add") + _doc("offline_eff_flat", 0.0), 0.0, 1.0)


# ---------------------------------------------------------------------------
#  Wind
# ---------------------------------------------------------------------------

func wind_manual() -> Dictionary:
	return _do_wind(true)


func _do_wind(is_manual: bool) -> Dictionary:
	stats["total_winds"] = float(stats.get("total_winds", 0.0)) + 1.0
	stats["winds_cycle"] = float(stats.get("winds_cycle", 0.0)) + 1.0
	if is_manual:
		stats["manual_winds"] = float(stats.get("manual_winds", 0.0)) + 1.0
	# Wind power uses momentum built by *previous* winds; the stack then rises.
	var power: float = click_power(true)
	if game_time - last_wind_at <= MOMENTUM_WINDOW:
		momentum = mini(WIND_MOMENTUM_MAX, momentum + 1)
	else:
		momentum = 1
	last_wind_at = game_time
	var crit: bool = rng.randf() < crit_chance()
	var echo: bool = rng.randf() < echo_chance()
	var amount: float = power
	if crit:
		amount *= crit_multiplier()
		stats["crits"] = float(stats.get("crits", 0.0)) + 1.0
	var gained: float = amount * (2.0 if echo else 1.0)
	add_aether(gained)
	emit_signal("wound", gained, crit, echo)
	_dirty_since_save = true
	return {"amount": gained, "crit": crit, "echo": echo}


func auto_wind_rate() -> float:
	if stat("auto_wind") <= 0.0 or no_auto_blocked():
		return 0.0
	return 2.5 + stat("auto_wind_rate_add")


# ---------------------------------------------------------------------------
#  Generators
# ---------------------------------------------------------------------------

func auto_enabled_count() -> int:
	var n: int = 0
	for g in Data.generators:
		if bool(auto_buy.get(g.id, false)) and gen_unlocked(g.id):
			n += 1
	return n


func buy_generator(id: String, amount: int) -> int:
	if not gen_unlocked(id):
		return 0
	var owned: int = int(gens.get(id, 0))
	var count: int = amount
	if count < 0:
		count = max_affordable(id)
	if count <= 0:
		return 0
	var cost: float = generator_bulk_cost(id, count)
	if cost > aether:
		return 0
	aether = maxf(0.0, aether - cost)
	gens[id] = owned + count
	stats["generators_bought"] = float(stats.get("generators_bought", 0.0)) + float(count)
	_dirty_since_save = true
	emit_signal("state_changed")
	return count


func toggle_auto(id: String) -> bool:
	if not gen_unlocked(id) or no_auto_blocked():
		return false
	auto_buy[id] = not bool(auto_buy.get(id, false))
	if auto_buy[id]:
		auto_timers[id] = 0.0
	_dirty_since_save = true
	emit_signal("state_changed")
	return true


# ---------------------------------------------------------------------------
#  Orrery Tree
# ---------------------------------------------------------------------------

func tree_node_cost(id: String, at_rank: int = -1) -> float:
	var n: Dictionary = Data.get_tree_node(id)
	if n.is_empty():
		return INF
	var rank: int = int(tree.get(id, 0)) if at_rank < 0 else at_rank
	return ceilf(float(n.base_cost) * pow(float(n.cost_growth), float(rank)))


func tree_refund_value(id: String) -> float:
	var rank: int = int(tree.get(id, 0))
	if rank <= 0:
		return 0.0
	return tree_node_cost(id, rank - 1)


func tree_total_refund() -> float:
	var total: float = 0.0
	for id in tree.keys():
		var rank: int = int(tree[id])
		for r in range(rank):
			total += tree_node_cost(id, r)
	return total


func node_max_rank(id: String) -> int:
	var n: Dictionary = Data.get_tree_node(id)
	return int(n.get("max_rank", 1))


func node_ranks(id: String) -> int:
	return int(tree.get(id, 0))


func node_prereqs_met(id: String) -> bool:
	var n: Dictionary = Data.get_tree_node(id)
	for pre in n.get("prereq", []):
		if int(tree.get(str(pre), 0)) <= 0:
			return false
	return true


func node_branch_req(id: String) -> int:
	var n: Dictionary = Data.get_tree_node(id)
	return int(n.get("branch_req", 0))


func node_state(id: String) -> String:
	var n: Dictionary = Data.get_tree_node(id)
	if n.is_empty():
		return "unknown"
	var rank: int = node_ranks(id)
	var mx: int = node_max_rank(id)
	if mx != -1 and rank >= mx:
		return "maxed"
	var br: String = str(n.get("branch", ""))
	if int(branch_ranks.get(br, 0)) < node_branch_req(id):
		return "locked"
	if not node_prereqs_met(id):
		return "locked"
	if insight >= tree_node_cost(id):
		return "affordable"
	return "available"


func node_locked_reason(id: String) -> String:
	var n: Dictionary = Data.get_tree_node(id)
	var br: String = str(n.get("branch", ""))
	var req: int = node_branch_req(id)
	if int(branch_ranks.get(br, 0)) < req:
		return "Needs %d ranks in %s" % [req, str(Data.get_branch(br).get("name", br))]
	for pre in n.get("prereq", []):
		if int(tree.get(str(pre), 0)) <= 0:
			var pn: Dictionary = Data.get_tree_node(str(pre))
			return "Requires %s" % str(pn.get("name", str(pre)))
	return ""


func buy_node(id: String, count: int = 1) -> int:
	var bought: int = 0
	for _i in range(count):
		if not Data.tree_by_id.has(id):
			break
		var mx: int = node_max_rank(id)
		if mx != -1 and node_ranks(id) >= mx:
			break
		var n: Dictionary = Data.get_tree_node(id)
		var br: String = str(n.get("branch", ""))
		if int(branch_ranks.get(br, 0)) < node_branch_req(id) or not node_prereqs_met(id):
			break
		var cost: float = tree_node_cost(id)
		if insight + 0.000001 < cost:
			break
		insight = maxf(0.0, insight - cost)
		tree[id] = node_ranks(id) + 1
		bought += 1
		_recalc()
	if bought > 0:
		_dirty_since_save = true
		emit_signal("tree_changed")
		emit_signal("state_changed")
	return bought


func refund_node(id: String) -> float:
	var rank: int = node_ranks(id)
	if rank <= 0:
		return 0.0
	var refund: float = tree_node_cost(id, rank - 1)
	insight += refund
	if rank - 1 <= 0:
		tree.erase(id)
		# Refunding a prerequisite would orphan purchased dependants; those are
		# refunded automatically so the build is always valid.
		_cascade_orphans()
	else:
		tree[id] = rank - 1
	_recalc()
	_dirty_since_save = true
	emit_signal("tree_changed")
	emit_signal("state_changed")
	return refund


func _cascade_orphans() -> void:
	var changed: bool = true
	var guard: int = 0
	while changed and guard < 200:
		changed = false
		guard += 1
		for id in tree.keys():
			if int(tree.get(id, 0)) <= 0:
				continue
			if not node_prereqs_met(id):
				var rank: int = int(tree[id])
				for r in range(rank):
					insight += tree_node_cost(id, r)
				tree.erase(id)
				changed = true


func respec_tree() -> float:
	var refund: float = tree_total_refund()
	insight += refund
	tree = {}
	_recalc()
	_dirty_since_save = true
	emit_signal("tree_changed")
	emit_signal("state_changed")
	return refund


func tree_rank_cap(id: String) -> int:
	var mx: int = node_max_rank(id)
	if mx == -1:
		# Compute how many ranks are affordable right now.
		var rank: int = node_ranks(id)
		var n: Dictionary = Data.get_tree_node(id)
		var r: float = float(n.cost_growth)
		var cost0: float = float(n.base_cost) * pow(r, float(rank))
		if insight < cost0:
			return 0
		var inner: float = 1.0 + insight * (r - 1.0) / (cost0 * r)
		return maxi(0, int(floor(log(inner) / log(r))))
	return mx - node_ranks(id)


func max_affordable_node_ranks(id: String) -> int:
	var n: Dictionary = Data.get_tree_node(id)
	if n.is_empty():
		return 0
	var rank: int = node_ranks(id)
	var mx: int = node_max_rank(id)
	var r: float = float(n.cost_growth)
	var cost0: float = float(n.base_cost) * pow(r, float(rank))
	var avail: float = insight
	var count: int = 0
	if r <= 1.00001:
		count = int(floor(avail / cost0))
	else:
		if avail < cost0:
			return 0
		var inner: float = 1.0 + avail * (r - 1.0) / (cost0 * r)
		count = int(floor(log(inner) / log(r)))
	if mx != -1:
		count = mini(count, mx - rank)
	while count > 0:
		var c: float = 0.0
		for r2 in range(count):
			c += cost0 * pow(r, float(r2))
		if c <= avail + 0.000001:
			break
		count -= 1
	return maxi(0, count)


func buy_node_max(id: String) -> int:
	var c: int = max_affordable_node_ranks(id)
	if c <= 0:
		return 0
	return buy_node(id, c)


# ---------------------------------------------------------------------------
#  Loadouts & share codes
# ---------------------------------------------------------------------------

func save_loadout(slot: int) -> bool:
	if slot < 0 or slot >= loadouts.size():
		return false
	var compact: Dictionary = {}
	for id in tree.keys():
		var rank: int = int(tree[id])
		if rank > 0:
			compact[id] = rank
	loadouts[slot] = compact
	_dirty_since_save = true
	emit_signal("state_changed")
	return true


func clear_loadout(slot: int) -> bool:
	if slot < 0 or slot >= loadouts.size():
		return false
	loadouts[slot] = {}
	_dirty_since_save = true
	emit_signal("state_changed")
	return true


func loadout_cost(ranks: Dictionary) -> float:
	var total: float = 0.0
	for id in ranks.keys():
		if not Data.tree_by_id.has(id):
			continue
		var n: Dictionary = Data.get_tree_node(id)
		var mx: int = int(n.max_rank)
		var rank: int = int(ranks[id])
		if mx != -1:
			rank = mini(rank, mx)
		for r in range(rank):
			total += ceilf(float(n.base_cost) * pow(float(n.cost_growth), float(r)))
	return total


func apply_loadout(slot: int) -> bool:
	if slot < 0 or slot >= loadouts.size():
		return false
	return apply_tree_build(loadouts[slot])


func apply_tree_build(ranks: Dictionary) -> bool:
	# Clean input first.
	var wanted: Dictionary = {}
	for id in ranks.keys():
		var sid: String = str(id)
		if not Data.tree_by_id.has(sid):
			continue
		var mx: int = node_max_rank(sid)
		var rank: int = int(ranks[id])
		if rank <= 0:
			continue
		if mx != -1:
			rank = mini(rank, mx)
		wanted[sid] = rank
	var refund: float = tree_total_refund()
	var budget: float = insight + refund
	var cost: float = loadout_cost(wanted)
	if cost > budget + 0.001:
		return false
	# Snapshot so an infeasible build can be rejected without side effects.
	var snap_tree: Dictionary = tree.duplicate(true)
	var snap_insight: float = insight
	# Apply from a clean slate so tier-unlock validation is exact.
	insight = budget
	tree = {}
	_recalc()
	# Repeated passes: tier-0 nodes first, then deeper tiers as branch ranks grow.
	for _pass in range(6):
		var progressed: bool = false
		for id in wanted.keys():
			var target: int = int(wanted[id])
			while node_ranks(id) < target:
				var n: Dictionary = Data.get_tree_node(id)
				var br: String = str(n.branch)
				if int(branch_ranks.get(br, 0)) < node_branch_req(id) or not node_prereqs_met(id):
					break
				var c: float = tree_node_cost(id)
				if insight + 0.000001 < c:
					break
				insight -= c
				tree[id] = node_ranks(id) + 1
				tree_ranks_total += 1
				branch_ranks[br] = int(branch_ranks.get(br, 0)) + 1
				progressed = true
		_recalc()
		if not progressed:
			break
	# Verify the result matches the request; if anything could not be placed
	# (missing prerequisite, tier gate, budget) restore the previous build.
	for id in wanted.keys():
		if node_ranks(id) != int(wanted[id]):
			tree = snap_tree
			insight = snap_insight
			_recalc()
			return false
	_recalc()
	_dirty_since_save = true
	emit_signal("tree_changed")
	emit_signal("state_changed")
	return true


func _is_base64_text(s: String) -> bool:
	if s.is_empty() or s.length() > 2000000 or s.length() % 4 != 0:
		return false
	for i in range(s.length()):
		var c: int = s.unicode_at(i)
		var ok: bool = (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c == 43 or c == 47 or c == 61
		if not ok:
			return false
	return true


func encode_build(ranks: Dictionary = {}) -> String:
	var src: Dictionary = ranks if not ranks.is_empty() else tree
	var compact: Dictionary = {}
	for id in src.keys():
		if Data.tree_by_id.has(id) and int(src[id]) > 0:
			compact[id] = int(src[id])
	var payload: Dictionary = {"v": 1, "r": compact}
	var text: String = JSON.stringify(payload, "", true)
	return "AC1-" + Marshalls.raw_to_base64(text.to_utf8_buffer())


func decode_build(code: String) -> Dictionary:
	var clean: String = code.strip_edges()
	if clean.begins_with("AC1-"):
		clean = clean.substr(4)
	if clean == "" or not _is_base64_text(clean):
		return {}
	var bytes: PackedByteArray = Marshalls.base64_to_raw(clean)
	if bytes.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var r: Variant = parsed.get("r", {})
	if typeof(r) != TYPE_DICTIONARY:
		return {}
	var out: Dictionary = {}
	for id in r.keys():
		var sid: String = str(id)
		if Data.tree_by_id.has(sid):
			var rank: int = int(r[id])
			if rank > 0:
				out[sid] = rank
	return out


func share_loadout(slot: int) -> String:
	if slot < 0 or slot >= loadouts.size():
		return ""
	return encode_build(loadouts[slot])


# ---------------------------------------------------------------------------
#  Ascension, Attunements, Doctrines, Continuum
# ---------------------------------------------------------------------------

func loom_ranks_total() -> int:
	var n: int = 0
	for id in aeon_ranks.keys():
		n += int(aeon_ranks[id])
	return n


func ascend_req() -> float:
	var req: float = ASCEND_BASE * pow(ASCEND_GROWTH, float(ascension_level))
	req *= maxf(0.1, 1.0 - stat("ascend_req_down"))
	req *= 1.0 / (1.0 + 0.06 * float(loom_ranks_total()))
	return req


func can_ascend() -> bool:
	return cycle_aether >= ascend_req()


func doctrine_budget() -> int:
	return 4 + 2 * ascension_level


func doctrine_weight_active() -> int:
	return doc_weight


func stardust_gain() -> float:
	if not can_ascend():
		return 0.0
	var base: float = 10.0 * pow(cycle_aether / ASCEND_BASE, 0.5)
	base *= 1.0 + 0.10 * float(ascension_level)
	base *= 1.0 + stat("stardust_add")
	base *= 1.0 + 0.12 * float(doc_weight)
	return maxf(1.0, floor(base))


func ascend() -> bool:
	if not can_ascend():
		return false
	var gained: float = stardust_gain()
	stardust += gained
	stats["stardust_total"] = float(stats.get("stardust_total", 0.0)) + gained
	ascension_level += 1
	stats["best_ascension_level"] = maxf(float(stats.get("best_ascension_level", 0.0)), float(ascension_level))
	_reset_cycle()
	# Dawn Chorus: start the new cycle with engines already built.
	var dawn: int = int(round(stat("special_dawn")))
	if dawn > 0:
		gens["well"] = int(gens.get("well", 0)) + 2 * dawn
		gens["gearmill"] = int(gens.get("gearmill", 0)) + 1 * dawn
	var start_i: float = stat("start_insight")
	if start_i > 0.0:
		add_insight_raw(start_i)
	_recalc()
	_dirty_since_save = true
	emit_signal("prestiged", "ascend")
	emit_signal("state_changed")
	emit_signal("tree_changed")
	return true


func continuum_unlocked() -> bool:
	return float(stats.get("best_ascension_level", 0.0)) >= 3.0


func aeons_gain() -> float:
	if not continuum_unlocked() or ascension_level < 3:
		return 0.0
	return float((ascension_level - 2) * 2)


func rewind() -> bool:
	if not continuum_unlocked() or ascension_level < 3:
		return false
	var gained: float = aeons_gain()
	aeons += gained
	stats["aeons_total"] = float(stats.get("aeons_total", 0.0)) + gained
	stats["rewinds"] = float(stats.get("rewinds", 0.0)) + 1.0
	ascension_level = 0
	stardust = 0.0
	attunements = {}
	attune_spent = 0.0
	doctrines_active = []
	_reset_cycle()
	# The Loom's Dawn Chorus (aeon_dawn) replaces tree start bonuses after a rewind.
	var dawn: int = int(round(_aeon_rank("aeon_dawn")))
	if dawn > 0:
		gens["well"] = int(gens.get("well", 0)) + 2 * dawn
		gens["gearmill"] = int(gens.get("gearmill", 0)) + 1 * dawn
	_recalc()
	_dirty_since_save = true
	emit_signal("prestiged", "rewind")
	emit_signal("state_changed")
	emit_signal("tree_changed")
	return true


func _reset_cycle() -> void:
	aether = 0.0
	cycle_aether = 0.0
	for g in Data.generators:
		gens[g.id] = 0
	momentum = 0
	last_wind_at = -999.0
	cycle_time = 0.0
	auto_timers = {}
	auto_wind_timer = 0.0
	alignment = {}
	alignment_left = 0.0
	next_alignment_in = ALIGNMENT_FIRST_DELAY
	zenith_left = 0.0
	comet = {}
	comet_next_in = COMET_FIRST_DELAY


func _aeon_rank(id: String) -> int:
	return int(aeon_ranks.get(id, 0))


func attunement_cost(id: String) -> float:
	var a: Dictionary = Data.attunements_by_id.get(id, {})
	if a.is_empty():
		return INF
	return ceilf(float(a.base_cost) * pow(ATTUNE_GROWTH, float(attune_ranks_total)))


func attunement_rank(id: String) -> int:
	return int(attunements.get(id, 0))


func attunement_maxed(id: String) -> bool:
	var mx: int = int(Data.attunements_by_id.get(id, {}).get("max_rank", 1))
	return mx != -1 and attunement_rank(id) >= mx


func buy_attunement(id: String) -> bool:
	if not Data.attunements_by_id.has(id) or attunement_maxed(id):
		return false
	var cost: float = attunement_cost(id)
	if stardust + 0.000001 < cost:
		return false
	stardust -= cost
	attune_spent += cost
	attunements[id] = attunement_rank(id) + 1
	_recalc()
	_dirty_since_save = true
	emit_signal("state_changed")
	return true


func refund_attunements() -> float:
	var refund: float = attune_spent
	stardust += refund
	attunements = {}
	attune_spent = 0.0
	_recalc()
	_dirty_since_save = true
	emit_signal("state_changed")
	return refund


func doctrine_is_active(id: String) -> bool:
	return id in doctrines_active


func can_toggle_doctrine(id: String) -> bool:
	if not Data.doctrines_by_id.has(id):
		return false
	if doctrine_is_active(id):
		return true
	var w: float = float(Data.doctrines_by_id[id].get("weight", 0.0))
	return float(doc_weight) + w <= float(doctrine_budget())


func toggle_doctrine(id: String) -> bool:
	if not Data.doctrines_by_id.has(id):
		return false
	if doctrine_is_active(id):
		doctrines_active.erase(id)
	else:
		if not can_toggle_doctrine(id):
			return false
		doctrines_active.append(id)
	_recalc()
	auto_timers = {}
	_dirty_since_save = true
	emit_signal("state_changed")
	return true


func aeon_cost(id: String) -> float:
	var a: Dictionary = Data.aeons_by_id.get(id, {})
	if a.is_empty():
		return INF
	return ceilf(float(a.base_cost) * pow(float(a.cost_growth), float(_aeon_rank(id))))


func buy_aeon(id: String) -> bool:
	if not Data.aeons_by_id.has(id):
		return false
	var a: Dictionary = Data.aeons_by_id[id]
	var mx: int = int(a.get("max_rank", 1))
	if mx != -1 and _aeon_rank(id) >= mx:
		return false
	var cost: float = aeon_cost(id)
	if aeons + 0.000001 < cost:
		return false
	aeons -= cost
	aeon_ranks[id] = _aeon_rank(id) + 1
	_recalc()
	_dirty_since_save = true
	emit_signal("state_changed")
	return true


# ---------------------------------------------------------------------------
#  Observations, Achievements, Guide
# ---------------------------------------------------------------------------

func max_owned_generator() -> int:
	var m: int = 0
	for g in Data.generators:
		m = maxi(m, int(gens.get(g.id, 0)))
	return m


func capstone_count() -> int:
	var n: int = 0
	for n_data in Data.tree_nodes:
		if bool(n_data.get("capstone", false)) and int(tree.get(str(n_data.get("id", "")), 0)) > 0:
			n += 1
	return n


func observation_times(id: String) -> int:
	return int(observations.get(id, 0))


func observation_target(o: Dictionary) -> float:
	if bool(o.get("repeatable", false)):
		return float(o.get("base_target", 1.0)) * pow(float(o.get("target_growth", 1.5)), float(observation_times(str(o.get("id", "")))))
	return float(o.get("target", 1.0))


func observation_reward(o: Dictionary) -> float:
	if bool(o.get("repeatable", false)):
		return float(o.get("reward", 1.0)) * pow(float(o.get("reward_growth", 1.2)), float(observation_times(str(o.get("id", "")))))
	return float(o.get("reward", 1.0))


func observation_is_done(o: Dictionary) -> bool:
	return metric(str(o.get("metric", ""))) >= observation_target(o)


func observation_can_claim(id: String) -> bool:
	var o: Dictionary = Data.observations_by_id.get(id, {})
	if o.is_empty():
		return false
	if not bool(o.get("repeatable", false)) and observation_times(id) > 0:
		return false
	return observation_is_done(o)


func claim_observation(id: String) -> float:
	if not observation_can_claim(id):
		return 0.0
	var o: Dictionary = Data.observations_by_id[id]
	var reward: float = observation_reward(o)
	observations[id] = observation_times(id) + 1
	stats["observations_claimed"] = float(stats.get("observations_claimed", 0.0)) + 1.0
	var gained: float = grant_insight(reward, true)
	_dirty_since_save = true
	emit_signal("observation_claimed", id)
	emit_signal("state_changed")
	auto_claim_observations()
	return gained


func auto_claim_observations() -> void:
	if stat("auto_claim") <= 0.0:
		return
	var guard: int = 0
	var did: bool = false
	while guard < 200:
		guard += 1
		var claimed_any: bool = false
		for o in Data.observations:
			var oid: String = str(o.get("id", ""))
			if observation_can_claim(oid):
				var oo: Dictionary = Data.observations_by_id[oid]
				var reward: float = observation_reward(oo)
				observations[oid] = observation_times(oid) + 1
				stats["observations_claimed"] = float(stats.get("observations_claimed", 0.0)) + 1.0
				grant_insight(reward, true)
				claimed_any = true
				did = true
		if not claimed_any:
			break
	if did:
		_dirty_since_save = true


func metric(metric_name: String) -> float:
	if metric_name.begins_with("gen_"):
		return float(int(gens.get(metric_name.substr(4), 0)))
	match metric_name:
		"total_winds":
			return float(stats.get("total_winds", 0.0))
		"winds_cycle":
			return float(stats.get("winds_cycle", 0.0))
		"total_aether":
			return total_aether
		"generators_bought":
			return float(stats.get("generators_bought", 0.0))
		"insight_earned":
			return float(stats.get("insight_earned", 0.0))
		"observations_claimed":
			return float(stats.get("observations_claimed", 0.0))
		"comets":
			return float(stats.get("comets", 0.0))
		"stardust_total":
			return float(stats.get("stardust_total", 0.0))
		"aeons_total":
			return float(stats.get("aeons_total", 0.0))
		"rewinds":
			return float(stats.get("rewinds", 0.0))
		"max_gen_owned":
			return float(max_owned_generator())
		"tree_ranks":
			return float(tree_ranks_total)
		"capstones":
			return float(capstone_count())
		"ascension_level":
			return float(ascension_level)
		"auto_buy_count":
			return float(auto_enabled_count())
		"doctrine_weight":
			return float(doc_weight)
		"attunement_ranks":
			return float(attune_ranks_total)
		"visited_tree":
			return float(meta.get("visited_tree", 0.0))
		"guide_done":
			return float(guide_index)
	return 0.0


func check_achievements() -> void:
	for a in Data.achievements:
		var aid: String = str(a.get("id", ""))
		if achievements.has(aid):
			continue
		if metric(str(a.get("metric", ""))) >= float(a.get("target", 0.0)):
			achievements[aid] = true
			_dirty_since_save = true
			emit_signal("achievement_unlocked", aid)
			emit_signal("state_changed")


func mark_visited(screen: String) -> void:
	if screen == "tree" and float(meta.get("visited_tree", 0.0)) < 1.0:
		meta["visited_tree"] = 1.0
		_dirty_since_save = true


func current_guide() -> Dictionary:
	if guide_index < 0 or guide_index >= Data.guide.size():
		return {}
	return Data.guide[guide_index]


func guide_progress() -> float:
	var g: Dictionary = current_guide()
	if g.is_empty():
		return 1.0
	var target: float = maxf(1.0, float(g.get("target", 1.0)))
	return clampf(metric(str(g.get("metric", ""))) / target, 0.0, 1.0)


func check_guide() -> void:
	if not bool(settings.get("tutorial", true)):
		return
	var guard: int = 0
	while guard < 16 and guide_index < Data.guide.size():
		guard += 1
		var g: Dictionary = Data.guide[guide_index]
		if metric(str(g.get("metric", ""))) >= float(g.get("target", 1.0)):
			guide_index += 1
			_dirty_since_save = true
			emit_signal("state_changed")
		else:
			break


func set_setting(key: String, value: Variant) -> void:
	if not DEFAULT_SETTINGS.has(key):
		return
	settings[key] = value
	_dirty_since_save = true
	emit_signal("state_changed")


func restart_guide() -> void:
	settings["tutorial"] = true
	guide_index = 0
	_dirty_since_save = true
	emit_signal("state_changed")


func skip_guide() -> void:
	guide_index = Data.guide.size()
	_dirty_since_save = true
	emit_signal("state_changed")


# ---------------------------------------------------------------------------
#  Sky: alignments and comets
# ---------------------------------------------------------------------------

func alignment_duration() -> float:
	return ALIGNMENT_BASE_DURATION * (1.0 + stat("event_duration")) * _doc("event_duration_mult", 1.0)


func start_alignment(forced_id: String = "") -> void:
	var pool: Array = Data.events
	if pool.is_empty():
		return
	var chosen: Dictionary = {}
	if forced_id != "" and Data.events_by_id.has(forced_id):
		chosen = Data.events_by_id[forced_id]
	else:
		chosen = pool[rng.randi_range(0, pool.size() - 1)]
	alignment = chosen
	alignment_left = alignment_duration()
	stats["events_seen"] = float(stats.get("events_seen", 0.0)) + 1.0
	emit_signal("event_started", str(chosen.get("id", "")))
	emit_signal("state_changed")


func end_alignment() -> void:
	if alignment.is_empty():
		return
	var old_id: String = str(alignment.get("id", ""))
	alignment = {}
	alignment_left = 0.0
	next_alignment_in = maxf(25.0, ALIGNMENT_INTERVAL - 25.0 * stat("event_duration"))
	emit_signal("event_ended", old_id)
	emit_signal("state_changed")


func comet_interval() -> float:
	var base: float = rng.randf_range(COMET_INTERVAL_MIN, COMET_INTERVAL_MAX)
	return maxf(18.0, base * _doc("comet_interval_mult", 1.0))


func comet_lifetime() -> float:
	return COMET_BASE_LIFE * (1.0 + stat("event_duration"))


func spawn_comet(forced_kind: String = "") -> void:
	if not comet.is_empty():
		return
	var kind: String = forced_kind
	if kind == "":
		var roll: float = rng.randf()
		if roll < 0.48:
			kind = "aether"
		elif roll < 0.80:
			kind = "zenith"
		else:
			kind = "insight"
	comet = {"kind": kind, "time_left": comet_lifetime(), "max_life": comet_lifetime()}
	emit_signal("comet_spawned", kind)
	emit_signal("state_changed")


func comet_time_left() -> float:
	if comet.is_empty():
		return 0.0
	return float(comet.get("time_left", 0.0))


func catch_comet() -> Dictionary:
	if comet.is_empty():
		return {}
	var kind: String = str(comet.get("kind", "aether"))
	comet = {}
	comet_next_in = comet_interval()
	stats["comets"] = float(stats.get("comets", 0.0)) + 1.0
	var result: Dictionary = {"kind": kind, "amount": 0.0}
	var reward_mult: float = 1.0 + stat("comet_reward")
	match kind:
		"aether":
			var bounty: float = maxf(25.0, aps() * 55.0 + click_power(false) * 15.0)
			bounty *= reward_mult
			add_aether(bounty)
			result["amount"] = bounty
		"zenith":
			zenith_left = ZENITH_BASE_TIME * (1.0 + stat("event_duration"))
			result["amount"] = ZENITH_MULT
		"insight":
			var gift: float = maxf(2.0, 3.0 + 0.15 * float(tree_ranks_total)) * reward_mult
			result["amount"] = grant_insight(gift, true)
	_dirty_since_save = true
	emit_signal("comet_ended")
	emit_signal("state_changed")
	return result


func _expire_comet() -> void:
	if comet.is_empty():
		return
	comet = {}
	comet_next_in = comet_interval()
	emit_signal("comet_ended")
	emit_signal("state_changed")


# ---------------------------------------------------------------------------
#  Simulation tick
# ---------------------------------------------------------------------------

func tick(dt: float) -> void:
	if dt <= 0.0:
		return
	game_time += dt
	cycle_time += dt
	play_time += dt
	autosave_timer += 0.0
	# Production and passive Insight.
	var rate: float = aps()
	if rate > 0.0:
		add_aether(rate * dt)
	var trickle: float = insight_per_second()
	if trickle > 0.0:
		add_insight_raw(trickle * dt)
	# Momentum decay.
	if momentum > 0 and game_time - last_wind_at > MOMENTUM_WINDOW:
		momentum = 0
	# Auto-Buy.
	if not no_auto_blocked():
		for g in Data.generators:
			var gid: String = g.id
			if not bool(auto_buy.get(gid, false)) or not gen_unlocked(gid):
				continue
			var interval: float = 1.0 / (1.0 + stat("autobuy_fast"))
			var t: float = float(auto_timers.get(gid, 0.0)) - dt
			if t <= 0.0:
				if buy_generator(gid, 1) > 0:
					t += interval
				else:
					t = interval * 0.35
			auto_timers[gid] = t
	# Auto-Wind.
	var aw_rate: float = auto_wind_rate()
	if aw_rate > 0.0:
		auto_wind_timer -= dt
		var guard: int = 0
		while auto_wind_timer <= 0.0 and guard < 12:
			guard += 1
			_do_wind(false)
			auto_wind_timer += 1.0 / aw_rate
	# Alignment event.
	if not alignment.is_empty():
		alignment_left -= dt
		if alignment_left <= 0.0:
			end_alignment()
	else:
		next_alignment_in -= dt
		if next_alignment_in <= 0.0:
			start_alignment()
	# Zenith surge timer.
	if zenith_left > 0.0:
		zenith_left = maxf(0.0, zenith_left - dt)
	# Starfall comet.
	if not comet.is_empty():
		comet["time_left"] = float(comet.get("time_left", 0.0)) - dt
		if float(comet["time_left"]) <= 0.0:
			_expire_comet()
	else:
		comet_next_in -= dt
		if comet_next_in <= 0.0:
			spawn_comet()
	# Auto-claim and periodic checks.
	check_timer -= dt
	if check_timer <= 0.0:
		check_timer = 0.25
		if stat("auto_claim") > 0.0:
			auto_claim_observations()
		check_achievements()
		check_guide()


func simulate(seconds: float, step: float = 0.1) -> void:
	var elapsed: float = 0.0
	while elapsed < seconds:
		var dt: float = minf(step, seconds - elapsed)
		tick(dt)
		elapsed += dt


# ---------------------------------------------------------------------------
#  Offline progress
# ---------------------------------------------------------------------------

func compute_offline(elapsed_seconds: float) -> Dictionary:
	var capped: float = clampf(elapsed_seconds, 0.0, offline_cap_seconds())
	var eff: float = offline_efficiency()
	var rate: float = aps()
	var gain_aether: float = rate * capped * eff
	var trickle: float = insight_per_second()
	var gain_insight: float = trickle * capped * eff
	return {
		"elapsed": elapsed_seconds,
		"capped": capped,
		"efficiency": eff,
		"aether": gain_aether,
		"insight": gain_insight,
		"away": elapsed_seconds > 45.0,
	}


func apply_offline(elapsed_seconds: float) -> Dictionary:
	var out: Dictionary = compute_offline(elapsed_seconds)
	if elapsed_seconds <= 45.0 or (float(out["aether"]) <= 0.0 and float(out["insight"]) <= 0.0):
		out["applied"] = false
		return out
	add_aether(float(out["aether"]))
	if float(out["insight"]) > 0.0:
		add_insight_raw(float(out["insight"]))
	out["applied"] = true
	_dirty_since_save = true
	return out


func _cleanup_offline_timers(): 
	# Events should not fire while the player was away.
	next_alignment_in = maxf(next_alignment_in, 20.0)
	comet_next_in = maxf(comet_next_in, 20.0)


# ---------------------------------------------------------------------------
#  Save / Load
# ---------------------------------------------------------------------------

func _int_dict(src: Dictionary, allowed: Dictionary, gap: int = 0) -> Dictionary:
	var out: Dictionary = {}
	for id in src.keys():
		if not allowed.is_empty() and not allowed.has(id):
			continue
		out[id] = maxi(gap, int(src[id]))
	return out


func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"aether": aether,
		"total_aether": total_aether,
		"cycle_aether": cycle_aether,
		"insight": insight,
		"stardust": stardust,
		"aeons": aeons,
		"ascension_level": ascension_level,
		"gens": gens.duplicate(true),
		"auto_buy": auto_buy.duplicate(true),
		"tree": tree.duplicate(true),
		"attunements": attunements.duplicate(true),
		"aeon_ranks": aeon_ranks.duplicate(true),
		"doctrines_active": doctrines_active.duplicate(),
		"observations": observations.duplicate(true),
		"achievements": achievements.duplicate(true),
		"loadouts": loadouts.duplicate(true),
		"settings": settings.duplicate(true),
		"stats": stats.duplicate(true),
		"meta": meta.duplicate(true),
		"guide_index": guide_index,
		"attune_spent": attune_spent,
		"play_time": play_time,
		"cycle_time": cycle_time,
		"last_saved": Time.get_unix_time_from_system(),
	}


func from_dict(d: Dictionary) -> void:
	_init_new_state()
	aether = maxf(0.0, float(d.get("aether", 0.0)))
	total_aether = maxf(0.0, float(d.get("total_aether", 0.0)))
	cycle_aether = maxf(0.0, float(d.get("cycle_aether", 0.0)))
	insight = maxf(0.0, float(d.get("insight", 0.0)))
	stardust = maxf(0.0, float(d.get("stardust", 0.0)))
	aeons = maxf(0.0, float(d.get("aeons", 0.0)))
	ascension_level = maxi(0, int(d.get("ascension_level", 0)))
	# Guard against NaN/inf in hand-edited saves.
	for key in ["aether", "total_aether", "cycle_aether", "insight", "stardust", "aeons"]:
		var v: float = float(get(key))
		if is_nan(v) or is_inf(v):
			set(key, 0.0)
	var gens_src: Dictionary = d.get("gens", {})
	for g in Data.generators:
		gens[g.id] = maxi(0, int(gens_src.get(g.id, 0)))
		auto_buy[g.id] = bool(d.get("auto_buy", {}).get(g.id, false))
	tree = _int_dict(d.get("tree", {}), Data.tree_by_id, 0)
	attunements = _int_dict(d.get("attunements", {}), Data.attunements_by_id, 0)
	aeon_ranks = _int_dict(d.get("aeon_ranks", {}), Data.aeons_by_id, 0)
	# Clamp finite max ranks on load.
	for id in tree.keys():
		var mx: int = node_max_rank(str(id))
		if mx != -1 and int(tree[id]) > mx:
			tree[id] = mx
	for id in attunements.keys():
		var mx2: int = int(Data.attunements_by_id.get(id, {}).get("max_rank", 1))
		if mx2 != -1 and int(attunements[id]) > mx2:
			attunements[id] = mx2
	for id in aeon_ranks.keys():
		var mx3: int = int(Data.aeons_by_id.get(id, {}).get("max_rank", 1))
		if mx3 != -1 and int(aeon_ranks[id]) > mx3:
			aeon_ranks[id] = mx3
	doctrines_active = []
	var da: Variant = d.get("doctrines_active", [])
	if typeof(da) == TYPE_ARRAY:
		for id in da:
			if Data.doctrines_by_id.has(str(id)):
				doctrines_active.append(str(id))
	observations = _int_dict(d.get("observations", {}), Data.observations_by_id, 0)
	var ach: Dictionary = d.get("achievements", {})
	for id in ach.keys():
		if Data.achievements_by_id.has(id):
			achievements[str(id)] = true
	loadouts = [{}, {}, {}]
	var lo: Variant = d.get("loadouts", [])
	if typeof(lo) == TYPE_ARRAY:
		for i in range(mini(3, lo.size())):
			if typeof(lo[i]) == TYPE_DICTIONARY:
				loadouts[i] = _int_dict(lo[i], Data.tree_by_id, 0)
	var saved_settings: Variant = d.get("settings", {})
	if typeof(saved_settings) == TYPE_DICTIONARY:
		for k in DEFAULT_SETTINGS.keys():
			if saved_settings.has(k):
				settings[k] = saved_settings[k]
		settings["music_vol"] = clampf(float(settings.get("music_vol", 0.55)), 0.0, 1.0)
		settings["sfx_vol"] = clampf(float(settings.get("sfx_vol", 0.75)), 0.0, 1.0)
		settings["text_scale"] = clampf(float(settings.get("text_scale", 1.0)), 0.85, 1.35)
	var saved_stats: Variant = d.get("stats", {})
	if typeof(saved_stats) == TYPE_DICTIONARY:
		for k in saved_stats.keys():
			stats[str(k)] = float(saved_stats[k])
	var saved_meta: Variant = d.get("meta", {})
	if typeof(saved_meta) == TYPE_DICTIONARY:
		for k in saved_meta.keys():
			meta[str(k)] = saved_meta[k]
	guide_index = clampi(int(d.get("guide_index", 0)), 0, Data.guide.size())
	attune_spent = maxf(0.0, float(d.get("attune_spent", 0.0)))
	play_time = maxf(0.0, float(d.get("play_time", 0.0)))
	cycle_time = maxf(0.0, float(d.get("cycle_time", 0.0)))
	game_time = 0.0
	# Save stores absolute wall-clock save time separately.
	meta["last_saved"] = float(d.get("last_saved", 0.0))
	_recalc()
	_validate_loaded_state()


func _validate_loaded_state() -> void:
	# Ensure active doctrines fit the budget; drop overflow.
	var total_w: int = 0
	var kept: Array = []
	for did in doctrines_active:
		var w: int = int(Data.doctrines_by_id.get(did, {}).get("weight", 0))
		if total_w + w <= doctrine_budget():
			total_w += w
			kept.append(did)
	doctrines_active = kept
	_dirty_since_save = false


func save_game() -> bool:
	if not save_enabled:
		return false
	meta["last_saved"] = Time.get_unix_time_from_system()
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(), "", false))
	f.close()
	autosave_timer = 0.0
	_dirty_since_save = false
	return true


func _load_from_disk() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var saved_at: float = float(parsed.get("last_saved", 0.0))
	from_dict(parsed)
	var now: float = Time.get_unix_time_from_system()
	var elapsed: float = maxf(0.0, now - saved_at)
	offline_pending = apply_offline(elapsed)
	_cleanup_offline_timers()
	check_achievements()
	check_guide()
	_dirty_since_save = false
	return true


func export_save() -> String:
	var d: Dictionary = to_dict()
	d["settings"] = settings.duplicate(true)
	return "ACLK-" + Marshalls.raw_to_base64(JSON.stringify(d, "", false).to_utf8_buffer())


func import_save(code: String) -> bool:
	var clean: String = code.strip_edges()
	if clean.begins_with("ACLK-"):
		clean = clean.substr(5)
	if not _is_base64_text(clean):
		return false
	var bytes: PackedByteArray = Marshalls.base64_to_raw(clean)
	if bytes.is_empty():
		return false
	var parsed: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	if not parsed.has("aether") or not parsed.has("gens"):
		return false
	var keep_settings: Dictionary = settings.duplicate(true)
	from_dict(parsed)
	settings = keep_settings
	meta["last_saved"] = Time.get_unix_time_from_system()
	offline_pending = {}
	_dirty_since_save = true
	save_game()
	emit_signal("state_changed")
	emit_signal("tree_changed")
	return true


func reset_all() -> void:
	new_game()
	check_guide()


func dismiss_offline() -> void:
	offline_pending = {}
	emit_signal("state_changed")
