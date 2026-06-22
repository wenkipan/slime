extends RefCounted

const GameData = preload("res://scripts/game_data.gd")

var game


func _init(game_ref) -> void:
	game = game_ref


static func arg_value(args, key: String, fallback: String = "") -> String:
	for index in range(args.size()):
		var arg := str(args[index])
		if arg == key and index + 1 < args.size():
			return str(args[index + 1])
		if arg.begins_with("%s=" % key):
			return arg.substr(key.length() + 1)
	return fallback


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var ok := true
	var errors: Array = []
	var action_results: Array = []

	var load_path := arg_value(args, "--api-load")
	if load_path != "":
		var load_result := load_state(load_path)
		if not bool(load_result["ok"]):
			ok = false
			errors.append(str(load_result["error"]))

	if ok:
		var actions_path := arg_value(args, "--api-actions")
		var actions: Array = []
		if actions_path != "":
			var action_read := read_json_file(actions_path)
			if not bool(action_read["ok"]):
				ok = false
				errors.append(str(action_read["error"]))
			else:
				actions = actions_from_data(action_read["data"])
		for action in actions:
			var action_result := apply_action(action)
			action_results.append(action_result)
			if not bool(action_result["ok"]):
				ok = false
				errors.append(str(action_result["message"]))
				break

	var save_path := arg_value(args, "--api-save")
	if save_path != "":
		var save_result := save_state(save_path)
		if not bool(save_result["ok"]):
			ok = false
			errors.append(str(save_result["error"]))

	emit({
		"ok": ok,
		"errors": errors,
		"actions": action_results,
		"state": public_state(),
	})
	game.get_tree().quit(0 if ok else 1)


func read_json_file(path: String) -> Dictionary:
	if path == "":
		return {"ok": false, "error": "missing json path", "data": null}
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "json file not found: %s" % path, "data": null}
	var text := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(text)
	if data == null:
		return {"ok": false, "error": "failed to parse json file: %s" % path, "data": null}
	return {"ok": true, "error": "", "data": data}


func actions_from_data(data) -> Array:
	if typeof(data) == TYPE_ARRAY:
		return data
	if typeof(data) == TYPE_DICTIONARY and data.has("actions"):
		var actions = data["actions"]
		if typeof(actions) == TYPE_ARRAY:
			return actions
	if typeof(data) == TYPE_DICTIONARY:
		return [data]
	return []


func apply_action(action) -> Dictionary:
	var before_log: int = game.event_log.size()
	if typeof(action) != TYPE_DICTIONARY:
		return action_result(false, "invalid", "action must be a JSON object", before_log)

	var action_type := str(action.get("type", "play"))
	match action_type:
		"snapshot":
			return action_result(true, action_type, "captured state snapshot", before_log, snapshot_payload())
		"legal_actions":
			return action_result(true, action_type, "listed legal actions", before_log, {
				"legal_actions": legal_actions(),
				"state_hash": state_hash(),
			})
		"batch_eval":
			return apply_batch_eval_action(action, before_log)
		"batch_eval_states":
			return apply_batch_eval_states_action(action, before_log)
		"restart":
			game.start_new_game()
			return action_result(true, action_type, "started a new game", before_log)
		"select":
			var slime_id := int(action.get("slime_id", action.get("target", -1)))
			if game._find_slime(slime_id).is_empty():
				return action_result(false, action_type, "slime not found: #%d" % slime_id, before_log)
			game.selected_slime_id = slime_id
			game._refresh_all()
			return action_result(true, action_type, "selected slime #%d" % slime_id, before_log)
		"play":
			return apply_play_action(action, before_log)
		"choose_reward", "reward":
			return apply_reward_action(action, before_log)
		"back_reward", "return_reward":
			return apply_back_reward_action(action_type, before_log)
		"skip_reward":
			return apply_skip_reward_action(action_type, before_log)
		"end_round", "end":
			if game.game_over:
				return action_result(false, action_type, "game is already over", before_log)
			if game.awaiting_reward:
				return action_result(false, action_type, "choose a reward before ending a round", before_log)
			if game.hand.is_empty():
				return action_result(true, action_type, "hand is empty; no manual end needed", before_log)
			game._end_player_phase()
			return action_result(true, action_type, "ended player phase", before_log)
	return action_result(false, action_type, "unknown action type: %s" % action_type, before_log)


