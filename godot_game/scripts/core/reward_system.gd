extends RefCounted

const GameData = preload("res://scripts/game_data.gd")


static func complete_battle(game) -> void:
	var battle_number: int = game.current_battle_index + 1
	game._log("第 %d 关胜利：总体积突破瓶压上限。" % battle_number, "f4c95d")
	game.gold += game.GOLD_PER_BATTLE
	game._log("获得金币：+%d（当前 %d）。" % [game.GOLD_PER_BATTLE, game.gold], "f4c95d")
	if game.current_battle_index >= GameData.battle_count() - 1:
		game.game_over = true
		game.result_label.text = "全部关卡完成！瓶子破裂。"
		game.result_label.add_theme_color_override("font_color", game.COLOR_YELLOW)
		return
	game.noncombat_events_remaining = game.NONCOMBAT_EVENTS_AFTER_BATTLE
	game._start_noncombat_event(battle_number)


static func start_noncombat_event(game, battle_number: int) -> void:
	game.awaiting_reward = true
	game.reward_stage = game.REWARD_STAGE_TYPE
	game.reward_context_battle_number = battle_number
	var event_index: int = game.NONCOMBAT_EVENTS_AFTER_BATTLE - game.noncombat_events_remaining + 1
	game.reward_context_event_group = reward_event_group_for_index(game, event_index)
	game.reward_context_tag = ""
	game.reward_choices = generate_reward_type_choices(game)
	game.result_label.text = "第 %d 关胜利！选择非战斗事件 %d/%d。" % [
		battle_number,
		event_index,
		game.NONCOMBAT_EVENTS_AFTER_BATTLE,
	]
	game.result_label.add_theme_color_override("font_color", game.COLOR_YELLOW)
	game._log("生成%s非战斗事件 %d/%d 三选一：%s。" % [
		reward_event_group_name(game),
		event_index,
		game.NONCOMBAT_EVENTS_AFTER_BATTLE,
		game._reward_choice_names(game.reward_choices),
	], "f4c95d")


static func generate_reward_type_choices(game) -> Array:
	var choices: Array = []
	var pattern := roll_reward_event_pattern(game)
	for raw_kind in pattern:
		var choice := make_reward_event_choice(game, str(raw_kind), choices)
		if not choice.is_empty():
			choices.append(choice)
	while choices.size() < 3:
		var appended := false
		for fallback_kind in reward_event_fallback_kinds(game):
			var choice := make_reward_event_choice(game, str(fallback_kind), choices)
			if choice.is_empty():
				continue
			choices.append(choice)
			appended = true
			break
		if not appended:
			break
	return choices


static func reward_event_group_for_index(game, event_index: int) -> int:
	return game.REWARD_EVENT_GROUP_FIRST if event_index <= 1 else game.REWARD_EVENT_GROUP_SECOND


static func reward_event_group_name(game, group: int = -1) -> String:
	if group < 0:
		group = game.reward_context_event_group
	match group:
		game.REWARD_EVENT_GROUP_FIRST:
			return "第一组"
		game.REWARD_EVENT_GROUP_SECOND:
			return "第二组"
	return "未分组"


static func roll_reward_event_pattern(game) -> Array:
	var patterns: Array = game.REWARD_FIRST_EVENT_PATTERNS if game.reward_context_event_group == game.REWARD_EVENT_GROUP_FIRST else game.REWARD_SECOND_EVENT_PATTERNS
	if patterns.is_empty():
		return []
	return patterns[game.rng.randi_range(0, patterns.size() - 1)].duplicate()


static func reward_event_fallback_kinds(game) -> Array:
	if game.reward_context_event_group == game.REWARD_EVENT_GROUP_FIRST:
		return [game.REWARD_STAGE_GAIN, game.REWARD_KIND_GOLD, game.REWARD_STAGE_SHOP]
	return [game.REWARD_STAGE_SHOP, game.REWARD_KIND_GOLD, game.REWARD_KIND_RANDOM_EVENT, game.REWARD_STAGE_UPGRADE, game.REWARD_STAGE_REMOVE, game.REWARD_STAGE_SLIME_UPGRADE, game.REWARD_STAGE_GAIN]


