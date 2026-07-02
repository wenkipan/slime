extends RefCounted

const GameData = preload("res://scripts/game_data.gd")

const MAX_ROUNDS := GameData.MAX_ROUNDS
const OPENING_HAND := GameData.OPENING_HAND
const REWARD_STAGE_TYPE := "type"
const REWARD_STAGE_RANDOM_EVENT := "random_event_result"
const REWARD_STAGE_GAIN := "gain"
const REWARD_STAGE_UPGRADE := "upgrade"
const REWARD_STAGE_REMOVE := "remove"
const REWARD_STAGE_SHOP := "shop"
const REWARD_STAGE_SHOP_REMOVE := "shop_remove"
const REWARD_STAGE_SLIME_UPGRADE := "slime_upgrade"
const REWARD_KIND_GOLD := "gold"
const REWARD_KIND_RANDOM_EVENT := "random_event"
const REWARD_EVENT_GROUP_FIRST := 1
const REWARD_EVENT_GROUP_SECOND := 2
const GOLD_PER_BATTLE := 10
const GOLD_PER_EVENT := 8
const NONCOMBAT_EVENTS_AFTER_BATTLE := 2
const SHOP_CARD_SLOTS := 5
const REWARD_FIRST_EVENT_PATTERNS := [
	[REWARD_STAGE_GAIN, REWARD_STAGE_GAIN, REWARD_STAGE_GAIN],
	[REWARD_STAGE_GAIN, REWARD_STAGE_GAIN, REWARD_KIND_GOLD],
	[REWARD_STAGE_GAIN, REWARD_STAGE_GAIN, REWARD_STAGE_SHOP],
]
const REWARD_SECOND_EVENT_PATTERNS := [
	[REWARD_STAGE_SHOP, REWARD_KIND_GOLD, REWARD_STAGE_GAIN],
	[REWARD_STAGE_SHOP, REWARD_KIND_GOLD, REWARD_KIND_RANDOM_EVENT],
	[REWARD_STAGE_SHOP, REWARD_STAGE_SHOP, REWARD_KIND_GOLD],
	[REWARD_KIND_RANDOM_EVENT, REWARD_STAGE_SLIME_UPGRADE, REWARD_STAGE_SHOP],
	[REWARD_STAGE_UPGRADE, REWARD_STAGE_REMOVE, REWARD_STAGE_SHOP],
	[REWARD_STAGE_SLIME_UPGRADE, REWARD_STAGE_UPGRADE, REWARD_KIND_RANDOM_EVENT],
	[REWARD_STAGE_UPGRADE, REWARD_STAGE_UPGRADE, REWARD_KIND_RANDOM_EVENT],
]

var game

var card_defs: Dictionary:
	get:
		return game.card_defs
	set(value):
		game.card_defs = value
var run_deck: Array:
	get:
		return game.run_deck
	set(value):
		game.run_deck = value
var deck: Array:
	get:
		return game.deck
	set(value):
		game.deck = value
var hand: Array:
	get:
		return game.hand
	set(value):
		game.hand = value
var discard: Array:
	get:
		return game.discard
	set(value):
		game.discard = value
var slimes: Array:
	get:
		return game.slimes
	set(value):
		game.slimes = value
var target_size: float:
	get:
		return game.target_size
	set(value):
		game.target_size = value
var gold: int:
	get:
		return game.gold
	set(value):
		game.gold = value
var awaiting_reward: bool:
	get:
		return game.awaiting_reward
	set(value):
		game.awaiting_reward = value
var reward_stage: String:
	get:
		return game.reward_stage
	set(value):
		game.reward_stage = value
var reward_choices: Array:
	get:
		return game.reward_choices
	set(value):
		game.reward_choices = value
var noncombat_events_remaining: int:
	get:
		return game.noncombat_events_remaining
	set(value):
		game.noncombat_events_remaining = value
var reward_context_event_group: int:
	get:
		return game.reward_context_event_group
	set(value):
		game.reward_context_event_group = value
var current_battle_index: int:
	get:
		return game.current_battle_index
	set(value):
		game.current_battle_index = value
var starting_slime_statuses: Dictionary:
	get:
		return game.starting_slime_statuses
	set(value):
		game.starting_slime_statuses = value
var selected_slime_id: int:
	get:
		return game.selected_slime_id
	set(value):
		game.selected_slime_id = value
var pending_secondary_slime_id: int:
	get:
		return game.pending_secondary_slime_id
	set(value):
		game.pending_secondary_slime_id = value
var pending_status_choice: String:
	get:
		return game.pending_status_choice
	set(value):
		game.pending_status_choice = value
var pending_discard_count: int:
	get:
		return game.pending_discard_count
	set(value):
		game.pending_discard_count = value
var pending_targets: Array:
	get:
		return game.pending_targets
	set(value):
		game.pending_targets = value
var upcoming_negative: String:
	get:
		return game.upcoming_negative
	set(value):
		game.upcoming_negative = value
var current_round: int:
	get:
		return game.current_round
	set(value):
		game.current_round = value
var slimes_died_this_round: int:
	get:
		return game.slimes_died_this_round
	set(value):
		game.slimes_died_this_round = value
var slimes_grew_this_round: bool:
	get:
		return game.slimes_grew_this_round
	set(value):
		game.slimes_grew_this_round = value
var slimes_created_this_round: bool:
	get:
		return game.slimes_created_this_round
	set(value):
		game.slimes_created_this_round = value
var consume_triggers_this_round: int:
	get:
		return game.consume_triggers_this_round
	set(value):
		game.consume_triggers_this_round = value
var plays_this_round: int:
	get:
		return game.plays_this_round
	set(value):
		game.plays_this_round = value
var starting_slime_size_bonus: float:
	get:
		return game.starting_slime_size_bonus
	set(value):
		game.starting_slime_size_bonus = value
var negative_card_label:
	get:
		return game.negative_card_label
var draw_pile_button:
	get:
		return game.draw_pile_button
var discard_pile_button:
	get:
		return game.discard_pile_button
var deck_overlay:
	get:
		return game.deck_overlay
var deck_overlay_cards:
	get:
		return game.deck_overlay_cards
var deck_overlay_title:
	get:
		return game.deck_overlay_title
var reward_overlay:
	get:
		return game.reward_overlay
var reward_overlay_choices:
	get:
		return game.reward_overlay_choices
var reward_overlay_skip_button:
	get:
		return game.reward_overlay_skip_button
var reward_overlay_skip_reward_button:
	get:
		return game.reward_overlay_skip_reward_button


func _init(game_ref) -> void:
	game = game_ref


func run() -> void:
	_run_self_test()


func get_tree():
	return game.get_tree()


func start_new_game() -> void:
	game.start_new_game()


func _start_current_battle(clear_history: bool = false) -> void:
	game._start_current_battle(clear_history)


func _start_next_round() -> void:
	game._start_next_round()


func _add_card_to_hand(card_name: String) -> bool:
	return game._add_card_to_hand(card_name)


func _add_status(slime: Dictionary, status: String, amount: int = 1) -> bool:
	return game._add_status(slime, status, amount)


func _card_count_from_indices(card: Dictionary, number_indices: Array, fallback: int) -> int:
	return game._card_count_from_indices(card, number_indices, fallback)


func _card_counts_for_names(card_names: Array) -> Dictionary:
	return game._card_counts_for_names(card_names)


func _card_has_tag(card_name: String, tag: String) -> bool:
	return game._card_has_tag(card_name, tag)


func _card_number(card: Dictionary, number_index: int, fallback: float) -> float:
	return game._card_number(card, number_index, fallback)


func _card_number_from_indices(card: Dictionary, number_indices: Array, fallback: float) -> float:
	return game._card_number_from_indices(card, number_indices, fallback)


func _check_end_condition() -> void:
	game._check_end_condition()


func _choose_reward(index: int, number_index: int = -1, delta: int = 1) -> bool:
	return game._choose_reward(index, number_index, delta)


func _clear_pending_choices() -> void:
	game._clear_pending_choices()


func _close_deck_overlay() -> void:
	game._close_deck_overlay()


func _complete_selected_reward_for_self_test(index: int = 0) -> bool:
	return game._complete_selected_reward_for_self_test(index)


func _create_slime(slime_size: float, statuses: Dictionary) -> Dictionary:
	return game._create_slime(slime_size, statuses)


func _current_round_draw_limit() -> int:
	return game._current_round_draw_limit()


func _battle_max_rounds() -> int:
	return game._battle_max_rounds()


func _consume(eater: Dictionary, victim: Dictionary) -> bool:
	return game._consume(eater, victim)


func _destroy_slime(slime: Dictionary, sacrifice_multiplier: int = 1) -> bool:
	return game._destroy_slime(slime, sacrifice_multiplier)


func _discard_remaining_hand(limit: int = -1) -> int:
	return game._discard_remaining_hand(limit)


func _draw_card_to_hand() -> bool:
	return game._draw_card_to_hand()


func _end_player_phase() -> void:
	game._end_player_phase()


func _execute_card(card: Dictionary) -> void:
	game._execute_card(card)


func _find_reward_choice_kind(kind: String) -> int:
	return game._find_reward_choice_kind(kind)


func _find_slime(slime_id: int) -> Dictionary:
	return game._find_slime(slime_id)


func _grow_slime(slime: Dictionary, amount: float, include_photosynthesis: bool = true) -> void:
	game._grow_slime(slime, amount, include_photosynthesis)


func _make_reward_event_choice(kind: String, existing_choices: Array) -> Dictionary:
	return game._make_reward_event_choice(kind, existing_choices)


func _open_deck_overlay() -> void:
	game._open_deck_overlay()


func _open_discard_pile_overlay() -> void:
	game._open_discard_pile_overlay()


func _open_draw_pile_overlay() -> void:
	game._open_draw_pile_overlay()


func _ordered_counted_card_names(counts: Dictionary) -> Array:
	return game._ordered_counted_card_names(counts)


func _play_card(index: int) -> void:
	game._play_card(index)


func _refresh_all() -> void:
	game._refresh_all()


func _resolve_round_statuses() -> void:
	game._resolve_round_statuses()


func _resolve_selected_target() -> Dictionary:
	return game._resolve_selected_target()


func _reward_choices_match_any_pattern(choices: Array, patterns: Array) -> bool:
	return game._reward_choices_match_any_pattern(choices, patterns)


func _remove_one_status(slime: Dictionary) -> bool:
	return game._remove_one_status(slime)