func apply_play_action(action: Dictionary, before_log: int) -> Dictionary:
	if game.game_over:
		return action_result(false, "play", "game is already over", before_log)
	if game.awaiting_reward:
		return action_result(false, "play", "choose a reward before playing cards", before_log)
	var has_primary_target := action.has("target") or action.has("target_id")
	var target_id := int(action.get("target", action.get("target_id", game.selected_slime_id)))
	if target_id > 0:
		if game._find_slime(target_id).is_empty():
			return action_result(false, "play", "slime not found: #%d" % target_id, before_log)
		game.selected_slime_id = target_id

	var index := -1
	if action.has("index"):
		index = int(action["index"])
	elif action.has("card"):
		index = find_hand_card(str(action["card"]))
	else:
		return action_result(false, "play", "play action needs card or index", before_log)

	if index < 0 or index >= game.hand.size():
		return action_result(false, "play", "card not found in hand", before_log)
	var card: Dictionary = game.hand[index]
	if game._card_is_disabled(card):
		return action_result(false, "play", "card is not playable now: %s" % card["name"], before_log)
	var secondary_target := int(action.get("secondary_target", action.get("target_b", -1)))
	var targets_needed: int = game._card_targets_needed(card)
	if targets_needed >= 2:
		if not has_primary_target:
			return action_result(false, "play", "%s needs target and target_b" % str(card["name"]), before_log)
		if secondary_target <= 0:
			return action_result(false, "play", "%s needs target and target_b" % str(card["name"]), before_log)
		if game._find_slime(secondary_target).is_empty():
			return action_result(false, "play", "secondary slime not found: #%d" % secondary_target, before_log)
		if secondary_target == target_id:
			return action_result(false, "play", "target_b must be different from target", before_log)
	elif secondary_target > 0 and game._find_slime(secondary_target).is_empty():
		return action_result(false, "play", "secondary slime not found: #%d" % secondary_target, before_log)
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
	return action_result(true, "play", "played %s" % card_name, before_log)


func apply_reward_action(action: Dictionary, before_log: int) -> Dictionary:
	if bool(action.get("skip", false)):
		return apply_skip_reward_action("skip_reward", before_log)
	if not game.awaiting_reward:
		return action_result(false, "choose_reward", "no reward choices are available", before_log)
	var index := -1
	if action.has("index"):
		index = int(action["index"])
	elif action.has("reward_type"):
		index = find_reward_choice(str(action["reward_type"]))
	elif action.has("card"):
		index = find_reward_choice(str(action["card"]))
	else:
		return action_result(false, "choose_reward", "choose_reward needs card or index", before_log)
	if index < 0 or index >= game.reward_choices.size():
		return action_result(false, "choose_reward", "reward choice not found", before_log)
	var chosen := reward_choice_label(game.reward_choices[index])
	var number_index := int(action.get("number_index", -1))
	var delta := int(action.get("delta", 1))
	if not game._choose_reward(index, number_index, delta):
		return action_result(false, "choose_reward", "failed to choose reward", before_log)
	return action_result(true, "choose_reward", "chose %s" % chosen, before_log)


func apply_back_reward_action(action_type: String, before_log: int) -> Dictionary:
	if not game.awaiting_reward:
		return action_result(false, action_type, "no reward screen is open", before_log)
	game._return_to_reward_type_choices()
	return action_result(true, action_type, "returned to previous reward choices", before_log)


func apply_skip_reward_action(action_type: String, before_log: int) -> Dictionary:
	if not game.awaiting_reward:
		return action_result(false, action_type, "no reward choices are available", before_log)
	if not game._skip_reward():
		return action_result(false, action_type, "failed to skip reward", before_log)
	return action_result(true, action_type, "skipped reward", before_log)