static func resolvable_random_event_kinds(game) -> Array:
	var result: Array = []
	for kind in game.REWARD_RANDOM_EVENT_KINDS:
		if reward_event_can_resolve(game, str(kind), ""):
			result.append(str(kind))
	return result


static func roll_random_event_choice(game) -> Dictionary:
	var kinds := resolvable_random_event_kinds(game)
	while not kinds.is_empty():
		var kind_index: int = game.rng.randi_range(0, kinds.size() - 1)
		var kind := str(kinds[kind_index])
		kinds.remove_at(kind_index)
		var choice := make_reward_event_choice(game, kind, [])
		if not choice.is_empty():
			return choice
	return {}


static func make_reward_event_choice(game, kind: String, existing_choices: Array) -> Dictionary:
	if not reward_event_can_resolve(game, kind, ""):
		return {}
	var tag := roll_reward_tag_for_kind(game, kind, existing_choices)
	if tag == "" and reward_event_uses_tag(game, kind):
		if reward_event_choice_exists(game, existing_choices, kind, ""):
			return {}
	return {
		"kind": kind,
		"name": reward_event_name(game, kind, tag),
		"description": reward_event_description(game, kind, tag),
		"tooltip": reward_event_tooltip(game, kind, tag),
		"tag": tag,
	}


static func reward_event_uses_tag(game, kind: String) -> bool:
	return kind == game.REWARD_STAGE_GAIN or kind == game.REWARD_STAGE_UPGRADE or kind == game.REWARD_STAGE_SHOP


static func roll_reward_tag_for_kind(game, kind: String, existing_choices: Array) -> String:
	if not reward_event_uses_tag(game, kind):
		return ""
	var tags := available_reward_tags_for_kind(game, kind)
	while not tags.is_empty():
		var tag_index: int = game.rng.randi_range(0, tags.size() - 1)
		var tag := str(tags[tag_index])
		tags.remove_at(tag_index)
		if not reward_event_choice_exists(game, existing_choices, kind, tag):
			return tag
	return ""


static func available_reward_tags_for_kind(game, kind: String) -> Array:
	var tags: Array = []
	for tag in game.REWARD_TAG_POOL:
		if reward_event_can_resolve(game, kind, str(tag)):
			tags.append(str(tag))
	return tags


static func reward_event_can_resolve(game, kind: String, tag: String) -> bool:
	match kind:
		game.REWARD_STAGE_GAIN:
			var minimum: int = 3 if tag != "" else 1
			return candidate_reward_card_names(game, "", tag, []).size() >= minimum
		game.REWARD_STAGE_UPGRADE:
			return not upgrade_candidates(game, tag).is_empty()
		game.REWARD_STAGE_REMOVE:
			return not game.run_deck.is_empty()
		game.REWARD_STAGE_SHOP:
			var minimum: int = game.SHOP_CARD_SLOTS if tag != "" else 1
			return candidate_reward_card_names(game, "", tag, []).size() >= minimum
		game.REWARD_KIND_RANDOM_EVENT:
			return not resolvable_random_event_kinds(game).is_empty()
		game.REWARD_KIND_GOLD, game.REWARD_STAGE_SLIME_UPGRADE:
			return true
	return false


static func reward_event_choice_exists(_game, choices: Array, kind: String, tag: String) -> bool:
	for choice in choices:
		if typeof(choice) != TYPE_DICTIONARY:
			continue
		if str(choice.get("kind", "")) == kind and str(choice.get("tag", "")) == tag:
			return true
	return false


static func reward_event_name(game, kind: String, tag: String) -> String:
	var prefix := "%s" % tag if tag != "" else ""
	match kind:
		game.REWARD_STAGE_GAIN:
			return "%s卡牌包" % prefix
		game.REWARD_STAGE_UPGRADE:
			return "%s升级包" % prefix
		game.REWARD_STAGE_REMOVE:
			return "删牌"
		game.REWARD_STAGE_SHOP:
			return "%s商店" % prefix
		game.REWARD_KIND_GOLD:
			return "获得金币"
		game.REWARD_KIND_RANDOM_EVENT:
			return "随机事件"
		game.REWARD_STAGE_SLIME_UPGRADE:
			return "初始史莱姆升级"
	return "未知事件"


