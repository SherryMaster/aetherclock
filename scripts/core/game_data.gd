class_name GameData
extends Node
## Typed, validated content database. Every node, engine, trial, achievement and
## codex entry is data; GameState never hard-codes a piece of content.

var generators: Array = []
var generators_by_id: Dictionary = {}
var generator_index: Dictionary = {}

var branches: Array = []
var branches_by_id: Dictionary = {}

var tree_nodes: Array = []
var tree_by_id: Dictionary = {}
var tree_by_branch: Dictionary = {}

var attunements: Array = []
var attunements_by_id: Dictionary = {}

var aeons: Array = []
var aeons_by_id: Dictionary = {}

var doctrines: Array = []
var doctrines_by_id: Dictionary = {}

var achievements: Array = []
var achievements_by_id: Dictionary = {}

var observations: Array = []
var observations_by_id: Dictionary = {}

var events: Array = []
var events_by_id: Dictionary = {}

var codex: Array = []
var codex_by_id: Dictionary = {}

var guide: Array = []

var errors: Array[String] = []
var loaded: bool = false

const TIER_REQ: Dictionary = {0: 0, 1: 4, 2: 10, 3: 18}
const KNOWN_STATS: Array[String] = [
	"prod_add", "cost_down", "click_pct", "click_from_aps_add", "crit_chance",
	"crit_mult_add", "insight_gain_add", "obs_insight_add", "insight_trickle",
	"momentum_effect", "comet_reward", "event_duration", "insight_from_aps_pct",
	"offline_eff_add", "offline_cap_add", "stardust_add", "auto_active_prod",
	"ascend_req_down", "start_insight", "echo_chance", "auto_wind_rate_add",
	"auto_wind", "auto_claim", "autobuy_fast", "special_dawn"
]


func load_all(base_dir: String = "res://data") -> bool:
	errors.clear()
	generators = _read_array(base_dir.path_join("generators.json"))
	branches = _read_array(base_dir.path_join("branches.json"))
	tree_nodes = _read_array(base_dir.path_join("tree.json"))
	attunements = _read_array(base_dir.path_join("attunements.json"))
	aeons = _read_array(base_dir.path_join("aeons.json"))
	doctrines = _read_array(base_dir.path_join("doctrines.json"))
	achievements = _read_array(base_dir.path_join("achievements.json"))
	observations = _read_array(base_dir.path_join("observations.json"))
	events = _read_array(base_dir.path_join("events.json"))
	codex = _read_array(base_dir.path_join("codex.json"))
	guide = _read_array(base_dir.path_join("guide.json"))

	_index()
	_validate()
	loaded = errors.is_empty()
	return loaded


func _read_array(path: String) -> Array:
	if not FileAccess.file_exists(path):
		errors.append("Missing data file: %s" % path)
		return []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		errors.append("Could not open data file: %s" % path)
		return []
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_ARRAY:
		errors.append("Data file is not a JSON array: %s" % path)
		return []
	return parsed


func _index() -> void:
	generators_by_id.clear()
	generator_index.clear()
	for i in range(generators.size()):
		var g: Dictionary = generators[i]
		generators_by_id[g.get("id", "")] = g
		generator_index[g.get("id", "")] = i
		g["_idx"] = i
		g["base_cost"] = float(g.get("base_cost", 1.0))
		g["base_rate"] = float(g.get("base_rate", 1.0))
		g["cost_scale"] = float(g.get("cost_scale", 1.15))
		g["unlock_at"] = float(g.get("unlock_at", 0.0))

	branches_by_id.clear()
	for i in range(branches.size()):
		var b: Dictionary = branches[i]
		b["_idx"] = i
		branches_by_id[b.get("id", "")] = b

	tree_by_id.clear()
	tree_by_branch.clear()
	for b in branches:
		tree_by_branch[b.get("id", "")] = []
	for n in tree_nodes:
		var id: String = str(n.get("id", ""))
		n["max_rank"] = int(n.get("max_rank", 1))
		n["base_cost"] = float(n.get("base_cost", 1.0))
		n["cost_growth"] = float(n.get("cost_growth", 1.3))
		n["tier"] = int(n.get("tier", 0))
		n["col"] = float(n.get("col", 0.0))
		n["branch_req"] = int(n.get("branch_req", TIER_REQ.get(n["tier"], 0)))
		n["capstone"] = bool(n.get("capstone", false))
		if not n.has("prereq"):
			n["prereq"] = []
		if not n.has("effects"):
			n["effects"] = []
		tree_by_id[id] = n
		if not tree_by_branch.has(n.get("branch", "")):
			tree_by_branch[n.get("branch", "")] = []
		tree_by_branch[n.get("branch", "")].append(n)

	_index_list(attunements, attunements_by_id)
	_index_list(aeons, aeons_by_id)
	_index_list(doctrines, doctrines_by_id)
	_index_list(achievements, achievements_by_id)
	_index_list(observations, observations_by_id)
	_index_list(events, events_by_id)
	_index_list(codex, codex_by_id)


