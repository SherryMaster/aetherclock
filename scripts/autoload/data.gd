extends GameData
## Autoload `Data` — the single validated content database shared by every screen.

func _ready() -> void:
	var ok := load_all("res://data")
	if not ok:
		push_error("Aetherclock content validation failed: " + "; ".join(errors))
	else:
		print("[Data] Loaded %d engines, %d tree nodes (%d branches), %d attunements, %d doctrines, %d aeons, %d achievements, %d observations." % [
			generators.size(), tree_nodes.size(), branches.size(), attunements.size(),
			doctrines.size(), aeons.size(), achievements.size(), observations.size()
		])