static func reward_event_description(game, kind: String, tag: String) -> String:
	var tag_text := "带有【%s】tag 的" % tag if tag != "" else ""
	match kind:
		game.REWARD_STAGE_GAIN:
			return "从%s卡牌中生成 3 张，选择 1 张加入卡组。" % tag_text
		game.REWARD_STAGE_UPGRADE:
			return "从当前卡组%s可改数字的牌中随机展示 3 张，选择一个数字 +1 或 -1。" % tag_text
		game.REWARD_STAGE_REMOVE:
			return "从当前卡组中任意移除 1 张牌。"
		game.REWARD_STAGE_SHOP:
			return "进入%s商店：货架卡牌按 tag 过滤，可购买、刷新或付费删卡。" % tag_text
		game.REWARD_KIND_GOLD:
			return "立即获得 %d 金币，然后继续时间线。" % game.GOLD_PER_EVENT
		game.REWARD_KIND_RANDOM_EVENT:
			return "先随机揭示商店、升级包、删牌、金币、初始史莱姆升级中的 1 项，再点击揭示结果触发。"
		game.REWARD_STAGE_SLIME_UPGRADE:
			return "强化之后每场战斗的初始史莱姆。"
	return ""


static func reward_event_tooltip(game, kind: String, tag: String) -> String:
	if tag == "":
		return reward_event_description(game, kind, tag)
	return "%s\n过滤 tag：%s" % [reward_event_description(game, kind, tag), tag]


static func generate_card_reward_choices(game, battle_number: int, tag: String = "") -> Array:
	var choices: Array = []
	var attempts := 0
	while choices.size() < 3 and attempts < 120:
		attempts += 1
		var rarity := GameData.roll_reward_rarity(battle_number, game.rng)
		var card_name := random_reward_card(game, rarity, choices, tag)
		if card_name == "":
			card_name = random_reward_card(game, "", choices, tag)
		if card_name == "" and tag != "":
			card_name = random_reward_card(game, "", choices, "")
		if card_name != "":
			choices.append({
				"kind": game.REWARD_STAGE_GAIN,
				"card_name": card_name,
				"tag": tag,
			})
	return choices


static func random_reward_card(game, rarity: String, excluded: Array, tag: String = "") -> String:
	var pool := candidate_reward_card_names(game, rarity, tag, excluded)
	if pool.is_empty():
		return ""
	return str(pool[game.rng.randi_range(0, pool.size() - 1)])


static func candidate_reward_card_names(game, rarity: String, tag: String, excluded: Array) -> Array:
	var pool: Array = []
	for card_name in GameData.player_deck():
		if reward_choices_have_card(game, excluded, str(card_name)):
			continue
		if not game.card_defs.has(card_name):
			continue
		if rarity != "" and str(game.card_defs[card_name].get("rarity", "")) != rarity:
			continue
		if tag != "" and not game._card_has_tag(str(card_name), tag):
			continue
		pool.append(card_name)
	return pool


static func reward_choices_have_card(_game, choices: Array, card_name: String) -> bool:
	for choice in choices:
		if typeof(choice) == TYPE_DICTIONARY and str(choice.get("card_name", "")) == card_name:
			return true
		if str(choice) == card_name:
			return true
	return false


static func generate_upgrade_reward_choices(game, tag: String = "") -> Array:
	var candidates := upgrade_candidates(game, tag)
	var choices: Array = []
	while choices.size() < 3 and not candidates.is_empty():
		var candidate_index: int = game.rng.randi_range(0, candidates.size() - 1)
		choices.append(candidates[candidate_index])
		candidates.remove_at(candidate_index)
	return choices


static func upgrade_candidates(game, tag: String = "") -> Array:
	var candidates: Array = []
	for deck_index in range(game.run_deck.size()):
		var card_name := str(game.run_deck[deck_index])
		if not game.card_defs.has(card_name):
			continue
		if tag != "" and not game._card_has_tag(card_name, tag):
			continue
		var numbers: Array = game._upgrade_number_options(game.card_defs[card_name])
		if numbers.is_empty():
			continue
		candidates.append({
			"kind": game.REWARD_STAGE_UPGRADE,
			"card_name": card_name,
			"deck_index": deck_index,
			"numbers": numbers,
			"tag": tag,
		})
	return candidates