func apply_batch_eval_action(action: Dictionary, before_log: int) -> Dictionary:
	var raw_branches = action.get("branches", [])
	if typeof(raw_branches) != TYPE_ARRAY:
		return action_result(false, "batch_eval", "branches must be an array", before_log)
	var base_state := export_state().duplicate(true)
	var results: Array = []
	for branch_index in range(raw_branches.size()):
		var raw_branch = raw_branches[branch_index]
		if typeof(raw_branch) != TYPE_DICTIONARY:
			results.append({
				"id": branch_index,
				"ok": false,
				"message": "branch must be a JSON object",
				"actions": [],
			})
			continue
		var branch: Dictionary = raw_branch
		var branch_id = branch.get("id", branch_index)
		var branch_actions := actions_from_data(branch.get("actions", []))
		import_state(base_state.duplicate(true))
		var branch_results: Array = []
		var ok := true
		var message := "ok"
		for branch_action in branch_actions:
			var branch_result := apply_action(branch_action)
			branch_results.append(branch_result)
			if not bool(branch_result.get("ok", false)):
				ok = false
				message = str(branch_result.get("message", "branch action failed"))
				break
		results.append({
			"id": branch_id,
			"ok": ok,
			"message": message,
			"actions": branch_results,
			"terminal": game.game_over or game.awaiting_reward,
			"score": evaluate_current_state(),
			"state_hash": state_hash(),
			"state": public_state(),
			"export_state": export_state(),
			"legal_actions": legal_actions(),
		})
	import_state(base_state.duplicate(true))
	return action_result(true, "batch_eval", "evaluated %d branch(es)" % results.size(), before_log, {
		"branches": results,
		"state_hash": state_hash(),
	})


func apply_batch_eval_states_action(action: Dictionary, before_log: int) -> Dictionary:
	var raw_scenarios = action.get("scenarios", [])
	if typeof(raw_scenarios) != TYPE_ARRAY:
		return action_result(false, "batch_eval_states", "scenarios must be an array", before_log)
	var original_state := export_state().duplicate(true)
	var scenario_results: Array = []
	for scenario_index in range(raw_scenarios.size()):
		var raw_scenario = raw_scenarios[scenario_index]
		if typeof(raw_scenario) != TYPE_DICTIONARY:
			scenario_results.append({
				"id": scenario_index,
				"ok": false,
				"message": "scenario must be a JSON object",
				"branches": [],
			})
			continue
		var scenario: Dictionary = raw_scenario
		var scenario_state = scenario.get("state", {})
		if typeof(scenario_state) != TYPE_DICTIONARY:
			scenario_results.append({
				"id": scenario.get("id", scenario_index),
				"ok": false,
				"message": "scenario state must be a JSON object",
				"branches": [],
			})
			continue
		var import_result := import_state((scenario_state as Dictionary).duplicate(true))
		if not bool(import_result.get("ok", false)):
			scenario_results.append({
				"id": scenario.get("id", scenario_index),
				"ok": false,
				"message": str(import_result.get("error", "failed to import scenario state")),
				"branches": [],
			})
			continue
		var scenario_base := export_state().duplicate(true)
		var branches := actions_from_data(scenario.get("branches", []))
		var branch_results: Array = []
		for branch_index in range(branches.size()):
			var raw_branch = branches[branch_index]
			if typeof(raw_branch) != TYPE_DICTIONARY:
				branch_results.append({
					"id": branch_index,
					"ok": false,
					"message": "branch must be a JSON object",
					"actions": [],
				})
				continue
			var branch: Dictionary = raw_branch
			var branch_actions := actions_from_data(branch.get("actions", []))
			import_state(scenario_base.duplicate(true))
			var action_results: Array = []
			var ok := true
			var message := "ok"
			for branch_action in branch_actions:
				var branch_result := apply_action(branch_action)
				action_results.append(branch_result)
				if not bool(branch_result.get("ok", false)):
					ok = false
					message = str(branch_result.get("message", "branch action failed"))
					break
			branch_results.append({
				"id": branch.get("id", branch_index),
				"ok": ok,
				"message": message,
				"actions": action_results,
				"terminal": game.game_over or game.awaiting_reward,
				"score": evaluate_current_state(),
				"state_hash": state_hash(),
				"state": public_state(),
				"export_state": export_state(),
				"legal_actions": legal_actions(),
			})
		scenario_results.append({
			"id": scenario.get("id", scenario_index),
			"ok": true,
			"message": "ok",
			"branches": branch_results,
		})
	import_state(original_state.duplicate(true))
	return action_result(true, "batch_eval_states", "evaluated %d scenario(s)" % scenario_results.size(), before_log, {
		"scenarios": scenario_results,
		"state_hash": state_hash(),
	})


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


