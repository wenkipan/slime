extends RefCounted

const GameData = preload("res://scripts/game_data.gd")


static func start_new_game(game) -> void:
	game._build_card_defs()
	game.upgraded_card_defs.clear()
	game.upgraded_card_serial = 0
	game.run_deck = GameData.starting_deck()
	game.gold = 0
	game.noncombat_events_remaining = 0
	game.starting_slime_size_bonus = 0.0
	game.starting_slime_statuses.clear()
	game.shop_remove_count = 0
	game.shop_refresh_count = 0
	game.shop_choices.clear()
	game.awaiting_reward = false
	game.reward_stage = game.REWARD_STAGE_TYPE
	game.reward_context_battle_number = 0
	game.reward_context_event_group = game.REWARD_EVENT_GROUP_NONE
	game.reward_context_tag = ""
	game.reward_choices.clear()
	game._start_current_battle(true)


static func start_current_battle(game, clear_history: bool = false) -> void:
	game._load_current_battle()
	game.slimes.clear()
	game.deck.clear()
	game.hand.clear()
	game.discard.clear()
	game.negative_deck.clear()
	game.upcoming_negative = ""
	game.next_slime_id = 1
	game.selected_slime_id = -1
	game.current_round = 0
	game.plays_this_round = 0
	game.slimes_died_this_round = 0
	game.slimes_grew_this_round = false
	game.slimes_created_this_round = false
	game.consume_triggers_this_round = 0
	game.last_played_card_name = ""
	game.slow_beast_active_ids.clear()
	game.max_plays_this_round = -1
	game.skip_status_next = false
	game.awaiting_reward = false
	game.reward_stage = game.REWARD_STAGE_TYPE
	game.reward_context_battle_number = 0
	game.reward_context_event_group = game.REWARD_EVENT_GROUP_NONE
	game.reward_context_tag = ""
	game.reward_choices.clear()
	game.noncombat_events_remaining = 0
	game.shop_refresh_count = 0
	game.shop_choices.clear()
	game.game_over = false
	game._clear_pending_choices()
	game._create_slime(4.0 + game.starting_slime_size_bonus, game.starting_slime_statuses)
	game._apply_starting_slime_setup()
	game.selected_slime_id = int(game.slimes[0]["id"])
	game._build_battle_deck()
	if clear_history:
		if game.log_label != null:
			game.log_label.clear()
		game.event_log.clear()
	game.result_label.text = ""
	game._log("实验开始：第 %d 关，目标体积 %.0f。" % [game.current_battle_index + 1, game.target_size], "69d39b")
	game._start_next_round()
	game._refresh_all()


static func start_next_round(game) -> void:
	game.current_round += 1
	game.plays_this_round = 0
	game.slimes_died_this_round = 0
	game.slimes_grew_this_round = false
	game.slimes_created_this_round = false
	game.consume_triggers_this_round = 0
	game.last_played_card_name = ""
	game.slow_beast_active_ids.clear()
	game.hand.clear()
	game._tick_status_cooldowns()
	game.upcoming_negative = game._draw_negative_card()
	game.max_plays_this_round = game._sticky_limit(game.upcoming_negative)
	game._trigger_round_start_statuses()
	var draw_limit: int = game._current_round_draw_limit()
	if game.current_round == 1:
		game._draw_opening_hand(draw_limit)
	while game.hand.size() < draw_limit and game._draw_card_to_hand(game.DRAW_SOURCE_ROUND):
		pass
	game._log("第 %d 回合：抽取 %d 张牌；本回合负面卡为 %s。" % [game.current_round, game.hand.size(), game.upcoming_negative], "82b6e8")
	if game.max_plays_this_round >= 0:
		game._log("粘滞生效：本回合最多打出 %d 张牌。" % game.max_plays_this_round, "f4c95d")


static func play_card(game, index: int) -> void:
	if game.game_over or game.awaiting_reward or index < 0 or index >= game.hand.size():
		return
	if game.pending_card_index == index:
		game._cancel_pending_card()
		return
	if game.pending_card_index >= 0:
		return
	var card: Dictionary = game.hand[index]
	var targets_needed: int = game._card_targets_needed(card)
	if targets_needed > 0 and game.pending_targets.size() < targets_needed:
		game.pending_card_index = index
		game._log("%s：请选择 %d 个目标。" % [card["name"], targets_needed], "f4c95d")
		game._refresh_all()
		return
	game._commit_card(index)