func _shop_remove_price() -> int:
	return game._shop_remove_price()


func _skip_reward() -> bool:
	return game._skip_reward()


func _split_slime(slime: Dictionary, parts: int) -> Array:
	return game._split_slime(slime, parts)


func _status_layer_count(statuses: Dictionary) -> int:
	return game._status_layer_count(statuses)


func _status_level(slime: Dictionary, status: String) -> int:
	return game._status_level(slime, status)


func _tick_status_cooldowns() -> void:
	game._tick_status_cooldowns()


func _total_size() -> float:
	return game._total_size()


func _trigger_all_statuses_once(target: Dictionary) -> void:
	game._trigger_all_statuses_once(target)


func _trigger_round_start_statuses() -> void:
	game._trigger_round_start_statuses()


func _start_status_case(statuses: Dictionary = {}) -> Dictionary:
	start_new_game()
	target_size = 999.0
	hand.clear()
	deck.clear()
	discard.clear()
	upcoming_negative = "空"
	slimes_died_this_round = 0
	slimes_grew_this_round = false
	slimes_created_this_round = false
	consume_triggers_this_round = 0
	plays_this_round = 0
	var holder := _resolve_selected_target()
	holder["size"] = 4.0
	holder["statuses"] = statuses.duplicate(true)
	holder["status_cooldowns"] = {}
	holder["battle_status_used"] = {}
	return holder


func _start_battle_with_starting_status(status: String) -> Dictionary:
	starting_slime_size_bonus = 0.0
	starting_slime_statuses.clear()
	starting_slime_statuses[status] = 1
	_start_current_battle(true)
	target_size = 999.0
	upcoming_negative = "空"
	return _resolve_selected_target()


func _run_start_slime_status_self_test() -> void:
	var tested_statuses := [
		"胃袋", "援军", "胃口", "细胞膜", "灵感", "回馈", "肥沃核心", "不稳定增殖",
		"巨无霸", "膨压", "消化液", "胚胎池", "独居优势", "分泌物", "迟缓代谢",
		"连击触媒", "淬炼", "首餐", "沉淀物", "低温储藏", "代谢", "过量培养",
		"杂质培养", "整备", "蜂群思维", "过度汲取", "激素失调", "献祭召唤",
		"暴食奖励", "狂暴倒数", "迟缓巨兽", "克隆实验", "净化仪式", "弃牌爆破",
		"献祭图腾",
	]
	for row in GameData.start_slime_status_rows():
		assert(tested_statuses.has(str(row[0])), "start_slime.md 状态缺少自测覆盖: %s" % str(row[0]))

	var stomach := _start_status_case({"胃袋": 1})
	var stomach_victim := _create_slime(1.0, {})
	_consume(stomach, stomach_victim)
	assert(_status_level(stomach, "肥胖") == 1, "胃袋：吞噬时自身应获得肥胖1")

	var reinforcements := _start_status_case({"援军": 1})
	current_round = 2
	var reinforcement_count := slimes.size()
	_trigger_round_start_statuses()
	assert(slimes.size() == reinforcement_count + 1, "援军：第二回合开始应创造1个个体")
	assert(is_equal_approx(float(slimes[slimes.size() - 1]["size"]), 2.0), "援军：创造个体应为size2")
	assert(_status_level(slimes[slimes.size() - 1], "牺牲") == 2, "援军：创造个体应携带牺牲2")

	var appetite_eater := _start_status_case({})
	var appetite_victim := _create_slime(1.0, {"胃口": 1})
	deck = ["甘露"]
	hand.clear()
	_consume(appetite_eater, appetite_victim)
	assert(hand.size() == 1, "胃口：被吞噬时应抽1张牌")

	var membrane := _start_status_case({"细胞膜": 1})
	var membrane_survivor := _create_slime(3.0, {})
	var membrane_before := float(membrane_survivor["size"])
	_destroy_slime(membrane)
	assert(is_equal_approx(float(membrane_survivor["size"]), membrane_before + 1.0), "细胞膜：死亡时随机1个个体增长1")

	var inspiration := _start_status_case({"灵感": 1})
	deck = ["甘露", "喂食"]
	_grow_slime(inspiration, 1.0)
	assert(hand.size() == 1, "灵感：增长时应抽1张牌")
	_grow_slime(inspiration, 1.0)
	assert(hand.size() == 1, "灵感：冷却1，同回合不应重复抽牌")

	var feedback := _start_status_case({"回馈": 1})
	hand.clear()
	_add_card_to_hand("甘露")
	_add_card_to_hand("分裂")
	var feedback_before := float(feedback["size"])
	_play_card(0)
	assert(is_equal_approx(float(feedback["size"]), feedback_before + 2.0), "回馈：打出消耗牌应额外随机增长1")

	var fertile := _start_status_case({"肥沃核心": 1})
	var fertile_before := float(fertile["size"])
	_add_status(fertile, "牺牲", 1)
	_add_status(fertile, "光合作用", 1)
	assert(is_equal_approx(float(fertile["size"]), fertile_before + 2.0), "肥沃核心：获得状态时冷却1增长2")

	var unstable := _start_status_case({"不稳定增殖": 1})
	var unstable_count := slimes.size()
	var unstable_created := _create_slime(6.0, {"牺牲": 1})
	assert(slimes.size() == unstable_count + 2, "不稳定增殖：创造个体时应额外创造1个")
	var unstable_bonus: Dictionary = slimes[slimes.size() - 1]
	assert(int(unstable_bonus["id"]) != int(unstable_created["id"]), "不稳定增殖：额外个体应独立于原创造个体")
	assert(is_equal_approx(float(unstable_bonus["size"]), 3.0), "不稳定增殖：额外个体size应为原个体size/2")
	assert(_status_level(unstable_bonus, "牺牲") == 1, "不稳定增殖：额外个体应复制状态")
	var unstable_after_first := slimes.size()
	_create_slime(4.0, {"牺牲": 1})
	assert(slimes.size() == unstable_after_first + 1, "不稳定增殖：冷却1同回合不应再次额外创造")
	_tick_status_cooldowns()
	var unstable_after_cooldown := slimes.size()
	_create_slime(4.0, {"牺牲": 1})
	assert(slimes.size() == unstable_after_cooldown + 2, "不稳定增殖：冷却结束后应可再次额外创造")

	var jumbo := _start_status_case({"巨无霸": 1})
	jumbo["size"] = 31.0
	_grow_slime(jumbo, 2.0)
	assert(is_equal_approx(float(jumbo["size"]), 34.0), "巨无霸：size>30时增长效果应+50%")

	var pressure := _start_status_case({"膨压": 1, "牺牲": 2})
	var pressure_other := _create_slime(8.0, {"光合作用": 1})
	slimes_created_this_round = false
	current_round = 5
	var pressure_before := float(pressure["size"])
	var pressure_other_before := float(pressure_other["size"])
	_trigger_round_start_statuses()
	assert(is_equal_approx(float(pressure["size"]), pressure_before + 3.0), "膨压：第5回合开始自身应按状态层数增长")
	assert(is_equal_approx(float(pressure_other["size"]), pressure_other_before + 2.0), "膨压：第5回合开始所有个体都按自身状态层数增长，并按增长规则触发光合作用")

	var digestive := _start_status_case({"消化液": 1})
	var digestive_victim := _create_slime(1.0, {})
	var digestive_before := float(digestive["size"])
	_consume(digestive, digestive_victim)
	assert(is_equal_approx(float(digestive["size"]), digestive_before + 3.0), "消化液：吞噬无状态个体时应额外增长2")

	var embryo := _start_status_case({"胚胎池": 1})
	var embryo_count := slimes.size()
	_resolve_round_statuses()
	assert(slimes.size() == embryo_count + 1, "胚胎池：回合结束应创造1个size1个体")

	var solitary := _start_status_case({"独居优势": 1})
	deck = ["甘露"]
	hand.clear()
	_trigger_round_start_statuses()
	assert(hand.size() == 1, "独居优势：回合开始仅1个体时应抽1张牌")

	var secretion := _start_status_case({"分泌物": 1})
	deck = ["甘露", "喂食"]
	hand.clear()
	_draw_card_to_hand()
	_draw_card_to_hand()
	assert(_status_level(secretion, "牺牲") == 1, "分泌物：抽牌时冷却1，应只获得一次牺牲1")

	var slow_metabolism := _start_status_case({"迟缓代谢": 1})
	var slow_other := _create_slime(3.0, {})
	slimes_created_this_round = false
	var slow_before := float(slow_metabolism["size"])
	var slow_other_before := float(slow_other["size"])
	_resolve_round_statuses()
	assert(is_equal_approx(float(slow_metabolism["size"]), slow_before + 1.0), "迟缓代谢：无增长回合结束应让所有个体增长1")
	assert(is_equal_approx(float(slow_other["size"]), slow_other_before + 1.0), "迟缓代谢：无增长回合结束应影响所有个体")

	var combo := _start_status_case({"连击触媒": 1})
	hand.clear()
	_add_card_to_hand("甘露")
	_add_card_to_hand("甘露")
	_add_card_to_hand("分裂")
	var combo_count := slimes.size()
	_play_card(0)
	_play_card(0)
	assert(slimes.size() == combo_count + 1, "连击触媒：连续打出同名牌应创造1个个体")
	assert(_status_level(slimes[slimes.size() - 1], "牺牲") == 1, "连击触媒：创造个体应携带牺牲1")

	var tempering := _start_status_case({"淬炼": 1, "牺牲": 2})
	var tempering_before := float(tempering["size"])
	_remove_one_status(tempering)
	assert(is_equal_approx(float(tempering["size"]), tempering_before + 1.0), "淬炼：失去1层状态时自身增长1")

	var first_meal := _start_status_case({"首餐": 1})
	var first_meal_victim := _create_slime(1.0, {})
	hand.clear()
	_add_card_to_hand("吞噬")
	_add_card_to_hand("分裂")
	pending_targets = [int(first_meal["id"]), int(first_meal_victim["id"])]
	var first_meal_before := float(first_meal["size"])
	_play_card(0)
	assert(is_equal_approx(float(first_meal["size"]), first_meal_before + 3.0), "首餐：首张吞噬tag牌应让吞噬者额外增长2")
	_clear_pending_choices()

	var sediment := _start_status_case({"沉淀物": 1})
	_resolve_round_statuses()
	assert(_status_level(sediment, "光合作用") == 1, "沉淀物：本回合无新个体时应获得光合作用1")

	var cold_storage := _start_status_case({"低温储藏": 1})
	var cold_before := float(cold_storage["size"])
	_resolve_round_statuses()
	assert(is_equal_approx(float(cold_storage["size"]), cold_before + 6.0), "低温储藏：无其他状态时回合结束自身增长6")
	var cold_blocked := _start_status_case({"低温储藏": 1, "牺牲": 1})
	var cold_blocked_before := float(cold_blocked["size"])
	_resolve_round_statuses()
	assert(is_equal_approx(float(cold_blocked["size"]), cold_blocked_before), "低温储藏：有其他状态时不应增长")

	var metabolism := _start_status_case({"代谢": 1})
	var metabolism_other := _create_slime(3.0, {})
	slimes_created_this_round = false
	plays_this_round = 3
	var metabolism_before := float(metabolism["size"])
	var metabolism_other_before := float(metabolism_other["size"])
	_resolve_round_statuses()
	assert(is_equal_approx(float(metabolism["size"]), metabolism_before + 1.0), "代谢：打出不超过3张牌时所有个体增长1")
	assert(is_equal_approx(float(metabolism_other["size"]), metabolism_other_before + 1.0), "代谢：应影响所有个体")

	var overgrowth := _start_status_case({"过量培养": 1})
	var overgrowth_before := float(overgrowth["size"])
	_grow_slime(overgrowth, 6.0)
	_grow_slime(overgrowth, 6.0)
	assert(is_equal_approx(float(overgrowth["size"]), overgrowth_before + 14.0), "过量培养：单次增长>=6时冷却1额外增长2")

	var impurity := _start_status_case({"杂质培养": 1, "牺牲": 1, "光合作用": 1})
	var impurity_before := float(impurity["size"])
	_resolve_round_statuses()
	assert(is_equal_approx(float(impurity["size"]), impurity_before + 4.0), "杂质培养：状态种类不少于3时回合结束增长3，并按增长规则触发光合作用")

	var preparation := _start_status_case({"整备": 1})
	preparation["size"] = 8.0
	var prepared_other := _create_slime(9.0, {})
	current_round = 4
	var preparation_before := float(preparation["size"])
	var prepared_other_before := float(prepared_other["size"])
	_trigger_round_start_statuses()
	assert(is_equal_approx(float(preparation["size"]), preparation_before + 2.0), "整备：第4回合开始size>=8个体增长2")
	assert(is_equal_approx(float(prepared_other["size"]), prepared_other_before + 2.0), "整备：应影响所有size>=8个体")

	var hive := _start_status_case({"蜂群思维": 1})
	var hive_small := _create_slime(1.0, {})
	slimes_created_this_round = false
	var hive_before := float(hive["size"])
	_resolve_round_statuses()
	assert(is_equal_approx(float(hive["size"]), hive_before + 2.0), "蜂群思维：每个size1个体应使最大个体size+2")
	assert(not hive_small.is_empty(), "蜂群思维：size1个体不应被消耗")

	var overdraw := _start_status_case({"过度汲取": 1, "迅捷": 2})
	assert(_current_round_draw_limit() == 7, "过度汲取：回合开始抽牌数应+2")
	deck = ["甘露"]
	hand.clear()
	var overdraw_before := float(overdraw["size"])
	_draw_card_to_hand()
	assert(is_equal_approx(float(overdraw["size"]), overdraw_before), "过度汲取：携带者不应触发其他状态")

	var hormone := _start_status_case({"激素失调": 1})
	hand.clear()
	_add_card_to_hand("喂食")
	_add_card_to_hand("分裂")
	pending_targets = [int(hormone["id"])]
	var hormone_before := float(hormone["size"])
	_play_card(0)
	assert(is_equal_approx(float(hormone["size"]), hormone_before + 8.0), "激素失调：首张增长牌效果应翻倍")

	var summon := _start_status_case({"献祭召唤": 1})
	var summon_victim := _create_slime(1.0, {})
	var summon_count := slimes.size()
	_destroy_slime(summon_victim)
	assert(slimes.size() == summon_count, "献祭召唤：消灭个体时应补创1个size1个体")
	assert(is_equal_approx(float(slimes[slimes.size() - 1]["size"]), 1.0), "献祭召唤：补创个体应为size1")

	var gluttony := _start_status_case({"暴食奖励": 1})
	consume_triggers_this_round = 3
	var gluttony_count := slimes.size()
	_resolve_round_statuses()
	assert(slimes.size() == gluttony_count + 1, "暴食奖励：回合内吞噬至少3次应创造size5个体")
	assert(is_equal_approx(float(slimes[slimes.size() - 1]["size"]), 5.0), "暴食奖励：创造个体应为size5")

	var countdown := _start_status_case({"狂暴倒数": 1})
	var countdown_other := _create_slime(2.0, {})
	assert(_battle_max_rounds() == MAX_ROUNDS - 1, "狂暴倒数：战斗上限应减少1回合")
	var countdown_before := float(countdown["size"])
	var countdown_other_before := float(countdown_other["size"])
	_grow_slime(countdown, 2.0)
	_grow_slime(countdown_other, 2.0)
	assert(is_equal_approx(float(countdown["size"]), countdown_before + 3.0), "狂暴倒数：携带者增长效果应+50%")
	assert(is_equal_approx(float(countdown_other["size"]), countdown_other_before + 3.0), "狂暴倒数：全局增长效果应+50%")

	var slow_beast := _start_status_case({"迟缓巨兽": 1})
	current_round = 1
	_trigger_round_start_statuses()
	var slow_beast_before := float(slow_beast["size"])
	_create_slime(1.0, {})
	_grow_slime(slow_beast, 1.0)
	assert(is_equal_approx(float(slow_beast["size"]), slow_beast_before + 5.0), "迟缓巨兽：回合开始仅1个体时，本回合增长效果应+4")

	var clone_lab := _start_status_case({"克隆实验": 1})
	hand.clear()
	_add_card_to_hand("萌芽")
	_add_card_to_hand("分裂")
	var clone_count := slimes.size()
	_play_card(0)
	assert(slimes.size() == clone_count + 4, "克隆实验：每场战斗首张创造牌应额外结算一次")

	var purification := _start_status_case({"净化仪式": 1, "牺牲": 1})
	deck = ["甘露"]
	hand.clear()
	_remove_one_status(purification)
	assert(hand.size() == 1, "净化仪式：史莱姆失去状态时应抽1张牌")

	var discard_blast := _start_status_case({"弃牌爆破": 1})
	hand.clear()
	_add_card_to_hand("甘露")
	_add_card_to_hand("喂食")
	var discard_blast_before := float(discard_blast["size"])
	_discard_remaining_hand()
	assert(is_equal_approx(float(discard_blast["size"]), discard_blast_before + 4.0), "弃牌爆破：每弃1张牌随机个体size+2")

	var sacrifice_totem := _start_battle_with_starting_status("献祭图腾")
	assert(_status_level(sacrifice_totem, "牺牲") == 3, "献祭图腾：应注入牺牲3")
	assert(hand.size() == 3, "献祭图腾：首回合抽牌数应-2")


