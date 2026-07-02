extends RefCounted

var game


func _init(game_ref) -> void:
	game = game_ref


func restart_game() -> Dictionary:
	game.start_new_game()
	return {"ok": true, "type": "restart", "message": "started a new game"}


func select_slime(action: Dictionary) -> Dictionary:
	var slime_id := int(action.get("slime_id", action.get("target", -1)))
	if game._find_slime(slime_id).is_empty():
		return {"ok": false, "type": "select", "message": "slime not found: #%d" % slime_id}
	game.selected_slime_id = slime_id
	game._refresh_all()
	return {"ok": true, "type": "select", "message": "selected slime #%d" % slime_id}


func end_round() -> Dictionary:
	if game.game_over:
		return {"ok": false, "type": "end_round", "message": "game is already over"}
	if game.awaiting_reward:
		return {"ok": false, "type": "end_round", "message": "choose a reward before ending a round"}
	if game.hand.is_empty():
		return {"ok": true, "type": "end_round", "message": "hand is empty; no manual end needed"}
	game._end_player_phase()
	return {"ok": true, "type": "end_round", "message": "ended player phase"}


func play_action(action: Dictionary) -> Dictionary:
	if game.game_over:
		return {"ok": false, "type": "play", "message": "game is already over"}
	if game.awaiting_reward:
		return {"ok": false, "type": "play", "message": "choose a reward before playing cards"}
	var has_primary_target := action.has("target") or action.has("target_id")
	var target_id := int(action.get("target", action.get("target_id", game.selected_slime_id)))
	if target_id > 0:
		if game._find_slime(target_id).is_empty():
			return {"ok": false, "type": "play", "message": "slime not found: #%d" % target_id}
		game.selected_slime_id = target_id

	var index := -1
	if action.has("index"):
		index = int(action["index"])
	elif action.has("card"):
		index = find_hand_card(str(action["card"]))
	else:
		return {"ok": false, "type": "play", "message": "play action needs card or index"}

	if index < 0 or index >= game.hand.size():
		return {"ok": false, "type": "play", "message": "card not found in hand"}
	var card: Dictionary = game.hand[index]
	if game._card_is_disabled(card):
		return {"ok": false, "type": "play", "message": "card is not playable now: %s" % card["name"]}
	var secondary_target := int(action.get("secondary_target", action.get("target_b", -1)))
	var targets_needed: int = game._card_targets_needed(card)
	if targets_needed >= 2:
		if not has_primary_target:
			return {"ok": false, "type": "play", "message": "%s needs target and target_b" % str(card["name"])}
		if secondary_target <= 0:
			return {"ok": false, "type": "play", "message": "%s needs target and target_b" % str(card["name"])}
		if game._find_slime(secondary_target).is_empty():
			return {"ok": false, "type": "play", "message": "secondary slime not found: #%d" % secondary_target}
		if secondary_target == target_id:
			return {"ok": false, "type": "play", "message": "target_b must be different from target"}
	elif secondary_target > 0 and game._find_slime(secondary_target).is_empty():
		return {"ok": false, "type": "play", "message": "secondary slime not found: #%d" % secondary_target}
	game.pending_targets.clear()
	if targets_needed >= 1 and target_id > 0:
		game.pending_targets.append(target_id)
	if targets_needed >= 2 and secondary_target > 0:
		game.pending_targets.append(secondary_target)
	game.pending_status_choice = str(action.get("status", ""))
	game.pending_discard_count = int(action.get("discard_count", -1))
	game.pending_action_count = int(action.get("count", -1))
	var card_name := str(card["name"])
	game._play_card(index)
	return {"ok": true, "type": "play", "message": "played %s" % card_name}


func reward_action(action: Dictionary) -> Dictionary:
	if bool(action.get("skip", false)):
		return skip_reward()
	if not game.awaiting_reward:
		return {"ok": false, "type": "choose_reward", "message": "no reward choices are available"}
	var index := -1
	if action.has("index"):
		index = int(action["index"])
	elif action.has("reward_type"):
		index = find_reward_choice(str(action["reward_type"]))
	elif action.has("card"):
		index = find_reward_choice(str(action["card"]))
	else:
		return {"ok": false, "type": "choose_reward", "message": "choose_reward needs card or index"}
	if index < 0 or index >= game.reward_choices.size():
		return {"ok": false, "type": "choose_reward", "message": "reward choice not found"}
	var chosen := reward_choice_label(game.reward_choices[index])
	var number_index := int(action.get("number_index", -1))
	var delta := int(action.get("delta", 1))
	if not game._choose_reward(index, number_index, delta):
		return {"ok": false, "type": "choose_reward", "message": "failed to choose reward"}
	return {"ok": true, "type": "choose_reward", "message": "chose %s" % chosen}


func back_reward() -> Dictionary:
	if not game.awaiting_reward:
		return {"ok": false, "type": "back_reward", "message": "no reward screen is open"}
	game._return_to_reward_type_choices()
	return {"ok": true, "type": "back_reward", "message": "returned to previous reward choices"}


func skip_reward() -> Dictionary:
	if not game.awaiting_reward:
		return {"ok": false, "type": "skip_reward", "message": "no reward choices are available"}
	if not game._skip_reward():
		return {"ok": false, "type": "skip_reward", "message": "failed to skip reward"}
	return {"ok": true, "type": "skip_reward", "message": "skipped reward"}


func find_hand_card(card_name: String) -> int:
	for index in range(game.hand.size()):
		if str(game.hand[index]["name"]) == card_name:
			return index
	return -1


func find_reward_choice(name: String) -> int:
	for index in range(game.reward_choices.size()):
		var choice = game.reward_choices[index]
		if typeof(choice) == TYPE_DICTIONARY:
			if str(choice.get("kind", "")) == name:
				return index
			if str(choice.get("name", "")) == name:
				return index
			if str(choice.get("card_name", "")) == name:
				return index
		elif str(choice) == name:
			return index
	return -1


func reward_choice_label(choice) -> String:
	if typeof(choice) == TYPE_DICTIONARY:
		if str(choice.get("name", "")) != "":
			return str(choice.get("name", ""))
		if str(choice.get("card_name", "")) != "":
			return str(choice.get("card_name", ""))
	return str(choice)