static func generate_remove_reward_choices(game) -> Array:
	var choices: Array = []
	var counts: Dictionary = game._card_counts_for_names(game.run_deck)
	for card_name in game._ordered_counted_card_names(counts):
		choices.append({
			"kind": game.REWARD_STAGE_REMOVE,
			"card_name": card_name,
			"count": int(counts[card_name]),
		})
	return choices


static func generate_slime_upgrade_choices(game) -> Array:
	var choices: Array = [
		{
			"kind": game.REWARD_STAGE_SLIME_UPGRADE,
			"upgrade_kind": "size",
			"name": "初始体积 +2",
			"description": "之后每场战斗的初始史莱姆 size +2。",
			"amount": 2.0,
		}
	]
	var status_rows := GameData.start_slime_status_rows()
	var available_rows: Array = []
	for row in status_rows:
		if typeof(row) != TYPE_ARRAY or row.size() < 2:
			continue
		var status := str(row[0])
		if status == "" or game.starting_slime_statuses.has(status):
			continue
		available_rows.append(row)
	while choices.size() < 3 and not available_rows.is_empty():
		var status_index: int = game.rng.randi_range(0, available_rows.size() - 1)
		var row: Array = available_rows[status_index]
		available_rows.remove_at(status_index)
		var status := str(row[0])
		var description := str(row[1])
		choices.append({
			"kind": game.REWARD_STAGE_SLIME_UPGRADE,
			"upgrade_kind": "status",
			"name": "初始状态：%s" % status,
			"description": "之后每场战斗的初始史莱姆获得【%s】：%s。" % [status, description],
			"tooltip": "来自 start_slime.md：%s：%s" % [status, description],
			"status": status,
			"amount": 1,
		})
	return choices


static func generate_shop_reward_choices(game, battle_number: int, tag: String = "") -> Array:
	var choices: Array = []
	var attempts := 0
	while choices.size() < game.SHOP_CARD_SLOTS and attempts < 180:
		attempts += 1
		var rarity := GameData.roll_reward_rarity(battle_number, game.rng)
		var card_name := random_reward_card(game, rarity, choices, tag)
		if card_name == "":
			card_name = random_reward_card(game, "", choices, tag)
		if card_name == "" and tag != "":
			card_name = random_reward_card(game, "", choices, "")
		if card_name == "" or not game.card_defs.has(card_name):
			continue
		var card: Dictionary = game.card_defs[card_name]
		choices.append({
			"kind": game.REWARD_KIND_SHOP_CARD,
			"card_name": card_name,
			"price": shop_card_price(game, card),
			"sold": false,
			"tag": tag,
		})
	choices.append({
		"kind": game.REWARD_KIND_SHOP_REMOVE,
		"name": "删卡服务",
		"price": shop_remove_price(game),
		"description": "从当前卡组中选择任意 1 张移除；每次购买后本局价格提高 %d。" % game.SHOP_REMOVE_INCREMENT,
		"tooltip": "当前删卡价格：%d 金币。" % shop_remove_price(game),
	})
	choices.append({
		"kind": game.REWARD_KIND_SHOP_REFRESH,
		"name": "刷新商品",
		"price": shop_refresh_price(game),
		"description": "重新生成 5 个卡牌栏位；同一商店内每次刷新更贵。",
		"tooltip": "当前刷新价格：%d 金币。" % shop_refresh_price(game),
	})
	choices.append({
		"kind": game.REWARD_KIND_SHOP_LEAVE,
		"name": "离开商店",
		"price": 0,
		"description": "结束本次商店事件，继续时间线。",
		"tooltip": "离开商店后不能再返回本次商品列表。",
	})
	return choices


static func generate_shop_remove_choices(game) -> Array:
	var choices: Array = []
	var counts: Dictionary = game._card_counts_for_names(game.run_deck)
	var price: int = shop_remove_price(game)
	for card_name in game._ordered_counted_card_names(counts):
		choices.append({
			"kind": game.REWARD_KIND_SHOP_REMOVE_CARD,
			"card_name": card_name,
			"count": int(counts[card_name]),
			"price": price,
		})
	return choices


