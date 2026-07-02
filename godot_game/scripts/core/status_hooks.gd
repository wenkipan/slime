extends RefCounted

const EffectPrimitives = preload("res://scripts/core/effect_primitives.gd")


func register(bus) -> void:
	if bus == null:
		return
	bus.subscribe("card_drawn", self, "_on_card_drawn")
	bus.subscribe("slime_created", self, "_on_slime_created")


func _on_card_drawn(event: Dictionary, game) -> void:
	if game == null:
		return
	var count: int = int(event.get("payload", {}).get("count", 1))
	if count <= 0:
		return
	var source := str(event.get("payload", {}).get("source", ""))
	if source != game.DRAW_SOURCE_CARD_EFFECT:
		return
	var triggers: Array = []
	for slime in game.slimes:
		if game.has_method("_slime_can_trigger_status") and not game._slime_can_trigger_status(slime, "迅捷"):
			continue
		var level: int = int(game._status_level(slime, "迅捷"))
		if level > 0:
			triggers.append({
				"id": int(slime["id"]),
				"growth": float(level),
			})
	for trigger in triggers:
		for index in range(count):
			EffectPrimitives.grow_slime_by_id(game, int(trigger["id"]), float(trigger["growth"]))


func _on_slime_created(event: Dictionary, game) -> void:
	if game == null:
		return
	var created_id: int = int(event.get("payload", {}).get("slime_id", -1))
	var triggers: Array = []
	for slime in game.slimes:
		if int(slime["id"]) == created_id:
			continue
		if game.has_method("_slime_can_trigger_status") and not game._slime_can_trigger_status(slime, "同化"):
			continue
		var level: int = int(game._status_level(slime, "同化"))
		if level > 0:
			triggers.append({
				"id": int(slime["id"]),
				"growth": float(level),
			})
	for trigger in triggers:
		EffectPrimitives.grow_slime_by_id(game, int(trigger["id"]), float(trigger["growth"]))