func action_result(ok: bool, action_type: String, message: String, before_log: int, extra: Dictionary = {}) -> Dictionary:
	var result := {
		"ok": ok,
		"type": action_type,
		"message": message,
		"log": game.event_log.slice(before_log),
	}
	for key in extra.keys():
		result[key] = extra[key]
	return result


func snapshot_payload() -> Dictionary:
	return {
		"state": public_state(),
		"export_state": export_state(),
		"legal_actions": legal_actions(),
		"state_hash": state_hash(),
		"score": evaluate_current_state(),
	}


func public_state() -> Dictionary:
	var upcoming := {}
	if game.upcoming_negative != "" and game.card_defs.has(game.upcoming_negative):
		upcoming = public_card(game.card_defs[game.upcoming_negative], false)
	return {
		"target_size": game.target_size,
		"battle": game.current_battle_index + 1,
		"max_rounds": GameData.MAX_ROUNDS,
		"current_round": game.current_round,
		"plays_this_round": game.plays_this_round,
		"total_size": game._total_size(),
		"slime_count": game.slimes.size(),
		"selected_slime_id": game.selected_slime_id,
		"game_over": game.game_over,
		"result": game.result_label.text,
		"gold": game.gold,
		"awaiting_reward": game.awaiting_reward,
		"reward_stage": game.reward_stage,
		"reward_context_event_group": game.reward_context_event_group,
		"reward_context_tag": game.reward_context_tag,
		"noncombat_events_remaining": game.noncombat_events_remaining,
		"reward_choices": public_reward_choices(),
		"starting_slime_size_bonus": game.starting_slime_size_bonus,
		"starting_slime_statuses": game.starting_slime_statuses.duplicate(true),
		"run_deck": game.run_deck.duplicate(),
		"upcoming_negative": upcoming,
		"round_end_preview": game._round_end_preview(),
		"skip_status_next": game.skip_status_next,
		"max_plays_this_round": game.max_plays_this_round,
		"deck_count": game.deck.size(),
		"discard_count": game.discard.size(),
		"hand": public_hand(),
		"slimes": public_slimes(),
		"state_hash": state_hash(),
		"recent_log": game.event_log.slice(maxi(game.event_log.size() - 12, 0)),
	}


func public_hand() -> Array:
	var result: Array = []
	for index in range(game.hand.size()):
		result.append(public_card(game.hand[index], game._card_is_disabled(game.hand[index]), index))
	return result


func public_reward_choices() -> Array:
	var result: Array = []
	for index in range(game.reward_choices.size()):
		var choice = game.reward_choices[index]
		if typeof(choice) == TYPE_DICTIONARY:
			result.append(public_reward_choice(choice, index))
		else:
			var card_name := str(choice)
			if game.card_defs.has(card_name):
				result.append(public_card(game.card_defs[card_name], false, index))
	return result


