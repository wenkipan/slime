extends RefCounted

const GameData = preload("res://scripts/game_data.gd")


static func export_state(game) -> Dictionary:
	return {
		"current_round": game.current_round,
		"current_battle_index": game.current_battle_index,
		"target_size": game.target_size,
		"rng_state": game.rng.state,
		"round_hazards": game.round_hazards.duplicate(),
		"plays_this_round": game.plays_this_round,
		"slimes_died_this_round": game.slimes_died_this_round,
		"slimes_grew_this_round": game.slimes_grew_this_round,
		"slimes_created_this_round": game.slimes_created_this_round,
		"consume_triggers_this_round": game.consume_triggers_this_round,
		"last_played_card_name": game.last_played_card_name,
		"slow_beast_active_ids": game.slow_beast_active_ids.duplicate(),
		"max_plays_this_round": game.max_plays_this_round,
		"skip_status_next": game.skip_status_next,
		"game_over": game.game_over,
		"gold": game.gold,
		"awaiting_reward": game.awaiting_reward,
		"reward_stage": game.reward_stage,
		"reward_context_battle_number": game.reward_context_battle_number,
		"reward_context_event_group": game.reward_context_event_group,
		"reward_context_tag": game.reward_context_tag,
		"reward_choices": game.reward_choices.duplicate(true),
		"noncombat_events_remaining": game.noncombat_events_remaining,
		"starting_slime_size_bonus": game.starting_slime_size_bonus,
		"starting_slime_statuses": game.starting_slime_statuses.duplicate(true),
		"shop_remove_count": game.shop_remove_count,
		"shop_refresh_count": game.shop_refresh_count,
		"shop_choices": game.shop_choices.duplicate(true),
		"run_deck": game.run_deck.duplicate(),
		"upgraded_card_defs": game.upgraded_card_defs.duplicate(true),
		"upgraded_card_serial": game.upgraded_card_serial,
		"next_slime_id": game.next_slime_id,
		"selected_slime_id": game.selected_slime_id,
		"upcoming_negative": game.upcoming_negative,
		"deck": game.deck.duplicate(),
		"hand": hand_names(game),
		"discard": game.discard.duplicate(),
		"negative_deck": game.negative_deck.duplicate(),
		"slimes": slime_snapshots(game),
		"event_log": game.event_log.duplicate(),
		"result_text": game.result_label.text if game.result_label != null else "",
	}


static func import_state(game, state: Dictionary) -> Dictionary:
	game.current_round = int(state.get("current_round", game.current_round))
	game.current_battle_index = int(state.get("current_battle_index", game.current_battle_index))
	game.target_size = float(state.get("target_size", game.target_size))
	if state.has("rng_state"):
		game.rng.state = int(state["rng_state"])
	game.round_hazards = string_array(state.get("round_hazards", game.round_hazards))
	game.plays_this_round = int(state.get("plays_this_round", game.plays_this_round))
	game.slimes_died_this_round = int(state.get("slimes_died_this_round", game.slimes_died_this_round))
	game.slimes_grew_this_round = bool(state.get("slimes_grew_this_round", game.slimes_grew_this_round))
	game.slimes_created_this_round = bool(state.get("slimes_created_this_round", game.slimes_created_this_round))
	game.consume_triggers_this_round = int(state.get("consume_triggers_this_round", game.consume_triggers_this_round))
	game.last_played_card_name = str(state.get("last_played_card_name", game.last_played_card_name))
	game.slow_beast_active_ids = int_array(state.get("slow_beast_active_ids", game.slow_beast_active_ids))
	game.max_plays_this_round = int(state.get("max_plays_this_round", game.max_plays_this_round))
	game.skip_status_next = bool(state.get("skip_status_next", game.skip_status_next))
	game.game_over = bool(state.get("game_over", game.game_over))
	game.gold = int(state.get("gold", game.gold))
	game.awaiting_reward = bool(state.get("awaiting_reward", game.awaiting_reward))
	game.reward_stage = str(state.get("reward_stage", game.reward_stage))
	game.reward_context_battle_number = int(state.get("reward_context_battle_number", game.reward_context_battle_number))
	game.reward_context_tag = str(state.get("reward_context_tag", game.reward_context_tag))
	game.reward_choices = reward_choices_from_state(state.get("reward_choices", game.reward_choices))
	game.noncombat_events_remaining = int(state.get("noncombat_events_remaining", game.noncombat_events_remaining))
	var fallback_event_index: int = game.NONCOMBAT_EVENTS_AFTER_BATTLE - game.noncombat_events_remaining + 1
	var fallback_event_group: int = game._reward_event_group_for_index(fallback_event_index) if game.awaiting_reward else game.REWARD_EVENT_GROUP_NONE
	game.reward_context_event_group = int(state.get("reward_context_event_group", fallback_event_group))
	game.starting_slime_size_bonus = float(state.get("starting_slime_size_bonus", game.starting_slime_size_bonus))
	game.starting_slime_statuses = status_dictionary(state.get("starting_slime_statuses", game.starting_slime_statuses))
	game.shop_remove_count = int(state.get("shop_remove_count", game.shop_remove_count))
	game.shop_refresh_count = int(state.get("shop_refresh_count", game.shop_refresh_count))
	game.shop_choices = reward_choices_from_state(state.get("shop_choices", game.shop_choices))
	game.run_deck = string_array(state.get("run_deck", game.run_deck))
	if game.run_deck.is_empty():
		game.run_deck = GameData.starting_deck()
	game.upgraded_card_defs.clear()
	var raw_upgraded = state.get("upgraded_card_defs", {})
	if typeof(raw_upgraded) == TYPE_DICTIONARY:
		for card_name in raw_upgraded.keys():
			var raw_card = raw_upgraded[card_name]
			if typeof(raw_card) != TYPE_DICTIONARY:
				continue
			var card_def: Dictionary = raw_card.duplicate(true)
			game.upgraded_card_defs[str(card_name)] = card_def
			game.card_defs[str(card_name)] = card_def
	game.upgraded_card_serial = int(state.get("upgraded_card_serial", game.upgraded_card_serial))
	game.next_slime_id = int(state.get("next_slime_id", game.next_slime_id))
	game.selected_slime_id = int(state.get("selected_slime_id", game.selected_slime_id))
	game.upcoming_negative = str(state.get("upcoming_negative", game.upcoming_negative))

	game.deck = string_array(state.get("deck", game.deck))
	game.discard = string_array(state.get("discard", game.discard))
	game.negative_deck = string_array(state.get("negative_deck", game.negative_deck))

	game.hand.clear()
	for card_name in string_array(state.get("hand", [])):
		game._add_card_to_hand(card_name)

	game.slimes.clear()
	var raw_slimes = state.get("slimes", [])
	if typeof(raw_slimes) == TYPE_ARRAY:
		for raw_slime in raw_slimes:
			if typeof(raw_slime) != TYPE_DICTIONARY:
				continue
			game.slimes.append({
				"id": int(raw_slime.get("id", 0)),
				"size": float(raw_slime.get("size", 0.0)),
				"statuses": status_dictionary(raw_slime.get("statuses", {})),
				"inspiration_cooldown": int(raw_slime.get("inspiration_cooldown", 0)),
				"status_cooldowns": int_dictionary(raw_slime.get("status_cooldowns", {})),
				"battle_status_used": bool_dictionary(raw_slime.get("battle_status_used", {})),
			})

	game.event_log = string_array(state.get("event_log", game.event_log))
	if game.result_label != null:
		game.result_label.text = str(state.get("result_text", game.result_label.text))
		if not game.awaiting_reward and not game.game_over:
			game.result_label.text = ""
	game._refresh_all()
	return {"ok": true, "error": ""}


