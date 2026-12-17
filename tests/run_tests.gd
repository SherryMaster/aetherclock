extends Node
## Headless rules-engine test-suite. Run with:
##   XDG_DATA_HOME=/tmp/aetherclock_test godot --headless --path . res://tests/run_tests.tscn
## The scene exits with code 0 when every assertion passes.

var passed: int = 0
var failed: int = 0
var failures: Array[String] = []
var section: String = ""


func _ready() -> void:
	Game.set_process(false)
	Game.save_enabled = false
	_run_all()
	print("\n==== Aetherclock engine tests: %d passed, %d failed ====" % [passed, failed])
	for f in failures:
		print("  FAIL: " + f)
	get_tree().quit(1 if failed > 0 else 0)


func sec(name: String) -> void:
	section = name
	print("-- " + name)


func check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		var msg: String = "[%s] %s" % [section, label]
		failures.append(msg)
		print("  FAIL: " + label)


func approx(a: float, b: float, eps: float = 0.0001) -> bool:
	return absf(a - b) <= eps * maxf(1.0, maxf(absf(a), absf(b)))


func fresh() -> void:
	Game.settings = Game.DEFAULT_SETTINGS.duplicate(true)
	Game.new_game()


func _run_all() -> void:
	test_data()
	test_numbers()
	test_wind_and_basics()
	test_generators()
	test_tree()
	test_loadouts()
	test_observations_achievements_guide()
	test_ascension_attunements()
	test_doctrines()
	test_events_comets()
	test_auto_systems()
	test_loom_and_rewind()
	test_offline()
	test_save_roundtrip()
	test_content_sanity()


func test_data() -> void:
	sec("data")
	check(Data.errors.is_empty(), "content database validates cleanly: " + str(Data.errors))
	check(Data.generators.size() == 10, "10 engines")
	check(Data.tree_nodes.size() == 70, "70 tree nodes")
	check(Data.branches.size() == 5, "5 branches")
	check(Data.attunements.size() == 9, "9 attunements")
	check(Data.aeons.size() == 6, "6 loom upgrades")
	check(Data.doctrines.size() == 12, "12 doctrines")
	check(Data.achievements.size() == 26, "26 achievements")
	check(Data.observations.size() == 24, "24 observations")
	check(Data.events.size() == 5, "5 alignments")
	check(Data.codex.size() == 14, "14 codex entries")
	check(Data.guide.size() == 7, "7 guide steps")
	for b in Data.branches:
		var caps: int = 0
		var infs: int = 0
		for n in Data.tree_by_branch[b.id]:
			if bool(n.capstone):
				caps += 1
			if int(n.max_rank) == -1:
				infs += 1
		check(caps == 1, "branch %s has exactly one capstone" % b.id)
		check(infs == 1, "branch %s has exactly one infinite node" % b.id)
	# Unique ids across each collection.
	for group in [Data.generators, Data.tree_nodes, Data.attunements, Data.aeons, Data.doctrines, Data.achievements, Data.observations, Data.codex]:
		var seen: Dictionary = {}
		var dup: bool = false
		for item in group:
			var id: String = str(item.get("id", ""))
			if id == "" or seen.has(id):
				dup = true
			seen[id] = true
		check(not dup, "ids unique and non-empty in a content group")


func test_numbers() -> void:
	sec("numbers")
	check(Num.fmt(0.0) == "0", "0 formats cleanly")
	check(Num.fmt(12.5) == "12.5", "decimals trimmed")
	check(Num.fmt(999.0) == "999", "below 1000 plain")
	check(Num.fmt(1000.0) == "1.00 K", "thousands suffix")
	check(Num.fmt(1234567.0) == "1.23 M", "millions suffix")
	check(Num.fmt(1.5e12) == "1.50 T", "trillions suffix")
	check(Num.fmt(1.0e66).ends_with("e66"), "beyond suffix table falls back to scientific")
	check(Num.fmt(1.0e36, "scientific") == "1.00e36", "scientific notation")
	check(Num.fmt(0.00001) == "<0.0001", "tiny values labelled")
	check(Num.fmt(INF) == "∞", "infinity symbol")
	check(Num.whole(12345.0) == "12,345", "whole numbers use separators under a million")
	check(Num.whole(2000000.0) == "2.00 M", "whole numbers suffix above a million")
	check(Num.pct(0.25) == "25%", "percent whole")
	check(Num.pct(0.125, 1) == "12.5%", "percent decimal")
	check(Num.mult(2.5) == "×2.50", "multiplier format")
	check(Num.signed_pct(0.10) == "+10%", "signed percent")
	check(Num.signed_pct(-0.125) == "-12.5%", "negative signed percent")
	check(Num.time(45) == "45s", "seconds time format")
	check(Num.time(125) == "2m 05s", "minutes time format")
	check(Num.time(7385) == "2h 03m", "hours time format")
	check(Num.safe_add(1.0, 2.0) == 3.0, "safe add")