func public_reward_choice(choice: Dictionary, index: int) -> Dictionary:
	var kind := str(choice.get("kind", game.reward_stage))
	var card_name := str(choice.get("card_name", ""))
	if kind == game.REWARD_KIND_SHOP_CARD and game.card_defs.has(card_name):
		var card := public_card(game.card_defs[card_name], bool(choice.get("sold", false)) or game.gold < int(choice.get("price", 0)), index)
		card["kind"] = kind
		card["card_name"] = card_name
		card["price"] = int(choice.get("price", 0))
		card["sold"] = bool(choice.get("sold", false))
		card["affordable"] = game.gold >= int(choice.get("price", 0))
		card["tag"] = str(choice.get("tag", ""))
		return card
	if kind == game.REWARD_KIND_SHOP_REMOVE_CARD and game.card_defs.has(card_name):
		return {
			"index": index,
			"kind": kind,
			"name": "付费删除 %s" % card_name,
			"card_name": card_name,
			"count": int(choice.get("count", 1)),
			"price": int(choice.get("price", 0)),
			"affordable": game.gold >= int(choice.get("price", 0)),
			"card": public_card(game.card_defs[card_name], false, -1),
		}
	if kind == game.REWARD_KIND_SHOP_REMOVE or kind == game.REWARD_KIND_SHOP_REFRESH or kind == game.REWARD_KIND_SHOP_LEAVE:
		return {
			"index": index,
			"kind": kind,
			"name": reward_choice_label(choice),
			"description": str(choice.get("description", "")),
			"price": int(choice.get("price", 0)),
			"affordable": game.gold >= int(choice.get("price", 0)),
		}
	if card_name == "" and str(choice.get("name", "")) != "":
		var named := {
			"index": index,
			"kind": kind,
			"name": str(choice.get("name", "")),
			"description": str(choice.get("description", "")),
		}
		if str(choice.get("tag", "")) != "":
			named["tag"] = str(choice.get("tag", ""))
		for key in ["upgrade_kind", "status", "amount"]:
			if choice.has(key):
				named[key] = choice[key]
		return named
	if kind == game.REWARD_STAGE_GAIN and game.card_defs.has(card_name):
		var card := public_card(game.card_defs[card_name], false, index)
		card["kind"] = kind
		card["card_name"] = card_name
		card["tag"] = str(choice.get("tag", ""))
		return card
	if kind == game.REWARD_STAGE_UPGRADE and game.card_defs.has(card_name):
		return {
			"index": index,
			"kind": kind,
			"name": "升级 %s" % card_name,
			"card_name": card_name,
			"deck_index": int(choice.get("deck_index", -1)),
			"numbers": choice.get("numbers", []),
			"tag": str(choice.get("tag", "")),
			"card": public_card(game.card_defs[card_name], false, -1),
		}
	if kind == game.REWARD_STAGE_REMOVE and game.card_defs.has(card_name):
		return {
			"index": index,
			"kind": kind,
			"name": "删除 %s" % card_name,
			"card_name": card_name,
			"count": int(choice.get("count", 1)),
			"card": public_card(game.card_defs[card_name], false, -1),
		}
	return {
		"index": index,
		"kind": kind,
		"name": reward_choice_label(choice),
	}


func public_card(card: Dictionary, disabled: bool = false, index: int = -1) -> Dictionary:
	return {
		"index": index,
		"name": str(card["name"]),
		"description": str(card["description"]),
		"target_mode": str(card["target_mode"]),
		"family": str(card["family"]),
		"rarity": str(card.get("rarity", "")),
		"tags": card.get("tags", []),
		"exhaust": bool(card.get("exhaust", false)),
		"disabled": disabled,
		"preview": game._card_preview(card),
	}


func public_slimes() -> Array:
	var result: Array = []
	for slime in game.slimes:
		result.append({
			"id": int(slime["id"]),
			"size": float(slime["size"]),
			"statuses": game._copy_statuses(slime["statuses"]),
			"inspiration_cooldown": int(slime.get("inspiration_cooldown", 0)),
		})
	return result


func legal_actions() -> Array:
	if game.game_over:
		return []
	if game.awaiting_reward:
		return legal_reward_actions()
	return legal_combat_actions()


func legal_combat_actions() -> Array:
	var result: Array = []
	for index in range(game.hand.size()):
		var card: Dictionary = game.hand[index]
		if game._card_is_disabled(card):
			continue
		var base_action := {
			"type": "play",
			"index": index,
			"card": str(card["name"]),
			"label": "打出 %s" % str(card["name"]),
		}
		match str(card["target_mode"]):
			"none":
				result.append(base_action)
			"single":
				for slime in game.slimes:
					var action := base_action.duplicate(true)
					action["target"] = int(slime["id"])
					action["label"] = "%s -> #%d" % [str(base_action["label"]), int(slime["id"])]
					append_count_variants(result, action, card)
			"state":
				for slime in game.slimes:
					var statuses: Array = game._copyable_statuses_on(slime)
					if statuses.is_empty():
						var action := base_action.duplicate(true)
						action["target"] = int(slime["id"])
						action["label"] = "%s -> #%d / 默认状态" % [str(base_action["label"]), int(slime["id"])]
						result.append(action)
					else:
						for status in statuses:
							var action := base_action.duplicate(true)
							action["target"] = int(slime["id"])
							action["status"] = str(status)
							action["label"] = "%s -> #%d / %s" % [str(base_action["label"]), int(slime["id"]), str(status)]
							result.append(action)
			"pair":
				for primary in game.slimes:
					for secondary in game.slimes:
						if int(primary["id"]) == int(secondary["id"]):
							continue
						var statuses: Array = [""]
						if str(game._base_card_name(card)) == "基因剥离":
							statuses = game._copyable_statuses_on(primary)
							if statuses.is_empty():
								statuses = [""]
						for status in statuses:
							var action := base_action.duplicate(true)
							action["target"] = int(primary["id"])
							action["target_b"] = int(secondary["id"])
							if str(status) != "":
								action["status"] = str(status)
							action["label"] = "%s -> #%d / #%d" % [str(base_action["label"]), int(primary["id"]), int(secondary["id"])]
							if str(status) != "":
								action["label"] = "%s / %s" % [str(action["label"]), str(status)]
							result.append(action)
	if not game.hand.is_empty():
		result.append({"type": "end_round", "label": "结束回合"})
	return result