static func save_state(game, path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return {"ok": false, "error": "failed to open state file for writing: %s" % path}
	file.store_string(JSON.stringify(export_state(game), "\t"))
	return {"ok": true, "error": ""}


static func hand_names(game) -> Array:
	var result: Array = []
	for card in game.hand:
		result.append(str(card["name"]))
	return result


static func slime_snapshots(game) -> Array:
	var result: Array = []
	for slime in game.slimes:
		result.append({
			"id": int(slime["id"]),
			"size": float(slime["size"]),
			"statuses": game._copy_statuses(slime["statuses"]),
			"inspiration_cooldown": int(slime.get("inspiration_cooldown", 0)),
			"status_cooldowns": slime.get("status_cooldowns", {}).duplicate(true),
			"battle_status_used": slime.get("battle_status_used", {}).duplicate(true),
		})
	return result


static func stable_string(value) -> String:
	match typeof(value):
		TYPE_DICTIONARY:
			var keys: Array = value.keys()
			keys.sort()
			var pieces := PackedStringArray()
			for key in keys:
				pieces.append("%s:%s" % [JSON.stringify(str(key)), stable_string(value[key])])
			return "{%s}" % ",".join(pieces)
		TYPE_ARRAY:
			var pieces := PackedStringArray()
			for item in value:
				pieces.append(stable_string(item))
			return "[%s]" % ",".join(pieces)
		TYPE_STRING:
			return JSON.stringify(str(value))
		TYPE_FLOAT:
			return "%.6f" % float(value)
		TYPE_INT:
			return str(int(value))
		TYPE_BOOL:
			return "true" if bool(value) else "false"
		TYPE_NIL:
			return "null"
	return JSON.stringify(value)


static func string_array(raw) -> Array:
	var result: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return result
	for item in raw:
		result.append(str(item))
	return result


static func int_array(raw) -> Array[int]:
	var result: Array[int] = []
	if typeof(raw) != TYPE_ARRAY:
		return result
	for item in raw:
		result.append(int(item))
	return result


static func reward_choices_from_state(raw) -> Array:
	var result: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return result
	for item in raw:
		if typeof(item) == TYPE_DICTIONARY:
			result.append(item.duplicate(true))
		else:
			result.append(str(item))
	return result


static func status_dictionary(raw) -> Dictionary:
	var result := {}
	if typeof(raw) != TYPE_DICTIONARY:
		return result
	for status in raw.keys():
		var level := int(raw[status])
		if level > 0:
			result[str(status)] = level
	return result


static func int_dictionary(raw) -> Dictionary:
	var result := {}
	if typeof(raw) != TYPE_DICTIONARY:
		return result
	for key in raw.keys():
		var value := int(raw[key])
		if value > 0:
			result[str(key)] = value
	return result


static func bool_dictionary(raw) -> Dictionary:
	var result := {}
	if typeof(raw) != TYPE_DICTIONARY:
		return result
	for key in raw.keys():
		if bool(raw[key]):
			result[str(key)] = true
	return result