static func shop_card_price(game, card: Dictionary) -> int:
	var rarity := str(card.get("rarity", "普通"))
	return int(game.SHOP_CARD_PRICES.get(rarity, game.SHOP_CARD_PRICES["普通"]))


static func shop_remove_price(game) -> int:
	return game.SHOP_REMOVE_BASE_PRICE + game.shop_remove_count * game.SHOP_REMOVE_INCREMENT


static func shop_refresh_price(game) -> int:
	return game.SHOP_REFRESH_BASE_PRICE + game.shop_refresh_count * game.SHOP_REFRESH_INCREMENT


static func choose_reward(game, index: int, number_index: int = -1, delta: int = 1) -> bool:
	if not game.awaiting_reward:
		return false
	if index < 0 or index >= game.reward_choices.size():
		return false
	match game.reward_stage:
		game.REWARD_STAGE_TYPE:
			return choose_reward_type(game, index)
		game.REWARD_STAGE_RANDOM_EVENT:
			return confirm_random_event_result(game, index)
		game.REWARD_STAGE_GAIN:
			return choose_card_reward(game, index)
		game.REWARD_STAGE_UPGRADE:
			return choose_upgrade_reward(game, index, number_index, delta)
		game.REWARD_STAGE_REMOVE:
			return choose_remove_reward(game, index)
		game.REWARD_STAGE_SHOP:
			return choose_shop_reward(game, index)
		game.REWARD_STAGE_SHOP_REMOVE:
			return choose_shop_remove_reward(game, index)
		game.REWARD_STAGE_SLIME_UPGRADE:
			return choose_slime_upgrade_reward(game, index)
	return false


static func choose_reward_type(game, index: int) -> bool:
	var choice: Dictionary = game.reward_choices[index]
	var kind := str(choice.get("kind", ""))
	if kind == game.REWARD_KIND_RANDOM_EVENT:
		return reveal_random_event_result(game)
	return trigger_reward_event(game, choice)


static func reveal_random_event_result(game) -> bool:
	var random_choice := roll_random_event_choice(game)
	if random_choice.is_empty():
		game._log("随机事件没有可用结果。", "ee6b6e")
		return false
	game.reward_stage = game.REWARD_STAGE_RANDOM_EVENT
	game.reward_context_tag = str(random_choice.get("tag", ""))
	game.reward_choices = [random_choice]
	game._log("随机事件揭示：%s。点击该事件后触发。" % str(random_choice.get("name", "未知事件")), "f4c95d")
	game._refresh_all()
	return true


static func confirm_random_event_result(game, index: int) -> bool:
	var choice: Dictionary = game.reward_choices[index]
	game._log("触发随机事件：%s。" % str(choice.get("name", "未知事件")), "69d39b")
	return trigger_reward_event(game, choice)