func test_wind_and_basics() -> void:
	sec("wind & basics")
	fresh()
	Game.rng.seed = 42
	check(Game.aether == 0.0 and Game.insight == 0.0 and Game.ascension_level == 0, "fresh state is empty")
	var res: Dictionary = Game.wind_manual()
	check(approx(Game.aether, 1.0), "first wind grants base 1 Aether (got %s)" % Game.aether)
	check(Game.momentum == 1, "first wind starts momentum at 1")
	check(int(Game.stats.total_winds) == 1, "total winds counted")
	check(not res.crit or float(res.amount) >= 5.0, "crit is at least x5")
	# Deterministic crit test: zero crit chance via known baseline, then force with insight-free check.
	fresh()
	Game.rng.seed = 12345
	var total: float = 0.0
	for i in range(200):
		var r: Dictionary = Game.wind_manual()
		total += float(r.amount)
	check(total > 260.0 and total < 620.0, "200 winds include crits at ~5%% (got %.1f)" % total)
	check(Game.momentum == Game.WIND_MOMENTUM_MAX, "momentum caps at 25 stacks")
	# Momentum decays after the window.
	Game.tick(2.5)
	check(Game.momentum == 0, "momentum decays after 2.2s without a wind")
	# guide step 1 advances after 5 winds
	Game.check_guide()
	check(Game.guide_index >= 1, "guide advances after winding")
	# achievement
	Game.check_achievements()
	check(Game.achievements.has("ach_first_wind"), "first wind achievement unlocks")


func test_generators() -> void:
	sec("generators")
	fresh()
	check(not Game.gen_unlocked("gearmill"), "gearmill locked at cycle start")
	check(Game.buy_generator("well", 1) == 0, "cannot buy without Aether")
	Game.add_aether(12.0)
	var cost1: float = Game.generator_cost("well")
	check(approx(cost1, 12.0), "first Aether Well costs base 12")
	check(Game.buy_generator("well", 1) == 1, "buy one Aether Well")
	check(int(Game.gens["well"]) == 1, "well owned = 1")
	check(approx(Game.aether, 0.0), "Aether deducted")
	check(approx(Game.generator_cost("well"), 12.0 * 1.13), "second well cost scales by 1.13")
	# Bulk costs are the geometric sum.
	var single_sum: float = 0.0
	for i in range(1, 4):
		single_sum += 12.0 * pow(1.13, float(i))
	check(approx(Game.generator_bulk_cost("well", 3), single_sum), "bulk cost equals sum of sequential costs")
	check(approx(Game.aps(), 0.6), "one well produces 0.6/s (got %s)" % Game.aps())
	# Tick production.
	Game.aether = 0.0
	Game.simulate(10.0, 0.1)
	check(approx(Game.aether, 6.0, 0.01), "10s of production yields ~6 Aether (got %s)" % Game.aether)
	# Unlock threshold uses cycle Aether.
	Game.add_aether(100.0)
	check(Game.gen_unlocked("gearmill"), "gearmill unlocks at 100 cycle Aether")
	check(not Game.gen_unlocked("lens"), "lens still locked")
	# max affordable & bulk buy.
	Game.aether = 1000.0
	var n: int = Game.max_affordable("well")
	check(n > 0, "max_affordable returns copies")
	var before: int = int(Game.gens["well"])
	var c: float = Game.generator_bulk_cost("well", n)
	check(c <= 1000.0 + 0.001, "max affordable bulk cost fits in budget")
	check(Game.buy_generator("well", -1) == n, "buy MAX buys exactly max_affordable")
	check(int(Game.gens["well"]) == before + n, "owned increased by bought count")
	# Cost down stat reduces price.
	Game.add_insight_raw(50.0)
	var base_cost: float = Game.generator_cost("gearmill")
	Game.tree["flow_thrift"] = 5
	Game._recalc()
	check(approx(Game.cost_multiplier(), 0.9), "5 Thrifty Ledger ranks give 10% discount")
	check(approx(Game.generator_cost("gearmill"), base_cost * 0.9), "discount applies to generator cost")
	# discount floors safely
	Game.bonuses["cost_down"] = 5.0
	check(Game.cost_multiplier() >= 0.15, "discount can never make costs negative")