func append_count_variants(result: Array, action: Dictionary, card: Dictionary) -> void:
	match str(game._base_card_name(card)):
		"复仇":
			var max_count := mini(maxi(game.slimes.size(), 1), 5)
			for count in range(1, max_count + 1):
				var variant := action.duplicate(true)
				variant["count"] = count
				variant["label"] = "%s / x%d" % [str(action["label"]), count]
				result.append(variant)
		"诀别礼":
			var remaining_after_play := maxi(game.hand.size() - 1, 0)
			if remaining_after_play <= 0:
				result.append(action)
			else:
				for count in range(1, remaining_after_play + 1):
					var variant := action.duplicate(true)
					variant["discard_count"] = count
					variant["label"] = "%s / 弃%d" % [str(action["label"]), count]
					result.append(variant)
		_:
			result.append(action)


func legal_reward_actions() -> Array:
	var result: Array = []
	var public_choices := public_reward_choices()
	for index in range(public_choices.size()):
		var choice: Dictionary = public_choices[index]
		var kind := str(choice.get("kind", game.reward_stage))
		if not reward_choice_is_actionable(choice):
			continue
		if kind == game.REWARD_STAGE_UPGRADE:
			append_upgrade_reward_actions(result, choice)
		else:
			result.append({
				"type": "choose_reward",
				"index": int(choice.get("index", index)),
				"kind": kind,
				"label": reward_action_label(choice),
			})
	if game.reward_stage != game.REWARD_STAGE_TYPE:
		result.append({
			"type": "back_reward",
			"label": "返回上一层奖励选择",
		})
	result.append({
		"type": "skip_reward",
		"label": "跳过奖励",
	})
	return result


func append_upgrade_reward_actions(result: Array, choice: Dictionary) -> void:
	var numbers: Array = choice.get("numbers", [])
	if numbers.is_empty():
		result.append({
			"type": "choose_reward",
			"index": int(choice.get("index", -1)),
			"kind": str(choice.get("kind", game.reward_stage)),
			"label": reward_action_label(choice),
		})
		return
	for number in numbers:
		var number_index := int(number.get("index", -1))
		if number_index < 0:
			continue
		for delta in [-1, 1]:
			var card_name := str(choice.get("card_name", ""))
			if game.card_defs.has(card_name) and not game._can_adjust_card_number(game.card_defs[card_name], number_index, delta):
				continue
			result.append({
				"type": "choose_reward",
				"index": int(choice.get("index", -1)),
				"number_index": number_index,
				"delta": delta,
				"kind": str(choice.get("kind", game.reward_stage)),
				"label": "%s 数字%d %s" % [reward_action_label(choice), number_index + 1, "+1" if delta > 0 else "-1"],
			})


func reward_choice_is_actionable(choice: Dictionary) -> bool:
	var kind := str(choice.get("kind", game.reward_stage))
	if kind in [game.REWARD_KIND_SHOP_CARD, game.REWARD_KIND_SHOP_REMOVE_CARD, game.REWARD_KIND_SHOP_REFRESH]:
		return bool(choice.get("affordable", false)) and not bool(choice.get("sold", false))
	if kind == game.REWARD_KIND_SHOP_REMOVE:
		return game.run_deck.size() > 0
	return true


func reward_action_label(choice: Dictionary) -> String:
	if str(choice.get("name", "")) != "":
		return str(choice.get("name", ""))
	if str(choice.get("card_name", "")) != "":
		return str(choice.get("card_name", ""))
	return str(choice)