static func trigger_reward_event(game, choice: Dictionary) -> bool:
	var kind := str(choice.get("kind", ""))
	game.reward_context_tag = str(choice.get("tag", ""))
	match kind:
		game.REWARD_STAGE_GAIN:
			game.reward_stage = game.REWARD_STAGE_GAIN
			game.reward_choices = generate_card_reward_choices(game, game.reward_context_battle_number, game.reward_context_tag)
			game._log("选择非战斗事件：%s。生成候选：%s。" % [str(choice.get("name", "卡牌包")), game._reward_choice_names(game.reward_choices)], "69d39b")
		game.REWARD_STAGE_UPGRADE:
			game.reward_stage = game.REWARD_STAGE_UPGRADE
			game.reward_choices = generate_upgrade_reward_choices(game, game.reward_context_tag)
			if game.reward_choices.is_empty():
				game.reward_stage = game.REWARD_STAGE_TYPE
				game.reward_choices = generate_reward_type_choices(game)
				game._log("当前卡组没有可升级的数字。", "ee6b6e")
				game._refresh_all()
				return false
			game._log("选择非战斗事件：%s。生成候选：%s。" % [str(choice.get("name", "升级包")), game._reward_choice_names(game.reward_choices)], "69d39b")
		game.REWARD_STAGE_REMOVE:
			game.reward_stage = game.REWARD_STAGE_REMOVE
			game.reward_choices = generate_remove_reward_choices(game)
			if game.reward_choices.is_empty():
				game.reward_stage = game.REWARD_STAGE_TYPE
				game.reward_choices = generate_reward_type_choices(game)
				game._log("当前卡组为空，无法删卡。", "ee6b6e")
				game._refresh_all()
				return false
			game._log("选择非战斗事件：删牌。", "69d39b")
		game.REWARD_STAGE_SHOP:
			game.reward_stage = game.REWARD_STAGE_SHOP
			game.shop_refresh_count = 0
			game.reward_choices = generate_shop_reward_choices(game, game.reward_context_battle_number, game.reward_context_tag)
			game.shop_choices = game.reward_choices.duplicate(true)
			game._log("选择非战斗事件：%s。生成商品：%s。" % [str(choice.get("name", "商店")), game._reward_choice_names(game.reward_choices)], "69d39b")
		game.REWARD_KIND_GOLD:
			game.gold += game.GOLD_PER_EVENT
			game._log("非战斗事件：获得金币 +%d（当前 %d）。" % [game.GOLD_PER_EVENT, game.gold], "f4c95d")
			advance_after_reward(game)
			return true
		game.REWARD_STAGE_SLIME_UPGRADE:
			game.reward_stage = game.REWARD_STAGE_SLIME_UPGRADE
			game.reward_choices = generate_slime_upgrade_choices(game)
			game._log("选择非战斗事件：初始史莱姆升级。", "69d39b")
		_:
			return false
	game._refresh_all()
	return true


static func choose_card_reward(game, index: int) -> bool:
	var choice: Dictionary = game.reward_choices[index]
	var card_name := str(choice.get("card_name", ""))
	if card_name == "" or not game.card_defs.has(card_name):
		return false
	game.run_deck.append(card_name)
	game._log("获得卡牌：%s 加入卡组。当前卡组 %d 张。" % [card_name, game.run_deck.size()], "69d39b")
	advance_after_reward(game)
	return true


static func choose_upgrade_reward(game, index: int, number_index: int = -1, delta: int = 1) -> bool:
	var choice: Dictionary = game.reward_choices[index]
	var card_name := str(choice.get("card_name", ""))
	var deck_index := int(choice.get("deck_index", -1))
	if card_name == "" or not game.card_defs.has(card_name):
		return false
	if deck_index < 0 or deck_index >= game.run_deck.size() or str(game.run_deck[deck_index]) != card_name:
		deck_index = game.run_deck.find(card_name)
	if deck_index < 0:
		return false
	var numbers: Array = choice.get("numbers", game._upgrade_number_options(game.card_defs[card_name]))
	if number_index < 0:
		if numbers.is_empty():
			return false
		number_index = int(numbers[0].get("index", -1))
	if not game._upgrade_number_index_is_available(numbers, number_index):
		return false
	delta = 1 if delta >= 0 else -1
	if not game._can_adjust_card_number(game.card_defs[card_name], number_index, delta):
		return false
	var upgraded_name: String = game._create_upgraded_card_variant(card_name, number_index, delta)
	game.run_deck[deck_index] = upgraded_name
	var sign := "+%d" % delta if delta > 0 else str(delta)
	game._log("升级卡牌：%s -> %s（数字%d %s）。" % [card_name, upgraded_name, number_index + 1, sign], "69d39b")
	advance_after_reward(game)
	return true


static func choose_remove_reward(game, index: int) -> bool:
	var choice: Dictionary = game.reward_choices[index]
	var card_name := str(choice.get("card_name", ""))
	var deck_index: int = game.run_deck.find(card_name)
	if deck_index < 0:
		return false
	game.run_deck.remove_at(deck_index)
	game._log("删卡：移除 %s。当前卡组 %d 张。" % [card_name, game.run_deck.size()], "69d39b")
	advance_after_reward(game)
	return true