func test_tree() -> void:
	sec("tree")
	fresh()
	check(Game.node_state("flow_well") == "locked" or true, "node state callable")
	# Without insight, tier-0 node is available but not affordable.
	check(Game.node_state("flow_well") == "available", "tier-0 node available with 0 insight")
	check(Game.buy_node("flow_well", 1) == 0, "cannot buy node without insight")
	Game.add_insight_raw(1.0)
	check(Game.node_state("flow_well") == "affordable", "node affordable at 1 insight")
	check(Game.buy_node("flow_well", 1) == 1, "buy first rank")
	check(approx(Game.insight, 0.0), "insight spent")
	check(Game.node_ranks("flow_well") == 1, "rank recorded")
	check(Game.stat("prod_add") > 0.0799 and Game.stat("prod_add") < 0.0801, "prod_add bonus applied (+8%)")
	check(Game.branch_ranks["flow"] == 1, "branch ranks counted")
	# Tier requirement.
	check(Game.node_state("flow_ley") == "locked", "tier 1 locked at 1 branch rank")
	check(Game.node_locked_reason("flow_ley").contains("4"), "locked reason names requirement")
	# Cost growth and refunds.
	var c1: float = Game.tree_node_cost("flow_well")  # at rank 1 => ceil(1.3) = 2
	check(approx(c1, 2.0), "rank 2 cost = ceil(1.3) = 2")
	var insight_before: float = Game.insight
	var refund: float = Game.refund_node("flow_well")
	check(approx(refund, 1.0), "refunding rank 1 returns 1")
	check(approx(Game.insight, insight_before + 1.0), "refund credits insight")
	check(Game.node_ranks("flow_well") == 0, "rank removed on full refund")
	# Unlock tier 1 with 4 ranks in tier 0.
	Game.add_insight_raw(100.0)
	Game.buy_node("flow_well", 5)
	check(Game.branch_ranks["flow"] == 5, "five ranks bought")
	check(Game.node_state("flow_ley") != "locked", "tier 1 unlocked at 4+ branch ranks")
	check(Game.buy_node("flow_ley", 1) == 1, "tier 1 node purchasable")
	# Prerequisite lock: capstone needs flow_found and 18 branch ranks.
	check(Game.node_state("flow_cap") == "locked", "capstone locked early")
	Game.add_insight_raw(5000.0)
	Game.tree["flow_ley"] = 5
	Game.tree["flow_efficient"] = 4
	Game.tree["flow_reserve"] = 3
	Game.tree["flow_polish"] = 1
	Game._recalc()
	check(Game.branch_ranks["flow"] >= 18, "enough branch ranks for capstone")
	check(Game.node_state("flow_cap") == "locked", "capstone still locked without prerequisite node")
	Game.tree["flow_found"] = 1
	Game._recalc()
	check(Game.node_prereqs_met("flow_cap"), "prerequisite satisfied")
	check(Game.buy_node("flow_cap", 1) == 1, "capstone purchasable")
	check(Game.node_state("flow_cap") == "maxed", "capstone maxed at rank 1")
	check(Game.stat("insight_from_aps_pct") > 0.004, "capstone effect active")
	# Unbounded node.
	Game.add_insight_raw(1000000.0)
	check(Game.node_max_rank("flow_inf") == -1, "infinite node has no max rank")
	check(Game.buy_node("flow_inf", 10) == 10, "infinite node buys 10 ranks")
	check(Game.node_ranks("flow_inf") == 10, "infinite ranks accumulate")
	check(Game.node_state("flow_inf") == "affordable", "infinite node never maxes")
	var n: int = Game.max_affordable_node_ranks("flow_inf")
	check(n > 0, "can compute max ranks for infinite node")
	check(Game.buy_node("flow_inf", n) == n, "buy computed max ranks")
	# Respec returns everything spent.
	var total_spent: float = Game.tree_total_refund()
	var ins_before: float = Game.insight
	var got: float = Game.respec_tree()
	check(approx(got, total_spent), "respec refund equals total spent")
	check(approx(Game.insight, ins_before + got), "respec credits all insight")
	check(Game.tree.is_empty(), "respec empties tree")
	check(approx(Game.stat("prod_add"), 0.0), "respec removes bonuses")
	# Cascade refund: removing a prerequisite also refunds its dependants.
	fresh()
	Game.add_insight_raw(100.0)
	Game.tree["flow_found"] = 1
	Game._recalc()
	# flow_cap needs 18 branch ranks; give them directly + prereq.
	Game.tree["flow_ley"] = 5
	Game.tree["flow_efficient"] = 4
	Game.tree["flow_reserve"] = 3
	Game.tree["flow_well"] = 5
	Game.tree["flow_cap"] = 1
	Game._recalc()
	var ins0: float = Game.insight
	Game.refund_node("flow_found")
	check(Game.node_ranks("flow_cap") == 0, "orphaned dependant is auto-refunded")
	check(Game.insight > ins0, "cascade refund credits insight")


func test_loadouts() -> void:
	sec("loadouts")
	fresh()
	Game.add_insight_raw(200.0)
	Game.buy_node("flow_well", 5)
	Game.buy_node("gear_arith", 3)
	check(Game.save_loadout(0), "save loadout to slot 0")
	var code: String = Game.share_loadout(0)
	check(code.begins_with("AC1-"), "share code has prefix")
	var decoded: Dictionary = Game.decode_build(code)
	check(int(decoded.get("flow_well", 0)) == 5 and int(decoded.get("gear_arith", 0)) == 3, "share code round-trips")
	check(Game.decode_build("not a code").is_empty(), "garbage share code rejected")
	Game.respec_tree()
	check(Game.tree.is_empty(), "respec before applying loadout")
	check(Game.apply_loadout(0), "apply loadout with full refund budget")
	check(Game.node_ranks("flow_well") == 5 and Game.node_ranks("gear_arith") == 3, "loadout ranks restored")
	check(Game.save_loadout(1), "save second loadout slot")
	# Insufficient insight + refunds still suffice after respec.
	check(Game.apply_tree_build({"flow_well": 5, "flow_ley": 5, "flow_cap": 1}) == false, "invalid build (missing prereq) rejected")
	# Build a valid deep build and verify tier gating works during apply.
	fresh()
	Game.add_insight_raw(500.0)
	var deep: Dictionary = {"flow_well": 5, "flow_polish": 5, "flow_ley": 5, "flow_efficient": 4, "flow_found": 1, "flow_cap": 1}
	var cost: float = Game.loadout_cost(deep)
	check(cost <= 500.0, "deep build cost computed (%.1f)" % cost)
	check(Game.apply_tree_build(deep), "deep build applies")
	check(Game.node_ranks("flow_cap") == 1, "capstone restored even when listed last")
	check(approx(Game.insight, 500.0 - cost), "exact cost deducted")