func evaluate_current_state() -> float:
	var public := public_state()
	var total := float(public.get("total_size", 0.0))
	var target := maxf(float(public.get("target_size", 1.0)), 1.0)
	var score := 1000.0 * total / target
	score += float(public.get("gold", 0)) * 1.5
	score += float(public.get("slime_count", 0)) * 3.0
	score += float(GameData.MAX_ROUNDS - int(public.get("current_round", GameData.MAX_ROUNDS))) * 8.0
	for slime in public.get("slimes", []):
		if typeof(slime) != TYPE_DICTIONARY:
			continue
		var statuses: Dictionary = slime.get("statuses", {})
		score += float(statuses.get("光合作用", 0)) * 8.0
		score += float(statuses.get("同化", 0)) * 6.0
		score += float(statuses.get("迅捷", 0)) * 5.0
		score += float(statuses.get("牺牲", 0)) * 3.0
		score -= float(statuses.get("腐蚀", 0)) * 8.0
		score -= float(statuses.get("寄生", 0)) * 4.0
		score -= float(statuses.get("饥饿", 0)) * 4.0
		score -= float(statuses.get("过敏", 0)) * 6.0
	if game.awaiting_reward:
		score += 100000.0
	if game.game_over:
		if str(game.result_label.text).contains("完成") or str(game.result_label.text).contains("破裂"):
			score += 200000.0
		else:
			score -= 100000.0
	return score


func state_hash() -> String:
	var canonical := export_state().duplicate(true)
	canonical.erase("event_log")
	canonical.erase("result_text")
	return str(stable_string(canonical).hash())


func stable_string(value) -> String:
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


func export_state() -> Dictionary:
	return {
		"current_round": game.current_round,
		"current_battle_index": game.current_battle_index,
		"target_size": game.target_size,
		"rng_state": game.rng.state,
		"round_hazards": game.round_hazards.duplicate(),
		"plays_this_round": game.plays_this_round,
		"slimes_died_this_round": game.slimes_died_this_round,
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
		"hand": hand_names(),
		"discard": game.discard.duplicate(),
		"negative_deck": game.negative_deck.duplicate(),
		"slimes": public_slimes(),
		"event_log": game.event_log.duplicate(),
		"result_text": game.result_label.text,
	}


func hand_names() -> Array:
	var result: Array = []
	for card in game.hand:
		result.append(str(card["name"]))
	return result


func load_state(path: String) -> Dictionary:
	var read_result := read_json_file(path)
	if not bool(read_result["ok"]):
		return read_result
	var data = read_result["data"]
	if typeof(data) == TYPE_DICTIONARY and data.has("state"):
		data = data["state"]
	if typeof(data) != TYPE_DICTIONARY:
		return {"ok": false, "error": "state file must contain a JSON object"}
	return import_state(data)


func import_state(state: Dictionary) -> Dictionary:
	game.current_round = int(state.get("current_round", game.current_round))
	game.current_battle_index = int(state.get("current_battle_index", game.current_battle_index))
	game.target_size = float(state.get("target_size", game.target_size))
	if state.has("rng_state"):
		game.rng.state = int(state["rng_state"])
	game.round_hazards = string_array(state.get("round_hazards", game.round_hazards))
	game.plays_this_round = int(state.get("plays_this_round", game.plays_this_round))
	game.slimes_died_this_round = int(state.get("slimes_died_this_round", game.slimes_died_this_round))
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
			})

	game.event_log = string_array(state.get("event_log", game.event_log))
	game.result_label.text = str(state.get("result_text", game.result_label.text))
	if not game.awaiting_reward and not game.game_over:
		game.result_label.text = ""
	game._refresh_all()
	return {"ok": true, "error": ""}


func string_array(raw) -> Array:
	var result: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return result
	for item in raw:
		result.append(str(item))
	return result


func reward_choices_from_state(raw) -> Array:
	var result: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return result
	for item in raw:
		if typeof(item) == TYPE_DICTIONARY:
			result.append(item.duplicate(true))
		else:
			result.append(str(item))
	return result


func status_dictionary(raw) -> Dictionary:
	var result := {}
	if typeof(raw) != TYPE_DICTIONARY:
		return result
	for status in raw.keys():
		var level := int(raw[status])
		if level > 0:
			result[str(status)] = level
	return result


func save_state(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return {"ok": false, "error": "failed to open state file for writing: %s" % path}
	file.store_string(JSON.stringify(export_state(), "\t"))
	return {"ok": true, "error": ""}


func emit(payload: Dictionary) -> void:
	print("SLIME_API_JSON %s" % JSON.stringify(payload))