static func choose_slime_upgrade_reward(game, index: int) -> bool:
	var choice: Dictionary = game.reward_choices[index]
	match str(choice.get("upgrade_kind", "")):
		"size":
			var amount := float(choice.get("amount", 0.0))
			game.starting_slime_size_bonus += amount
			game._log("初始史莱姆升级：之后每场战斗初始体积 +%s（累计 +%s）。" % [
				game._format_size(amount),
				game._format_size(game.starting_slime_size_bonus),
			], "69d39b")
		"status":
			var status := str(choice.get("status", ""))
			var amount := int(choice.get("amount", 1))
			if status == "" or amount <= 0:
				return false
			game.starting_slime_statuses[status] = int(game.starting_slime_statuses.get(status, 0)) + amount
			game._log("初始史莱姆升级：之后每场战斗初始获得 %s%d。" % [
				status,
				int(game.starting_slime_statuses[status]),
			], "69d39b")
		_:
			return false
	advance_after_reward(game)
	return true


static func choose_shop_reward(game, index: int) -> bool:
	var choice: Dictionary = game.reward_choices[index]
	match str(choice.get("kind", "")):
		game.REWARD_KIND_SHOP_CARD:
			return buy_shop_card(game, index, choice)
		game.REWARD_KIND_SHOP_REMOVE:
			if game.run_deck.is_empty():
				game._log("当前卡组为空，无法删卡。", "ee6b6e")
				return false
			game.shop_choices = game.reward_choices.duplicate(true)
			game.reward_stage = game.REWARD_STAGE_SHOP_REMOVE
			game.reward_choices = generate_shop_remove_choices(game)
			game._log("进入商店删卡：价格 %d 金币。" % shop_remove_price(game), "69d39b")
			game._refresh_all()
			return true
		game.REWARD_KIND_SHOP_REFRESH:
			return refresh_shop_inventory(game, choice)
		game.REWARD_KIND_SHOP_LEAVE:
			game._log("离开商店：剩余金币 %d，当前卡组 %d 张。" % [game.gold, game.run_deck.size()], "93a8b8")
			advance_after_reward(game)
			return true
	return false


static func buy_shop_card(game, index: int, choice: Dictionary) -> bool:
	var card_name := str(choice.get("card_name", ""))
	if card_name == "" or not game.card_defs.has(card_name):
		return false
	if bool(choice.get("sold", false)):
		return false
	var price := int(choice.get("price", shop_card_price(game, game.card_defs[card_name])))
	if game.gold < price:
		game._log("金币不足：购买 %s 需要 %d，当前 %d。" % [card_name, price, game.gold], "ee6b6e")
		return false
	game.gold -= price
	game.run_deck.append(card_name)
	choice["sold"] = true
	game.reward_choices[index] = choice
	game.shop_choices = game.reward_choices.duplicate(true)
	game._log("商店购买：%s 花费 %d 金币。剩余 %d，当前卡组 %d 张。" % [card_name, price, game.gold, game.run_deck.size()], "69d39b")
	game._refresh_all()
	return true


static func refresh_shop_inventory(game, choice: Dictionary) -> bool:
	var price := int(choice.get("price", shop_refresh_price(game)))
	if game.gold < price:
		game._log("金币不足：刷新商品需要 %d，当前 %d。" % [price, game.gold], "ee6b6e")
		return false
	game.gold -= price
	game.shop_refresh_count += 1
	game.reward_choices = generate_shop_reward_choices(game, game.reward_context_battle_number, game.reward_context_tag)
	game.shop_choices = game.reward_choices.duplicate(true)
	game._log("商店刷新：花费 %d 金币。剩余 %d。" % [price, game.gold], "69d39b")
	game._refresh_all()
	return true


static func choose_shop_remove_reward(game, index: int) -> bool:
	var choice: Dictionary = game.reward_choices[index]
	var card_name := str(choice.get("card_name", ""))
	var deck_index: int = game.run_deck.find(card_name)
	if deck_index < 0:
		return false
	var price := int(choice.get("price", shop_remove_price(game)))
	if game.gold < price:
		game._log("金币不足：删卡需要 %d，当前 %d。" % [price, game.gold], "ee6b6e")
		return false
	game.gold -= price
	game.shop_remove_count += 1
	game.run_deck.remove_at(deck_index)
	game._log("商店删卡：移除 %s，花费 %d 金币。剩余 %d，当前卡组 %d 张。" % [card_name, price, game.gold, game.run_deck.size()], "69d39b")
	game.reward_stage = game.REWARD_STAGE_SHOP
	game.reward_choices = refresh_shop_service_prices(game, game.shop_choices.duplicate(true))
	game.shop_choices = game.reward_choices.duplicate(true)
	game._refresh_all()
	return true