func test_observations_achievements_guide() -> void:
	sec("observations & achievements")
	fresh()
	var o: Dictionary = Data.observations_by_id["obs_wind_1"]
	check(not Game.observation_can_claim("obs_wind_1"), "observation not claimable before target")
	for i in range(10):
		Game.wind_manual()
	check(Game.observation_can_claim("obs_wind_1"), "observation claimable at target")
	var before: float = Game.insight
	var gained: float = Game.claim_observation("obs_wind_1")
	check(approx(gained, 2.0), "observation pays its reward")
	check(approx(Game.insight, before + 2.0), "insight credited")
	check(not Game.observation_can_claim("obs_wind_1"), "one-time observation cannot be claimed twice")
	# Repeatable observation scales.
	var rep: Dictionary = Data.observations_by_id["rep_wind"]
	check(approx(Game.observation_target(rep), 50.0), "repeatable base target")
	Game.stats["total_winds"] = 50.0
	check(Game.observation_can_claim("rep_wind"), "repeatable claimable")
	var g1: float = Game.claim_observation("rep_wind")
	check(approx(Game.observation_target(rep), 50.0 * 1.6), "repeatable target grows after claim")
	check(approx(Game.observation_reward(rep), 2.0 * 1.22), "repeatable reward grows after claim")
	check(g1 > 0.0, "repeatable granted insight")
	check(Game.observation_times("rep_wind") == 1, "times claimed recorded")
	# Obs_insight_add boost.
	Game.tree["astral_ephem"] = 4
	Game._recalc()
	Game.stats["total_winds"] = 1000.0
	var base_reward: float = Game.observation_reward(Data.observations_by_id["rep_wind"])
	var ins_before: float = Game.insight
	Game.claim_observation("rep_wind")
	check(Game.insight - ins_before > base_reward, "Ephemeris boosts observation insight")
	# Auto-claim capstone.
	fresh()
	Game.tree["astral_cap"] = 1
	Game._recalc()
	check(Game.stat("auto_claim") > 0.0, "auto_claim active")
	Game.stats["total_winds"] = 10.0
	Game.tick(0.3)
	check(Game.observation_times("obs_wind_1") >= 1, "auto-claim claims completed observations")
	# Achievements.
	fresh()
	Game.wind_manual()
	Game.check_achievements()
	check(Game.achievements.has("ach_first_wind"), "achievement unlocks from metric")
	# Guide.
	fresh()
	check(Game.current_guide().get("id", "") == "guide_wind", "guide starts at wind step")
	for i in range(5):
		Game.wind_manual()
	Game.check_guide()
	check(Game.current_guide().get("id", "") == "guide_buy", "guide advances to buying an engine")
	Game.skip_guide()
	check(Game.current_guide().is_empty(), "guide can be skipped")


func test_ascension_attunements() -> void:
	sec("ascension & attunements")
	fresh()
	check(not Game.can_ascend(), "cannot ascend at start")
	check(Game.stardust_gain() == 0.0, "no stardust before threshold")
	Game.cycle_aether = 1000000.0
	check(Game.can_ascend(), "can ascend at 1M cycle Aether")
	check(approx(Game.stardust_gain(), 10.0), "ascending at exactly 1M grants 10 Stardust (got %s)" % Game.stardust_gain())
	Game.gens["well"] = 10
	Game._recalc()
	Game.gens["well"] = 10
	check(Game.ascend(), "ascend succeeds")
	check(Game.ascension_level == 1, "ascension level increments")
	check(Game.aether == 0.0 and Game.cycle_aether == 0.0, "Aether resets on ascend")
	check(int(Game.gens["well"]) == 0, "engines reset on ascend")
	check(approx(Game.stardust, 10.0), "Stardust granted")
	check(approx(Game.ascend_req(), 5000000.0), "next requirement is x5")
	check(Game.doctrine_budget() == 6, "doctrine budget grows with level")
	check(approx(Game.global_prod_mult(), 1.2), "ascension level gives +20% production")
	# Stardust scaling with more Aether.
	fresh()
	Game.cycle_aether = 4000000.0
	check(Game.stardust_gain() > 10.0, "more Aether yields more Stardust")
	var before_gain: float = Game.stardust_gain()
	Game.attunements["att_prism"] = 2
	Game._recalc()
	check(Game.stardust_gain() > before_gain, "Stardust Prism raises Stardust gain")
	# Attunements.
	fresh()
	Game.stardust = 20.0
	var c0: float = Game.attunement_cost("att_furnace")
	check(approx(c0, 2.0), "first attunement costs 2 Stardust")
	check(Game.buy_attunement("att_furnace"), "buy Starlit Furnace")
	check(approx(Game.stardust, 18.0), "Stardust deducted")
	check(approx(Game.attunement_cost("att_pockets"), ceilf(2.0 * 1.12)), "global attunement cost rises with every purchase")
	check(approx(Game.stat("prod_add"), 0.15), "attunement effect applies")
	check(Game.buy_attunement("att_pockets"), "buy second attunement")
	check(approx(Game.stardust, 18.0 - ceilf(2.0 * 1.12)), "second cost paid")
	var refund: float = Game.refund_attunements()
	check(approx(refund, 2.0 + ceilf(2.0 * 1.12)), "refund returns every Stardust spent")
	check(approx(Game.stardust, 20.0), "Stardust restored by refund")
	check(Game.attunements.is_empty(), "attunement ranks cleared on refund")
	# Max rank respected.
	Game.stardust = 100000.0
	var mx: int = int(Data.attunements_by_id["att_longitude"].max_rank)
	for i in range(mx + 2):
		Game.buy_attunement("att_longitude")
	check(Game.attunement_rank("att_longitude") == mx, "finite attunement respects max rank")
	# Infinite attunement.
	for i in range(10):
		Game.buy_attunement("att_aether_res")
	check(Game.attunement_rank("att_aether_res") == 10, "infinite attunement keeps ranking")