static func commit_card(game, index: int) -> void:
	var card: Dictionary = game.hand[index]
	if game.pending_targets.size() >= 1:
		game.selected_slime_id = int(game.pending_targets[0])
	if game.pending_targets.size() >= 2:
		game.pending_secondary_slime_id = int(game.pending_targets[1])
	game.pending_card_index = -1
	game.pending_targets.clear()
	game.hand.remove_at(index)
	game.plays_this_round += 1
	var card_name := str(card["name"])
	var base_card_name: String = game._base_card_name(card)
	var previous_card_name: String = game.last_played_card_name
	var primary_slime_id: int = game.selected_slime_id
	var card_is_exhaust: bool = game._card_is_exhaust(card)
	var card_growth_multiplier: float = game._growth_multiplier_for_card(card)
	var extra_casts: int = game._clone_experiment_extra_casts(card)
	game._log("第 %d 回合：打出 %s（已打出 %d 张）。" % [game.current_round, card_name, game.plays_this_round], "69d39b")
	var previous_growth_multiplier: float = game.active_card_growth_multiplier
	game.active_card_growth_multiplier = card_growth_multiplier
	for cast_index in range(1 + extra_casts):
		if cast_index > 0:
			game._log("克隆实验触发：%s 的效果额外结算 1 次。" % card_name, "82b6e8")
		game._execute_card(card)
	game.active_card_growth_multiplier = previous_growth_multiplier
	if game._card_has_tag(base_card_name, "吞噬"):
		game._trigger_first_meal(primary_slime_id)
	if card_is_exhaust:
		game._trigger_exhaust_card_feedback()
	if previous_card_name != "" and previous_card_name == base_card_name:
		game._trigger_combo_catalyst()
	game.last_played_card_name = base_card_name
	game._clear_pending_choices()
	if card_is_exhaust:
		game._log("%s 被消耗，未进入弃牌堆。" % card_name, "f4c95d")
	else:
		game.discard.append(card_name)
	game._remove_dead_slimes()
	game._check_end_condition()
	if not game.game_over and not game.awaiting_reward:
		if game.max_plays_this_round >= 0 and game.plays_this_round >= game.max_plays_this_round and not game.hand.is_empty():
			game._log("粘滞达到上限，剩余手牌被迫弃置。", "f4c95d")
			game._discard_remaining_hand()
			game._finish_round()
		elif game.hand.is_empty():
			game._finish_round()
	game._refresh_all()


static func end_player_phase(game) -> void:
	if game.game_over or game.awaiting_reward or game.hand.is_empty():
		return
	var skipped_names := PackedStringArray()
	for card in game.hand:
		var card_name := str(card["name"])
		skipped_names.append(card_name)
		game.discard.append(card_name)
	var skipped_count: int = game.hand.size()
	game.hand.clear()
	game._trigger_discard_statuses(skipped_count)
	game._log("第 %d 回合：结束玩家阶段，弃掉 %d 张手牌：%s。" % [
		game.current_round,
		skipped_count,
		", ".join(skipped_names),
	], "93a8b8")
	game._finish_round()
	game._refresh_all()


static func finish_round(game) -> void:
	if game.upcoming_negative != "":
		var negative_card: Dictionary = game.card_defs[game.upcoming_negative]
		game._log("第 %d 回合负面卡阶段：触发 %s。" % [game.current_round, game.upcoming_negative], "f4c95d")
		game._execute_card(negative_card)
		game.upcoming_negative = ""
		game._remove_dead_slimes()
		game._check_end_condition()
		if game.game_over or game.awaiting_reward:
			return
	if game.skip_status_next:
		game.skip_status_next = false
		game._log("冬眠生效：本回合状态效果不触发。", "82b6e8")
	else:
		game._resolve_round_statuses()
		game._remove_dead_slimes()
		game._check_end_condition()
		if game.game_over or game.awaiting_reward:
			return
	var battle_max_rounds: int = game._battle_max_rounds()
	if game.current_round >= battle_max_rounds:
		game.game_over = true
		game.result_label.text = "%d 回合结束，瓶子没有破裂。" % battle_max_rounds
		game.result_label.add_theme_color_override("font_color", game.COLOR_RED)
		game._log("实验失败：%d 回合后总体积不足。" % battle_max_rounds, "ee6b6e")
	else:
		game._start_next_round()