func _run_card_update_self_test() -> void:
	var expected_player_cards := GameData.player_deck()
	var pending_cards := GameData.pending_card_names()
	var starting_deck := GameData.starting_deck()
	assert(starting_deck.size() == 8, "core.md 初始卡组应为 8 张")
	assert(starting_deck.count("分裂") == 2, "初始卡组应包含分裂*2")
	assert(starting_deck.count("吞噬") == 2, "初始卡组应包含吞噬*2")
	assert(starting_deck.count("甘露") == 2, "初始卡组应包含甘露*2")
	assert(starting_deck.count("喂食") == 2, "初始卡组应包含喂食*2")
	assert(int(GameData.drop_rates_for_battle(1).get("普通", 0)) == 80, "第1-3关应使用 droprate.md 的普通80%")
	assert(int(GameData.drop_rates_for_battle(1).get("稀有", 0)) == 20, "第1-3关应使用 droprate.md 的稀有20%")
	assert(int(GameData.drop_rates_for_battle(4).get("稀有", 0)) == 40, "第4关应使用4-6掉落率")
	assert(GameData.DEFAULT_TARGET_SIZE == 25.0, "默认目标应与 map.md 第一关目标对齐")
	var start_slime_rows := GameData.start_slime_status_rows()
	var start_slime_status_names: Array = []
	for row in start_slime_rows:
		start_slime_status_names.append(str(row[0]))
	assert(start_slime_status_names.has("援军"), "start_slime.md 状态设计应进入初始史莱姆状态池")
	assert(not start_slime_status_names.has("应激反应"), "start_slime.md 非实现状态不应进入初始史莱姆状态池")
	assert(expected_player_cards.size() == GameData.player_card_rows().size(), "card.csv 已实现牌都需要有行为映射")
	for card_name in expected_player_cards:
		assert(card_defs.has(card_name), "玩家牌库缺少 card.csv 已实现牌: %s" % card_name)
	for card_name in pending_cards:
		assert(not expected_player_cards.has(card_name), "玩家牌库不应包含待定/非实现牌: %s" % card_name)
	assert(not card_defs.has("弱小"), "card.csv 已移除的旧牌不应出现在牌库定义中")
	assert(not expected_player_cards.has("压强") and not card_defs.has("压强"), "card.csv 已移除的压强不应出现在玩家牌库")
	assert(pending_cards.has("精神分裂症") and not card_defs.has("精神分裂症"), "精神分裂症应按 card.csv 移入待定/非实现")
	assert(card_defs.has("基因链反应"), "card.csv 新增的基因链反应应进入玩家牌库")
	assert(card_defs.has("孢子爆发"), "card.csv 新增的孢子爆发应进入玩家牌库")
	assert(str(card_defs["孤军"].get("rarity", "")) == "普通", "孤军稀有度应来自 card.csv")
	assert(str(card_defs["燃烧"].get("rarity", "")) == "普通", "燃烧稀有度应来自 card.csv")
	assert(str(card_defs["遗嘱"].get("rarity", "")) == "稀有", "遗嘱稀有度应来自 card.csv")
	assert(card_defs["甘露"].get("tags", []).has("增长"), "card.csv tag 应进入卡牌定义")
	assert(card_defs["空瓶"].get("tags", []).has("运转"), "多标签卡牌应可用于组合事件过滤")
	assert(str(card_defs["新生萌芽"].get("target_mode", "")) == "none", "新生萌芽应按 card.csv 创造新个体")
	assert(str(card_defs["适者生存"].get("target_mode", "")) == "single", "适者生存应按 card.csv 只指定成长目标")
	assert(str(card_defs["同化大法"].get("target_mode", "")) == "none", "同化大法应按 card.csv 创造同化个体")
	assert(bool(card_defs["砸砸"].get("exhaust", false)), "砸砸应由 card.csv 描述识别为消耗牌")
	if card_defs.has("胃胀气"):
		assert(not bool(card_defs["胃胀气"].get("exhaust", false)), "胃胀气当前 card.csv 未标记为消耗牌")
	else:
		assert(not expected_player_cards.has("胃胀气"), "待定的胃胀气不应进入玩家牌库")
	for row in GameData.hazard_card_rows():
		assert(card_defs.has(str(row[0])), "负面牌缺少定义: %s" % str(row[0]))
	assert(GameData.battle_count() == 18, "map.md 应提供 18 场战斗")
	var first_battle := GameData.battle_at(0)
	var final_battle := GameData.battle_at(GameData.battle_count() - 1)
	assert(float(first_battle.get("target", 0.0)) == 25.0, "第1关目标应为25")
	assert(first_battle.get("hazards", []).size() == MAX_ROUNDS, "第1关应配置5回合负面卡")
	for battle_index in range(GameData.battle_count()):
		var battle := GameData.battle_at(battle_index)
		assert(battle.get("hazards", []).size() == MAX_ROUNDS, "第%d关应配置5回合负面卡" % [battle_index + 1])
	assert(float(final_battle.get("target", 0.0)) == 300.0, "最终关目标应为300")
	assert(final_battle.get("hazards", []).size() == MAX_ROUNDS, "最终关应配置5回合负面卡")
	assert(final_battle.get("hazards", []) == ["过敏", "融合", "虚无", "虚无", "冬眠"], "最终关负面卡应与 map.md 对齐")

	start_new_game()
	assert(run_deck.size() == starting_deck.size(), "新游戏应使用 core.md 初始卡组")
	assert(deck.size() + hand.size() == starting_deck.size(), "第一回合应从初始卡组抽5张，而不是从全牌池抽牌")
	var opening_hand_names: Array = []
	for card in hand:
		var hand_card_name := str(card["name"])
		opening_hand_names.append(hand_card_name)
		assert(starting_deck.has(hand_card_name), "第一回合手牌只能来自初始卡组: %s" % hand_card_name)
	for opening_card in OPENING_HAND:
		assert(opening_hand_names.has(opening_card), "第一回合手牌应保底包含: %s" % opening_card)
	assert(negative_card_label != null and negative_card_label.text.contains("本回合负面卡"), "负面卡效果应显示在实验瓶区")
	assert(draw_pile_button != null and draw_pile_button.text.contains("抽牌堆"), "底部应展示抽牌堆按钮")
	assert(discard_pile_button != null and discard_pile_button.text.contains("弃牌堆"), "底部应展示弃牌堆按钮")
	_open_deck_overlay()
	assert(deck_overlay.visible, "点击卡组按钮后应显示卡组覆盖层")
	assert(deck_overlay_cards.get_child_count() == _ordered_counted_card_names(_card_counts_for_names(run_deck)).size(), "卡组覆盖层应展示当前卡组全部牌名")
	_close_deck_overlay()
	assert(not deck_overlay.visible, "卡组覆盖层应能关闭")
	_open_draw_pile_overlay()
	assert(deck_overlay.visible and deck_overlay_title.text == "抽牌堆", "点击抽牌堆应显示抽牌堆覆盖层")
	assert(deck_overlay_cards.get_child_count() == _ordered_counted_card_names(_card_counts_for_names(deck)).size(), "抽牌堆覆盖层应展示当前抽牌堆牌名")
	_close_deck_overlay()
	discard = ["甘露", "甘露", "喂食"]
	_open_discard_pile_overlay()
	assert(deck_overlay.visible and deck_overlay_title.text == "弃牌堆", "点击弃牌堆应显示弃牌堆覆盖层")
	assert(deck_overlay_cards.get_child_count() == 2, "弃牌堆覆盖层应按名称汇总展示弃牌")
	_close_deck_overlay()
	discard.clear()
	target_size = 1.0
	_check_end_condition()
	_refresh_all()
	assert(gold == GOLD_PER_BATTLE, "战斗胜利后应获得金币")
	assert(awaiting_reward and reward_stage == REWARD_STAGE_TYPE and reward_choices.size() == 3, "战斗胜利后应生成非战斗事件三选一")
	assert(noncombat_events_remaining == NONCOMBAT_EVENTS_AFTER_BATTLE, "战斗后应连续处理2次非战斗事件")
	assert(reward_context_event_group == REWARD_EVENT_GROUP_FIRST, "第一次非战斗事件应来自第一组")
	assert(_reward_choices_match_any_pattern(reward_choices, REWARD_FIRST_EVENT_PATTERNS), "第一次非战斗事件应符合第一组组合")
	assert(reward_overlay.visible, "战斗胜利后应显示奖励覆盖层")
	assert(reward_overlay_choices.get_child_count() == 3, "奖励覆盖层应给出3个组合事件")
	var first_pack_index := _find_reward_choice_kind(REWARD_STAGE_GAIN)
	assert(first_pack_index >= 0, "第一组应包含卡牌包")
	var first_pack_tag := str(reward_choices[first_pack_index].get("tag", ""))
	assert(_choose_reward(first_pack_index), "应能选择组合卡牌包")
	assert(reward_stage == REWARD_STAGE_GAIN and reward_choices.size() == 3, "卡牌包应继续生成三张候选牌")
	assert(reward_overlay_skip_button.visible and reward_overlay_skip_button.text == "返回事件选择", "卡牌包应能返回事件三选一")
	assert(reward_overlay_skip_reward_button.visible and reward_overlay_skip_reward_button.text == "跳过卡牌包", "卡牌包应显示跳过按钮")
	if first_pack_tag != "":
		for choice in reward_choices:
			assert(_card_has_tag(str(choice.get("card_name", "")), first_pack_tag), "卡牌包候选应符合事件 tag")
	var pack_old_deck_size := run_deck.size()
	var pack_old_battle := current_battle_index
	assert(_choose_reward(0), "应能选择一张卡牌包奖励")
	assert(run_deck.size() == pack_old_deck_size + 1, "卡牌包应加入长期卡组")
	assert(current_battle_index == pack_old_battle, "第一次非战斗事件后不应立刻进入下一关")
	assert(awaiting_reward and reward_stage == REWARD_STAGE_TYPE and noncombat_events_remaining == 1, "第一次事件后应继续第二次非战斗事件")
	assert(reward_context_event_group == REWARD_EVENT_GROUP_SECOND, "第二次非战斗事件应来自第二组")
	assert(_reward_choices_match_any_pattern(reward_choices, REWARD_SECOND_EVENT_PATTERNS), "第二次非战斗事件应符合第二组组合")
	reward_choices = [_make_reward_event_choice(REWARD_KIND_RANDOM_EVENT, [])]
	_refresh_all()
	var random_event_battle := current_battle_index
	var random_event_remaining := noncombat_events_remaining
	assert(_choose_reward(0), "随机事件首次点击应揭示结果")
	assert(awaiting_reward and reward_stage == REWARD_STAGE_RANDOM_EVENT, "随机事件首次点击后应等待玩家确认")
	assert(reward_choices.size() == 1 and str(reward_choices[0].get("kind", "")) != REWARD_KIND_RANDOM_EVENT, "随机事件应显示随机到的具体事件")
	assert(current_battle_index == random_event_battle and noncombat_events_remaining == random_event_remaining, "随机事件揭示结果时不应推进时间线")
	assert(reward_overlay_choices.get_child_count() == 1, "随机事件揭示后覆盖层应只显示随机到的事件")
	assert(_complete_selected_reward_for_self_test(0), "确认随机事件后应能解析并完成")
	assert(current_battle_index == pack_old_battle + 1, "完成第二组事件后应进入下一关")
	assert(not awaiting_reward and current_round == 1, "非战斗事件结束后应开启下一场战斗")
	assert(not reward_overlay.visible, "非战斗事件结束后应关闭覆盖层")

	target_size = 1.0
	_check_end_condition()
	_refresh_all()
	assert(reward_overlay.visible, "再次胜利后应重新显示奖励覆盖层")
	reward_choices = [_make_reward_event_choice(REWARD_STAGE_SHOP, [])]
	_refresh_all()
	var shop_event_index := -1
	for index in range(reward_choices.size()):
		if str(reward_choices[index].get("kind", "")) == REWARD_STAGE_SHOP:
			shop_event_index = index
			break
	assert(shop_event_index >= 0, "第2关组合应包含商店事件")
	var shop_event_tag := str(reward_choices[shop_event_index].get("tag", ""))
	assert(_choose_reward(shop_event_index), "应能选择组合商店")
	assert(reward_stage == REWARD_STAGE_SHOP and reward_choices.size() == SHOP_CARD_SLOTS + 3, "商店应展示5个卡牌栏位和3个服务项")
	if shop_event_tag != "":
		for index in range(SHOP_CARD_SLOTS):
			assert(_card_has_tag(str(reward_choices[index].get("card_name", "")), shop_event_tag), "商店货架应符合事件 tag")
	var shop_deck_size := run_deck.size()
	var shop_card_price := int(reward_choices[0].get("price", 0))
	if gold < shop_card_price:
		gold = shop_card_price
	var shop_gold := gold
	assert(_choose_reward(0), "应能在商店购买一张卡")
	assert(run_deck.size() == shop_deck_size + 1, "商店购买卡牌应加入长期卡组")
	assert(gold == shop_gold - shop_card_price, "商店购买卡牌应扣除金币")
	if gold < _shop_remove_price():
		gold = _shop_remove_price()
	assert(_choose_reward(SHOP_CARD_SLOTS), "应能进入商店删卡")
	assert(reward_stage == REWARD_STAGE_SHOP_REMOVE and not reward_choices.is_empty(), "商店删卡应展示当前卡组")
	var paid_remove_deck_size := run_deck.size()
	var paid_remove_gold := gold
	var paid_remove_price := int(reward_choices[0].get("price", 0))
	assert(_choose_reward(0), "应能在商店付费删除一张卡")
	assert(run_deck.size() == paid_remove_deck_size - 1, "商店删卡应移除长期卡组中的1张牌")
	assert(gold == paid_remove_gold - paid_remove_price, "商店删卡应扣除金币")
	var shop_battle := current_battle_index
	assert(_choose_reward(reward_choices.size() - 1), "应能离开商店")
	assert(current_battle_index == shop_battle and awaiting_reward and noncombat_events_remaining == 1, "离开第一间商店后应继续第二次事件")
	reward_choices = [_make_reward_event_choice(REWARD_KIND_GOLD, [])]
	_refresh_all()
	var gold_event_index := -1
	for index in range(reward_choices.size()):
		if str(reward_choices[index].get("kind", "")) == REWARD_KIND_GOLD:
			gold_event_index = index
			break
	assert(gold_event_index >= 0, "第2关组合应包含金币事件")
	var before_event_gold := gold
	assert(_choose_reward(gold_event_index), "应能选择金币事件")
	assert(gold == before_event_gold + GOLD_PER_EVENT, "金币事件应发放额外金币")
	assert(current_battle_index == shop_battle + 1, "第二次事件后应进入下一关")

	target_size = 1.0
	_check_end_condition()
	_refresh_all()
	reward_choices = [_make_reward_event_choice(REWARD_STAGE_UPGRADE, [])]
	_refresh_all()
	var upgrade_event_index := -1
	for index in range(reward_choices.size()):
		if str(reward_choices[index].get("kind", "")) == REWARD_STAGE_UPGRADE:
			upgrade_event_index = index
			break
	assert(upgrade_event_index >= 0, "第3关组合应包含升级包")
	var upgrade_event_tag := str(reward_choices[upgrade_event_index].get("tag", ""))
	assert(_choose_reward(upgrade_event_index), "应能选择升级包")
	assert(reward_stage == REWARD_STAGE_UPGRADE and not reward_choices.is_empty(), "升级包应给出候选")
	assert(reward_overlay_skip_button.visible and reward_overlay_skip_button.text == "返回事件选择", "升级包应能返回事件三选一")
	assert(reward_overlay_skip_reward_button.visible and reward_overlay_skip_reward_button.text == "跳过升级包", "升级包应显示跳过按钮")
	if upgrade_event_tag != "":
		for choice in reward_choices:
			assert(_card_has_tag(str(choice.get("card_name", "")), upgrade_event_tag), "升级候选应符合事件 tag")
	var upgrade_deck_size := run_deck.size()
	var upgrade_battle := current_battle_index
	var upgrade_choice: Dictionary = reward_choices[0]
	var upgrade_number := int(upgrade_choice["numbers"][0]["index"])
	assert(_choose_reward(0, upgrade_number, 1), "应能升级一张候选卡")
	assert(run_deck.size() == upgrade_deck_size, "升级卡牌不应改变卡组张数")
	assert(card_defs.has(str(run_deck[upgrade_choice["deck_index"]])), "升级后的变体牌应有卡牌定义")
	assert(current_battle_index == upgrade_battle and awaiting_reward and noncombat_events_remaining == 1, "第一次升级事件后应继续第二次事件")
	reward_choices = [_make_reward_event_choice(REWARD_STAGE_SLIME_UPGRADE, [])]
	_refresh_all()
	var slime_upgrade_event_index := -1
	for index in range(reward_choices.size()):
		if str(reward_choices[index].get("kind", "")) == REWARD_STAGE_SLIME_UPGRADE:
			slime_upgrade_event_index = index
			break
	assert(slime_upgrade_event_index >= 0, "第3关组合应包含初始史莱姆升级")
	assert(_choose_reward(slime_upgrade_event_index), "应能选择初始史莱姆升级事件")
	assert(reward_stage == REWARD_STAGE_SLIME_UPGRADE and reward_choices.size() == 3, "初始史莱姆升级应给出三项候选")
	var start_status_names: Array = []
	for row in GameData.start_slime_status_rows():
		start_status_names.append(str(row[0]))
	var slime_status_choice_index := -1
	for index in range(reward_choices.size()):
		var choice: Dictionary = reward_choices[index]
		if str(choice.get("upgrade_kind", "")) != "status":
			continue
		var offered_status := str(choice.get("status", ""))
		assert(start_status_names.has(offered_status), "初始史莱姆状态候选应来自 start_slime.md: %s" % offered_status)
		if slime_status_choice_index < 0:
			slime_status_choice_index = index
	assert(slime_status_choice_index >= 0, "初始史莱姆升级应提供 start_slime.md 状态候选")
	var chosen_start_status := str(reward_choices[slime_status_choice_index].get("status", ""))
	assert(_choose_reward(slime_status_choice_index), "应能选择初始状态升级")
	assert(int(starting_slime_statuses.get(chosen_start_status, 0)) == 1, "初始状态升级应持久记录所选状态")
	assert(current_battle_index == upgrade_battle + 1, "第二次事件后应进入下一关")
	assert(_status_level(slimes[0], chosen_start_status) == 1, "新战斗初始史莱姆应携带所选 start_slime.md 状态")

	target_size = 1.0
	_check_end_condition()
	_refresh_all()
	reward_choices = [{
		"kind": REWARD_STAGE_REMOVE,
		"name": "删牌",
		"description": "测试删牌事件",
	}]
	_refresh_all()
	assert(_choose_reward(0), "应能选择删牌事件")
	assert(reward_stage == REWARD_STAGE_REMOVE and not reward_choices.is_empty(), "删牌应展示当前卡组")
	var remove_deck_size := run_deck.size()
	var remove_battle := current_battle_index
	assert(_choose_reward(0), "应能删除一张卡")
	assert(run_deck.size() == remove_deck_size - 1, "删牌应移除长期卡组中的1张牌")
	assert(current_battle_index == remove_battle and awaiting_reward and noncombat_events_remaining == 1, "删牌后应继续剩余事件")
	assert(_skip_reward(), "应能跳过剩余事件")
	assert(current_battle_index == remove_battle + 1, "跳过剩余事件后应进入下一关")
	assert(not awaiting_reward and current_round == 1, "删牌事件结束后应开启下一场战斗")
	assert(not reward_overlay.visible, "删牌事件结束后应关闭覆盖层")

	start_new_game()
	var feeding_target: Dictionary = _resolve_selected_target()
	var feeding_before := float(feeding_target["size"])
	_execute_card(card_defs["喂食"])
	assert(is_equal_approx(float(feeding_target["size"]), feeding_before + 4.0), "喂食应使目标增长4")
	var knead_before := float(feeding_target["size"])
	_execute_card(card_defs["揉捏"])
	assert(is_equal_approx(float(feeding_target["size"]), knead_before + 7.0), "揉捏对无状态目标应先增长3再增长4")
	_add_status(feeding_target, "寄生", 1)
	var knead_status_before := float(feeding_target["size"])
	_execute_card(card_defs["揉捏"])
	assert(is_equal_approx(float(feeding_target["size"]), knead_status_before + 3.0), "揉捏对有状态目标应只增长3")
	var molt_before := float(feeding_target["size"])
	var molt_growth := _card_number_from_indices(card_defs["蜕皮"], [1], 5.0)
	_execute_card(card_defs["蜕皮"])
	assert(is_equal_approx(float(feeding_target["size"]), molt_before + molt_growth), "蜕皮应移除1层状态并按卡面增长")
	assert(_status_layer_count(feeding_target["statuses"]) == 0, "蜕皮应移除目标的1层状态")
	_create_slime(2.0, {})
	var crown_before := float(feeding_target["size"])
	_execute_card(card_defs["王冠"])
	assert(is_equal_approx(float(feeding_target["size"]), crown_before + 2.0), "王冠应按当前个体数增长")

	start_new_game()
	var solo: Dictionary = _resolve_selected_target()
	var solo_size := float(solo["size"])
	_execute_card(card_defs["孤军"])
	assert(is_equal_approx(float(solo["size"]), solo_size * 1.5), "孤军应在单个体时 ×1.5")
	_execute_card(card_defs["萌芽"])
	_create_slime(0.5, {})
	var before_harvest := _total_size()
	_execute_card(card_defs["收割"])
	assert(_total_size() > before_harvest, "收割应把 size<=1 个体转化为增长")
	for slime in slimes:
		assert(float(slime["size"]) > 1.0, "收割后不应留下 size<=1 个体")

	start_new_game()
	var largest := _resolve_selected_target()
	var largest_id := int(largest["id"])
	var smaller := _create_slime(3.0, {})
	_execute_card(card_defs["压榨培养"])
	assert(_find_slime(largest_id).is_empty(), "压榨培养应消灭最大史莱姆")
	assert(is_equal_approx(float(smaller["size"]), 5.0), "压榨培养应使其余史莱姆增长2")

	start_new_game()
	var status_target: Dictionary = _resolve_selected_target()
	_add_status(status_target, "牺牲", 2)
	_add_status(status_target, "寄生", 1)
	var overload_before := float(status_target["size"])
	var overload_multiplier := _card_number_from_indices(card_defs["超载"], [1, 0], 2.0)
	_execute_card(card_defs["超载"])
	assert(is_equal_approx(float(status_target["size"]), overload_before + 3.0 * overload_multiplier), "超载应按状态层数和卡面倍率增长")

	start_new_game()
	deck = ["甘露", "分裂"]
	discard.clear()
	hand.clear()
	var shear_target: Dictionary = _resolve_selected_target()
	var shear_before := float(shear_target["size"])
	_execute_card(card_defs["削肉"])
	assert(is_equal_approx(float(shear_target["size"]), shear_before - 6.0), "削肉应使目标size-6")
	assert(hand.size() == 2, "削肉应抽2张牌")

	start_new_game()
	var terminal_target: Dictionary = _resolve_selected_target()
	var will_a := _create_slime(1.0, {})
	var will_b := _create_slime(0.5, {})
	_execute_card(card_defs["遗嘱"])
	assert(_status_level(will_a, "牺牲") == 1 and _status_level(will_b, "牺牲") == 1, "遗嘱应给所有size1个体牺牲1")
	var terminal_before := float(terminal_target["size"])
	var terminal_multiplier := _card_number(card_defs["临终膨胀"], 0, 1.0)
	_execute_card(card_defs["临终膨胀"])
	assert(is_equal_approx(float(terminal_target["size"]), terminal_before + 2.0 * terminal_multiplier), "临终膨胀应按全场牺牲层数和卡面倍率增长")

	start_new_game()
	hand.clear()
	_add_card_to_hand("甘露")
	_add_card_to_hand("喂食")
	var sacrifice_target: Dictionary = _resolve_selected_target()
	_execute_card(card_defs["诀别礼"])
	assert(hand.is_empty(), "诀别礼应弃置剩余手牌")
	assert(_status_level(sacrifice_target, "牺牲") == 2, "诀别礼应按弃牌数注入牺牲")
	var survivor := _create_slime(5.0, {})
	selected_slime_id = int(sacrifice_target["id"])
	_execute_card(card_defs["引爆"])
	assert(not _find_slime(int(sacrifice_target["id"])).is_empty(), "引爆不应消灭目标")
	assert(slimes_died_this_round == 0, "引爆不应计入本回合死亡")
	assert(is_equal_approx(float(survivor["size"]), 7.0), "引爆应让牺牲效果触发一次")
	_destroy_slime(sacrifice_target)
	assert(_find_slime(int(sacrifice_target["id"])).is_empty(), "牺牲目标应能被正常消灭")
	var before_judgement := float(survivor["size"])
	_execute_card(card_defs["死亡审判"])
	assert(is_equal_approx(float(survivor["size"]), before_judgement - 1.0), "死亡审判应惩罚本回合死亡后的存活个体")

	start_new_game()
	var blast_target: Dictionary = _resolve_selected_target()
	_add_status(blast_target, "光合作用", 2)
	var blast_before := float(blast_target["size"])
	_execute_card(card_defs["引爆"])
	assert(is_equal_approx(float(blast_target["size"]), blast_before + 2.0), "引爆应按新光合作用效果增长一次")

	start_new_game()
	hand.clear()
	_add_card_to_hand("甘露")
	_add_card_to_hand("喂食")
	_add_card_to_hand("萌芽")
	var counted_farewell_target: Dictionary = _resolve_selected_target()
	pending_discard_count = 1
	_execute_card(card_defs["诀别礼"])
	assert(hand.size() == 2, "诀别礼指定 x 时只应弃置 x 张")
	assert(_status_level(counted_farewell_target, "牺牲") == 1, "诀别礼指定 x 时应注入牺牲x")
	_clear_pending_choices()

	start_new_game()
	var revenge_target: Dictionary = _resolve_selected_target()
	var revenge_target_id := int(revenge_target["id"])
	var revenge_survivor := _create_slime(4.0, {})
	selected_slime_id = revenge_target_id
	deck = ["甘露"]
	discard.clear()
	_execute_card(card_defs["复仇"])
	assert(_find_slime(revenge_target_id).is_empty(), "复仇应消灭所选目标")
	assert(float(revenge_survivor["size"]) > 4.0, "复仇应从抽牌堆打出一张牌")

	start_new_game()
	var pair_a: Dictionary = _resolve_selected_target()
	var pair_b := _create_slime(2.0, {})
	var pair_c := _create_slime(6.0, {})
	var pair_a_before := float(pair_a["size"])
	var pair_b_before := float(pair_b["size"])
	_execute_card(card_defs["置换反应"])
	assert(is_equal_approx(float(pair_a["size"]), pair_a_before), "置换反应缺少 B 目标时不应结算 A")
	assert(is_equal_approx(float(pair_b["size"]), pair_b_before), "置换反应缺少 B 目标时不应结算 B")
	pending_secondary_slime_id = int(pair_b["id"])
	var exchange_growth := _card_number_from_indices(card_defs["置换反应"], [3, 1], 5.0)
	_execute_card(card_defs["置换反应"])
	assert(is_equal_approx(float(pair_b["size"]), pair_b_before + exchange_growth), "置换反应应支持指定 B 目标按卡面增长")
	assert(is_equal_approx(float(pair_c["size"]), 6.0), "置换反应指定 B 时不应自动增长最大其他个体")
	_clear_pending_choices()

	start_new_game()
	var infect_target: Dictionary = _resolve_selected_target()
	var infect_other := _create_slime(2.0, {})
	_add_status(infect_target, "寄生", 2)
	_add_status(infect_target, "牺牲", 1)
	pending_status_choice = "牺牲"
	_execute_card(card_defs["感染"])
	assert(_status_level(infect_other, "牺牲") == 1, "感染应支持指定复制状态")
	assert(_status_level(infect_other, "寄生") == 0, "感染指定状态时不应复制其他状态")
	_clear_pending_choices()

	start_new_game()
	_create_slime(2.0, {})
	_execute_card(card_defs["大浪淘沙"])
	for slime in slimes:
		assert(float(slime["size"]) > 2.0, "大浪淘沙应消灭 size<=2 的个体")

	start_new_game()
	var gas_target: Dictionary = _resolve_selected_target()
	_add_status(gas_target, "光合作用", 2)
	_add_status(gas_target, "牺牲", 1)
	if card_defs.has("胃胀气"):
		_execute_card(card_defs["胃胀气"])
		assert(slimes.size() == 3, "胃胀气应按目标状态总层数分裂")
	else:
		assert(not expected_player_cards.has("胃胀气"), "待定的胃胀气不应执行已实现自测")

	start_new_game()
	var clone_target: Dictionary = _resolve_selected_target()
	_add_status(clone_target, "光合作用", 2)
	_add_status(clone_target, "基因克隆", 1)
	_split_slime(clone_target, 2)
	for slime in slimes:
		assert(_status_level(slime, "光合作用") == 2, "基因克隆分裂时应完整复制光合作用层数")
		assert(_status_level(slime, "基因克隆") == 1, "基因克隆分裂时应复制自身")

	start_new_game()
	var fat_eater: Dictionary = _resolve_selected_target()
	var fat_victim := _create_slime(2.0, {"肥胖": 2})
	pending_secondary_slime_id = int(fat_victim["id"])
	_execute_card(card_defs["吞噬"])
	var spawned_fat_body := false
	for slime in slimes:
		if int(slime["id"]) != int(fat_eater["id"]) and is_equal_approx(float(slime["size"]), 2.0):
			spawned_fat_body = true
	assert(_status_level(fat_eater, "肥胖") == 2, "吞噬应获得受害者肥胖状态")
	assert(spawned_fat_body, "肥胖个体被吞噬时应创造 size x 个体")
	_clear_pending_choices()

	start_new_game()
	var stomach_eater: Dictionary = _resolve_selected_target()
	_add_status(stomach_eater, "胃袋", 1)
	var stomach_victim := _create_slime(1.0, {})
	pending_secondary_slime_id = int(stomach_victim["id"])
	_execute_card(card_defs["吞噬"])
	assert(_status_level(stomach_eater, "肥胖") == 1, "胃袋个体吞噬时应获得肥胖1")
	_clear_pending_choices()

	start_new_game()
	var assimilation_subject: Dictionary = _resolve_selected_target()
	_add_status(assimilation_subject, "同化", 1)
	var assimilation_before := float(assimilation_subject["size"])
	_create_slime(1.0, {})
	assert(is_equal_approx(float(assimilation_subject["size"]), assimilation_before + 1.0), "同化应在创建个体时通过 hook 增长")

	start_new_game()
	var swiftness_subject: Dictionary = _resolve_selected_target()
	_add_status(swiftness_subject, "迅捷", 2)
	var swiftness_before := float(swiftness_subject["size"])
	deck = ["甘露"]
	hand.clear()
	assert(_draw_card_to_hand(), "迅捷自测需要能普通抽 1 张牌")
	assert(is_equal_approx(float(swiftness_subject["size"]), swiftness_before), "迅捷不应响应非出牌效果抽牌")
	deck = ["甘露", "喂食"]
	hand.clear()
	_add_card_to_hand("空瓶")
	_play_card(0)
	assert(is_equal_approx(float(swiftness_subject["size"]), swiftness_before + 4.0), "迅捷应响应出牌效果抽牌，并按每张牌增长")

	start_new_game()
	var growth_target: Dictionary = _resolve_selected_target()
	_add_status(growth_target, "成长", 1)
	_add_status(growth_target, "光合作用", 1)
	var growth_size_before := float(growth_target["size"])
	_grow_slime(growth_target, 1.0)
	assert(is_equal_approx(float(growth_target["size"]), growth_size_before + 2.0), "光合作用应在增长时额外增长层数")
	assert(_status_level(growth_target, "光合作用") == 2, "成长应在增长后随机强化一个可叠加状态")

	start_new_game()
	hand.clear()
	_add_card_to_hand("甘露")
	_add_card_to_hand("喂食")
	var leaf_target: Dictionary = _resolve_selected_target()
	var leaf_layers := _card_count_from_indices(card_defs["绿叶"], [1], 2)
	_execute_card(card_defs["绿叶"])
	assert(hand.is_empty(), "绿叶应弃置2张剩余手牌")
	assert(_status_level(leaf_target, "光合作用") == leaf_layers, "绿叶应按卡面注入光合作用")

	start_new_game()
	var plunder_target: Dictionary = _resolve_selected_target()
	_add_status(plunder_target, "牺牲", 2)
	_add_status(plunder_target, "寄生", 1)
	if card_defs.has("掠夺"):
		_execute_card(card_defs["掠夺"])
		assert(_status_level(plunder_target, "光合作用") == 3, "掠夺应把所有状态层转成等量光合作用")
		assert(_status_layer_count(plunder_target["statuses"]) == 3, "掠夺后目标应只保留转换后的光合作用层")
	else:
		assert(not expected_player_cards.has("掠夺"), "待定的掠夺不应执行已实现自测")

	start_new_game()
	var rob_eater: Dictionary = _resolve_selected_target()
	var rob_victim := _create_slime(2.0, {"光合作用": 2, "牺牲": 1})
	pending_secondary_slime_id = int(rob_victim["id"])
	_execute_card(card_defs["抢掠"])
	assert(_find_slime(int(rob_victim["id"])).is_empty(), "抢掠应吞噬 B 目标")
	assert(_status_level(rob_eater, "光合作用") == 3, "抢掠应在吞噬转移后额外复制被吞噬状态1层")
	assert(_status_level(rob_eater, "牺牲") == 2, "抢掠应对被吞噬目标的每种状态各额外复制1层")
	assert(_status_level(rob_eater, "吞噬") == 0, "抢掠不应再注入吞噬状态")
	_clear_pending_choices()

	start_new_game()
	var new_status_target: Dictionary = _resolve_selected_target()
	var fitness_victim := _create_slime(2.0, {})
	_execute_card(card_defs["适者生存"])
	_execute_card(card_defs["胃袋成长"])
	_execute_card(card_defs["基因编程"])
	assert(not _find_slime(int(fitness_victim["id"])).is_empty(), "适者生存不应消灭额外目标")
	assert(_status_level(new_status_target, "成长") == 1, "适者生存应为 A 注入成长")
	assert(_status_level(new_status_target, "胃袋") == 1, "胃袋成长应注入胃袋")
	assert(_status_level(new_status_target, "基因克隆") == 1, "基因编程应注入基因克隆")
	_clear_pending_choices()

	start_new_game()
	var assimilation_count_before := slimes.size()
	_execute_card(card_defs["同化大法"])
	var assimilation_created: Dictionary = slimes[slimes.size() - 1]
	assert(slimes.size() == assimilation_count_before + 1, "同化大法应创造一个新个体")
	assert(is_equal_approx(float(assimilation_created["size"]), 3.0), "同化大法应创造 size3 个体")
	assert(_status_level(assimilation_created, "同化") == 1, "同化大法应创造携带同化1的个体")

	start_new_game()
	var diet_eater: Dictionary = _resolve_selected_target()
	_create_slime(1.0, {})
	_create_slime(2.0, {})
	deck = ["吞噬", "喂食", "融合", "凝聚"]
	discard.clear()
	_execute_card(card_defs["减肥"])
	assert(not deck.has("吞噬"), "减肥应移除抽牌堆中的所有吞噬")
	assert(not deck.has("融合") and not deck.has("凝聚"), "减肥应移除抽牌堆中所有带吞噬tag的卡")
	assert(discard.count("吞噬") == 1, "减肥打出的非消耗吞噬应进入弃牌堆")
	assert(not discard.has("融合") and not discard.has("凝聚"), "减肥打出的消耗吞噬tag牌不应进入弃牌堆")
	assert(slimes.size() == 1, "减肥应让目标连续吞噬两个可吞噬个体")

	start_new_game()
	var recombine_target: Dictionary = _resolve_selected_target()
	var recombine_id := int(recombine_target["id"])
	_add_status(recombine_target, "光合作用", 2)
	_execute_card(card_defs["基因重组"])
	assert(_find_slime(recombine_id).is_empty(), "基因重组应消灭目标")
	assert(slimes.size() == 2, "基因重组应创造两个 size1 个体")
	for slime in slimes:
		assert(is_equal_approx(float(slime["size"]), 1.0), "基因重组子体应为 size1")
		assert(_status_level(slime, "光合作用") == 2, "基因重组子体应继承全部状态")

	start_new_game()
	var insight_target: Dictionary = _resolve_selected_target()
	deck = ["甘露", "喂食"]
	hand.clear()
	_execute_card(card_defs["开窍"])
	assert(_status_level(insight_target, "灵感") == 1, "开窍应注入灵感")
	_grow_slime(insight_target, 1.0)
	assert(hand.size() == 1, "灵感应在增长后抽1张牌")
	assert(int(insight_target.get("inspiration_cooldown", 0)) == 1, "灵感触发后应进入冷却")
	_grow_slime(insight_target, 1.0)
	assert(hand.size() == 1, "灵感冷却中不应重复抽牌")

	start_new_game()
	var legacy_source: Dictionary = _resolve_selected_target()
	var legacy_receiver := _create_slime(3.0, {})
	_execute_card(card_defs["传承"])
	_add_status(legacy_source, "光合作用", 2)
	assert(_status_level(legacy_source, "遗产") == 1, "传承应注入遗产")
	_destroy_slime(legacy_source)
	assert(_status_level(legacy_receiver, "遗产") == 1, "遗产应复制自身状态")
	assert(_status_level(legacy_receiver, "光合作用") == 2, "遗产应复制全部状态层数")

	start_new_game()
	_execute_card(card_defs["哀鸣"])
	var elegy_holder: Dictionary = slimes[slimes.size() - 1]
	assert(_status_level(elegy_holder, "挽歌") == 1, "哀鸣应创造挽歌个体")
	_add_status(elegy_holder, "挽歌", 1)
	assert(_status_level(elegy_holder, "挽歌") == 2, "挽歌应支持按 x 叠层")
	var elegy_before := float(elegy_holder["size"])
	_destroy_slime(_resolve_selected_target())
	assert(is_equal_approx(float(elegy_holder["size"]), elegy_before + 2.0), "挽歌应在其他单位死亡时按层数增长")

	start_new_game()
	var chain_target: Dictionary = _resolve_selected_target()
	_add_status(chain_target, "光合作用", 2)
	_add_status(chain_target, "牺牲", 1)
	var chain_count_before := slimes.size()
	_execute_card(card_defs["基因链反应"])
	assert(slimes.size() == chain_count_before + 3, "基因链反应应按全场状态层数创造 size1 个体")
	for index in range(chain_count_before, slimes.size()):
		assert(is_equal_approx(float(slimes[index]["size"]), 1.0), "基因链反应创造的个体应为 size1")

	start_new_game()
	var spore_target: Dictionary = _resolve_selected_target()
	var spore_receiver := _create_slime(3.0, {})
	_add_status(spore_target, "光合作用", 2)
	_add_status(spore_target, "牺牲", 1)
	selected_slime_id = int(spore_target["id"])
	_execute_card(card_defs["孢子爆发"])
	assert(_find_slime(int(spore_target["id"])).is_empty(), "孢子爆发应消灭目标")
	assert(_status_level(spore_receiver, "光合作用") == 4, "孢子爆发应把目标光合作用层数翻倍分配")
	assert(_status_level(spore_receiver, "牺牲") == 2, "孢子爆发应把目标牺牲层数翻倍分配")

	start_new_game()
	var dissect_target: Dictionary = _resolve_selected_target()
	_add_status(dissect_target, "光合作用", 2)
	_add_status(dissect_target, "牺牲", 1)
	deck = ["甘露", "喂食", "分裂"]
	hand.clear()
	_execute_card(card_defs["解刨"])
	assert(hand.size() == 2, "解刨应按状态种类数抽牌")

	start_new_game()
	var peel_source: Dictionary = _resolve_selected_target()
	var peel_receiver := _create_slime(2.0, {})
	_add_status(peel_source, "光合作用", 2)
	pending_secondary_slime_id = int(peel_receiver["id"])
	pending_status_choice = "光合作用"
	_execute_card(card_defs["基因剥离"])
	assert(_status_level(peel_source, "光合作用") == 0, "基因剥离应移除 A 的被转移状态")
	assert(_status_level(peel_receiver, "光合作用") == 2, "基因剥离应把该状态转移到 B")
	_clear_pending_choices()

	start_new_game()
	var catalyst_target: Dictionary = _resolve_selected_target()
	_execute_card(card_defs["分裂触媒"])
	assert(_status_level(catalyst_target, "肥胖") == 2, "分裂触媒应注入肥胖2")

	start_new_game()
	var condense_eater: Dictionary = _resolve_selected_target()
	var condense_victim := _create_slime(2.0, {})
	pending_secondary_slime_id = int(condense_victim["id"])
	_execute_card(card_defs["凝聚"])
	assert(_status_level(condense_eater, "肥胖") == 2, "凝聚应注入肥胖2")
	_clear_pending_choices()

	start_new_game()
	var split_target: Dictionary = _resolve_selected_target()
	var split_size := float(split_target["size"])
	_execute_card(card_defs["分裂"])
	assert(slimes.size() == 2, "分裂应把目标分成两个个体")
	for slime in slimes:
		assert(is_equal_approx(float(slime["size"]), split_size * 0.5), "分裂后的两个个体应二等分 size")

	start_new_game()
	var smash_target: Dictionary = _resolve_selected_target()
	var smash_size := float(smash_target["size"])
	_execute_card(card_defs["砸砸"])
	assert(slimes.size() == 4, "砸砸应把目标分裂为4等分")
	for slime in slimes:
		assert(is_equal_approx(float(slime["size"]), smash_size * 0.25), "砸砸后的个体应四等分 size")

	start_new_game()
	var water_target: Dictionary = _resolve_selected_target()
	var water_before := float(water_target["size"])
	_execute_card(card_defs["浇水"])
	assert(is_equal_approx(float(water_target["size"]), water_before + 6.0), "浇水应触发3次增长2")

	start_new_game()
	var merge_a: Dictionary = _resolve_selected_target()
	_create_slime(2.0, {})
	_create_slime(3.0, {})
	var merge_total := _total_size()
	_execute_card(card_defs["融合"])
	assert(slimes.size() == 1, "融合应把可吞噬个体合并为1个")
	assert(is_equal_approx(float(slimes[0]["size"]), merge_total), "融合后 size 总量应守恒")

	start_new_game()
	var escape_target: Dictionary = _resolve_selected_target()
	var escape_target_id := int(escape_target["id"])
	var escape_survivor := _create_slime(2.0, {})
	deck = ["甘露"]
	hand.clear()
	_execute_card(card_defs["紧急避险"])
	assert(_find_slime(escape_target_id).is_empty(), "紧急避险应消灭目标")
	assert(not _find_slime(int(escape_survivor["id"])).is_empty(), "紧急避险不应消灭其他个体")
	assert(hand.size() == 1, "紧急避险应抽1张牌")

	start_new_game()
	deck = ["甘露", "喂食"]
	hand.clear()
	_execute_card(card_defs["空瓶"])
	assert(hand.size() == 2, "空瓶在场上仅有1个体时应抽2张牌")

	start_new_game()
	var burn_a: Dictionary = _resolve_selected_target()
	var burn_b := _create_slime(2.0, {})
	hand.clear()
	_add_card_to_hand("甘露")
	_add_card_to_hand("喂食")
	_add_card_to_hand("分裂")
	var burn_a_before := float(burn_a["size"])
	var burn_b_before := float(burn_b["size"])
	_execute_card(card_defs["燃烧"])
	assert(hand.is_empty(), "燃烧应弃置所有剩余手牌")
	assert(is_equal_approx(float(burn_a["size"]), burn_a_before + 3.0), "燃烧应让每个体增长弃牌数")
	assert(is_equal_approx(float(burn_b["size"]), burn_b_before + 3.0), "燃烧应影响所有个体")

	start_new_game()
	var bait_count_before := slimes.size()
	_execute_card(card_defs["诱饵"])
	var bait_slime: Dictionary = slimes[slimes.size() - 1]
	assert(slimes.size() == bait_count_before + 1, "诱饵应创造1个个体")
	assert(is_equal_approx(float(bait_slime["size"]), 2.0), "诱饵创造的个体应为size2")
	assert(_status_level(bait_slime, "牺牲") == 2, "诱饵创造的个体应携带牺牲2")

	start_new_game()
	var transfer_target: Dictionary = _resolve_selected_target()
	_add_status(transfer_target, "光合作用", 2)
	_add_status(transfer_target, "胃袋", 1)
	_execute_card(card_defs["异常转移"])
	assert(_status_level(transfer_target, "牺牲") == 3, "异常转移应把全部状态层数转换为牺牲")
	assert(transfer_target["statuses"].size() == 1, "异常转移后目标应只保留牺牲状态")

	start_new_game()
	var farewell_victim: Dictionary = _resolve_selected_target()
	var farewell_victim_id := int(farewell_victim["id"])
	_add_status(farewell_victim, "牺牲", 1)
	_execute_card(card_defs["全军赴死"])
	assert(_find_slime(farewell_victim_id).is_empty(), "全军赴死应消灭带牺牲的个体")
	assert(slimes.size() == 1 and is_equal_approx(float(slimes[0]["size"]), 5.0), "全军赴死创造的size4个体应吃到牺牲增长")

	start_new_game()
	var whale_victim: Dictionary = _resolve_selected_target()
	var whale_victim_id := int(whale_victim["id"])
	var whale_a := _create_slime(2.0, {})
	var whale_b := _create_slime(3.0, {})
	_execute_card(card_defs["鲸落"])
	assert(_find_slime(whale_victim_id).is_empty(), "鲸落应消灭最大个体")
	assert(_status_level(whale_a, "牺牲") == 1 and _status_level(whale_b, "牺牲") == 1, "鲸落应给所有幸存个体牺牲1")

	start_new_game()
	var purify_a: Dictionary = _resolve_selected_target()
	var purify_b := _create_slime(2.0, {"牺牲": 1})
	_add_status(purify_a, "光合作用", 2)
	var purify_count_before := slimes.size()
	_execute_card(card_defs["净化"])
	assert(_status_layer_count(purify_a["statuses"]) == 0 and _status_layer_count(purify_b["statuses"]) == 0, "净化应清除所有既有状态")
	assert(slimes.size() == purify_count_before + 3, "净化应按清除层数创造size1个体")

	start_new_game()
	var nutrients_victim: Dictionary = _resolve_selected_target()
	var nutrients_victim_id := int(nutrients_victim["id"])
	var nutrients_receiver := _create_slime(2.0, {})
	_execute_card(card_defs["肥沃养分"])
	assert(_find_slime(nutrients_victim_id).is_empty(), "肥沃养分应消灭最大史莱姆")
	assert(_status_level(nutrients_receiver, "光合作用") == 1, "肥沃养分应给所有幸存个体光合作用1")

	start_new_game()
	var hungry_giant: Dictionary = _resolve_selected_target()
	var hungry_before := float(hungry_giant["size"])
	_execute_card(card_defs["空腹巨兽"])
	assert(is_equal_approx(float(hungry_giant["size"]), hungry_before + 10.0), "空腹巨兽应让目标增长10")
	assert(_status_level(hungry_giant, "饥饿") == 1, "空腹巨兽应注入饥饿1")

	start_new_game()
	var mirror_target: Dictionary = _resolve_selected_target()
	_add_status(mirror_target, "光合作用", 2)
	_execute_card(card_defs["镜像"])
	var mirror_copy: Dictionary = slimes[slimes.size() - 1]
	assert(slimes.size() == 2, "镜像应创造一个副本")
	assert(is_equal_approx(float(mirror_copy["size"]), float(mirror_target["size"])), "镜像副本应复制size")
	assert(_status_level(mirror_copy, "光合作用") == 2, "镜像副本应复制状态")

	start_new_game()
	deck = ["甘露"]
	hand.clear()
	_execute_card(card_defs["急速"])
	var haste_slime: Dictionary = slimes[slimes.size() - 1]
	assert(_status_level(haste_slime, "迅捷") == 2, "急速应创造迅捷2个体")
	assert(hand.size() == 1, "急速应抽1张牌")
	assert(is_equal_approx(float(haste_slime["size"]), 3.0), "急速创建的迅捷个体应响应随后抽牌增长2")

	start_new_game()
	var winter_target: Dictionary = _resolve_selected_target()
	_add_status(winter_target, "光合作用", 2)
	_add_status(winter_target, "灵感", 1)
	_add_status(winter_target, "迅捷", 2)
	_add_status(winter_target, "同化", 1)
	_add_status(winter_target, "牺牲", 2)
	deck = ["甘露", "喂食"]
	hand.clear()
	upcoming_negative = "冬眠"
	var winter_before := float(winter_target["size"])
	_grow_slime(winter_target, 1.0)
	assert(is_equal_approx(float(winter_target["size"]), winter_before + 1.0), "冬眠时光合作用和灵感不应响应增长")
	assert(hand.is_empty(), "冬眠时灵感不应抽牌")
	var winter_after_growth := float(winter_target["size"])
	hand.clear()
	_add_card_to_hand("空瓶")
	_play_card(0)
	assert(is_equal_approx(float(winter_target["size"]), winter_after_growth), "冬眠时迅捷不应响应抽牌")
	var winter_after_draw := float(winter_target["size"])
	var winter_survivor := _create_slime(1.0, {})
	assert(is_equal_approx(float(winter_target["size"]), winter_after_draw), "冬眠时同化不应响应创造")
	_destroy_slime(winter_target)
	assert(is_equal_approx(float(winter_survivor["size"]), 1.0), "冬眠时牺牲不应响应死亡")
	upcoming_negative = ""

	start_new_game()
	var parasite_target: Dictionary = _resolve_selected_target()
	parasite_target["size"] = 6.0
	_add_status(parasite_target, "寄生", 2)
	var parasite_before := float(parasite_target["size"])
	var parasite_count_before := slimes.size()
	_trigger_all_statuses_once(parasite_target)
	assert(is_equal_approx(float(parasite_target["size"]), parasite_before - 2.0), "引爆应能触发寄生一次")
	assert(slimes.size() == parasite_count_before + 1, "寄生触发应创造1个size1个体")
	var parasite_after := float(parasite_target["size"])
	var parasite_count_after := slimes.size()
	_trigger_all_statuses_once(parasite_target)
	_resolve_round_statuses()
	assert(is_equal_approx(float(parasite_target["size"]), parasite_after), "寄生冷却1同回合不应被引爆或回合末重复触发")
	assert(slimes.size() == parasite_count_after, "寄生冷却1同回合不应重复创造个体")
	_tick_status_cooldowns()
	_resolve_round_statuses()
	assert(is_equal_approx(float(parasite_target["size"]), parasite_after - 2.0), "寄生冷却应在下一回合恢复")
	assert(slimes.size() == parasite_count_after + 1, "寄生下一回合应可再次创造个体")

	start_new_game()
	var hunger_target: Dictionary = _resolve_selected_target()
	var hunger_victim := _create_slime(1.0, {})
	_add_status(hunger_target, "饥饿", 1)
	_trigger_all_statuses_once(hunger_target)
	assert(_find_slime(int(hunger_victim["id"])).is_empty(), "引爆应能触发饥饿吞噬最小个体")
	var hunger_after := float(hunger_target["size"])
	_trigger_all_statuses_once(hunger_target)
	_resolve_round_statuses()
	assert(is_equal_approx(float(hunger_target["size"]), hunger_after), "饥饿冷却1同回合不应再次触发")

	start_new_game()
	hand.clear()
	discard.clear()
	_add_card_to_hand("砸砸")
	upcoming_negative = "空"
	assert(bool(card_defs["砸砸"].get("exhaust", false)), "砸砸应由 card.csv 识别为消耗牌")
	pending_targets = [selected_slime_id]
	_play_card(0)
	assert(not discard.has("砸砸"), "消耗牌打出后不应进入弃牌堆")