static func refresh_shop_service_prices(game, choices: Array) -> Array:
	for index in range(choices.size()):
		if typeof(choices[index]) != TYPE_DICTIONARY:
			continue
		var choice: Dictionary = choices[index]
		match str(choice.get("kind", "")):
			game.REWARD_KIND_SHOP_REMOVE:
				choice["price"] = shop_remove_price(game)
				choice["tooltip"] = "当前删卡价格：%d 金币。" % shop_remove_price(game)
			game.REWARD_KIND_SHOP_REFRESH:
				choice["price"] = shop_refresh_price(game)
				choice["tooltip"] = "当前刷新价格：%d 金币。" % shop_refresh_price(game)
		choices[index] = choice
	return choices


static func return_to_reward_type_choices(game) -> void:
	if not game.awaiting_reward or game.reward_stage == game.REWARD_STAGE_TYPE:
		return
	if game.reward_stage == game.REWARD_STAGE_SHOP:
		game._log("离开商店：剩余金币 %d，当前卡组 %d 张。" % [game.gold, game.run_deck.size()], "93a8b8")
		advance_after_reward(game)
		return
	if game.reward_stage == game.REWARD_STAGE_SHOP_REMOVE:
		game.reward_stage = game.REWARD_STAGE_SHOP
		game.reward_choices = refresh_shop_service_prices(game, game.shop_choices.duplicate(true))
		game.shop_choices = game.reward_choices.duplicate(true)
		game.result_label.text = "第 %d 关胜利！商店。" % game.reward_context_battle_number
		game._refresh_all()
		return
	game.reward_stage = game.REWARD_STAGE_TYPE
	game.reward_context_tag = ""
	game.reward_choices = generate_reward_type_choices(game)
	game.result_label.text = "第 %d 关胜利！选择非战斗事件。" % game.reward_context_battle_number
	game._refresh_all()


static func skip_reward(game) -> bool:
	if not game.awaiting_reward:
		return false
	game._log("跳过%s：当前卡组 %d 张。" % [reward_skip_stage_name(game), game.run_deck.size()], "93a8b8")
	advance_after_reward(game)
	return true


static func reward_skip_stage_name(game) -> String:
	match game.reward_stage:
		game.REWARD_STAGE_RANDOM_EVENT:
			return "随机事件"
		game.REWARD_STAGE_GAIN:
			return game._reward_stage_title("卡牌包")
		game.REWARD_STAGE_UPGRADE:
			return game._reward_stage_title("升级包")
		game.REWARD_STAGE_REMOVE:
			return "删卡"
		game.REWARD_STAGE_SHOP:
			return game._reward_stage_title("商店")
		game.REWARD_STAGE_SHOP_REMOVE:
			return "商店删卡"
		game.REWARD_STAGE_SLIME_UPGRADE:
			return "初始史莱姆升级"
	return "非战斗事件"


static func advance_after_reward(game) -> void:
	var battle_number: int = game.reward_context_battle_number
	game.noncombat_events_remaining = maxi(game.noncombat_events_remaining - 1, 0)
	if game.noncombat_events_remaining > 0:
		game.reward_stage = game.REWARD_STAGE_TYPE
		game.reward_context_tag = ""
		game.shop_refresh_count = 0
		game.shop_choices.clear()
		game._start_noncombat_event(battle_number)
		game._refresh_all()
		return
	game.awaiting_reward = false
	game.reward_stage = game.REWARD_STAGE_TYPE
	game.reward_context_battle_number = 0
	game.reward_context_event_group = game.REWARD_EVENT_GROUP_NONE
	game.reward_context_tag = ""
	game.reward_choices.clear()
	game.shop_refresh_count = 0
	game.shop_choices.clear()
	game.current_battle_index += 1
	game._start_current_battle(false)