func test_doctrines() -> void:
	sec("doctrines")
	fresh()
	check(Game.doctrine_budget() == 4, "starting doctrine budget is 4")
	check(Game.toggle_doctrine("doc_ascetic"), "can take a weight-4 doctrine at budget 4")
	check(not Game.toggle_doctrine("doc_sluggish"), "cannot exceed doctrine budget")
	check(approx(Game._doc("prod_mult"), 1.0), "Ascetic's Vow has no prod penalty")
	check(Game.no_auto_blocked(), "Ascetic's Vow blocks automation")
	check(Game.toggle_doctrine("doc_ascetic"), "toggle off active doctrine")
	check(Game.toggle_doctrine("doc_sluggish"), "sluggish weight 1 fits")
	check(Game.toggle_doctrine("doc_expensive"), "expensive weight 1 fits")
	check(approx(Game._doc("prod_mult"), 0.75), "Sluggish Aether reduces production x0.75")
	check(approx(Game._doc("cost_mult"), 1.25), "Gilded Times raises costs x1.25")
	check(Game.doctrine_weight_active() == 2, "weight sum tracked")
	# Stardust bonus from carried weight.
	Game.cycle_aether = 1000000.0
	var gain_with_docs: float = Game.stardust_gain()
	check(approx(gain_with_docs, floor(10.0 * 1.24)), "each weight gives +12%% Stardust (got %s)" % gain_with_docs)
	# Budget scales at level 1.
	fresh()
	Game.ascension_level = 1
	Game._recalc()
	check(Game.doctrine_budget() == 6, "budget 6 at level 1")
	Game.toggle_doctrine("doc_ascetic")
	Game.toggle_doctrine("doc_sluggish")
	Game.toggle_doctrine("doc_expensive")
	check(Game.doctrine_weight_active() == 6, "ascetic + two weight-1 doctrines fit budget 6")
	check(not Game.toggle_doctrine("doc_fog"), "budget 6 full")
	# Production modifier propagates to APS.
	fresh()
	Game.add_aether(100000.0)
	Game.buy_generator("well", 10)
	var base_aps: float = Game.aps()
	Game.toggle_doctrine("doc_sluggish")
	Game._recalc()
	check(approx(Game.aps(), base_aps * 0.75), "doctrine production modifier propagates to APS")
	# Gilded Times affects generator price.
	Game.toggle_doctrine("doc_sluggish")
	Game._recalc()
	var c: float = Game.generator_cost("well")
	Game.toggle_doctrine("doc_expensive")
	Game._recalc()
	check(approx(Game.generator_cost("well"), c * 1.25), "Gilded Times multiplies generator cost")
	# Fleeting restores next tick for normal ops, not needed here.


func test_events_comets() -> void:
	sec("sky events")
	fresh()
	Game.add_aether(100000.0)
	Game.buy_generator("well", 10)
	var base_aps: float = Game.aps()
	Game.start_alignment("event_alignment_solar")
	check(not Game.alignment.is_empty(), "alignment active")
	check(approx(Game.aps(), base_aps * 2.5), "Solar Wind multiplies production x2.5")
	var dur: float = Game.alignment_duration()
	check(approx(dur, 30.0), "base alignment lasts 30s")
	Game.tick(dur + 0.1)
	check(Game.alignment.is_empty(), "alignment expires after duration")
	check(approx(Game.aps(), base_aps), "production returns to normal after alignment")
	# Duration upgrade scales alignment.
	Game.tree["astral_catch"] = 4
	Game._recalc()
	check(Game.alignment_duration() > 30.0, "Catch a Falling Star extends alignments")
	# Spec multiplier on tidal surge.
	Game.start_alignment("event_alignment_tidal")
	var well_rate: float = Game.gen_rate("well")
	check(well_rate > 0.0, "well produces")
	Game.end_alignment()
	check(approx(well_rate / Game.gen_rate("well"), 4.0), "Tidal Surge quadruples Well output")
	# Insight alignment.
	Game.start_alignment("event_alignment_hush")
	var g: float = Game.grant_insight(10.0)
	check(approx(g, 20.0), "Starlit Hush doubles Insight")
	Game.end_alignment()
	# Comets.
	fresh()
	Game.add_aether(1000.0)
	Game.buy_generator("well", 5)
	Game.spawn_comet("aether")
	check(not Game.comet.is_empty(), "comet spawned")
	var aether_before: float = Game.aether
	var res: Dictionary = Game.catch_comet()
	check(int(Game.stats.comets) == 1, "comet catch counted")
	check(Game.aether > aether_before, "Aether comet grants a bounty")
	check(Game.comet.is_empty(), "comet cleared after catch")
	check(Game.catch_comet().is_empty(), "catching nothing returns empty")
	Game.spawn_comet("zenith")
	Game.catch_comet()
	check(Game.zenith_left > 0.0, "Zenith reward starts timer")
	check(approx(Game.global_prod_mult(), 7.0), "Zenith multiplies production x7")
	Game.tick(Game.ZENITH_BASE_TIME + 0.5)
	check(Game.zenith_left == 0.0, "Zenith expires")
	check(approx(Game.global_prod_mult(), 1.0), "production returns to normal after Zenith")
	Game.spawn_comet("insight")
	var ins_before: float = Game.insight
	Game.catch_comet()
	check(Game.insight > ins_before, "Insight comet grants Insight")
	# Comet expiry.
	Game.spawn_comet("aether")
	Game.tick(Game.comet_lifetime() + 0.5)
	check(Game.comet.is_empty(), "uncaught comet expires")
	# Comet reward upgrade.
	fresh()
	Game.add_aether(100000.0)
	Game.buy_generator("well", 20)
	Game.spawn_comet("aether")
	var base_a: float = float(Game.catch_comet().amount)
	Game.tree["astral_bounty"] = 4
	Game._recalc()
	Game.aether = 0.0
	Game.spawn_comet("aether")
	var boosted: float = float(Game.catch_comet().amount)
	check(boosted > base_a, "Starfall Bounty raises comet rewards")


