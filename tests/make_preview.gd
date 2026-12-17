extends Node
## Developer utility: writes a rich mid/late-game save into the active
## XDG_DATA_HOME so every screen can be previewed with populated content.
## Run: XDG_DATA_HOME=/tmp/opencode/ac_preview godot --headless --path . res://tests/make_preview.tscn

const BUILD: Dictionary = {
	"flow_well": 3, "flow_polish": 2, "flow_prospect": 2, "flow_thrift": 1,
	"flow_ley": 2, "flow_abacus": 2, "flow_efficient": 1, "flow_reserve": 2,
	"flow_tidal": 2, "flow_draught": 1, "flow_found": 1, "flow_press": 1,
	"flow_cap": 1, "flow_inf": 4,
	"gear_bearings": 3, "gear_arith": 2, "gear_hand": 2, "gear_salvage": 2,
	"gear_governor": 2, "gear_tools": 2, "gear_bulk": 1, "gear_winding": 1,
	"gear_flywheel": 2, "gear_assembly": 1, "gear_counter": 1,
	"astral_reader": 2, "astral_eye": 2, "astral_chaser": 1, "astral_study": 2,
	"astral_focus": 1, "astral_sky": 2, "astral_catch": 1, "astral_ledger": 1,
	"astral_fate": 2, "astral_map": 1, "astral_ephem": 2,
	"chrono_hour": 1, "chrono_watch": 2, "chrono_epoch": 1, "chrono_pendulum": 2,
	"chrono_night": 1, "chrono_moments": 1, "chrono_foresight": 1, "chrono_cycle": 2,
	"chrono_core": 2, "chrono_div": 1,
	"nova_spark": 2, "nova_palm": 2, "nova_pulse": 1, "nova_rhythm": 2,
	"nova_flare": 2, "nova_cadence": 1, "nova_kindled": 1, "nova_thunder": 1,
	"nova_super": 1, "nova_echo": 1,
}

const ALT_LOADOUT_A: Dictionary = {
	"flow_well": 5, "flow_polish": 3, "flow_prospect": 3, "flow_thrift": 3,
	"flow_ley": 3, "flow_abacus": 2, "flow_efficient": 3, "flow_reserve": 2,
	"flow_tidal": 2, "flow_draught": 3, "flow_found": 2, "flow_press": 2,
	"flow_cap": 1, "flow_inf": 6,
}

const ALT_LOADOUT_B: Dictionary = {
	"nova_spark": 5, "nova_palm": 4, "nova_pulse": 4, "nova_rhythm": 4,
	"nova_flare": 3, "nova_cadence": 3, "nova_kindled": 3, "nova_thunder": 3,
	"nova_super": 1, "nova_echo": 2, "nova_tidal": 1,
}


func _ready() -> void:
	Game.save_enabled = true
	Game.new_game()

	# --- Early/mid cycle ------------------------------------------------
	Game.aether = 150000.0
	Game.total_aether = 150000.0
	Game.cycle_aether = 150000.0
	for gid in ["well", "gearmill", "lens", "armillary"]:
		Game.buy_generator(gid, 15)
	Game.simulate(240.0)
	Game.add_aether(4.0e6)
	for gid in ["well", "gearmill", "lens", "armillary", "tidal", "kiln"]:
		Game.buy_generator(gid, 12)
	Game.add_aether(2.0e6)
	Game.stats["total_winds"] = 1750.0
	Game.stats["winds_cycle"] = 260.0
	Game.stats["crits"] = 132.0
	Game.stats["manual_winds"] = 1400.0
	Game.stats["events_seen"] = 4.0
	Game.stats["comets"] = 4.0
	Game.stats["zenith_catches"] = 2.0
	Game.stats["generators_bought"] = 140.0

	# --- Tree ------------------------------------------------------------
	var cost: float = Game.loadout_cost(BUILD)
	Game.insight = cost + 23.0
	Game.stats["insight_earned"] = cost + 61.0
	if not Game.apply_tree_build(BUILD):
		push_error("Preview tree build failed (cost %s, insight %s)" % [cost, Game.insight])
	Game.branch_ranks = Game.branch_ranks
	Game.save_loadout(0)
	Game.loadouts[1] = ALT_LOADOUT_A.duplicate(true)
	Game.loadouts[2] = ALT_LOADOUT_B.duplicate(true)

	# --- Ascensions and a rewind ----------------------------------------
	for target in [1.6e6, 7.5e6, 4.0e7]:
		Game.cycle_aether = target
		Game.ascend()
	Game.rewind()
	Game.stats["aeons_total"] = float(Game.stats.get("aeons_total", 0.0)) + 32.0
	Game.aeons = float(Game.aeons) + 32.0
	for target in [1.4e6, 8.0e6]:
		Game.cycle_aether = target
		Game.ascend()
	# Aeon upgrades
	for aid in ["aeon_dawn", "aeon_dawn", "aeon_hours", "aeon_engine", "aeon_engine", "aeon_quick"]:
		Game.buy_aeon(aid)
	# Attunements
	for aid in ["att_furnace", "att_furnace", "att_mind", "att_mind", "att_fingers", "att_pockets", "att_longitude", "att_glass", "att_prism"]:
		Game.buy_attunement(aid)
	# Doctrines (weight 7 of budget 8 at level 2)
	for did in ["doc_sluggish", "doc_expensive", "doc_day", "doc_focus", "doc_fog"]:
		Game.toggle_doctrine(did)

	# --- Mid-run economy for the Orrery view ----------------------------
	Game.add_aether(6.5e6)
	for gid in ["well", "gearmill", "lens", "armillary", "tidal", "kiln"]:
		Game.buy_generator(gid, 14)
	Game.simulate(150.0)
	Game.add_aether(1.2e6)
	Game.toggle_auto("well")
	Game.toggle_auto("gearmill")
	Game.toggle_auto("lens")
	Game.toggle_auto("armillary")
	# Observations: claim anything that is ready.
	for o in Data.observations:
		var oid: String = str(o.get("id", ""))
		if Game.observation_can_claim(oid):
			Game.claim_observation(oid)
	for o2 in Data.observations:
		var oid2: String = str(o2.get("id", ""))
		if Game.observation_can_claim(oid2):
			Game.claim_observation(oid2)
	Game.guide_index = Data.guide.size()
	Game.settings["tutorial"] = true
	Game.check_achievements()
	Game.save_game()
	print("[Preview] level=%d stardust=%s aeons=%s insight=%s tree_ranks=%d attune=%d doc_weight=%d ach=%d obs=%d aether=%s aps=%s" % [
		Game.ascension_level, Game.stardust, Game.aeons, Game.insight, Game.tree_ranks_total,
		Game.attune_ranks_total, Game.doc_weight, Game.achievements.size(), Game.stats.get("observations_claimed", 0), Game.aether, Game.aps(),
	])
	get_tree().quit()