func _run_self_test() -> void:
	target_size = 999.0
	var initial_total := _total_size()
	_execute_card(card_defs["甘露"])
	assert(_total_size() > initial_total, "甘露应提高总体积")
	var target: Dictionary = _resolve_selected_target()
	_execute_card(card_defs["分裂触媒"])
	assert(_status_level(target, "肥胖") == 2, "分裂触媒应注入肥胖2")
	var fat_smoke_eater := _create_slime(3.0, {})
	selected_slime_id = int(fat_smoke_eater["id"])
	pending_secondary_slime_id = int(target["id"])
	var before_count := slimes.size()
	_execute_card(card_defs["吞噬"])
	assert(slimes.size() == before_count, "肥胖个体被吞噬时应补出 1 个 size x 个体")
	_clear_pending_choices()
	selected_slime_id = int(fat_smoke_eater["id"])
	var sprout_count_before := slimes.size()
	var sprout_layers := _card_count_from_indices(card_defs["新生萌芽"], [2], 2)
	_execute_card(card_defs["新生萌芽"])
	assert(slimes.size() == sprout_count_before + 1, "新生萌芽应创造一个新个体")
	var sprout: Dictionary = slimes[slimes.size() - 1]
	assert(is_equal_approx(float(sprout["size"]), 1.0), "新生萌芽应创造 size1 个体")
	assert(_status_level(sprout, "光合作用") == sprout_layers, "新生萌芽应按卡面数字创造携带光合作用的个体")
	var sprout_size := float(sprout["size"])
	_grow_slime(sprout, 1.0)
	assert(is_equal_approx(float(sprout["size"]), sprout_size + 1.0 + float(sprout_layers)), "光合作用应在增长时额外增长层数")
	var sprout_after_growth := float(sprout["size"])
	_resolve_round_statuses()
	assert(is_equal_approx(float(sprout["size"]), sprout_after_growth), "光合作用不应在回合结算时主动增长")
	_execute_card(card_defs["暴饮暴食"])
	assert(_status_level(_resolve_selected_target(), "寄生") >= 2, "暴饮暴食应注入寄生2")
	var round_before_end := current_round
	hand.clear()
	_add_card_to_hand("喂食")
	deck = ["甘露", "分裂", "吞噬", "甘露", "喂食"]
	discard.clear()
	upcoming_negative = "冬眠"
	_end_player_phase()
	assert(discard.has("喂食"), "结束回合应弃掉剩余手牌")
	assert(current_round == round_before_end + 1, "结束回合应推进到下一回合")
	assert(not hand.is_empty(), "结束回合后下一回合应自动抽牌")
	_run_start_slime_status_self_test()
	_run_card_update_self_test()
	print("SLIME_ROUND_DEMO_SMOKE_OK")
	get_tree().quit()