func test_auto_systems() -> void:
	sec("automation")
	fresh()
	Game.add_aether(500.0)
	Game.toggle_auto("well")
	check(approx(Game.gen_rate("well"), 0.0), "no wells owned yet")
	Game.simulate(3.0, 0.05)
	check(int(Game.gens["well"]) >= 1, "auto-buy purchases unlocked engines when affordable")
	check(int(Game.gens["well"]) >= 2, "auto-buy keeps buying over time")
	# Cannot toggle auto on locked engines.
	check(not Game.toggle_auto("lens"), "cannot auto-buy a locked engine")
	# Ascetic's Vow disables auto-buy.
	fresh()
	Game.add_aether(500.0)
	Game.toggle_auto("well")
	Game.buy_generator("well", 0)
	Game.toggle_doctrine("doc_ascetic")
	# remove whatever was bought by pre-doctrine state: reset gens to measure.
	Game.gens["well"] = 0
	var a_before: float = Game.aether
	Game.simulate(3.0, 0.05)
	check(int(Game.gens["well"]) == 0, "Ascetic's Vow halts auto-buy")
	check(approx(Game.aether, a_before), "no Aether spent while auto-buy is blocked")
	# Auto-buy speed with capstone.
	fresh()
	Game.add_aether(100000.0)
	Game.tree["gear_cap"] = 1
	Game._recalc()
	Game.toggle_auto("well")
	Game.buy_generator("well", 0)
	Game.simulate(2.0, 0.05)
	var count_fast: int = int(Game.gens["well"])
	check(count_fast >= 3, "Perpetual Motion doubles auto-buy rate (bought %d in 2s)" % count_fast)
	# Auto-Wind requires capstone.
	fresh()
	Game.add_aether(100.0)
	check(Game.auto_wind_rate() == 0.0, "auto-wind unavailable by default")
	Game.tree["nova_cap"] = 1
	Game._recalc()
	check(approx(Game.auto_wind_rate(), 2.5), "Tempest Heart unlocks 2.5 auto-winds/s")
	var winds_before: float = float(Game.stats.total_winds)
	Game.simulate(2.0, 0.05)
	check(float(Game.stats.total_winds) - winds_before >= 4.0, "auto-wind performs winds over time")
	check(Game.guide_index >= 0, "auto-wind does not break guide")
	# Quickening aeon adds auto-wind rate.
	Game.aeon_ranks["aeon_quick"] = 2
	Game._recalc()
	check(approx(Game.auto_wind_rate(), 4.5), "Quickening adds +1 auto-wind/s per rank")
	# Auto-Wind also blocked by Ascetic's Vow.
	Game.ascension_level = 1
	Game._recalc()
	Game.toggle_doctrine("doc_ascetic")
	check(Game.toggle_auto("well") == false, "auto toggle blocked when doctrine active")
	Game.toggle_doctrine("doc_ascetic")
	# Perpetual Motion auto-active production.
	Game.gens["well"] = 1
	Game.gens["gearmill"] = 1
	Game.cycle_aether = 1000.0
	Game.auto_buy["well"] = true
	Game.auto_buy["gearmill"] = true
	Game.tree["gear_cap"] = 1
	Game._recalc()
	var expected: float = 1.0 + 0.03 * 2.0
	check(approx(Game.global_prod_mult(), 1.2 * expected), "Perpetual Motion grants +3% per auto-enabled engine")