func _index_list(list: Array, target: Dictionary) -> void:
	target.clear()
	for i in range(list.size()):
		var item: Dictionary = list[i]
		item["_idx"] = i
		for key in ["max_rank", "base_cost", "cost_growth", "tier", "target", "reward", "weight", "base_target", "target_growth", "reward_growth"]:
			if item.has(key):
				item[key] = float(item[key])
		target[item.get("id", "")] = item


func _validate() -> void:
	if generators.is_empty():
		errors.append("No generators defined")
	for g in generators:
		if str(g.get("id", "")) == "":
			errors.append("Generator missing id")
	# Tree validation: ids, branch refs, prerequisites, cycles, effect keys.
	for id in tree_by_id.keys():
		var n: Dictionary = tree_by_id[id]
		if not branches_by_id.has(n.get("branch", "")):
			errors.append("Node %s references unknown branch %s" % [id, n.get("branch", "")])
		for pre in n.get("prereq", []):
			if not tree_by_id.has(pre):
				errors.append("Node %s has unknown prerequisite %s" % [id, pre])
		for ef in n.get("effects", []):
			var stat: String = str(ef.get("stat", ""))
			if not _is_known_stat(stat):
				errors.append("Node %s uses unknown stat %s" % [id, stat])
		var mx: int = int(n["max_rank"])
		if mx == 0 or mx < -1:
			errors.append("Node %s has invalid max_rank %s" % [id, str(mx)])
		if float(n["base_cost"]) <= 0.0:
			errors.append("Node %s has non-positive cost" % id)
	# Cycle detection in prerequisite graph.
	var color: Dictionary = {}
	for id in tree_by_id.keys():
		if _has_cycle(id, color):
			errors.append("Cycle detected in prerequisites at %s" % id)
			break
	# Every branch needs a capstone and at least one infinite node.
	for b in branches:
		var bid: String = b.get("id", "")
		var has_cap := false
		var has_inf := false
		for n in tree_by_branch.get(bid, []):
			if n.get("capstone", false):
				has_cap = true
			if int(n["max_rank"]) == -1:
				has_inf = true
		if not has_cap:
			errors.append("Branch %s has no capstone" % bid)
		if not has_inf:
			errors.append("Branch %s has no infinite node" % bid)
	# Other content.
	for group in [attunements, aeons, observations]:
		for item in group:
			for ef in item.get("effects", []):
				if not _is_known_stat(str(ef.get("stat", ""))):
					errors.append("Entry %s uses unknown stat %s" % [item.get("id", "?"), str(ef.get("stat", ""))])
	for d in doctrines:
		if float(d.get("weight", 0.0)) <= 0.0:
			errors.append("Doctrine %s has invalid weight" % d.get("id", "?"))
	if events.is_empty():
		errors.append("No celestial events defined")
	for e in events:
		if not e.has("effects"):
			errors.append("Event %s has no effects" % e.get("id", "?"))


func _is_known_stat(stat: String) -> bool:
	if stat.begins_with("gen_"):
		return generators_by_id.has(stat.substr(4))
	return stat in KNOWN_STATS


func _has_cycle(id: String, color: Dictionary) -> bool:
	if color.get(id, 0) == 1:
		return true
	if color.get(id, 0) == 2:
		return false
	color[id] = 1
	var n: Dictionary = tree_by_id.get(id, {})
	for pre in n.get("prereq", []):
		if _has_cycle(str(pre), color):
			return true
	color[id] = 2
	return false


func get_generator(id: String) -> Dictionary:
	return generators_by_id.get(id, {})


func get_tree_node(id: String) -> Dictionary:
	return tree_by_id.get(id, {})


func get_branch(id: String) -> Dictionary:
	return branches_by_id.get(id, {})


func default_max_rank_ok(item_id: String, kind: String, rank: int) -> bool:
	var src: Dictionary = {}
	match kind:
		"tree": src = tree_by_id.get(item_id, {})
		"attunement": src = attunements_by_id.get(item_id, {})
		"aeon": src = aeons_by_id.get(item_id, {})
	if src.is_empty():
		return false
	var mx: int = int(src.get("max_rank", 1))
	return rank >= 0 and (mx == -1 or rank <= mx)