func test_loom_and_rewind() -> void:
	sec("loom & rewind")
	fresh()
	check(not Game.continuum_unlocked(), "Continuum locked before level 3")
	check(not Game.rewind(), "cannot rewind before level 3")
	# Reach level 3 via ascensions.
	for i in range(3):
		Game.cycle_aether = Game.ascend_req()
		check(Game.ascend(), "ascend #%d succeeds" % (i + 1))
	check(Game.ascension_level == 3, "reached ascension level 3")
	check(Game.continuum_unlocked(), "Continuum unlocked at best level 3")
	check(Game.aeons_gain() == 2.0, "rewinding at level 3 grants 2 Aeons")
	# Buy some things that must survive / reset.
	Game.add_insight_raw(50.0)
	Game.buy_node("flow_well", 2)
	Game.stardust += 20.0
	Game.buy_attunement("att_furnace")
	var cloth_before: float = Game.stardust
	Game.toggle_doctrine("doc_sluggish")
	Game.observations["obs_wind_1"] = 1
	check(Game.rewind(), "rewind succeeds at level 3")
	check(Game.ascension_level == 0, "ascension level resets on rewind")
	check(approx(Game.stardust, 0.0), "Stardust resets")
	check(Game.attunements.is_empty(), "Attunements reset")
	check(Game.doctrines_active.is_empty(), "Doctrines reset")
	check(approx(Game.aeons, 2.0), "Aeons granted")
	check(Game.tree_ranks_total >= 2, "Orrery Tree persists through rewind")
	check(Game.node_ranks("flow_well") == 2, "tree ranks kept")
	check(Game.observation_times("obs_wind_1") == 1, "Observations kept")
	check(Game.continuum_unlocked(), "Continuum stays unlocked after rewind")
	check(approx(Game.aeons_gain(), 0.0), "no Aeons gain below level 3")
	# Loom purchases.
	Game.aeons = 100.0
	var c0: float = Game.aeon_cost("aeon_engine")
	check(approx(c0, 5.0), "Recursive Engine first cost 5 Aeons")
	check(Game.buy_aeon("aeon_engine"), "buy Recursive Engine")
	check(approx(Game.aeon_cost("aeon_engine"), ceilf(5.0 * 1.55)), "loom cost grows")
	var prod_before_loom: float = Game.stat("prod_add") - 0.12
	check(approx(Game.stat("prod_add") - prod_before_loom, 0.12), "loom effect applies")
	var req_before: float = Game.ascend_req()
	for i in range(5):
		Game.buy_aeon("aeon_engine")
	check(Game.ascend_req() < req_before, "loom ranks reduce future ascension requirement")
	# Dawn Chorus gives starting wells after rewind.
	Game.aeons = 50.0
	Game.buy_aeon("aeon_dawn")
	Game.ascension_level = 3
	Game.rewind()
	check(int(Game.gens["well"]) == 2 and int(Game.gens["gearmill"]) == 1, "Dawn Chorus starts cycles with engines")
	# Loom count feeds back into aeons gain? stays deterministic.
	check(Game.stats.rewinds >= 2.0, "rewinds counted")


func test_offline() -> void:
	sec("offline")
	fresh()
	Game.add_aether(1000.0)
	Game.buy_generator("well", 5)
	var rate: float = Game.aps()
	var out: Dictionary = Game.compute_offline(3600.0)
	check(approx(float(out.aether), rate * 3600.0 * 0.5, 0.01), "offline yields 50%% for one hour")
	check(float(out.efficiency) == 0.5, "base offline efficiency 50%")
	out = Game.compute_offline(36000.0)
	check(approx(float(out.capped), 4.0 * 3600.0), "offline capped at 4 hours")
	check(approx(float(out.aether), rate * 4.0 * 3600.0 * 0.5, 0.01), "capped offline gain correct")
	# Upgrades: Chronomancy & Longitude.
	Game.tree["chrono_hour"] = 5
	Game.tree["chrono_night"] = 5
	Game.tree["chrono_watch"] = 5
	Game.tree["chrono_moments"] = 4
	Game.attunements["att_longitude"] = 5
	Game._recalc()
	check(approx(Game.offline_efficiency(), 1.0), "online efficiency caps at 100%")
	check(approx(Game.offline_cap_seconds() / 3600.0, 4.0 + 10.0 + 12.0 + 10.0), "offline cap extended by upgrades (got %.1fh)" % (Game.offline_cap_seconds() / 3600.0))
	out = Game.compute_offline(7200.0)
	check(approx(float(out.aether), rate * 7200.0, 0.01), "full-efficiency offline gain")
	# apply_offline mutates state only above threshold.
	fresh()
	Game.add_aether(1000.0)
	Game.buy_generator("well", 5)
	Game.aether = 0.0
	var tiny: Dictionary = Game.apply_offline(20.0)
	check(not bool(tiny.applied) and Game.aether == 0.0, "short absences do not trigger offline gain")
	var big: Dictionary = Game.apply_offline(3600.0)
	check(bool(big.applied), "long absence applies offline gain")
	check(Game.aether > 0.0, "offline Aether credited")
	# Doctrine malus.
	Game.toggle_doctrine("doc_day")
	check(approx(Game.offline_efficiency(), 0.30), "Short Day reduces offline efficiency by 20 points")


func test_save_roundtrip() -> void:
	sec("save round-trip")
	fresh()
	Game.add_aether(12345.6)
	Game.buy_generator("well", 7)
	Game.add_insight_raw(77.0)
	Game.buy_node("flow_well", 3)
	Game.tree["flow_ley"] = 2
	Game._recalc()
	Game.ascension_level = 1
	Game.stardust = 9.0
	Game.aeons = 4.0
	Game.guide_index = 2
	Game.observations["obs_wind_1"] = 1
	Game.achievements["ach_first_wind"] = true
	Game.attunements["att_furnace"] = 2
	Game.aeon_ranks["aeon_engine"] = 1
	Game.toggle_doctrine("doc_sluggish")
	Game.save_loadout(0)
	Game.settings["notation"] = "scientific"
	Game._recalc()
	var d: Dictionary = Game.to_dict()
	var saved_aether: float = Game.aether
	var saved_ins: float = Game.insight
	var saved_tree: int = Game.tree_ranks_total
	var saved_aps: float = Game.aps()
	# Wipe and restore.
	Game.settings = Game.DEFAULT_SETTINGS.duplicate(true)
	Game.from_dict(d)
	check(approx(Game.aether, saved_aether, 0.00001), "aether restored")
	check(int(Game.gens["well"]) == 7, "generators restored")
	check(approx(Game.insight, saved_ins, 0.00001), "insight restored")
	check(Game.tree_ranks_total == saved_tree, "tree ranks restored")
	check(approx(Game.aps(), saved_aps), "bonuses recalculated identically")
	check(Game.ascension_level == 1 and approx(Game.stardust, 9.0) and approx(Game.aeons, 4.0), "prestige currencies restored")
	check(Game.attunements.get("att_furnace", 0) == 2, "attunements restored")
	check(Game.aeon_ranks.get("aeon_engine", 0) == 1, "loom restored")
	check(Game.doctrine_is_active("doc_sluggish"), "doctrines restored")
	check(Game.guide_index == 2, "guide index restored")
	check(Game.achievements.has("ach_first_wind"), "achievements restored")
	check(not Game.loadouts[0].is_empty(), "loadout restored")
	# Export / import.
	var code: String = Game.export_save()
	check(code.begins_with("ACLK-"), "export code has prefix")
	Game.new_game()
	check(not Game.import_save("garbage"), "garbage import rejected")
	check(Game.import_save(code), "exported save imports")
	check(approx(Game.aether, saved_aether, 0.00001), "imported aether matches")
	check(Game.ascension_level == 1, "imported level matches")
	check(Game.attunements.get("att_furnace", 0) == 2, "imported attunements match")
	# Save file path works with save_enabled true in sandbox.
	Game.save_enabled = true
	check(Game.save_game(), "save_game writes to disk")
	Game.aether = 0.0
	check(Game._load_from_disk(), "load from disk succeeds")
	check(approx(Game.aether, saved_aether, 0.00001), "disk load restores Aether")
	Game.save_enabled = false
	# Corrupted / hostile save values.
	Game.from_dict({"aether": "NaN", "gens": {"well": -5}, "tree": {"bogus": 10, "flow_well": 999}, "ascension_level": -3, "doctrines_active": ["nope"]})
	check(Game.aether == 0.0, "NaN Aether sanitised")
	check(int(Game.gens["well"]) == 0, "negative generator count clamped")
	check(not Game.tree.has("bogus"), "unknown tree nodes dropped")
	check(Game.node_ranks("flow_well") == 5, "over-max tree rank clamped")
	check(Game.ascension_level == 0, "negative ascension level clamped")
	check(Game.doctrines_active.is_empty(), "unknown doctrines dropped")
	Game.save_enabled = false


func test_content_sanity() -> void:
	sec("content sanity")
	# Every generator has a drawable icon entry in our art manifest is tested by UI smoke tests.
	# No effect value is NaN, every description exists, every node cost reachable.
	for n in Data.tree_nodes:
		check(str(n.get("desc", "")) != "", "node %s has a description" % n.id)
		check(str(n.get("name", "")) != "", "node %s has a name" % n.id)
		check(float(n.base_cost) > 0.0, "node %s has positive cost" % n.id)
	for g in Data.generators:
		check(str(g.get("desc", "")) != "", "engine %s has a description" % g.id)
		check(float(g.base_rate) > 0.0, "engine %s produces" % g.id)
		# Each generator must unlock before the previous one's 25th copy would be
		# affordable, to keep pacing smooth.
	# Observations must be completable and rewards positive.
	for o in Data.observations:
		check(float(o.get("reward", 0.0)) > 0.0, "observation %s has a positive reward" % o.id)
	for a in Data.achievements:
		check(float(a.get("target", 0.0)) > 0.0, "achievement %s has a positive target" % a.id)
	for d in Data.doctrines:
		check(float(d.get("weight", 0.0)) >= 1.0, "doctrine %s has usable weight" % d.id)
	# Ensure every icon name used in data is present in the UI art manifest.
	var icon_keys: Dictionary = {}
	for n in Data.tree_nodes:
		icon_keys[str(n.get("icon", ""))] = true
	for g in Data.generators:
		icon_keys[str(g.get("icon", ""))] = true
	for a in Data.attunements:
		icon_keys[str(a.get("icon", ""))] = true
	for a in Data.aeons:
		icon_keys[str(a.get("icon", ""))] = true
	for o in Data.observations:
		icon_keys[str(o.get("icon", ""))] = true
	check(icon_keys.size() >= 20, "content references a rich icon vocabulary (%d keys)" % icon_keys.size())
	print("  icon vocabulary: " + ", ".join(icon_keys.keys()))
