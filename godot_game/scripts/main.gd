extends Control

const GameData = preload("res://scripts/game_data.gd")
const SlimeTheme = preload("res://scripts/slime_theme.gd")
const AgentApi = preload("res://scripts/agent_api.gd")
const MessageBus = preload("res://scripts/core/message_bus.gd")
const StatusHooks = preload("res://scripts/core/status_hooks.gd")
const CardEffects = preload("res://scripts/core/card_effects.gd")

const MAX_ROUNDS := GameData.MAX_ROUNDS
const CARDS_PER_ROUND := GameData.CARDS_PER_ROUND
const DEFAULT_TARGET_SIZE := GameData.DEFAULT_TARGET_SIZE
const MAX_SLIMES := GameData.MAX_SLIMES
const OPENING_HAND := GameData.OPENING_HAND
const PLAYER_DECK := GameData.PLAYER_DECK
const NEGATIVE_DECK := GameData.NEGATIVE_DECK
const HARMFUL_STATUSES := GameData.HARMFUL_STATUSES
const STATUS_HELP := GameData.STATUS_HELP
const REWARD_STAGE_TYPE := "type"
const REWARD_STAGE_GAIN := "gain"
const REWARD_STAGE_UPGRADE := "upgrade"
const REWARD_STAGE_REMOVE := "remove"
const REWARD_STAGE_SHOP := "shop"
const REWARD_STAGE_SHOP_REMOVE := "shop_remove"
const REWARD_STAGE_SLIME_UPGRADE := "slime_upgrade"
const REWARD_KIND_GOLD := "gold"
const REWARD_KIND_RANDOM_EVENT := "random_event"
const REWARD_KIND_SHOP_CARD := "shop_card"
const REWARD_KIND_SHOP_REMOVE := "shop_remove_service"
const REWARD_KIND_SHOP_REMOVE_CARD := "shop_remove_card"
const REWARD_KIND_SHOP_REFRESH := "shop_refresh"
const REWARD_KIND_SHOP_LEAVE := "shop_leave"
const REWARD_EVENT_GROUP_NONE := 0
const REWARD_EVENT_GROUP_FIRST := 1
const REWARD_EVENT_GROUP_SECOND := 2
const GOLD_PER_BATTLE := 10
const GOLD_PER_EVENT := 8
const NONCOMBAT_EVENTS_AFTER_BATTLE := 2
const SHOP_CARD_SLOTS := 5
const SHOP_CARD_PRICES := {
	"普通": 9,
	"稀有": 15,
	"罕见": 24,
}
const SHOP_REMOVE_BASE_PRICE := 22
const SHOP_REMOVE_INCREMENT := 10
const SHOP_REFRESH_BASE_PRICE := 4
const SHOP_REFRESH_INCREMENT := 4
const REWARD_TAG_POOL := ["增长", "状态", "运转", "吞噬", "分裂", "创造", "消灭", "牺牲", "光合作用", "肥胖"]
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
const REWARD_RANDOM_EVENT_KINDS := [REWARD_STAGE_SHOP, REWARD_STAGE_UPGRADE, REWARD_STAGE_REMOVE, REWARD_KIND_GOLD, REWARD_STAGE_SLIME_UPGRADE]
const SLIME_UPGRADE_STATUS_OPTIONS := ["光合作用", "牺牲", "肥胖", "胃袋", "成长"]
const NON_STACKING_STATUSES := [
	"硬化", "胃袋", "成长", "基因克隆", "灵感", "遗产", "蒲公英", "突触", "巨无霸",
	"近朱者赤", "幽灵", "膨胀爆发", "易碎", "回响", "不稳定",
]

const COLOR_BG := SlimeTheme.COLOR_BG
const COLOR_PANEL := SlimeTheme.COLOR_PANEL
const COLOR_PANEL_LIGHT := SlimeTheme.COLOR_PANEL_LIGHT
const COLOR_TEXT := SlimeTheme.COLOR_TEXT
const COLOR_MUTED := SlimeTheme.COLOR_MUTED
const COLOR_LIME := SlimeTheme.COLOR_LIME
const COLOR_YELLOW := SlimeTheme.COLOR_YELLOW
const COLOR_RED := SlimeTheme.COLOR_RED

var card_defs := {}
var slimes: Array = []
var deck: Array = []
var hand: Array = []
var discard: Array = []
var negative_deck: Array = []
var run_deck: Array = []
var upcoming_negative := ""
var next_slime_id := 1
var selected_slime_id := -1
var current_round := 0
var plays_this_round := 0
var slimes_died_this_round := 0
var current_battle_index := 0
var target_size := DEFAULT_TARGET_SIZE
var round_hazards: Array = []
var max_plays_this_round := -1
var skip_status_next := false
var awaiting_reward := false
var reward_stage := REWARD_STAGE_TYPE
var reward_context_battle_number := 0
var reward_context_event_group := REWARD_EVENT_GROUP_NONE
var reward_context_tag := ""
var reward_choices: Array = []
var upgraded_card_defs := {}
var upgraded_card_serial := 0
var gold := 0
var noncombat_events_remaining := 0
var starting_slime_size_bonus := 0.0
var starting_slime_statuses := {}
var shop_remove_count := 0
var shop_refresh_count := 0
var shop_choices: Array = []
var game_over := false
var rng := RandomNumberGenerator.new()
var message_bus
var status_hooks
var pending_secondary_slime_id := -1
var pending_status_choice := ""
var pending_discard_count := -1
var pending_action_count := -1
var pending_card_index := -1
var pending_targets: Array = []

var pressure_label: Label
var round_label: Label
var pile_label: Label
var gold_label: Label
var objective_label: Label
var selected_label: Label
var result_label: Label
var negative_card_label: Label
var hand_title_label: Label
var end_round_button: Button
var draw_pile_button: Button
var discard_pile_button: Button
var slime_container: HFlowContainer
var hand_container: HBoxContainer
var log_label: RichTextLabel
var reward_overlay: Control
var reward_overlay_title: Label
var reward_overlay_subtitle: Label
var reward_overlay_choices: HFlowContainer
var reward_overlay_skip_button: Button
var reward_overlay_skip_reward_button: Button
var deck_overlay: Control
var deck_overlay_title: Label
var deck_overlay_subtitle: Label
var deck_overlay_cards: HFlowContainer
var card_list_overlay_mode := "deck"
var event_log: Array = []


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var seed_arg := AgentApi.arg_value(args, "--seed")
	if seed_arg != "":
		var api_seed := int(seed_arg)
		seed(api_seed)
		rng.seed = api_seed
	else:
		rng.randomize()
	_setup_message_bus()
	var battle_arg := AgentApi.arg_value(args, "--battle")
	if battle_arg != "":
		current_battle_index = clampi(int(battle_arg) - 1, 0, GameData.battle_count() - 1)
	_build_card_defs()
	_build_ui()
	start_new_game()
	if "--agent-api" in args:
		call_deferred("_run_agent_api")
	elif "--self-test" in args:
		call_deferred("_run_self_test")


func _build_card_defs() -> void:
	card_defs = GameData.build_card_defs()


func _setup_message_bus() -> void:
	message_bus = MessageBus.new()
	status_hooks = StatusHooks.new()
	status_hooks.register(message_bus)


func _publish_game_event(topic: String, payload: Dictionary = {}) -> Dictionary:
	if message_bus == null:
		return {
			"topic": topic,
			"payload": payload,
			"cancelled": false,
			"results": [],
		}
	return message_bus.publish(topic, payload, self)


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = COLOR_BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	move_child(background, 0)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	add_child(margin)

	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	margin.add_child(page)
	page.add_child(_build_header())

	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	page.add_child(content)
	content.add_child(_build_bottle_panel())
	page.add_child(_build_hand_panel())
	add_child(_build_reward_overlay())
	add_child(_build_deck_overlay())


func _build_header() -> Control:
	var header := HBoxContainer.new()
	header.custom_minimum_size.y = 58
	header.add_theme_constant_override("separation", 16)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := Label.new()
	title.text = "瓶中的史莱姆"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", COLOR_TEXT)
	title_box.add_child(title)
	objective_label = Label.new()
	objective_label.text = "%d 回合内把总体积撑到 %.0f；每回合抽五张，可按需提前结束" % [MAX_ROUNDS, DEFAULT_TARGET_SIZE]
	objective_label.add_theme_font_size_override("font_size", 13)
	objective_label.add_theme_color_override("font_color", COLOR_MUTED)
	title_box.add_child(objective_label)
	header.add_child(title_box)

	pressure_label = _make_stat_label()
	round_label = _make_stat_label()
	pile_label = _make_stat_label()
	gold_label = _make_stat_label()
	header.add_child(pressure_label)
	header.add_child(round_label)
	header.add_child(pile_label)
	header.add_child(gold_label)

	var deck_button := Button.new()
	deck_button.text = "卡组"
	deck_button.custom_minimum_size = Vector2(84, 42)
	deck_button.tooltip_text = "查看当前卡组全部卡牌"
	_apply_button_style(deck_button, COLOR_PANEL_LIGHT, Color("2d4358"), COLOR_TEXT)
	deck_button.pressed.connect(_open_deck_overlay)
	header.add_child(deck_button)

	var restart := Button.new()
	restart.text = "重新实验"
	restart.custom_minimum_size = Vector2(108, 42)
	_apply_button_style(restart, COLOR_PANEL_LIGHT, Color("2d4358"), COLOR_TEXT)
	restart.pressed.connect(start_new_game)
	header.add_child(restart)
	return header


func _make_stat_label() -> Label:
	var label := Label.new()
	label.custom_minimum_size = Vector2(116, 44)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", COLOR_TEXT)
	label.add_theme_stylebox_override("normal", _stylebox(COLOR_PANEL, 12, Color("2b4052"), 1))
	return label


func _build_bottle_panel() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _stylebox(Color("102938"), 20, Color("4d8da2"), 2))
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	var top := HBoxContainer.new()
	var title := Label.new()
	title.text = "实验瓶"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", COLOR_TEXT)
	top.add_child(title)
	selected_label = Label.new()
	selected_label.add_theme_font_size_override("font_size", 13)
	selected_label.add_theme_color_override("font_color", COLOR_YELLOW)
	top.add_child(selected_label)
	box.add_child(top)

	var hint := Label.new()
	hint.text = "点击史莱姆选择目标；打出手牌后立即进入一个阶段并结算状态。"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color("9fc6d2"))
	box.add_child(hint)

	slime_container = HFlowContainer.new()
	slime_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slime_container.add_theme_constant_override("h_separation", 12)
	slime_container.add_theme_constant_override("v_separation", 12)
	box.add_child(slime_container)

	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 12)
	box.add_child(bottom_row)

	result_label = Label.new()
	result_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	result_label.add_theme_font_size_override("font_size", 18)
	result_label.add_theme_color_override("font_color", COLOR_YELLOW)
	bottom_row.add_child(result_label)

	negative_card_label = Label.new()
	negative_card_label.custom_minimum_size = Vector2(360, 92)
	negative_card_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	negative_card_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	negative_card_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	negative_card_label.add_theme_font_size_override("font_size", 13)
	negative_card_label.add_theme_color_override("font_color", COLOR_TEXT)
	negative_card_label.add_theme_stylebox_override("normal", _stylebox(Color("101923"), 10, Color("604149"), 1))
	bottom_row.add_child(negative_card_label)
	return panel


func _build_hand_panel() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.y = 204
	panel.add_theme_stylebox_override("panel", _stylebox(COLOR_PANEL, 14, Color("2b4052"), 1))
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	var hand_header := HBoxContainer.new()
	hand_header.add_theme_constant_override("separation", 10)
	box.add_child(hand_header)
	hand_title_label = Label.new()
	hand_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_title_label.add_theme_font_size_override("font_size", 15)
	hand_title_label.add_theme_color_override("font_color", COLOR_TEXT)
	hand_header.add_child(hand_title_label)
	end_round_button = Button.new()
	end_round_button.text = "结束回合"
	end_round_button.custom_minimum_size = Vector2(108, 34)
	end_round_button.tooltip_text = "弃掉剩余手牌，进入负面卡阶段"
	_apply_button_style(end_round_button, Color("604149"), Color("7a505a"), COLOR_TEXT)
	end_round_button.pressed.connect(_on_end_round_button_pressed)
	hand_header.add_child(end_round_button)

	var card_row := HBoxContainer.new()
	card_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_row.add_theme_constant_override("separation", 10)
	box.add_child(card_row)

	draw_pile_button = _make_pile_button("抽牌堆", _open_draw_pile_overlay)
	card_row.add_child(draw_pile_button)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_row.add_child(scroll)
	hand_container = HBoxContainer.new()
	hand_container.add_theme_constant_override("separation", 10)
	hand_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(hand_container)

	discard_pile_button = _make_pile_button("弃牌堆", _open_discard_pile_overlay)
	card_row.add_child(discard_pile_button)
	return panel


func _make_pile_button(label: String, callback: Callable) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(92, 132)
	button.text = "%s\n0" % label
	button.tooltip_text = "查看%s" % label
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_stylebox_override("normal", _stylebox(Color("142331"), 10, Color("4d8da2"), 1))
	button.add_theme_stylebox_override("hover", _stylebox(Color("1e3548"), 10, COLOR_YELLOW, 2))
	button.add_theme_stylebox_override("pressed", _stylebox(Color("0f1b26"), 10, Color("ffffff"), 2))
	button.add_theme_color_override("font_color", COLOR_TEXT)
	button.pressed.connect(callback)
	return button


func _apply_overlay_surface_bounds(surface: Control) -> void:
	surface.anchor_left = 0.1
	surface.anchor_top = 0.1
	surface.anchor_right = 0.9
	surface.anchor_bottom = 0.9
	surface.offset_left = 0.0
	surface.offset_top = 0.0
	surface.offset_right = 0.0
	surface.offset_bottom = 0.0
	surface.mouse_filter = Control.MOUSE_FILTER_STOP


func _build_reward_overlay() -> Control:
	reward_overlay = Control.new()
	reward_overlay.name = "RewardOverlay"
	reward_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reward_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	reward_overlay.visible = false
	reward_overlay.z_index = 50

	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.66)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	reward_overlay.add_child(shade)

	var surface := Control.new()
	_apply_overlay_surface_bounds(surface)
	reward_overlay.add_child(surface)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", _stylebox(Color.TRANSPARENT, 0))
	surface.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)

	reward_overlay_title = Label.new()
	reward_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reward_overlay_title.add_theme_font_size_override("font_size", 22)
	reward_overlay_title.add_theme_color_override("font_color", COLOR_TEXT)
	box.add_child(reward_overlay_title)

	reward_overlay_subtitle = Label.new()
	reward_overlay_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reward_overlay_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reward_overlay_subtitle.add_theme_font_size_override("font_size", 13)
	reward_overlay_subtitle.add_theme_color_override("font_color", COLOR_MUTED)
	box.add_child(reward_overlay_subtitle)

	var reward_scroll := ScrollContainer.new()
	reward_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reward_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	reward_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	reward_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	box.add_child(reward_scroll)

	reward_overlay_choices = HFlowContainer.new()
	reward_overlay_choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reward_overlay_choices.size_flags_vertical = Control.SIZE_EXPAND_FILL
	reward_overlay_choices.add_theme_constant_override("h_separation", 12)
	reward_overlay_choices.add_theme_constant_override("v_separation", 12)
	reward_scroll.add_child(reward_overlay_choices)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 10)
	box.add_child(actions)
	reward_overlay_skip_button = Button.new()
	reward_overlay_skip_button.text = "返回事件选择"
	reward_overlay_skip_button.custom_minimum_size = Vector2(132, 36)
	reward_overlay_skip_button.tooltip_text = "返回本次非战斗事件三选一"
	_apply_button_style(reward_overlay_skip_button, Color("604149"), Color("7a505a"), COLOR_TEXT)
	reward_overlay_skip_button.pressed.connect(_return_to_reward_type_choices)
	actions.add_child(reward_overlay_skip_button)
	reward_overlay_skip_reward_button = Button.new()
	reward_overlay_skip_reward_button.text = "跳过本包"
	reward_overlay_skip_reward_button.custom_minimum_size = Vector2(132, 36)
	reward_overlay_skip_reward_button.tooltip_text = "放弃本次奖励，继续下一项事件或下一关"
	_apply_button_style(reward_overlay_skip_reward_button, Color("4a3f24"), Color("66552d"), COLOR_TEXT)
	reward_overlay_skip_reward_button.pressed.connect(_on_skip_reward_button_pressed)
	actions.add_child(reward_overlay_skip_reward_button)
	return reward_overlay


func _build_deck_overlay() -> Control:
	deck_overlay = Control.new()
	deck_overlay.name = "DeckOverlay"
	deck_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	deck_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	deck_overlay.visible = false
	deck_overlay.z_index = 60

	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.66)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	deck_overlay.add_child(shade)

	var surface := Control.new()
	_apply_overlay_surface_bounds(surface)
	deck_overlay.add_child(surface)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", _stylebox(Color.TRANSPARENT, 0))
	surface.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)

	deck_overlay_title = Label.new()
	deck_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deck_overlay_title.add_theme_font_size_override("font_size", 22)
	deck_overlay_title.add_theme_color_override("font_color", COLOR_TEXT)
	box.add_child(deck_overlay_title)

	deck_overlay_subtitle = Label.new()
	deck_overlay_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deck_overlay_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	deck_overlay_subtitle.add_theme_font_size_override("font_size", 13)
	deck_overlay_subtitle.add_theme_color_override("font_color", COLOR_MUTED)
	box.add_child(deck_overlay_subtitle)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	box.add_child(scroll)

	deck_overlay_cards = HFlowContainer.new()
	deck_overlay_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_overlay_cards.add_theme_constant_override("h_separation", 12)
	deck_overlay_cards.add_theme_constant_override("v_separation", 12)
	scroll.add_child(deck_overlay_cards)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(actions)
	var close_button := Button.new()
	close_button.text = "关闭"
	close_button.custom_minimum_size = Vector2(108, 36)
	close_button.tooltip_text = "关闭牌列表"
	_apply_button_style(close_button, COLOR_PANEL_LIGHT, Color("2d4358"), COLOR_TEXT)
	close_button.pressed.connect(_close_deck_overlay)
	actions.add_child(close_button)
	return deck_overlay


func start_new_game() -> void:
	_build_card_defs()
	upgraded_card_defs.clear()
	upgraded_card_serial = 0
	run_deck = GameData.starting_deck()
	gold = 0
	noncombat_events_remaining = 0
	starting_slime_size_bonus = 0.0
	starting_slime_statuses.clear()
	shop_remove_count = 0
	shop_refresh_count = 0
	shop_choices.clear()
	awaiting_reward = false
	reward_stage = REWARD_STAGE_TYPE
	reward_context_battle_number = 0
	reward_context_event_group = REWARD_EVENT_GROUP_NONE
	reward_context_tag = ""
	reward_choices.clear()
	_start_current_battle(true)


func _start_current_battle(clear_history: bool = false) -> void:
	_load_current_battle()
	slimes.clear()
	deck.clear()
	hand.clear()
	discard.clear()
	negative_deck.clear()
	upcoming_negative = ""
	next_slime_id = 1
	selected_slime_id = -1
	current_round = 0
	plays_this_round = 0
	slimes_died_this_round = 0
	max_plays_this_round = -1
	skip_status_next = false
	awaiting_reward = false
	reward_stage = REWARD_STAGE_TYPE
	reward_context_battle_number = 0
	reward_context_event_group = REWARD_EVENT_GROUP_NONE
	reward_context_tag = ""
	reward_choices.clear()
	noncombat_events_remaining = 0
	shop_refresh_count = 0
	shop_choices.clear()
	game_over = false
	_clear_pending_choices()
	_create_slime(4.0 + starting_slime_size_bonus, starting_slime_statuses)
	selected_slime_id = int(slimes[0]["id"])
	_build_battle_deck()
	if clear_history:
		if log_label != null:
			log_label.clear()
		event_log.clear()
	result_label.text = ""
	_log("实验开始：第 %d 关，目标体积 %.0f。" % [current_battle_index + 1, target_size], "69d39b")
	_start_next_round()
	_refresh_all()


func _load_current_battle() -> void:
	var battle := GameData.battle_at(current_battle_index)
	target_size = float(battle.get("target", DEFAULT_TARGET_SIZE))
	round_hazards = []
	var hazards = battle.get("hazards", [])
	if typeof(hazards) == TYPE_ARRAY:
		for hazard in hazards:
			round_hazards.append(str(hazard))


func _build_battle_deck() -> void:
	if run_deck.is_empty():
		run_deck = GameData.starting_deck()
	deck = run_deck.duplicate()
	deck.shuffle()
	negative_deck = GameData.negative_deck()
	negative_deck.shuffle()


func _start_next_round() -> void:
	current_round += 1
	plays_this_round = 0
	slimes_died_this_round = 0
	hand.clear()
	_tick_status_cooldowns()
	upcoming_negative = _draw_negative_card()
	max_plays_this_round = _sticky_limit(upcoming_negative)
	if current_round == 1:
		_draw_opening_hand()
	while hand.size() < CARDS_PER_ROUND and _draw_card_to_hand():
		pass
	_log("第 %d 回合：抽取 %d 张牌；本回合负面卡为 %s。" % [current_round, hand.size(), upcoming_negative], "82b6e8")
	if max_plays_this_round >= 0:
		_log("粘滞生效：本回合最多打出 %d 张牌。" % max_plays_this_round, "f4c95d")


func _draw_negative_card() -> String:
	var scripted_index := current_round - 1
	if scripted_index >= 0 and scripted_index < round_hazards.size():
		return str(round_hazards[scripted_index])
	if negative_deck.is_empty():
		negative_deck = GameData.negative_deck()
		negative_deck.shuffle()
	return str(negative_deck.pop_back())


func _sticky_limit(card_name: String) -> int:
	if not card_name.begins_with("粘滞"):
		return -1
	return int(card_name.substr("粘滞".length()))


func _draw_opening_hand() -> void:
	for card_name in OPENING_HAND:
		if hand.size() >= CARDS_PER_ROUND:
			return
		if _take_card_from_deck(card_name):
			if _add_card_to_hand(card_name):
				_publish_game_event("card_drawn", {"card_name": card_name, "count": 1})


func _take_card_from_deck(card_name: String) -> bool:
	var index := deck.find(card_name)
	if index >= 0:
		deck.remove_at(index)
		return true
	return false


func _draw_card_to_hand() -> bool:
	var card_name := _draw_card_name()
	if card_name == "":
		return false
	var added := _add_card_to_hand(card_name)
	if added:
		_publish_game_event("card_drawn", {"card_name": card_name, "count": 1})
	return added


func _draw_card_name() -> String:
	if deck.is_empty() and not discard.is_empty():
		deck = discard.duplicate()
		discard.clear()
		deck.shuffle()
		_log("弃牌堆洗回牌库。", "93a8b8")
	if deck.is_empty():
		return ""
	return str(deck.pop_back())


func _add_card_to_hand(card_name: String) -> bool:
	if not card_defs.has(card_name):
		return false
	hand.append(card_defs[card_name].duplicate(true))
	return true


func _create_slime(slime_size: float, statuses: Dictionary) -> Dictionary:
	if slimes.size() >= MAX_SLIMES:
		return {}
	var slime := {
		"id": next_slime_id,
		"size": maxf(slime_size, 0.0),
		"statuses": _copy_statuses(statuses),
		"inspiration_cooldown": 0,
	}
	next_slime_id += 1
	slimes.append(slime)
	_publish_game_event("slime_created", {
		"slime_id": int(slime["id"]),
		"size": float(slime["size"]),
		"statuses": _copy_statuses(slime["statuses"]),
	})
	return slime


func _create_slime_copies(count: int, slime_size: float, statuses: Dictionary) -> int:
	var created := 0
	for index in range(maxi(count, 0)):
		if not _create_slime(slime_size, statuses).is_empty():
			created += 1
	return created


func _refresh_all() -> void:
	_refresh_header()
	_refresh_slimes()
	_refresh_hand()
	_refresh_round_info()
	_refresh_reward_overlay()
	_refresh_deck_overlay()


func _refresh_header() -> void:
	var total := _total_size()
	objective_label.text = "第 %d 关：%d 回合内把总体积撑到 %.0f；每回合抽五张，可按需提前结束" % [
		current_battle_index + 1,
		MAX_ROUNDS,
		target_size,
	]
	pressure_label.text = "瓶压\n%s / %.0f" % [_format_size(total), target_size]
	pressure_label.add_theme_color_override("font_color", COLOR_LIME if total < target_size else COLOR_YELLOW)
	round_label.text = "回合\n%d / %d" % [current_round, MAX_ROUNDS]
	pile_label.text = "牌堆\n%d 抽 / %d 弃" % [deck.size(), discard.size()]
	gold_label.text = "金币\n%d" % gold
	gold_label.add_theme_color_override("font_color", COLOR_YELLOW)


func _refresh_slimes() -> void:
	_clear_container(slime_container)
	if slimes.is_empty():
		selected_label.text = "无存活个体"
		return
	if _find_slime(selected_slime_id).is_empty():
		selected_slime_id = int(slimes[0]["id"])
	if pending_card_index >= 0 and pending_card_index < hand.size():
		var pcard: Dictionary = hand[pending_card_index]
		var needed := _card_targets_needed(pcard)
		var target_texts := PackedStringArray()
		for tid in pending_targets:
			target_texts.append("#%d" % int(tid))
		if target_texts.is_empty():
			selected_label.text = "%s：请选择目标（0/%d）" % [pcard["name"], needed]
		else:
			selected_label.text = "%s：已选 %s（%d/%d）" % [pcard["name"], ", ".join(target_texts), pending_targets.size(), needed]
	else:
		selected_label.text = "已选择：#%d" % selected_slime_id
	for slime in slimes:
		var button := Button.new()
		button.custom_minimum_size = Vector2(150, 116)
		button.text = "史莱姆 #%d\nsize %s\n%s" % [
			int(slime["id"]),
			_format_size(float(slime["size"])),
			_status_text(slime["statuses"]),
		]
		button.tooltip_text = _slime_tooltip(slime)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_font_size_override("font_size", 14)
		var slime_id := int(slime["id"])
		var is_selected := slime_id == selected_slime_id and pending_card_index < 0
		var is_pending_target := pending_card_index >= 0 and pending_targets.has(slime_id)
		var fill := Color("4bbf79") if is_selected else Color("2d925d")
		var border := COLOR_YELLOW if is_selected else Color("75dda1")
		if is_pending_target:
			fill = Color("f4c95d")
			border = Color("fff1a8")
		button.add_theme_stylebox_override("normal", _stylebox(fill, 30, border, 3 if is_selected else 1))
		button.add_theme_stylebox_override("hover", _stylebox(Color("58ca84"), 30, Color("d8f7df"), 2))
		button.add_theme_stylebox_override("pressed", _stylebox(Color("23814e"), 30, COLOR_YELLOW, 3))
		button.add_theme_color_override("font_color", Color("07140d"))
		button.disabled = game_over
		button.pressed.connect(_select_slime.bind(int(slime["id"])))
		slime_container.add_child(button)


func _refresh_hand() -> void:
	_clear_container(hand_container)
	_refresh_pile_buttons()
	if awaiting_reward:
		hand_title_label.text = "手牌 · 非战斗事件选择中"
		end_round_button.text = "等待事件"
		end_round_button.tooltip_text = "请在覆盖层选择事件或跳过"
		end_round_button.disabled = true
		return
	end_round_button.text = "结束回合"
	end_round_button.tooltip_text = "弃掉剩余手牌，进入负面卡阶段"
	if pending_card_index >= 0 and pending_card_index < hand.size():
		var pcard: Dictionary = hand[pending_card_index]
		var needed := _card_targets_needed(pcard)
		hand_title_label.text = "手牌 · %s 需要 %d 个目标（已选 %d）" % [pcard["name"], needed, pending_targets.size()]
		end_round_button.text = "取消选择"
		end_round_button.tooltip_text = "取消当前目标选择"
		end_round_button.disabled = game_over
	else:
		hand_title_label.text = "手牌 · 第 %d 回合剩余 %d 张（点击手牌打出，或结束回合）" % [
			current_round,
			hand.size(),
		]
		end_round_button.disabled = game_over or hand.is_empty()
	for index in range(hand.size()):
		var card: Dictionary = hand[index]
		var button := Button.new()
		button.custom_minimum_size = Vector2(168, 132)
		button.text = "%s\n%s\n%s" % [
			card["name"],
			_card_target_label(card),
			card["description"],
		]
		button.tooltip_text = _card_tooltip(card)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 13)
		var card_color := _card_color(card["family"])
		var is_pending_card := pending_card_index == index
		if is_pending_card:
			button.add_theme_stylebox_override("normal", _stylebox(card_color, 10, COLOR_YELLOW, 3))
			button.add_theme_stylebox_override("hover", _stylebox(card_color.lightened(0.10), 10, COLOR_YELLOW, 3))
		else:
			button.add_theme_stylebox_override("normal", _stylebox(card_color, 10, card_color.lightened(0.25), 1))
			button.add_theme_stylebox_override("hover", _stylebox(card_color.lightened(0.10), 10, COLOR_YELLOW, 2))
		button.add_theme_stylebox_override("pressed", _stylebox(card_color.darkened(0.12), 10, Color("ffffff"), 2))
		button.add_theme_color_override("font_color", COLOR_TEXT)
		button.disabled = game_over or (pending_card_index >= 0 and not is_pending_card) or _card_is_disabled(card)
		button.pressed.connect(_play_card.bind(index))
		hand_container.add_child(button)


func _refresh_pile_buttons() -> void:
	if draw_pile_button != null:
		draw_pile_button.text = "抽牌堆\n%d" % deck.size()
		draw_pile_button.tooltip_text = "查看抽牌堆（%d 张）" % deck.size()
		draw_pile_button.disabled = false
	if discard_pile_button != null:
		discard_pile_button.text = "弃牌堆\n%d" % discard.size()
		discard_pile_button.tooltip_text = "查看弃牌堆（%d 张）" % discard.size()
		discard_pile_button.disabled = false


func _refresh_reward_overlay() -> void:
	if reward_overlay == null:
		return
	reward_overlay.visible = awaiting_reward
	if not awaiting_reward:
		return
	_clear_container(reward_overlay_choices)
	_refresh_reward_back_button()
	match reward_stage:
		REWARD_STAGE_GAIN:
			_refresh_gain_reward_choices()
		REWARD_STAGE_UPGRADE:
			_refresh_upgrade_reward_choices()
		REWARD_STAGE_REMOVE:
			_refresh_remove_reward_choices()
		REWARD_STAGE_SHOP:
			_refresh_shop_reward_choices()
		REWARD_STAGE_SHOP_REMOVE:
			_refresh_shop_remove_choices()
		REWARD_STAGE_SLIME_UPGRADE:
			_refresh_slime_upgrade_choices()
		_:
			_refresh_reward_type_choices()


func _refresh_reward_back_button() -> void:
	reward_overlay_skip_button.visible = reward_stage != REWARD_STAGE_TYPE
	reward_overlay_skip_button.disabled = game_over
	reward_overlay_skip_reward_button.visible = reward_stage == REWARD_STAGE_GAIN or reward_stage == REWARD_STAGE_UPGRADE
	reward_overlay_skip_reward_button.disabled = game_over
	match reward_stage:
		REWARD_STAGE_SHOP:
			reward_overlay_skip_button.text = "离开商店"
			reward_overlay_skip_button.tooltip_text = "结束商店奖励并进入下一关"
		REWARD_STAGE_SHOP_REMOVE:
			reward_overlay_skip_button.text = "返回商店"
			reward_overlay_skip_button.tooltip_text = "返回商店商品列表"
		_:
			reward_overlay_skip_button.text = "返回事件选择"
			reward_overlay_skip_button.tooltip_text = "返回本次非战斗事件三选一"
	match reward_stage:
		REWARD_STAGE_GAIN:
			reward_overlay_skip_reward_button.text = "跳过卡牌包"
			reward_overlay_skip_reward_button.tooltip_text = "不拿本次卡牌奖励，继续下一项事件或下一关"
		REWARD_STAGE_UPGRADE:
			reward_overlay_skip_reward_button.text = "跳过升级包"
			reward_overlay_skip_reward_button.tooltip_text = "不改本次候选卡牌，继续下一项事件或下一关"
		_:
			reward_overlay_skip_reward_button.text = "跳过本包"
			reward_overlay_skip_reward_button.tooltip_text = "放弃本次奖励，继续下一项事件或下一关"


func _refresh_reward_type_choices() -> void:
	var event_index := NONCOMBAT_EVENTS_AFTER_BATTLE - noncombat_events_remaining + 1
	reward_overlay_title.text = "第 %d 关突破 · %s事件 %d/%d" % [
		current_battle_index + 1,
		_reward_event_group_name(),
		event_index,
		NONCOMBAT_EVENTS_AFTER_BATTLE,
	]
	reward_overlay_subtitle.text = "胜利已获得 %d 金币；本次从组合事件中选择 1 项。当前金币 %d，卡组 %d 张。" % [
		GOLD_PER_BATTLE,
		gold,
		run_deck.size(),
	]
	for index in range(reward_choices.size()):
		var choice: Dictionary = reward_choices[index]
		var button := Button.new()
		button.custom_minimum_size = Vector2(232, 148)
		button.text = "%s\n%s" % [str(choice.get("name", "")), str(choice.get("description", ""))]
		button.tooltip_text = str(choice.get("tooltip", choice.get("description", "")))
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 15)
		var fill := Color("24384a")
		match str(choice.get("kind", "")):
			REWARD_STAGE_GAIN:
				fill = Color("244a38")
			REWARD_STAGE_UPGRADE:
				fill = Color("4a3f24")
			REWARD_STAGE_REMOVE:
				fill = Color("4a2d33")
			REWARD_STAGE_SHOP:
				fill = Color("3d3550")
			REWARD_KIND_GOLD:
				fill = Color("4a3f24")
			REWARD_KIND_RANDOM_EVENT:
				fill = Color("3f3d30")
			REWARD_STAGE_SLIME_UPGRADE:
				fill = Color("24424a")
		button.add_theme_stylebox_override("normal", _stylebox(fill, 10, COLOR_YELLOW, 2))
		button.add_theme_stylebox_override("hover", _stylebox(fill.lightened(0.10), 10, Color("ffffff"), 2))
		button.add_theme_stylebox_override("pressed", _stylebox(fill.darkened(0.12), 10, Color("ffffff"), 2))
		button.add_theme_color_override("font_color", COLOR_TEXT)
		button.disabled = game_over
		button.pressed.connect(_choose_reward.bind(index))
		reward_overlay_choices.add_child(button)


func _refresh_gain_reward_choices() -> void:
	reward_overlay_title.text = _reward_stage_title("卡牌包")
	reward_overlay_subtitle.text = "免费选择 1 张加入卡组；当前金币 %d。%s" % [gold, _reward_tag_filter_text()]
	for index in range(reward_choices.size()):
		var choice: Dictionary = reward_choices[index]
		var card_name := str(choice.get("card_name", ""))
		if not card_defs.has(card_name):
			continue
		var card: Dictionary = card_defs[card_name]
		var button := _make_reward_card_button(card)
		button.pressed.connect(_choose_reward.bind(index))
		reward_overlay_choices.add_child(button)


func _refresh_upgrade_reward_choices() -> void:
	reward_overlay_title.text = _reward_stage_title("升级包")
	reward_overlay_subtitle.text = "从现有卡组随机给出 3 张可改数字的牌；选择一个数字 +1 或 -1。%s" % _reward_tag_filter_text()
	for index in range(reward_choices.size()):
		var choice: Dictionary = reward_choices[index]
		var card_name := str(choice.get("card_name", ""))
		if not card_defs.has(card_name):
			continue
		reward_overlay_choices.add_child(_make_upgrade_reward_panel(choice, index))


func _refresh_remove_reward_choices() -> void:
	reward_overlay_title.text = "删卡"
	reward_overlay_subtitle.text = "免费选择当前卡组中的任意 1 张牌移除；相同牌按数量汇总显示。"
	for index in range(reward_choices.size()):
		var choice: Dictionary = reward_choices[index]
		var card_name := str(choice.get("card_name", ""))
		if not card_defs.has(card_name):
			continue
		var card: Dictionary = card_defs[card_name]
		var button := _make_reward_card_button(card)
		button.text = "%s x%d\n【删卡】\n%s" % [
			card_name,
			int(choice.get("count", 1)),
			card["description"],
		]
		button.tooltip_text = "移除 1 张：\n%s" % _card_tooltip(card)
		button.pressed.connect(_choose_reward.bind(index))
		reward_overlay_choices.add_child(button)


func _refresh_shop_reward_choices() -> void:
	reward_overlay_title.text = _reward_stage_title("商店")
	reward_overlay_subtitle.text = "当前金币 %d。购买新卡、付费删卡或刷新商品；离开后继续时间线。%s" % [gold, _reward_tag_filter_text()]
	for index in range(reward_choices.size()):
		var choice: Dictionary = reward_choices[index]
		match str(choice.get("kind", "")):
			REWARD_KIND_SHOP_CARD:
				var card_name := str(choice.get("card_name", ""))
				if not card_defs.has(card_name):
					continue
				var card: Dictionary = card_defs[card_name]
				var button := _make_shop_card_button(card, choice)
				button.pressed.connect(_choose_reward.bind(index))
				reward_overlay_choices.add_child(button)
			REWARD_KIND_SHOP_REMOVE, REWARD_KIND_SHOP_REFRESH, REWARD_KIND_SHOP_LEAVE:
				var button := _make_shop_service_button(choice)
				button.pressed.connect(_choose_reward.bind(index))
				reward_overlay_choices.add_child(button)


func _refresh_shop_remove_choices() -> void:
	var price := _shop_remove_price()
	reward_overlay_title.text = "商店删卡"
	reward_overlay_subtitle.text = "选择当前卡组中的任意 1 张牌移除；价格 %d 金币，当前金币 %d。" % [price, gold]
	for index in range(reward_choices.size()):
		var choice: Dictionary = reward_choices[index]
		var card_name := str(choice.get("card_name", ""))
		if not card_defs.has(card_name):
			continue
		var card: Dictionary = card_defs[card_name]
		var button := _make_reward_card_button(card)
		var can_afford := gold >= int(choice.get("price", price))
		button.text = "%s x%d\n【删卡 · %d 金币】\n%s" % [
			card_name,
			int(choice.get("count", 1)),
			int(choice.get("price", price)),
			card["description"],
		]
		button.tooltip_text = "花费 %d 金币移除 1 张：\n%s" % [int(choice.get("price", price)), _card_tooltip(card)]
		button.disabled = game_over or not can_afford
		button.pressed.connect(_choose_reward.bind(index))
		reward_overlay_choices.add_child(button)


func _refresh_slime_upgrade_choices() -> void:
	reward_overlay_title.text = "初始史莱姆升级"
	reward_overlay_subtitle.text = "选择 1 项局内持久升级；之后每场战斗的初始史莱姆都会带上该强化。"
	for index in range(reward_choices.size()):
		var choice: Dictionary = reward_choices[index]
		var button := Button.new()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(220, 128)
		button.text = "%s\n%s" % [str(choice.get("name", "")), str(choice.get("description", ""))]
		button.tooltip_text = str(choice.get("description", ""))
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 13)
		var fill := Color("24424a")
		button.add_theme_stylebox_override("normal", _stylebox(fill, 10, COLOR_YELLOW, 2))
		button.add_theme_stylebox_override("hover", _stylebox(fill.lightened(0.10), 10, Color("ffffff"), 2))
		button.add_theme_stylebox_override("pressed", _stylebox(fill.darkened(0.12), 10, Color("ffffff"), 2))
		button.add_theme_color_override("font_color", COLOR_TEXT)
		button.disabled = game_over
		button.pressed.connect(_choose_reward.bind(index))
		reward_overlay_choices.add_child(button)


func _make_reward_card_button(card: Dictionary) -> Button:
	var button := Button.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(220, 164)
	button.text = "%s\n【%s】\n%s" % [
		card["name"],
		str(card.get("rarity", "奖励")),
		card["description"],
	]
	button.tooltip_text = _card_tooltip(card)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 13)
	var card_color := _card_color(card["family"])
	button.add_theme_stylebox_override("normal", _stylebox(card_color, 10, COLOR_YELLOW, 2))
	button.add_theme_stylebox_override("hover", _stylebox(card_color.lightened(0.10), 10, Color("ffffff"), 2))
	button.add_theme_stylebox_override("pressed", _stylebox(card_color.darkened(0.12), 10, Color("ffffff"), 2))
	button.add_theme_color_override("font_color", COLOR_TEXT)
	button.disabled = game_over
	return button


func _make_shop_card_button(card: Dictionary, choice: Dictionary) -> Button:
	var button := _make_reward_card_button(card)
	var price := int(choice.get("price", _shop_card_price(card)))
	var sold := bool(choice.get("sold", false))
	var state_text := "已售出" if sold else "%d 金币" % price
	button.text = "%s\n【%s · %s】\n%s" % [
		card["name"],
		str(card.get("rarity", "奖励")),
		state_text,
		card["description"],
	]
	button.tooltip_text = "%s\n价格：%d 金币\n当前金币：%d" % [_card_tooltip(card), price, gold]
	button.disabled = game_over or sold or gold < price
	return button


func _make_shop_service_button(choice: Dictionary) -> Button:
	var button := Button.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(220, 108)
	var price := int(choice.get("price", 0))
	var price_text := "免费" if price <= 0 else "%d 金币" % price
	button.text = "%s\n【%s】\n%s" % [
		str(choice.get("name", "")),
		price_text,
		str(choice.get("description", "")),
	]
	button.tooltip_text = str(choice.get("tooltip", choice.get("description", "")))
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 13)
	var fill := Color("3d3550")
	match str(choice.get("kind", "")):
		REWARD_KIND_SHOP_REMOVE:
			fill = Color("4a2d33")
		REWARD_KIND_SHOP_REFRESH:
			fill = Color("24384a")
		REWARD_KIND_SHOP_LEAVE:
			fill = Color("253b32")
	button.add_theme_stylebox_override("normal", _stylebox(fill, 10, COLOR_YELLOW, 2))
	button.add_theme_stylebox_override("hover", _stylebox(fill.lightened(0.10), 10, Color("ffffff"), 2))
	button.add_theme_stylebox_override("pressed", _stylebox(fill.darkened(0.12), 10, Color("ffffff"), 2))
	button.add_theme_color_override("font_color", COLOR_TEXT)
	button.disabled = game_over or gold < price
	return button


func _make_upgrade_reward_panel(choice: Dictionary, reward_index: int) -> Control:
	var card_name := str(choice.get("card_name", ""))
	var card: Dictionary = card_defs[card_name]
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(244, 196)
	panel.add_theme_stylebox_override("panel", _stylebox(_card_color(card["family"]), 10, COLOR_YELLOW, 2))

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	var title := Label.new()
	title.text = "%s\n%s" % [card_name, str(card["description"])]
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", COLOR_TEXT)
	box.add_child(title)

	var numbers: Array = choice.get("numbers", [])
	for number in numbers:
		if typeof(number) != TYPE_DICTIONARY:
			continue
		var number_index := int(number.get("index", -1))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		box.add_child(row)

		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.text = "数字%d：%s" % [number_index + 1, str(number.get("text", ""))]
		label.add_theme_font_size_override("font_size", 12)
		label.add_theme_color_override("font_color", COLOR_TEXT)
		row.add_child(label)

		var minus := _make_upgrade_delta_button(number, -1)
		minus.pressed.connect(_choose_reward.bind(reward_index, number_index, -1))
		row.add_child(minus)

		var plus := _make_upgrade_delta_button(number, 1)
		plus.pressed.connect(_choose_reward.bind(reward_index, number_index, 1))
		row.add_child(plus)
	return panel


func _make_upgrade_delta_button(number: Dictionary, delta: int) -> Button:
	var button := Button.new()
	var next_value := maxf(0.0, float(number.get("value", 0.0)) + float(delta))
	var sign := "+%d" % delta if delta > 0 else str(delta)
	button.text = "%s -> %s" % [sign, _format_card_number(next_value, bool(number.get("is_float", false)))]
	button.custom_minimum_size = Vector2(72, 30)
	button.tooltip_text = "把该数字%s 1" % ("增加" if delta > 0 else "减少")
	_apply_button_style(button, COLOR_PANEL_LIGHT, Color("2d4358"), COLOR_TEXT)
	button.disabled = game_over or (delta < 0 and float(number.get("value", 0.0)) <= 0.0)
	return button


func _open_deck_overlay() -> void:
	_open_card_list_overlay("deck")


func _open_draw_pile_overlay() -> void:
	_open_card_list_overlay("draw")


func _open_discard_pile_overlay() -> void:
	_open_card_list_overlay("discard")


func _open_card_list_overlay(mode: String) -> void:
	if deck_overlay == null:
		return
	card_list_overlay_mode = mode
	deck_overlay.visible = true
	_refresh_deck_overlay()


func _close_deck_overlay() -> void:
	if deck_overlay == null:
		return
	deck_overlay.visible = false


func _refresh_deck_overlay() -> void:
	if deck_overlay == null or not deck_overlay.visible:
		return
	var source_names := _card_list_source_names()
	deck_overlay_title.text = _card_list_title()
	deck_overlay_subtitle.text = _card_list_subtitle(source_names)
	_clear_container(deck_overlay_cards)
	var counts := _card_counts_for_names(source_names)
	if counts.is_empty():
		var empty := Label.new()
		empty.custom_minimum_size = Vector2(260, 72)
		empty.text = "暂无卡牌"
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.add_theme_font_size_override("font_size", 16)
		empty.add_theme_color_override("font_color", COLOR_MUTED)
		empty.add_theme_stylebox_override("normal", _stylebox(Color("101923"), 10, Color("26394b"), 1))
		deck_overlay_cards.add_child(empty)
		return
	for card_name in _ordered_counted_card_names(counts):
		if not card_defs.has(card_name):
			continue
		var card: Dictionary = card_defs[card_name]
		var count := int(counts[card_name])
		var button := Button.new()
		button.custom_minimum_size = Vector2(196, 132)
		button.text = "%s x%d\n【%s】 %s\n%s" % [
			card_name,
			count,
			str(card.get("rarity", "")),
			_card_target_label(card),
			card["description"],
		]
		button.tooltip_text = _card_tooltip(card)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 12)
		var card_color := _card_color(card["family"])
		button.add_theme_stylebox_override("normal", _stylebox(card_color, 10, card_color.lightened(0.25), 1))
		button.add_theme_stylebox_override("hover", _stylebox(card_color.lightened(0.10), 10, COLOR_YELLOW, 2))
		button.add_theme_stylebox_override("pressed", _stylebox(card_color.darkened(0.12), 10, Color("ffffff"), 2))
		button.add_theme_color_override("font_color", COLOR_TEXT)
		deck_overlay_cards.add_child(button)


func _card_list_source_names() -> Array:
	match card_list_overlay_mode:
		"draw":
			return deck
		"discard":
			return discard
	return run_deck


func _card_list_title() -> String:
	match card_list_overlay_mode:
		"draw":
			return "抽牌堆"
		"discard":
			return "弃牌堆"
	return "当前卡组"


func _card_list_subtitle(source_names: Array) -> String:
	match card_list_overlay_mode:
		"draw":
			return "共 %d 张；相同牌按数量汇总显示。" % source_names.size()
		"discard":
			return "共 %d 张；相同牌按数量汇总显示。" % source_names.size()
	return "共 %d 张；抽牌堆 %d，手牌 %d，弃牌堆 %d。" % [
		source_names.size(),
		deck.size(),
		hand.size(),
		discard.size(),
	]


func _card_counts_for_names(card_names: Array) -> Dictionary:
	var counts := {}
	for card_name in card_names:
		var name := str(card_name)
		counts[name] = int(counts.get(name, 0)) + 1
	return counts


func _ordered_counted_card_names(counts: Dictionary) -> Array:
	var ordered: Array = []
	for card_name in GameData.player_deck():
		var name := str(card_name)
		if counts.has(name) and not ordered.has(name):
			ordered.append(name)
	var remaining := counts.keys()
	remaining.sort()
	for card_name in remaining:
		var name := str(card_name)
		if not ordered.has(name):
			ordered.append(name)
	return ordered


func _refresh_round_info() -> void:
	if negative_card_label == null:
		return
	if awaiting_reward:
		negative_card_label.text = "非战斗事件\n%s\n金币 %d · 当前卡组 %d 张" % [_reward_stage_text(), gold, run_deck.size()]
		negative_card_label.tooltip_text = "每场战斗结束后获得金币，并连续处理 2 次由元素 + tag 组合生成的非战斗事件。"
		return
	if upcoming_negative != "" and card_defs.has(upcoming_negative):
		var card: Dictionary = card_defs[upcoming_negative]
		negative_card_label.text = "本回合负面卡\n%s\n%s" % [
			upcoming_negative,
			str(card["description"]),
		]
	else:
		negative_card_label.text = "本回合负面卡\n已结算\n等待下一回合"
	negative_card_label.tooltip_text = _round_summary_tooltip()


func _card_target_label(card: Dictionary) -> String:
	match str(card["target_mode"]):
		"single":
			return "【指定目标】"
		"pair":
			return "【A/B 两目标】"
		"state":
			return "【复制所选状态】"
	return "【全体/环境】"


func _card_is_disabled(card: Dictionary) -> bool:
	var mode := str(card["target_mode"])
	if awaiting_reward or slimes.is_empty():
		return true
	if max_plays_this_round >= 0 and plays_this_round >= max_plays_this_round:
		return true
	if str(card["name"]) == "绿叶" and hand.size() < 3:
		return true
	if mode == "pair" and slimes.size() < 2:
		return true
	return false


func _card_is_exhaust(card: Dictionary) -> bool:
	if bool(card.get("exhaust", false)):
		return true
	var description := str(card.get("description", "")).strip_edges()
	return description.begins_with("消耗.") or description.begins_with("消耗。")


func _card_targets_needed(card: Dictionary) -> int:
	match str(card["target_mode"]):
		"single", "state":
			return 1
		"pair":
			return 2
	return 0


func _select_slime(slime_id: int) -> void:
	if game_over or awaiting_reward:
		return
	if pending_card_index >= 0:
		_add_pending_target(slime_id)
		return
	selected_slime_id = slime_id
	_refresh_slimes()


func _on_end_round_button_pressed() -> void:
	if pending_card_index >= 0:
		_cancel_pending_card()
	elif awaiting_reward:
		_skip_reward()
	else:
		_end_player_phase()


func _play_card(index: int) -> void:
	if game_over or awaiting_reward or index < 0 or index >= hand.size():
		return
	if pending_card_index == index:
		_cancel_pending_card()
		return
	if pending_card_index >= 0:
		return
	var card: Dictionary = hand[index]
	var targets_needed := _card_targets_needed(card)
	if targets_needed > 0 and pending_targets.size() < targets_needed:
		pending_card_index = index
		_log("%s：请选择 %d 个目标。" % [card["name"], targets_needed], "f4c95d")
		_refresh_all()
		return
	_commit_card(index)


func _commit_card(index: int) -> void:
	var card: Dictionary = hand[index]
	if pending_targets.size() >= 1:
		selected_slime_id = int(pending_targets[0])
	if pending_targets.size() >= 2:
		pending_secondary_slime_id = int(pending_targets[1])
	pending_card_index = -1
	pending_targets.clear()
	hand.remove_at(index)
	plays_this_round += 1
	_log("第 %d 回合：打出 %s（已打出 %d 张）。" % [current_round, card["name"], plays_this_round], "69d39b")
	_execute_card(card)
	_clear_pending_choices()
	if _card_is_exhaust(card):
		_log("%s 被消耗，未进入弃牌堆。" % str(card["name"]), "f4c95d")
	else:
		discard.append(str(card["name"]))
	_remove_dead_slimes()
	_check_end_condition()
	if not game_over and not awaiting_reward:
		if max_plays_this_round >= 0 and plays_this_round >= max_plays_this_round and not hand.is_empty():
			_log("粘滞达到上限，剩余手牌被迫弃置。", "f4c95d")
			_discard_remaining_hand()
			_finish_round()
		elif hand.is_empty():
			_finish_round()
	_refresh_all()


func _add_pending_target(slime_id: int) -> void:
	if pending_card_index < 0 or pending_card_index >= hand.size():
		return
	if _find_slime(slime_id).is_empty():
		return
	var card: Dictionary = hand[pending_card_index]
	if pending_targets.has(slime_id):
		_log("不能重复选择相同目标。", "ee6b6e")
		return
	pending_targets.append(slime_id)
	var targets_needed := _card_targets_needed(card)
	if pending_targets.size() >= targets_needed:
		_commit_card(pending_card_index)
	else:
		var remaining := targets_needed - pending_targets.size()
		_log("已选择 #%d，还需 %d 个目标。" % [slime_id, remaining], "f4c95d")
		_refresh_all()


func _cancel_pending_card() -> void:
	if pending_card_index < 0:
		return
	var card_name := str(hand[pending_card_index]["name"]) if pending_card_index < hand.size() else "?"
	pending_card_index = -1
	pending_targets.clear()
	_log("已取消 %s 的目标选择。" % card_name, "93a8b8")
	_refresh_all()


func _end_player_phase() -> void:
	if game_over or awaiting_reward or hand.is_empty():
		return
	var skipped_names := PackedStringArray()
	for card in hand:
		var card_name := str(card["name"])
		skipped_names.append(card_name)
		discard.append(card_name)
	var skipped_count := hand.size()
	hand.clear()
	_log("第 %d 回合：结束玩家阶段，弃掉 %d 张手牌：%s。" % [
		current_round,
		skipped_count,
		", ".join(skipped_names),
	], "93a8b8")
	_finish_round()
	_refresh_all()


func _finish_round() -> void:
	if upcoming_negative != "":
		var negative_card: Dictionary = card_defs[upcoming_negative]
		_log("第 %d 回合负面卡阶段：触发 %s。" % [current_round, upcoming_negative], "f4c95d")
		_execute_card(negative_card)
		upcoming_negative = ""
		_remove_dead_slimes()
		_check_end_condition()
		if game_over or awaiting_reward:
			return
	if skip_status_next:
		skip_status_next = false
		_log("冬眠生效：本回合状态效果不触发。", "82b6e8")
	else:
		_resolve_round_statuses()
		_remove_dead_slimes()
		_check_end_condition()
		if game_over or awaiting_reward:
			return
	if current_round >= MAX_ROUNDS:
		game_over = true
		result_label.text = "%d 回合结束，瓶子没有破裂。" % MAX_ROUNDS
		result_label.add_theme_color_override("font_color", COLOR_RED)
		_log("实验失败：%d 回合后总体积不足。" % MAX_ROUNDS, "ee6b6e")
	else:
		_start_next_round()


func _execute_card(card: Dictionary) -> void:
	CardEffects.execute(self, card)


func _grow_all(amount: float) -> void:
	var ids: Array[int] = []
	for slime in slimes:
		ids.append(int(slime["id"]))
	for slime_id in ids:
		_grow_slime(_find_slime(slime_id), amount)


func _split_all_slimes() -> void:
	var ids := _slime_ids()
	for slime_id in ids:
		_split_slime(_find_slime(slime_id), 2)


func _weaken_random_slimes(amount: int) -> void:
	for index in range(amount):
		if slimes.is_empty():
			return
		var target: Dictionary = slimes[rng.randi_range(0, slimes.size() - 1)]
		target["size"] = float(target["size"]) - 1.0
		_remove_dead_slimes()


func _erode_all(amount: int) -> void:
	for slime in slimes:
		slime["size"] = float(slime["size"]) - float(amount)


func _hazard_amount(card_name: String) -> int:
	var digits := ""
	for index in range(card_name.length()):
		var character := card_name.substr(index, 1)
		if character >= "0" and character <= "9":
			digits += character
	return int(digits) if digits != "" else 1


func _split_by_status_layers(target: Dictionary) -> void:
	if target.is_empty():
		return
	var layers := _status_layer_count(target["statuses"])
	if layers < 2:
		_log("胃胀气需要目标至少携带 2 层状态。", "93a8b8")
		return
	_split_slime(target, layers)


func _discard_exact_remaining_hand(count: int, reason: String) -> bool:
	if hand.size() < count:
		_log("%s需要弃置 %d 张剩余手牌，当前仅有 %d 张。" % [reason, count, hand.size()], "ee6b6e")
		return false
	_discard_remaining_hand(count)
	return true


func _plunder_statuses_into_photosynthesis(target: Dictionary) -> void:
	if target.is_empty():
		return
	var layers := _status_layer_count(target["statuses"])
	if layers <= 0:
		_log("掠夺需要目标携带状态。", "93a8b8")
		return
	target["statuses"].clear()
	_add_status(target, "光合作用", layers)


func _transfer_status_to_secondary(source: Dictionary) -> void:
	if source.is_empty():
		return
	var receiver := _resolve_required_secondary_slime(int(source["id"]))
	if receiver.is_empty():
		_log("基因剥离需要指定 B 目标。", "ee6b6e")
		return
	if _status_level(receiver, "硬化") > 0:
		_log("基因剥离的 B 目标无法携带更多状态。", "ee6b6e")
		return
	var status := pending_status_choice if pending_status_choice != "" else _dominant_status_name(source)
	if status == "" or _status_level(source, status) <= 0:
		_log("基因剥离没有可转移的状态。", "93a8b8")
		return
	var amount := _status_level(source, status)
	if _add_status(receiver, status, amount):
		source["statuses"].erase(status)
		_log("基因剥离将 %s%d 从 #%d 转移到 #%d。" % [
			status,
			amount,
			int(source["id"]),
			int(receiver["id"]),
		], "82b6e8")


func _play_all_consume_from_deck(eater: Dictionary) -> void:
	if eater.is_empty():
		return
	var tagged_cards: Array = []
	var remaining_deck: Array = []
	for card_name in deck:
		var name := str(card_name)
		if _card_has_tag(name, "吞噬"):
			tagged_cards.append(name)
		else:
			remaining_deck.append(card_name)
	if tagged_cards.is_empty():
		_log("减肥没有在抽牌堆中找到带吞噬 tag 的卡。", "93a8b8")
		return
	deck = remaining_deck
	var played := 0
	for card_name in tagged_cards:
		if not card_defs.has(card_name):
			continue
		var current_eater := _find_slime(int(eater["id"]))
		var card: Dictionary = card_defs[card_name]
		var target_mode := str(card.get("target_mode", ""))
		if current_eater.is_empty() and target_mode != "none":
			break
		plays_this_round += 1
		played += 1
		_clear_pending_choices()
		if not current_eater.is_empty():
			selected_slime_id = int(current_eater["id"])
		if target_mode == "pair":
			var victim := _smallest_edible_slime(int(current_eater["id"]))
			if victim.is_empty():
				_log("减肥打出 %s，但没有可吞噬的 B 目标。" % card_name, "93a8b8")
			else:
				pending_secondary_slime_id = int(victim["id"])
				_log("减肥从抽牌堆打出 %s。" % card_name, "82b6e8")
				_execute_card(card)
		else:
			_log("减肥从抽牌堆打出 %s。" % card_name, "82b6e8")
			_execute_card(card)
		if _card_is_exhaust(card):
			_log("%s 被消耗，未进入弃牌堆。" % card_name, "f4c95d")
		else:
			discard.append(card_name)
		_clear_pending_choices()
		_remove_dead_slimes()
		_check_end_condition()
		if game_over or awaiting_reward:
			break
	if played < tagged_cards.size():
		_log("减肥未能打完所有吞噬 tag 卡，实际打出 %d / %d 张。" % [played, tagged_cards.size()], "93a8b8")


func _survival_of_fittest(receiver: Dictionary) -> void:
	if receiver.is_empty():
		return
	var victim := _resolve_required_secondary_slime(int(receiver["id"]))
	if victim.is_empty():
		_log("适者生存需要指定 B 目标。", "ee6b6e")
		return
	if _destroy_slime(victim):
		_add_status(receiver, "成长", 1)


func _recombine_genes(target: Dictionary, created_count: int = 2, created_size: float = 1.0) -> void:
	if target.is_empty():
		return
	var inherited_statuses := _copy_statuses(target["statuses"])
	var target_id := int(target["id"])
	if not _destroy_slime(target):
		return
	var created := 0
	for index in range(maxi(created_count, 0)):
		if not _create_slime(created_size, inherited_statuses).is_empty():
			created += 1
	_log("基因重组消灭 #%d，并创造 %d 个继承状态的 size%s 个体。" % [target_id, created, _format_size(created_size)], "82b6e8")


func _gene_chain_reaction(create_per_layer: int = 1, created_size: float = 1.0) -> void:
	var total_layers := _total_status_layers()
	if total_layers <= 0:
		_log("基因链反应没有找到可响应的状态层。", "93a8b8")
		return
	var requested := total_layers * maxi(create_per_layer, 0)
	var created := _create_slime_copies(requested, created_size, {})
	_log("基因链反应响应 %d 层状态，创造 %d 个 size%s 个体。" % [total_layers, created, _format_size(created_size)], "82b6e8")


func _spore_burst(target: Dictionary) -> void:
	if target.is_empty():
		return
	var target_id := int(target["id"])
	var copied_statuses := _copy_statuses(target["statuses"])
	if not _destroy_slime(target):
		return
	var copied_layers := _status_layer_count(copied_statuses)
	if copied_layers <= 0:
		_log("孢子爆发消灭 #%d，但目标没有状态可分配。" % target_id, "93a8b8")
		return
	var assigned := _distribute_copied_status_layers_randomly(copied_statuses, 2, target_id)
	_log("孢子爆发消灭 #%d，并随机分配 %d/%d 层状态。" % [target_id, assigned, copied_layers * 2], "82b6e8")


func _distribute_copied_status_layers_randomly(source_statuses: Dictionary, copies_per_layer: int, excluded_id: int = -1) -> int:
	var receiver_ids: Array[int] = []
	for slime in slimes:
		if int(slime["id"]) == excluded_id or _status_level(slime, "硬化") > 0:
			continue
		receiver_ids.append(int(slime["id"]))
	if receiver_ids.is_empty() or copies_per_layer <= 0:
		return 0
	var keys := source_statuses.keys()
	keys.sort()
	if keys.has("硬化"):
		keys.erase("硬化")
		keys.append("硬化")
	var assigned := 0
	for key in keys:
		var status := str(key)
		var layers := int(source_statuses.get(status, 0)) * copies_per_layer
		for layer in range(layers):
			receiver_ids = _filter_status_receiver_ids(receiver_ids)
			if receiver_ids.is_empty():
				return assigned
			var receiver_id := int(receiver_ids[rng.randi_range(0, receiver_ids.size() - 1)])
			var receiver := _find_slime(receiver_id)
			if _add_status(receiver, status, 1):
				assigned += 1
				if status == "硬化":
					receiver_ids.erase(receiver_id)
	return assigned


func _filter_status_receiver_ids(receiver_ids: Array[int]) -> Array[int]:
	var filtered: Array[int] = []
	for receiver_id in receiver_ids:
		var receiver := _find_slime(int(receiver_id))
		if receiver.is_empty() or _status_level(receiver, "硬化") > 0:
			continue
		filtered.append(int(receiver_id))
	return filtered


func _grow_slime(slime: Dictionary, amount: float, include_photosynthesis: bool = true) -> void:
	if slime.is_empty() or not _slime_exists(int(slime["id"])) or amount <= 0.0:
		return
	var actual := amount
	if include_photosynthesis:
		actual += float(_status_level(slime, "光合作用"))
	var clean_level := _status_level(slime, "洁净")
	if clean_level > 0 and slime["statuses"].size() < 3:
		actual += float(clean_level)
	slime["size"] = float(slime["size"]) + actual
	_apply_growth_status(slime)
	_apply_inspiration_status(slime)


func _apply_growth_status(slime: Dictionary) -> void:
	if slime.is_empty() or _status_level(slime, "成长") <= 0:
		return
	var candidates: Array = []
	var statuses: Dictionary = slime["statuses"]
	var keys := statuses.keys()
	keys.sort()
	for key in keys:
		var status := str(key)
		if _status_can_stack(status) and int(statuses.get(status, 0)) > 0:
			candidates.append(status)
	if candidates.is_empty():
		return
	for index in range(_status_level(slime, "成长")):
		var status := str(candidates[rng.randi_range(0, candidates.size() - 1)])
		_add_status(slime, status, 1)


func _status_can_stack(status: String) -> bool:
	return not NON_STACKING_STATUSES.has(status)


func _apply_inspiration_status(slime: Dictionary) -> void:
	if slime.is_empty() or _status_level(slime, "灵感") <= 0:
		return
	if int(slime.get("inspiration_cooldown", 0)) > 0:
		return
	slime["inspiration_cooldown"] = 1
	if _draw_card_to_hand():
		_log("灵感触发：#%d 增长后抽取 1 张牌。" % int(slime["id"]), "82b6e8")
	else:
		_log("灵感触发，但抽牌堆为空。", "93a8b8")


func _tick_status_cooldowns() -> void:
	for slime in slimes:
		var cooldown := int(slime.get("inspiration_cooldown", 0))
		if cooldown > 0:
			slime["inspiration_cooldown"] = cooldown - 1


func _split_slime(slime: Dictionary, parts: int) -> Array:
	if slime.is_empty() or parts < 2 or not _slime_exists(int(slime["id"])):
		return []
	parts = mini(parts, MAX_SLIMES - slimes.size() + 1)
	if parts < 2:
		_log("个体数量已达上限，无法继续分裂。", "ee6b6e")
		return []
	var original_statuses := _copy_statuses(slime["statuses"])
	var fragment_count := _status_level(slime, "碎片")
	var piece_size := float(slime["size"]) / float(parts)
	var split_statuses := _clone_statuses_for_parts(original_statuses, parts) if _status_level(slime, "基因克隆") > 0 else _distribute_statuses(original_statuses, parts)
	var pieces: Array = [slime]
	slime["size"] = piece_size
	slime["statuses"] = split_statuses[0]
	for index in range(1, parts):
		pieces.append(_create_slime(piece_size, split_statuses[index]))
	for index in range(fragment_count):
		if slimes.size() >= MAX_SLIMES:
			break
		pieces.append(_create_slime(1.0, {}))
	return pieces


func _distribute_statuses(statuses: Dictionary, parts: int) -> Array:
	var result: Array = []
	for index in range(parts):
		result.append({})
	var keys := statuses.keys()
	keys.sort()
	for key in keys:
		var status := str(key)
		var level := int(statuses[key])
		for layer in range(level):
			var target_index := layer % parts
			result[target_index][status] = int(result[target_index].get(status, 0)) + 1
	return result


func _clone_statuses_for_parts(statuses: Dictionary, parts: int) -> Array:
	var result: Array = []
	for index in range(parts):
		result.append(_copy_statuses(statuses))
	return result


func _merge_all() -> void:
	if slimes.size() < 2:
		return
	var eater := _largest_slime()
	var victim_ids: Array[int] = []
	for slime in slimes:
		if int(slime["id"]) != int(eater["id"]) and _status_level(slime, "硬化") <= 0:
			victim_ids.append(int(slime["id"]))
	for victim_id in victim_ids:
		var victim := _find_slime(victim_id)
		if not victim.is_empty():
			_consume(eater, victim)
	if not eater.is_empty():
		selected_slime_id = int(eater["id"])


func _consume_smallest_with(eater: Dictionary) -> bool:
	if eater.is_empty():
		return false
	var victim := _smallest_edible_slime(int(eater["id"]))
	if victim.is_empty():
		_log("没有可吞噬的其他个体。", "ee6b6e")
		return false
	return _consume(eater, victim)


func _consume_chosen_with(eater: Dictionary) -> bool:
	if eater.is_empty():
		return false
	var victim := _resolve_required_secondary_slime(int(eater["id"]))
	if victim.is_empty():
		_log("需要指定不同的 B 目标。", "ee6b6e")
		return false
	return _consume(eater, victim)


func _rob_chosen_with(eater: Dictionary, extra_layers: int = 1) -> bool:
	if eater.is_empty():
		return false
	var victim := _resolve_required_secondary_slime(int(eater["id"]))
	if victim.is_empty():
		_log("抢掠需要指定不同的 B 目标。", "ee6b6e")
		return false
	var victim_statuses := _copy_statuses(victim["statuses"])
	if not _consume(eater, victim):
		return false
	if victim_statuses.is_empty():
		_log("抢掠吞噬的目标没有状态可额外复制。", "93a8b8")
		return true
	for status in victim_statuses.keys():
		_add_status(eater, str(status), extra_layers)
	return true


func _resolve_required_secondary_slime(primary_id: int) -> Dictionary:
	if pending_secondary_slime_id <= 0:
		_log("双目标牌需要先指定 B 目标。", "ee6b6e")
		return {}
	if not _secondary_target_is_valid(primary_id, pending_secondary_slime_id):
		return {}
	return _find_slime(pending_secondary_slime_id)


func _secondary_target_is_valid(primary_id: int, secondary_id: int) -> bool:
	if secondary_id <= 0:
		_log("双目标牌需要指定 B 目标。", "ee6b6e")
		return false
	if secondary_id == primary_id:
		_log("B 目标不能与 A 目标相同。", "ee6b6e")
		return false
	if _find_slime(secondary_id).is_empty():
		_log("B 目标 #%d 不存在。" % secondary_id, "ee6b6e")
		return false
	return true


func _consume(eater: Dictionary, victim: Dictionary) -> bool:
	if eater.is_empty() or victim.is_empty() or eater == victim:
		return false
	if _status_level(victim, "硬化") > 0:
		_log("硬化个体无法被吞噬。", "ee6b6e")
		return false
	var victim_size := float(victim["size"])
	var victim_statuses := _copy_statuses(victim["statuses"])
	var victim_had_status := _status_layer_count(victim_statuses) > 0
	var victim_id := int(victim["id"])
	eater["size"] = float(eater["size"]) + victim_size
	slimes.erase(victim)
	slimes_died_this_round += 1
	if selected_slime_id == victim_id:
		selected_slime_id = int(eater["id"]) if _slime_exists(int(eater["id"])) else -1
	if _status_level(eater, "硬化") <= 0:
		for status in victim_statuses.keys():
			_add_status(eater, str(status), int(victim_statuses[status]))
	var victim_obesity := int(victim_statuses.get("肥胖", 0))
	if victim_obesity > 0:
		_create_slime(float(victim_obesity), {})
	if _status_level(eater, "胃袋") > 0:
		_add_status(eater, "肥胖", 1)
	var greed := _status_level(eater, "贪婪")
	if greed > 0 and victim_had_status:
		_grow_slime(eater, float(greed))
	_apply_death_triggers(victim_statuses, victim_id)
	return true


func _destroy_slime(slime: Dictionary, sacrifice_multiplier: int = 1) -> bool:
	if slime.is_empty() or not _slime_exists(int(slime["id"])):
		return false
	var destroyed_id := int(slime["id"])
	var victim_statuses := _copy_statuses(slime["statuses"])
	slimes.erase(slime)
	slimes_died_this_round += 1
	if selected_slime_id == destroyed_id:
		var next_target := _largest_slime()
		selected_slime_id = -1 if next_target.is_empty() else int(next_target["id"])
	_apply_death_triggers(victim_statuses, destroyed_id, sacrifice_multiplier)
	return true


func _apply_death_triggers(victim_statuses: Dictionary, victim_id: int, sacrifice_multiplier: int = 1) -> void:
	var sacrifice := int(victim_statuses.get("牺牲", 0)) * maxi(sacrifice_multiplier, 0)
	if sacrifice > 0:
		_grow_all(float(sacrifice))
	_trigger_elegy_growth(victim_id)
	if int(victim_statuses.get("遗产", 0)) > 0:
		_copy_legacy_statuses_to_random_survivor(victim_statuses, victim_id)


func _trigger_elegy_growth(victim_id: int) -> void:
	var elegy_ids: Array[int] = []
	for slime in slimes:
		if int(slime["id"]) != victim_id and _status_level(slime, "挽歌") > 0:
			elegy_ids.append(int(slime["id"]))
	for slime_id in elegy_ids:
		var slime := _find_slime(slime_id)
		if not slime.is_empty():
			_grow_slime(slime, float(_status_level(slime, "挽歌")))


func _copy_legacy_statuses_to_random_survivor(source_statuses: Dictionary, excluded_id: int = -1) -> bool:
	var candidates: Array[int] = []
	for slime in slimes:
		if int(slime["id"]) == excluded_id or _status_level(slime, "硬化") > 0:
			continue
		candidates.append(int(slime["id"]))
	if candidates.is_empty():
		_log("遗产触发，但没有可继承状态的存活个体。", "93a8b8")
		return false
	var receiver := _find_slime(candidates[rng.randi_range(0, candidates.size() - 1)])
	var copied := _grant_copied_statuses(receiver, source_statuses)
	_log("遗产触发：#%d 继承了 %d 种状态。" % [int(receiver["id"]), copied], "82b6e8")
	return copied > 0


func _grant_copied_statuses(receiver: Dictionary, source_statuses: Dictionary) -> int:
	if receiver.is_empty() or _status_level(receiver, "硬化") > 0:
		return 0
	var receiver_statuses: Dictionary = receiver["statuses"]
	var keys := source_statuses.keys()
	keys.sort()
	if keys.has("硬化"):
		keys.erase("硬化")
		keys.append("硬化")
	var copied := 0
	for key in keys:
		var status := str(key)
		var amount := int(source_statuses.get(status, 0))
		if amount <= 0:
			continue
		var was_new := int(receiver_statuses.get(status, 0)) <= 0
		var allergy := int(receiver_statuses.get("过敏", 0))
		if not _status_can_stack(status):
			receiver_statuses[status] = 1
		else:
			receiver_statuses[status] = int(receiver_statuses.get(status, 0)) + amount
		if was_new and allergy > 0 and status != "过敏":
			receiver["size"] = float(receiver["size"]) - float(allergy)
		if was_new:
			copied += 1
			_publish_status_added(int(receiver["id"]), status, amount, true)
	return copied


func _destroy_target_and_draw(target: Dictionary, draw_count: int = 1) -> void:
	var destroyed_id := -1 if target.is_empty() else int(target["id"])
	if not _destroy_slime(target):
		return
	var drawn := _draw_cards_to_hand(draw_count)
	if drawn > 0:
		_log("紧急避险消灭 #%d，并抽取 %d 张牌。" % [destroyed_id, drawn], "82b6e8")
	else:
		_log("紧急避险消灭 #%d，但牌库为空。" % destroyed_id, "93a8b8")


func _draw_cards_to_hand(count: int) -> int:
	var drawn := 0
	for index in range(count):
		if _draw_card_to_hand():
			drawn += 1
		else:
			break
	if drawn < count:
		_log("牌库不足，实际抽取 %d 张牌。" % drawn, "93a8b8")
	return drawn


func _draw_and_execute_from_deck(count: int) -> int:
	var played := 0
	for index in range(count):
		var card_name := _draw_card_name()
		if card_name == "":
			break
		if not card_defs.has(card_name):
			continue
		plays_this_round += 1
		played += 1
		_log("复仇从抽牌堆打出 %s。" % card_name, "82b6e8")
		_clear_pending_choices()
		var card: Dictionary = card_defs[card_name]
		_execute_card(card)
		if _card_is_exhaust(card):
			_log("%s 被消耗，未进入弃牌堆。" % card_name, "f4c95d")
		else:
			discard.append(card_name)
		_remove_dead_slimes()
		_check_end_condition()
		if game_over or awaiting_reward:
			break
	if played < count:
		_log("复仇未能打满 %d 张，实际打出 %d 张。" % [count, played], "93a8b8")
	return played


func _discard_remaining_hand(limit: int = -1) -> int:
	var discarded_names := PackedStringArray()
	var count := hand.size() if limit < 0 else mini(limit, hand.size())
	for index in range(count):
		var card_name := str(hand[index]["name"])
		discarded_names.append(card_name)
		discard.append(card_name)
	for index in range(count):
		hand.remove_at(0)
	if count > 0:
		_log("弃置 %d 张剩余手牌：%s。" % [count, ", ".join(discarded_names)], "93a8b8")
	return count


func _harvest_size_one(max_size: float = 1.0, growth_per_destroyed: float = 2.0) -> void:
	var target_ids: Array[int] = []
	for slime in slimes:
		if float(slime["size"]) <= max_size:
			target_ids.append(int(slime["id"]))
	var destroyed := 0
	for slime_id in target_ids:
		if _destroy_slime(_find_slime(slime_id)):
			destroyed += 1
	if destroyed <= 0:
		_log("收割没有找到 size<=%s 个体。" % _format_size(max_size), "93a8b8")
		return
	var receiver := _largest_slime()
	if not receiver.is_empty():
		_grow_slime(receiver, float(destroyed) * growth_per_destroyed)


func _destroy_largest_and_grow_others(growth_amount: float = 2.0) -> void:
	var victim := _largest_slime()
	if victim.is_empty():
		return
	if _destroy_slime(victim):
		_grow_all(growth_amount)


func _exchange_reaction(source: Dictionary, loss_amount: float = 5.0, growth_amount: float = 5.0) -> void:
	if source.is_empty():
		return
	var receiver := _resolve_required_secondary_slime(int(source["id"]))
	if receiver.is_empty():
		_log("置换反应需要指定 B 目标。", "ee6b6e")
		return
	source["size"] = float(source["size"]) - loss_amount
	_grow_slime(receiver, growth_amount)


func _overload_target(target: Dictionary, multiplier: float = 2.0) -> void:
	if target.is_empty():
		return
	var layers := _status_layer_count(target["statuses"])
	if layers <= 0:
		_log("超载需要目标携带状态。", "93a8b8")
		return
	_grow_slime(target, float(layers) * multiplier)


func _shear_target(target: Dictionary, loss_amount: float = 6.0, draw_count: int = 2) -> void:
	if target.is_empty():
		return
	target["size"] = float(target["size"]) - loss_amount
	_draw_cards_to_hand(draw_count)


func _terminal_swelling(target: Dictionary, growth_per_layer: float = 1.0) -> void:
	if target.is_empty():
		return
	var sacrifice_layers := _sacrifice_layer_count()
	if sacrifice_layers <= 0:
		_log("临终膨胀没有找到牺牲层数。", "93a8b8")
		return
	_grow_slime(target, float(sacrifice_layers) * growth_per_layer)


func _grant_sacrifice_to_size_one(max_size: float = 1.0, amount: int = 1) -> void:
	var granted := 0
	for slime in slimes:
		if float(slime["size"]) <= max_size:
			if _add_status(slime, "牺牲", amount):
				granted += 1
	if granted <= 0:
		_log("遗嘱没有找到 size<=%s 个体。" % _format_size(max_size), "93a8b8")


func _trigger_all_statuses_once(target: Dictionary) -> void:
	if target.is_empty() or not _slime_exists(int(target["id"])):
		return
	var target_id := int(target["id"])
	var statuses := _copy_statuses(target["statuses"])
	if statuses.is_empty():
		_log("引爆需要目标携带状态。", "93a8b8")
		return
	var photosynthesis := int(statuses.get("光合作用", 0))
	if photosynthesis > 0:
		_grow_slime(_find_slime(target_id), float(photosynthesis), false)
	var sacrifice := int(statuses.get("牺牲", 0))
	if sacrifice > 0:
		_grow_all(float(sacrifice))
	var inspiration_target := _find_slime(target_id)
	if int(statuses.get("灵感", 0)) > 0 and not inspiration_target.is_empty():
		_apply_inspiration_status(inspiration_target)
	if int(statuses.get("遗产", 0)) > 0:
		_copy_legacy_statuses_to_random_survivor(statuses, target_id)
	var elegy_target := _find_slime(target_id)
	if int(statuses.get("挽歌", 0)) > 0 and not elegy_target.is_empty():
		_grow_slime(elegy_target, float(statuses.get("挽歌", 0)))
	var obesity := int(statuses.get("肥胖", 0))
	if obesity > 0:
		_create_slime(float(obesity), {})
	var stomach_target := _find_slime(target_id)
	if int(statuses.get("胃袋", 0)) > 0 and not stomach_target.is_empty():
		_add_status(stomach_target, "肥胖", 1)
	var cleanliness := int(statuses.get("洁净", 0))
	var clean_target := _find_slime(target_id)
	if cleanliness > 0 and not clean_target.is_empty() and clean_target["statuses"].size() < 3:
		_grow_slime(clean_target, float(cleanliness))
	var corrosion := int(statuses.get("腐蚀", 0))
	var parasite := int(statuses.get("寄生", 0))
	var decay_target := _find_slime(target_id)
	if not decay_target.is_empty():
		if corrosion > 0:
			decay_target["size"] = float(decay_target["size"]) - float(corrosion)
		if parasite > 0:
			decay_target["size"] = float(decay_target["size"]) - float(parasite)
			_create_slime(1.0, {})
	_resolve_contagion([target_id])
	_resolve_hunger([target_id])


func _sacrifice_layer_count() -> int:
	var total := 0
	for slime in slimes:
		total += _status_level(slime, "牺牲")
	return total


func _dissect_target(target: Dictionary) -> void:
	if target.is_empty():
		return
	var status_types: int = target["statuses"].size()
	if status_types <= 0:
		_log("解刨需要目标携带至少 1 种状态。", "93a8b8")
		return
	if _destroy_slime(target):
		_draw_cards_to_hand(status_types)


func _revenge_from_target(target: Dictionary) -> void:
	var count := maxi(1, pending_action_count)
	var targets: Array[int] = []
	if not target.is_empty():
		targets.append(int(target["id"]))
	for slime in slimes:
		if targets.size() >= count:
			break
		var slime_id := int(slime["id"])
		if not targets.has(slime_id):
			targets.append(slime_id)
	var destroyed := 0
	for slime_id in targets:
		if destroyed >= count:
			break
		if _destroy_slime(_find_slime(slime_id)):
			destroyed += 1
	if destroyed > 0:
		_draw_and_execute_from_deck(destroyed)
	else:
		_log("复仇没有成功消灭目标。", "93a8b8")


func _destroy_all_with_status(status: String) -> int:
	var target_ids: Array[int] = []
	for slime in slimes:
		if _status_level(slime, status) > 0:
			target_ids.append(int(slime["id"]))
	var destroyed := 0
	for slime_id in target_ids:
		if _destroy_slime(_find_slime(slime_id)):
			destroyed += 1
	if destroyed <= 0:
		_log("没有携带 %s 的个体可消灭。" % status, "93a8b8")
	return destroyed


func _convert_statuses_to_sacrifice(target: Dictionary) -> void:
	if target.is_empty():
		return
	var layers := _status_layer_count(target["statuses"])
	if layers <= 0:
		_log("异常转移需要目标携带状态。", "93a8b8")
		return
	target["statuses"].clear()
	target["statuses"]["牺牲"] = layers


func _destroy_slimes_by_size(max_size: float) -> int:
	var target_ids: Array[int] = []
	for slime in slimes:
		if float(slime["size"]) <= max_size:
			target_ids.append(int(slime["id"]))
	var destroyed := 0
	for slime_id in target_ids:
		if _destroy_slime(_find_slime(slime_id)):
			destroyed += 1
	if destroyed <= 0:
		_log("没有 size<=%s 的个体可消灭。" % _format_size(max_size), "93a8b8")
	return destroyed


func _whale_fall(sacrifice_amount: int = 1) -> void:
	var largest := _largest_slime()
	if largest.is_empty():
		return
	if _destroy_slime(largest):
		for slime in slimes:
			_add_status(slime, "牺牲", sacrifice_amount)


func _fertile_nutrients(amount: int = 1) -> void:
	var largest := _largest_slime()
	if largest.is_empty():
		return
	var destroyed_id := int(largest["id"])
	if not _destroy_slime(largest):
		return
	var granted := 0
	for slime in slimes:
		if _add_status(slime, "光合作用", amount):
			granted += 1
	_log("肥沃养分消灭 #%d，并为 %d 个幸存个体注入光合作用%d。" % [destroyed_id, granted, amount], "82b6e8")


func _death_judgement() -> void:
	if slimes_died_this_round <= 0:
		_log("死亡审判未发现本回合死亡。", "93a8b8")
		return
	for slime in slimes:
		slime["size"] = float(slime["size"]) - 1.0


func _resolve_round_statuses() -> void:
	var snapshot_ids := _slime_ids()
	for slime_id in snapshot_ids:
		var slime := _find_slime(slime_id)
		if slime.is_empty():
			continue
		var corrosion := _status_level(slime, "腐蚀")
		if corrosion > 0:
			slime["size"] = float(slime["size"]) - float(corrosion)
		var parasite := _status_level(slime, "寄生")
		if parasite > 0:
			slime["size"] = float(slime["size"]) - float(parasite)
			_create_slime(1.0, {})
	_remove_dead_slimes()
	_resolve_contagion(snapshot_ids)
	_resolve_hunger(snapshot_ids)


func _resolve_contagion(snapshot_ids: Array) -> void:
	for slime_id in snapshot_ids:
		var slime := _find_slime(slime_id)
		if slime.is_empty() or _status_level(slime, "传染") <= 0:
			continue
		var transferable := _copyable_statuses_on(slime)
		if transferable.is_empty() or slimes.size() < 2:
			continue
		var other_ids: Array[int] = []
		for other in slimes:
			if int(other["id"]) != slime_id:
				other_ids.append(int(other["id"]))
		if other_ids.is_empty():
			continue
		var status := str(transferable[rng.randi_range(0, transferable.size() - 1)])
		var target := _find_slime(other_ids[rng.randi_range(0, other_ids.size() - 1)])
		_add_status(target, status, 1)


func _resolve_hunger(snapshot_ids: Array) -> void:
	for slime_id in snapshot_ids:
		var slime := _find_slime(slime_id)
		if slime.is_empty():
			continue
		var hunger := _status_level(slime, "饥饿")
		for index in range(hunger):
			var victim := _smallest_edible_slime(slime_id)
			if victim.is_empty():
				slime["size"] = float(slime["size"]) - float((hunger - index) * 3)
				break
			_consume(slime, victim)
			if slime.is_empty() or not _slime_exists(slime_id):
				break


func _add_status(slime: Dictionary, status: String, amount: int = 1) -> bool:
	if slime.is_empty() or amount <= 0 or not _slime_exists(int(slime["id"])):
		return false
	if _status_level(slime, "硬化") > 0:
		return false
	if _status_level(slime, "蒲公英") > 0 and HARMFUL_STATUSES.has(status):
		_create_slime(1.0, {status: amount})
		_log("蒲公英把 %s%d 分离到新的 size1 个体。" % [status, amount], "f4c95d")
		return true
	var statuses: Dictionary = slime["statuses"]
	var was_new := int(statuses.get(status, 0)) <= 0
	var allergy := int(statuses.get("过敏", 0))
	if not _status_can_stack(status):
		statuses[status] = 1
	else:
		statuses[status] = int(statuses.get(status, 0)) + amount
	if was_new and allergy > 0 and status != "过敏":
		slime["size"] = float(slime["size"]) - float(allergy)
	if was_new:
		_publish_status_added(int(slime["id"]), status, amount, true)
	return true


func _publish_status_added(source_id: int, status: String, amount: int, was_new: bool) -> void:
	_publish_game_event("status_added", {
		"slime_id": source_id,
		"status": status,
		"amount": amount,
		"was_new": was_new,
	})


func _remove_one_status(slime: Dictionary) -> bool:
	if slime.is_empty() or _status_layer_count(slime["statuses"]) == 0:
		return false
	var statuses: Dictionary = slime["statuses"]
	var keys := statuses.keys()
	keys.sort()
	var status := str(keys[0])
	statuses[status] = int(statuses[status]) - 1
	if int(statuses[status]) <= 0:
		statuses.erase(status)
	return true


func _purify_all(create_per_layer: int = 1, created_size: float = 1.0) -> void:
	var removed_layers := 0
	for slime in slimes:
		removed_layers += _status_layer_count(slime["statuses"])
		slime["statuses"].clear()
	for index in range(removed_layers * maxi(create_per_layer, 0)):
		if slimes.size() >= MAX_SLIMES:
			break
		_create_slime(created_size, {})


func _infect_from_target(target: Dictionary, amount: int = 1) -> void:
	if target.is_empty():
		return
	var status := pending_status_choice if pending_status_choice != "" else _dominant_status_name(target)
	if status == "":
		_log("感染没有可复制的状态。", "93a8b8")
		return
	if _status_level(target, status) <= 0:
		_log("感染目标没有状态 %s。" % status, "ee6b6e")
		return
	for slime in slimes:
		if int(slime["id"]) != int(target["id"]):
			_add_status(slime, status, amount)


func _compress_from_target(source: Dictionary) -> void:
	if source.is_empty():
		return
	var receiver := _largest_other_slime(int(source["id"]))
	if receiver.is_empty():
		_log("压缩没有可接收的其他个体。", "ee6b6e")
		return
	var amount := float(source["size"]) * 0.5
	source["size"] = float(source["size"]) - amount
	receiver["size"] = float(receiver["size"]) + amount


func _graft_from_target(source: Dictionary) -> void:
	if source.is_empty() or _status_layer_count(source["statuses"]) == 0:
		_log("嫁接没有可转移的状态。", "93a8b8")
		return
	var receiver := _largest_other_slime(int(source["id"]))
	if receiver.is_empty() or _status_level(receiver, "硬化") > 0:
		_log("嫁接没有可携带状态的其他个体。", "ee6b6e")
		return
	var statuses := _copy_statuses(source["statuses"])
	for status in statuses.keys():
		_add_status(receiver, str(status), int(statuses[status]))
	source["statuses"].clear()


func _flatten_sizes() -> void:
	if slimes.is_empty():
		return
	var average := _total_size() / float(slimes.size())
	for slime in slimes:
		slime["size"] = average


func _swap_largest_and_smallest_statuses() -> void:
	if slimes.size() < 2:
		return
	var largest := _largest_slime()
	var smallest := _smallest_slime()
	if largest.is_empty() or smallest.is_empty() or largest == smallest:
		return
	var largest_statuses := _copy_statuses(largest["statuses"])
	largest["statuses"] = _copy_statuses(smallest["statuses"])
	smallest["statuses"] = largest_statuses


func _remove_dead_slimes() -> void:
	var survivors: Array = []
	var casualties: Array = []
	for slime in slimes:
		if float(slime["size"]) > 0.0:
			survivors.append(slime)
		else:
			casualties.append(slime)
	slimes = survivors
	for slime in casualties:
		slimes_died_this_round += 1
		_apply_death_triggers(_copy_statuses(slime["statuses"]), int(slime["id"]))
	if not _find_slime(selected_slime_id).is_empty():
		return
	var next_target := _largest_slime()
	selected_slime_id = -1 if next_target.is_empty() else int(next_target["id"])


func _check_end_condition() -> void:
	if slimes.is_empty():
		game_over = true
		result_label.text = "实验失败：史莱姆全部消失。"
		result_label.add_theme_color_override("font_color", COLOR_RED)
		_log("实验终止。", "ee6b6e")
	elif not awaiting_reward and _total_size() >= target_size:
		_complete_battle()
	else:
		result_label.text = ""


func _complete_battle() -> void:
	var battle_number := current_battle_index + 1
	_log("第 %d 关胜利：总体积突破瓶压上限。" % battle_number, "f4c95d")
	gold += GOLD_PER_BATTLE
	_log("获得金币：+%d（当前 %d）。" % [GOLD_PER_BATTLE, gold], "f4c95d")
	if current_battle_index >= GameData.battle_count() - 1:
		game_over = true
		result_label.text = "全部关卡完成！瓶子破裂。"
		result_label.add_theme_color_override("font_color", COLOR_YELLOW)
		return
	noncombat_events_remaining = NONCOMBAT_EVENTS_AFTER_BATTLE
	_start_noncombat_event(battle_number)


func _start_noncombat_event(battle_number: int) -> void:
	awaiting_reward = true
	reward_stage = REWARD_STAGE_TYPE
	reward_context_battle_number = battle_number
	var event_index := NONCOMBAT_EVENTS_AFTER_BATTLE - noncombat_events_remaining + 1
	reward_context_event_group = _reward_event_group_for_index(event_index)
	reward_context_tag = ""
	reward_choices = _generate_reward_type_choices()
	result_label.text = "第 %d 关胜利！选择非战斗事件 %d/%d。" % [
		battle_number,
		event_index,
		NONCOMBAT_EVENTS_AFTER_BATTLE,
	]
	result_label.add_theme_color_override("font_color", COLOR_YELLOW)
	_log("生成%s非战斗事件 %d/%d 三选一：%s。" % [
		_reward_event_group_name(),
		event_index,
		NONCOMBAT_EVENTS_AFTER_BATTLE,
		_reward_choice_names(reward_choices),
	], "f4c95d")


func _generate_reward_type_choices() -> Array:
	var choices: Array = []
	var pattern := _roll_reward_event_pattern()
	for raw_kind in pattern:
		var choice := _make_reward_event_choice(str(raw_kind), choices)
		if not choice.is_empty():
			choices.append(choice)
	while choices.size() < 3:
		var appended := false
		for fallback_kind in _reward_event_fallback_kinds():
			var choice := _make_reward_event_choice(str(fallback_kind), choices)
			if choice.is_empty():
				continue
			choices.append(choice)
			appended = true
			break
		if not appended:
			break
	return choices


func _reward_event_group_for_index(event_index: int) -> int:
	return REWARD_EVENT_GROUP_FIRST if event_index <= 1 else REWARD_EVENT_GROUP_SECOND


func _reward_event_group_name(group: int = -1) -> String:
	if group < 0:
		group = reward_context_event_group
	match group:
		REWARD_EVENT_GROUP_FIRST:
			return "第一组"
		REWARD_EVENT_GROUP_SECOND:
			return "第二组"
	return "未分组"


func _roll_reward_event_pattern() -> Array:
	var patterns := REWARD_FIRST_EVENT_PATTERNS if reward_context_event_group == REWARD_EVENT_GROUP_FIRST else REWARD_SECOND_EVENT_PATTERNS
	if patterns.is_empty():
		return []
	return patterns[rng.randi_range(0, patterns.size() - 1)].duplicate()


func _reward_event_fallback_kinds() -> Array:
	if reward_context_event_group == REWARD_EVENT_GROUP_FIRST:
		return [REWARD_STAGE_GAIN, REWARD_KIND_GOLD, REWARD_STAGE_SHOP]
	return [REWARD_STAGE_SHOP, REWARD_KIND_GOLD, REWARD_KIND_RANDOM_EVENT, REWARD_STAGE_UPGRADE, REWARD_STAGE_REMOVE, REWARD_STAGE_SLIME_UPGRADE, REWARD_STAGE_GAIN]


func _resolvable_random_event_kinds() -> Array:
	var result: Array = []
	for kind in REWARD_RANDOM_EVENT_KINDS:
		if _reward_event_can_resolve(str(kind), ""):
			result.append(str(kind))
	return result


func _roll_random_event_choice() -> Dictionary:
	var kinds := _resolvable_random_event_kinds()
	while not kinds.is_empty():
		var kind_index := rng.randi_range(0, kinds.size() - 1)
		var kind := str(kinds[kind_index])
		kinds.remove_at(kind_index)
		var choice := _make_reward_event_choice(kind, [])
		if not choice.is_empty():
			return choice
	return {}


func _make_reward_event_choice(kind: String, existing_choices: Array) -> Dictionary:
	if not _reward_event_can_resolve(kind, ""):
		return {}
	var tag := _roll_reward_tag_for_kind(kind, existing_choices)
	if tag == "" and _reward_event_uses_tag(kind):
		if _reward_event_choice_exists(existing_choices, kind, ""):
			return {}
	return {
		"kind": kind,
		"name": _reward_event_name(kind, tag),
		"description": _reward_event_description(kind, tag),
		"tooltip": _reward_event_tooltip(kind, tag),
		"tag": tag,
	}


func _reward_event_uses_tag(kind: String) -> bool:
	return kind == REWARD_STAGE_GAIN or kind == REWARD_STAGE_UPGRADE or kind == REWARD_STAGE_SHOP


func _roll_reward_tag_for_kind(kind: String, existing_choices: Array) -> String:
	if not _reward_event_uses_tag(kind):
		return ""
	var tags := _available_reward_tags_for_kind(kind)
	while not tags.is_empty():
		var tag_index := rng.randi_range(0, tags.size() - 1)
		var tag := str(tags[tag_index])
		tags.remove_at(tag_index)
		if not _reward_event_choice_exists(existing_choices, kind, tag):
			return tag
	return ""


func _available_reward_tags_for_kind(kind: String) -> Array:
	var tags: Array = []
	for tag in REWARD_TAG_POOL:
		if _reward_event_can_resolve(kind, str(tag)):
			tags.append(str(tag))
	return tags


func _reward_event_can_resolve(kind: String, tag: String) -> bool:
	match kind:
		REWARD_STAGE_GAIN:
			var minimum := 3 if tag != "" else 1
			return _candidate_reward_card_names("", tag, []).size() >= minimum
		REWARD_STAGE_UPGRADE:
			return not _upgrade_candidates(tag).is_empty()
		REWARD_STAGE_REMOVE:
			return not run_deck.is_empty()
		REWARD_STAGE_SHOP:
			var minimum := SHOP_CARD_SLOTS if tag != "" else 1
			return _candidate_reward_card_names("", tag, []).size() >= minimum
		REWARD_KIND_RANDOM_EVENT:
			return not _resolvable_random_event_kinds().is_empty()
		REWARD_KIND_GOLD, REWARD_STAGE_SLIME_UPGRADE:
			return true
	return false


func _reward_event_choice_exists(choices: Array, kind: String, tag: String) -> bool:
	for choice in choices:
		if typeof(choice) != TYPE_DICTIONARY:
			continue
		if str(choice.get("kind", "")) == kind and str(choice.get("tag", "")) == tag:
			return true
	return false


func _reward_event_name(kind: String, tag: String) -> String:
	var prefix := "%s" % tag if tag != "" else ""
	match kind:
		REWARD_STAGE_GAIN:
			return "%s卡牌包" % prefix
		REWARD_STAGE_UPGRADE:
			return "%s升级包" % prefix
		REWARD_STAGE_REMOVE:
			return "删牌"
		REWARD_STAGE_SHOP:
			return "%s商店" % prefix
		REWARD_KIND_GOLD:
			return "获得金币"
		REWARD_KIND_RANDOM_EVENT:
			return "随机事件"
		REWARD_STAGE_SLIME_UPGRADE:
			return "初始史莱姆升级"
	return "未知事件"


func _reward_event_description(kind: String, tag: String) -> String:
	var tag_text := "带有【%s】tag 的" % tag if tag != "" else ""
	match kind:
		REWARD_STAGE_GAIN:
			return "从%s卡牌中生成 3 张，选择 1 张加入卡组。" % tag_text
		REWARD_STAGE_UPGRADE:
			return "从当前卡组%s可改数字的牌中随机展示 3 张，选择一个数字 +1 或 -1。" % tag_text
		REWARD_STAGE_REMOVE:
			return "从当前卡组中任意移除 1 张牌。"
		REWARD_STAGE_SHOP:
			return "进入%s商店：货架卡牌按 tag 过滤，可购买、刷新或付费删卡。" % tag_text
		REWARD_KIND_GOLD:
			return "立即获得 %d 金币，然后继续时间线。" % GOLD_PER_EVENT
		REWARD_KIND_RANDOM_EVENT:
			return "进入后从商店、升级包、删牌、金币、初始史莱姆升级中确定 1 项。"
		REWARD_STAGE_SLIME_UPGRADE:
			return "强化之后每场战斗的初始史莱姆。"
	return ""


func _reward_event_tooltip(kind: String, tag: String) -> String:
	if tag == "":
		return _reward_event_description(kind, tag)
	return "%s\n过滤 tag：%s" % [_reward_event_description(kind, tag), tag]


func _generate_card_reward_choices(battle_number: int, tag: String = "") -> Array:
	var choices: Array = []
	var attempts := 0
	while choices.size() < 3 and attempts < 120:
		attempts += 1
		var rarity := GameData.roll_reward_rarity(battle_number, rng)
		var card_name := _random_reward_card(rarity, choices, tag)
		if card_name == "":
			card_name = _random_reward_card("", choices, tag)
		if card_name == "" and tag != "":
			card_name = _random_reward_card("", choices, "")
		if card_name != "":
			choices.append({
				"kind": REWARD_STAGE_GAIN,
				"card_name": card_name,
				"tag": tag,
			})
	return choices


func _random_reward_card(rarity: String, excluded: Array, tag: String = "") -> String:
	var pool := _candidate_reward_card_names(rarity, tag, excluded)
	if pool.is_empty():
		return ""
	return str(pool[rng.randi_range(0, pool.size() - 1)])


func _candidate_reward_card_names(rarity: String, tag: String, excluded: Array) -> Array:
	var pool: Array = []
	for card_name in GameData.player_deck():
		if _reward_choices_have_card(excluded, str(card_name)):
			continue
		if not card_defs.has(card_name):
			continue
		if rarity != "" and str(card_defs[card_name].get("rarity", "")) != rarity:
			continue
		if tag != "" and not _card_has_tag(str(card_name), tag):
			continue
		pool.append(card_name)
	return pool


func _card_has_tag(card_name: String, tag: String) -> bool:
	if tag == "":
		return true
	if not card_defs.has(card_name):
		return false
	var tags: Array = card_defs[card_name].get("tags", [])
	return tags.has(tag)


func _reward_choices_have_card(choices: Array, card_name: String) -> bool:
	for choice in choices:
		if typeof(choice) == TYPE_DICTIONARY and str(choice.get("card_name", "")) == card_name:
			return true
		if str(choice) == card_name:
			return true
	return false


func _generate_upgrade_reward_choices(tag: String = "") -> Array:
	var candidates := _upgrade_candidates(tag)
	var choices: Array = []
	while choices.size() < 3 and not candidates.is_empty():
		var candidate_index := rng.randi_range(0, candidates.size() - 1)
		choices.append(candidates[candidate_index])
		candidates.remove_at(candidate_index)
	return choices


func _upgrade_candidates(tag: String = "") -> Array:
	var candidates: Array = []
	for deck_index in range(run_deck.size()):
		var card_name := str(run_deck[deck_index])
		if not card_defs.has(card_name):
			continue
		if tag != "" and not _card_has_tag(card_name, tag):
			continue
		var numbers := _upgrade_number_options(card_defs[card_name])
		if numbers.is_empty():
			continue
		candidates.append({
			"kind": REWARD_STAGE_UPGRADE,
			"card_name": card_name,
			"deck_index": deck_index,
			"numbers": numbers,
			"tag": tag,
		})
	return candidates


func _generate_remove_reward_choices() -> Array:
	var choices: Array = []
	var counts := _card_counts_for_names(run_deck)
	for card_name in _ordered_counted_card_names(counts):
		choices.append({
			"kind": REWARD_STAGE_REMOVE,
			"card_name": card_name,
			"count": int(counts[card_name]),
		})
	return choices


func _generate_slime_upgrade_choices() -> Array:
	var choices: Array = [
		{
			"kind": REWARD_STAGE_SLIME_UPGRADE,
			"upgrade_kind": "size",
			"name": "初始体积 +2",
			"description": "之后每场战斗的初始史莱姆 size +2。",
			"amount": 2.0,
		}
	]
	var statuses := SLIME_UPGRADE_STATUS_OPTIONS.duplicate()
	while choices.size() < 3 and not statuses.is_empty():
		var status_index := rng.randi_range(0, statuses.size() - 1)
		var status := str(statuses[status_index])
		statuses.remove_at(status_index)
		choices.append({
			"kind": REWARD_STAGE_SLIME_UPGRADE,
			"upgrade_kind": "status",
			"name": "初始%s +1" % status,
			"description": "之后每场战斗的初始史莱姆获得 %s1。" % status,
			"status": status,
			"amount": 1,
		})
	return choices


func _generate_shop_reward_choices(battle_number: int, tag: String = "") -> Array:
	var choices: Array = []
	var attempts := 0
	while choices.size() < SHOP_CARD_SLOTS and attempts < 180:
		attempts += 1
		var rarity := GameData.roll_reward_rarity(battle_number, rng)
		var card_name := _random_reward_card(rarity, choices, tag)
		if card_name == "":
			card_name = _random_reward_card("", choices, tag)
		if card_name == "" and tag != "":
			card_name = _random_reward_card("", choices, "")
		if card_name == "" or not card_defs.has(card_name):
			continue
		var card: Dictionary = card_defs[card_name]
		choices.append({
			"kind": REWARD_KIND_SHOP_CARD,
			"card_name": card_name,
			"price": _shop_card_price(card),
			"sold": false,
			"tag": tag,
		})
	choices.append({
		"kind": REWARD_KIND_SHOP_REMOVE,
		"name": "删卡服务",
		"price": _shop_remove_price(),
		"description": "从当前卡组中选择任意 1 张移除；每次购买后本局价格提高 %d。" % SHOP_REMOVE_INCREMENT,
		"tooltip": "当前删卡价格：%d 金币。" % _shop_remove_price(),
	})
	choices.append({
		"kind": REWARD_KIND_SHOP_REFRESH,
		"name": "刷新商品",
		"price": _shop_refresh_price(),
		"description": "重新生成 5 个卡牌栏位；同一商店内每次刷新更贵。",
		"tooltip": "当前刷新价格：%d 金币。" % _shop_refresh_price(),
	})
	choices.append({
		"kind": REWARD_KIND_SHOP_LEAVE,
		"name": "离开商店",
		"price": 0,
		"description": "结束本次商店事件，继续时间线。",
		"tooltip": "离开商店后不能再返回本次商品列表。",
	})
	return choices


func _generate_shop_remove_choices() -> Array:
	var choices: Array = []
	var counts := _card_counts_for_names(run_deck)
	var price := _shop_remove_price()
	for card_name in _ordered_counted_card_names(counts):
		choices.append({
			"kind": REWARD_KIND_SHOP_REMOVE_CARD,
			"card_name": card_name,
			"count": int(counts[card_name]),
			"price": price,
		})
	return choices


func _shop_card_price(card: Dictionary) -> int:
	var rarity := str(card.get("rarity", "普通"))
	return int(SHOP_CARD_PRICES.get(rarity, SHOP_CARD_PRICES["普通"]))


func _shop_remove_price() -> int:
	return SHOP_REMOVE_BASE_PRICE + shop_remove_count * SHOP_REMOVE_INCREMENT


func _shop_refresh_price() -> int:
	return SHOP_REFRESH_BASE_PRICE + shop_refresh_count * SHOP_REFRESH_INCREMENT


func _choose_reward(index: int, number_index: int = -1, delta: int = 1) -> bool:
	if not awaiting_reward:
		return false
	if index < 0 or index >= reward_choices.size():
		return false
	match reward_stage:
		REWARD_STAGE_TYPE:
			return _choose_reward_type(index)
		REWARD_STAGE_GAIN:
			return _choose_card_reward(index)
		REWARD_STAGE_UPGRADE:
			return _choose_upgrade_reward(index, number_index, delta)
		REWARD_STAGE_REMOVE:
			return _choose_remove_reward(index)
		REWARD_STAGE_SHOP:
			return _choose_shop_reward(index)
		REWARD_STAGE_SHOP_REMOVE:
			return _choose_shop_remove_reward(index)
		REWARD_STAGE_SLIME_UPGRADE:
			return _choose_slime_upgrade_reward(index)
	return false


func _choose_reward_type(index: int) -> bool:
	var choice: Dictionary = reward_choices[index]
	var kind := str(choice.get("kind", ""))
	if kind == REWARD_KIND_RANDOM_EVENT:
		var random_choice := _roll_random_event_choice()
		if random_choice.is_empty():
			_log("随机事件没有可用结果。", "ee6b6e")
			return false
		choice = random_choice
		kind = str(choice.get("kind", ""))
		_log("随机事件确定为：%s。" % str(choice.get("name", _reward_event_name(kind, str(choice.get("tag", ""))))), "f4c95d")
	reward_context_tag = str(choice.get("tag", ""))
	match kind:
		REWARD_STAGE_GAIN:
			reward_stage = REWARD_STAGE_GAIN
			reward_choices = _generate_card_reward_choices(reward_context_battle_number, reward_context_tag)
			_log("选择非战斗事件：%s。生成候选：%s。" % [str(choice.get("name", "卡牌包")), _reward_choice_names(reward_choices)], "69d39b")
		REWARD_STAGE_UPGRADE:
			reward_stage = REWARD_STAGE_UPGRADE
			reward_choices = _generate_upgrade_reward_choices(reward_context_tag)
			if reward_choices.is_empty():
				reward_stage = REWARD_STAGE_TYPE
				reward_choices = _generate_reward_type_choices()
				_log("当前卡组没有可升级的数字。", "ee6b6e")
				_refresh_all()
				return false
			_log("选择非战斗事件：%s。生成候选：%s。" % [str(choice.get("name", "升级包")), _reward_choice_names(reward_choices)], "69d39b")
		REWARD_STAGE_REMOVE:
			reward_stage = REWARD_STAGE_REMOVE
			reward_choices = _generate_remove_reward_choices()
			if reward_choices.is_empty():
				reward_stage = REWARD_STAGE_TYPE
				reward_choices = _generate_reward_type_choices()
				_log("当前卡组为空，无法删卡。", "ee6b6e")
				_refresh_all()
				return false
			_log("选择非战斗事件：删牌。", "69d39b")
		REWARD_STAGE_SHOP:
			reward_stage = REWARD_STAGE_SHOP
			shop_refresh_count = 0
			reward_choices = _generate_shop_reward_choices(reward_context_battle_number, reward_context_tag)
			shop_choices = reward_choices.duplicate(true)
			_log("选择非战斗事件：%s。生成商品：%s。" % [str(choice.get("name", "商店")), _reward_choice_names(reward_choices)], "69d39b")
		REWARD_KIND_GOLD:
			gold += GOLD_PER_EVENT
			_log("非战斗事件：获得金币 +%d（当前 %d）。" % [GOLD_PER_EVENT, gold], "f4c95d")
			_advance_after_reward()
			return true
		REWARD_STAGE_SLIME_UPGRADE:
			reward_stage = REWARD_STAGE_SLIME_UPGRADE
			reward_choices = _generate_slime_upgrade_choices()
			_log("选择非战斗事件：初始史莱姆升级。", "69d39b")
		_:
			return false
	_refresh_all()
	return true


func _choose_card_reward(index: int) -> bool:
	var choice: Dictionary = reward_choices[index]
	var card_name := str(choice.get("card_name", ""))
	if card_name == "" or not card_defs.has(card_name):
		return false
	run_deck.append(card_name)
	_log("获得卡牌：%s 加入卡组。当前卡组 %d 张。" % [card_name, run_deck.size()], "69d39b")
	_advance_after_reward()
	return true


func _choose_upgrade_reward(index: int, number_index: int = -1, delta: int = 1) -> bool:
	var choice: Dictionary = reward_choices[index]
	var card_name := str(choice.get("card_name", ""))
	var deck_index := int(choice.get("deck_index", -1))
	if card_name == "" or not card_defs.has(card_name):
		return false
	if deck_index < 0 or deck_index >= run_deck.size() or str(run_deck[deck_index]) != card_name:
		deck_index = run_deck.find(card_name)
	if deck_index < 0:
		return false
	var numbers: Array = choice.get("numbers", _upgrade_number_options(card_defs[card_name]))
	if number_index < 0:
		if numbers.is_empty():
			return false
		number_index = int(numbers[0].get("index", -1))
	if not _upgrade_number_index_is_available(numbers, number_index):
		return false
	delta = 1 if delta >= 0 else -1
	if not _can_adjust_card_number(card_defs[card_name], number_index, delta):
		return false
	var upgraded_name := _create_upgraded_card_variant(card_name, number_index, delta)
	run_deck[deck_index] = upgraded_name
	var sign := "+%d" % delta if delta > 0 else str(delta)
	_log("升级卡牌：%s -> %s（数字%d %s）。" % [card_name, upgraded_name, number_index + 1, sign], "69d39b")
	_advance_after_reward()
	return true


func _choose_remove_reward(index: int) -> bool:
	var choice: Dictionary = reward_choices[index]
	var card_name := str(choice.get("card_name", ""))
	var deck_index := run_deck.find(card_name)
	if deck_index < 0:
		return false
	run_deck.remove_at(deck_index)
	_log("删卡：移除 %s。当前卡组 %d 张。" % [card_name, run_deck.size()], "69d39b")
	_advance_after_reward()
	return true


func _choose_slime_upgrade_reward(index: int) -> bool:
	var choice: Dictionary = reward_choices[index]
	match str(choice.get("upgrade_kind", "")):
		"size":
			var amount := float(choice.get("amount", 0.0))
			starting_slime_size_bonus += amount
			_log("初始史莱姆升级：之后每场战斗初始体积 +%s（累计 +%s）。" % [
				_format_size(amount),
				_format_size(starting_slime_size_bonus),
			], "69d39b")
		"status":
			var status := str(choice.get("status", ""))
			var amount := int(choice.get("amount", 1))
			if status == "" or amount <= 0:
				return false
			starting_slime_statuses[status] = int(starting_slime_statuses.get(status, 0)) + amount
			_log("初始史莱姆升级：之后每场战斗初始获得 %s%d。" % [
				status,
				int(starting_slime_statuses[status]),
			], "69d39b")
		_:
			return false
	_advance_after_reward()
	return true


func _choose_shop_reward(index: int) -> bool:
	var choice: Dictionary = reward_choices[index]
	match str(choice.get("kind", "")):
		REWARD_KIND_SHOP_CARD:
			return _buy_shop_card(index, choice)
		REWARD_KIND_SHOP_REMOVE:
			if run_deck.is_empty():
				_log("当前卡组为空，无法删卡。", "ee6b6e")
				return false
			shop_choices = reward_choices.duplicate(true)
			reward_stage = REWARD_STAGE_SHOP_REMOVE
			reward_choices = _generate_shop_remove_choices()
			_log("进入商店删卡：价格 %d 金币。" % _shop_remove_price(), "69d39b")
			_refresh_all()
			return true
		REWARD_KIND_SHOP_REFRESH:
			return _refresh_shop_inventory(choice)
		REWARD_KIND_SHOP_LEAVE:
			_log("离开商店：剩余金币 %d，当前卡组 %d 张。" % [gold, run_deck.size()], "93a8b8")
			_advance_after_reward()
			return true
	return false


func _buy_shop_card(index: int, choice: Dictionary) -> bool:
	var card_name := str(choice.get("card_name", ""))
	if card_name == "" or not card_defs.has(card_name):
		return false
	if bool(choice.get("sold", false)):
		return false
	var price := int(choice.get("price", _shop_card_price(card_defs[card_name])))
	if gold < price:
		_log("金币不足：购买 %s 需要 %d，当前 %d。" % [card_name, price, gold], "ee6b6e")
		return false
	gold -= price
	run_deck.append(card_name)
	choice["sold"] = true
	reward_choices[index] = choice
	shop_choices = reward_choices.duplicate(true)
	_log("商店购买：%s 花费 %d 金币。剩余 %d，当前卡组 %d 张。" % [card_name, price, gold, run_deck.size()], "69d39b")
	_refresh_all()
	return true


func _refresh_shop_inventory(choice: Dictionary) -> bool:
	var price := int(choice.get("price", _shop_refresh_price()))
	if gold < price:
		_log("金币不足：刷新商品需要 %d，当前 %d。" % [price, gold], "ee6b6e")
		return false
	gold -= price
	shop_refresh_count += 1
	reward_choices = _generate_shop_reward_choices(reward_context_battle_number, reward_context_tag)
	shop_choices = reward_choices.duplicate(true)
	_log("商店刷新：花费 %d 金币。剩余 %d。" % [price, gold], "69d39b")
	_refresh_all()
	return true


func _choose_shop_remove_reward(index: int) -> bool:
	var choice: Dictionary = reward_choices[index]
	var card_name := str(choice.get("card_name", ""))
	var deck_index := run_deck.find(card_name)
	if deck_index < 0:
		return false
	var price := int(choice.get("price", _shop_remove_price()))
	if gold < price:
		_log("金币不足：删卡需要 %d，当前 %d。" % [price, gold], "ee6b6e")
		return false
	gold -= price
	shop_remove_count += 1
	run_deck.remove_at(deck_index)
	_log("商店删卡：移除 %s，花费 %d 金币。剩余 %d，当前卡组 %d 张。" % [card_name, price, gold, run_deck.size()], "69d39b")
	reward_stage = REWARD_STAGE_SHOP
	reward_choices = _refresh_shop_service_prices(shop_choices.duplicate(true))
	shop_choices = reward_choices.duplicate(true)
	_refresh_all()
	return true


func _refresh_shop_service_prices(choices: Array) -> Array:
	for index in range(choices.size()):
		if typeof(choices[index]) != TYPE_DICTIONARY:
			continue
		var choice: Dictionary = choices[index]
		match str(choice.get("kind", "")):
			REWARD_KIND_SHOP_REMOVE:
				choice["price"] = _shop_remove_price()
				choice["tooltip"] = "当前删卡价格：%d 金币。" % _shop_remove_price()
			REWARD_KIND_SHOP_REFRESH:
				choice["price"] = _shop_refresh_price()
				choice["tooltip"] = "当前刷新价格：%d 金币。" % _shop_refresh_price()
		choices[index] = choice
	return choices


func _return_to_reward_type_choices() -> void:
	if not awaiting_reward or reward_stage == REWARD_STAGE_TYPE:
		return
	if reward_stage == REWARD_STAGE_SHOP:
		_log("离开商店：剩余金币 %d，当前卡组 %d 张。" % [gold, run_deck.size()], "93a8b8")
		_advance_after_reward()
		return
	if reward_stage == REWARD_STAGE_SHOP_REMOVE:
		reward_stage = REWARD_STAGE_SHOP
		reward_choices = _refresh_shop_service_prices(shop_choices.duplicate(true))
		shop_choices = reward_choices.duplicate(true)
		result_label.text = "第 %d 关胜利！商店。" % reward_context_battle_number
		_refresh_all()
		return
	reward_stage = REWARD_STAGE_TYPE
	reward_context_tag = ""
	reward_choices = _generate_reward_type_choices()
	result_label.text = "第 %d 关胜利！选择非战斗事件。" % reward_context_battle_number
	_refresh_all()


func _on_skip_reward_button_pressed() -> void:
	_skip_reward()


func _skip_reward() -> bool:
	if not awaiting_reward:
		return false
	_log("跳过%s：当前卡组 %d 张。" % [_reward_skip_stage_name(), run_deck.size()], "93a8b8")
	_advance_after_reward()
	return true


func _reward_skip_stage_name() -> String:
	match reward_stage:
		REWARD_STAGE_GAIN:
			return _reward_stage_title("卡牌包")
		REWARD_STAGE_UPGRADE:
			return _reward_stage_title("升级包")
		REWARD_STAGE_REMOVE:
			return "删卡"
		REWARD_STAGE_SHOP:
			return _reward_stage_title("商店")
		REWARD_STAGE_SHOP_REMOVE:
			return "商店删卡"
		REWARD_STAGE_SLIME_UPGRADE:
			return "初始史莱姆升级"
	return "非战斗事件"


func _advance_after_reward() -> void:
	var battle_number := reward_context_battle_number
	noncombat_events_remaining = maxi(noncombat_events_remaining - 1, 0)
	if noncombat_events_remaining > 0:
		reward_stage = REWARD_STAGE_TYPE
		reward_context_tag = ""
		shop_refresh_count = 0
		shop_choices.clear()
		_start_noncombat_event(battle_number)
		_refresh_all()
		return
	awaiting_reward = false
	reward_stage = REWARD_STAGE_TYPE
	reward_context_battle_number = 0
	reward_context_event_group = REWARD_EVENT_GROUP_NONE
	reward_context_tag = ""
	reward_choices.clear()
	shop_refresh_count = 0
	shop_choices.clear()
	current_battle_index += 1
	_start_current_battle(false)


func _resolve_selected_target() -> Dictionary:
	var target := _find_slime(selected_slime_id)
	if target.is_empty():
		target = _largest_slime()
	return target


func _clear_pending_choices() -> void:
	pending_secondary_slime_id = -1
	pending_status_choice = ""
	pending_discard_count = -1
	pending_action_count = -1
	pending_card_index = -1
	pending_targets.clear()


func _find_slime(slime_id: int) -> Dictionary:
	for slime in slimes:
		if int(slime["id"]) == slime_id:
			return slime
	return {}


func _slime_exists(slime_id: int) -> bool:
	return not _find_slime(slime_id).is_empty()


func _slime_ids() -> Array:
	var ids: Array[int] = []
	for slime in slimes:
		ids.append(int(slime["id"]))
	return ids


func _largest_slime() -> Dictionary:
	var result := {}
	for slime in slimes:
		if result.is_empty() or float(slime["size"]) > float(result["size"]):
			result = slime
	return result


func _smallest_slime() -> Dictionary:
	var result := {}
	for slime in slimes:
		if result.is_empty() or float(slime["size"]) < float(result["size"]):
			result = slime
	return result


func _largest_other_slime(excluded_id: int) -> Dictionary:
	var result := {}
	for slime in slimes:
		if int(slime["id"]) == excluded_id:
			continue
		if result.is_empty() or float(slime["size"]) > float(result["size"]):
			result = slime
	return result


func _smallest_edible_slime(excluded_id: int) -> Dictionary:
	var result := {}
	for slime in slimes:
		if int(slime["id"]) == excluded_id or _status_level(slime, "硬化") > 0:
			continue
		if result.is_empty() or float(slime["size"]) < float(result["size"]):
			result = slime
	return result


func _copyable_statuses_on(slime: Dictionary) -> Array:
	var result: Array = []
	var statuses: Dictionary = slime["statuses"]
	var keys := statuses.keys()
	keys.sort()
	for key in keys:
		var status := str(key)
		if int(statuses.get(status, 0)) > 0:
			result.append(status)
	return result


func _dominant_status_name(slime: Dictionary) -> String:
	var statuses: Dictionary = slime["statuses"]
	var result := ""
	var best_level := 0
	var keys := statuses.keys()
	keys.sort()
	for key in keys:
		var status := str(key)
		var level := int(statuses[key])
		if level > best_level:
			result = status
			best_level = level
	return result


func _status_level(slime: Dictionary, status: String) -> int:
	if slime.is_empty():
		return 0
	return int(slime["statuses"].get(status, 0))


func _status_layer_count(statuses: Dictionary) -> int:
	var total := 0
	for value in statuses.values():
		total += int(value)
	return total


func _copy_statuses(statuses: Dictionary) -> Dictionary:
	var copy := {}
	for status in statuses.keys():
		var level := int(statuses[status])
		if level > 0:
			copy[str(status)] = level
	return copy


func _total_size() -> float:
	var total := 0.0
	for slime in slimes:
		total += float(slime["size"])
	return total


func _total_status_layers() -> int:
	var total := 0
	for slime in slimes:
		total += _status_layer_count(slime["statuses"])
	return total


func _count_slimes_with_status(status: String) -> int:
	var count := 0
	for slime in slimes:
		if _status_level(slime, status) > 0:
			count += 1
	return count


func _count_slimes_at_or_below(max_size: float) -> int:
	var count := 0
	for slime in slimes:
		if float(slime["size"]) <= max_size:
			count += 1
	return count


func _slime_ref_text(slime: Dictionary) -> String:
	if slime.is_empty():
		return "无"
	return "#%d(size %s)" % [int(slime["id"]), _format_size(float(slime["size"]))]


func _join_string_array(values: Array, separator: String = ", ") -> String:
	var pieces := PackedStringArray()
	for value in values:
		pieces.append(str(value))
	return separator.join(pieces)


func _reward_choice_names(choices: Array) -> String:
	var pieces := PackedStringArray()
	for choice in choices:
		if typeof(choice) == TYPE_DICTIONARY:
			if str(choice.get("name", "")) != "":
				pieces.append(str(choice.get("name", "")))
			else:
				pieces.append(str(choice.get("card_name", "")))
		else:
			pieces.append(str(choice))
	return ", ".join(pieces)


func _reward_choice_kinds(choices: Array) -> Array:
	var result: Array = []
	for choice in choices:
		if typeof(choice) == TYPE_DICTIONARY:
			result.append(str(choice.get("kind", "")))
		else:
			result.append(str(choice))
	return result


func _reward_kind_counts(kinds: Array) -> Dictionary:
	var counts := {}
	for kind in kinds:
		var key := str(kind)
		counts[key] = int(counts.get(key, 0)) + 1
	return counts


func _reward_choices_match_pattern(choices: Array, pattern: Array) -> bool:
	return _reward_kind_counts(_reward_choice_kinds(choices)) == _reward_kind_counts(pattern)


func _reward_choices_match_any_pattern(choices: Array, patterns: Array) -> bool:
	for pattern in patterns:
		if _reward_choices_match_pattern(choices, pattern):
			return true
	return false


func _find_reward_choice_kind(kind: String) -> int:
	for index in range(reward_choices.size()):
		var choice = reward_choices[index]
		if typeof(choice) == TYPE_DICTIONARY and str(choice.get("kind", "")) == kind:
			return index
	return -1


func _complete_selected_reward_for_self_test(index: int = 0) -> bool:
	if not _choose_reward(index):
		return false
	if not awaiting_reward:
		return true
	match reward_stage:
		REWARD_STAGE_TYPE:
			return true
		REWARD_STAGE_GAIN, REWARD_STAGE_UPGRADE:
			return _skip_reward()
		REWARD_STAGE_REMOVE:
			return _choose_reward(0) if not reward_choices.is_empty() else _skip_reward()
		REWARD_STAGE_SHOP:
			return _choose_reward(reward_choices.size() - 1) if not reward_choices.is_empty() else false
		REWARD_STAGE_SHOP_REMOVE:
			_return_to_reward_type_choices()
			return _choose_reward(reward_choices.size() - 1) if reward_stage == REWARD_STAGE_SHOP and not reward_choices.is_empty() else false
		REWARD_STAGE_SLIME_UPGRADE:
			return _choose_reward(0) if not reward_choices.is_empty() else false
	return true


func _reward_stage_text() -> String:
	match reward_stage:
		REWARD_STAGE_GAIN:
			return "%s：从 3 张候选牌中选择 1 张" % _reward_stage_title("卡牌包")
		REWARD_STAGE_UPGRADE:
			return "%s：选择候选牌上的一个数字 +1 或 -1" % _reward_stage_title("升级包")
		REWARD_STAGE_REMOVE:
			return "删卡：从当前卡组移除 1 张牌"
		REWARD_STAGE_SHOP:
			return "%s：金币购买新卡、刷新商品或付费删卡" % _reward_stage_title("商店")
		REWARD_STAGE_SHOP_REMOVE:
			return "商店删卡：花费金币移除当前卡组中的 1 张牌"
		REWARD_STAGE_SLIME_UPGRADE:
			return "初始史莱姆升级：强化之后每场战斗的初始个体"
	var event_index := NONCOMBAT_EVENTS_AFTER_BATTLE - noncombat_events_remaining + 1
	return "%s非战斗事件 %d/%d：组合三选一" % [_reward_event_group_name(), event_index, NONCOMBAT_EVENTS_AFTER_BATTLE]


func _reward_stage_title(default_title: String) -> String:
	if reward_context_tag == "":
		return default_title
	return "%s%s" % [reward_context_tag, default_title]


func _reward_tag_filter_text() -> String:
	if reward_context_tag == "":
		return ""
	return " 当前过滤 tag：%s。" % reward_context_tag


func _base_card_name(card: Dictionary) -> String:
	return str(card.get("base_name", card.get("name", "")))


func _card_number_infos(card: Dictionary) -> Array:
	return _number_infos_for_text(str(card.get("description", "")))


func _number_infos_for_text(text: String) -> Array:
	var result: Array = []
	var cursor := 0
	while cursor < text.length():
		var ch := text.substr(cursor, 1)
		if not _is_ascii_digit(ch):
			cursor += 1
			continue
		var start := cursor
		var number_text := ""
		var has_dot := false
		while cursor < text.length():
			var current := text.substr(cursor, 1)
			if _is_ascii_digit(current):
				number_text += current
				cursor += 1
			elif current == "." and not has_dot and cursor + 1 < text.length() and _is_ascii_digit(text.substr(cursor + 1, 1)):
				has_dot = true
				number_text += current
				cursor += 1
			else:
				break
		result.append({
			"index": result.size(),
			"text": number_text,
			"value": float(number_text),
			"is_float": has_dot,
			"start": start,
			"length": cursor - start,
		})
	return result


func _is_ascii_digit(value: String) -> bool:
	return value >= "0" and value <= "9"


func _card_number(card: Dictionary, number_index: int, fallback: float) -> float:
	for info in _card_number_infos(card):
		if int(info.get("index", -1)) == number_index:
			return float(info.get("value", fallback))
	return fallback


func _card_number_from_indices(card: Dictionary, number_indices: Array, fallback: float) -> float:
	for number_index in number_indices:
		for info in _card_number_infos(card):
			if int(info.get("index", -1)) == int(number_index):
				return float(info.get("value", fallback))
	return fallback


func _card_count_from_indices(card: Dictionary, number_indices: Array, fallback: int) -> int:
	return maxi(0, int(round(_card_number_from_indices(card, number_indices, float(fallback)))))


func _format_card_number(value: float, was_float: bool) -> String:
	if was_float or not is_equal_approx(value, float(int(value))):
		return "%.1f" % value
	return str(int(value))


func _upgrade_number_options(card: Dictionary) -> Array:
	var supported := _supported_upgrade_number_indices(card)
	if supported.is_empty():
		return []
	var options: Array = []
	for info in _card_number_infos(card):
		var number_index := int(info.get("index", -1))
		if supported.has(number_index):
			options.append(info.duplicate(true))
	return options


func _supported_upgrade_number_indices(card: Dictionary) -> Array:
	var number_count := _card_number_infos(card).size()
	match _base_card_name(card):
		"甘露":
			return [0]
		"喂食":
			return [1] if number_count > 1 else [0]
		"孤军":
			return [1] if number_count > 1 else [0]
		"揉捏":
			return [1, 2] if number_count > 2 else [0, 1]
		"砸砸":
			return [0]
		"浇水":
			return [0, 1]
		"蜕皮":
			return [1]
		"紧急避险":
			return [0]
		"收割":
			return [0, 1]
		"压榨培养":
			return [0]
		"置换反应":
			return [1, 3] if number_count > 3 else [0, 1]
		"超载":
			return [1] if number_count > 1 else [0]
		"削肉":
			return [1, 2] if number_count > 2 else [0, 1]
		"萌芽":
			return [0, 1]
		"空瓶":
			return [1]
		"感染":
			return [0]
		"诱饵":
			return [0, 1, 2]
		"临终膨胀":
			return [0]
		"遗嘱":
			return [0, 1]
		"引爆":
			return [0]
		"全军赴死":
			return [0, 1]
		"鲸落":
			return [0]
		"净化":
			return [0, 1]
		"新生萌芽":
			return [0, 1, 2] if number_count > 2 else range(number_count)
		"光照":
			return [1]
		"肥沃养分":
			return [0]
		"绿叶":
			return [0, 1]
		"抢掠":
			return [0]
		"暴饮暴食":
			return [0, 1]
		"空腹巨兽":
			return [0]
		"分裂触媒":
			return [1] if number_count > 1 else [0]
		"凝聚":
			return [0]
		"基因重组":
			return [1, 2] if number_count > 2 else [0, 1]
		"哀鸣":
			return [0, 1, 2] if number_count > 2 else range(number_count)
		"同化大法":
			return [0, 1] if number_count > 1 else [0]
		"急速":
			return [0, 1]
		"基因链反应":
			return [1, 2] if number_count > 2 else range(number_count)
	return []


func _upgrade_number_index_is_available(numbers: Array, number_index: int) -> bool:
	for number in numbers:
		if typeof(number) == TYPE_DICTIONARY and int(number.get("index", -1)) == number_index:
			return true
	return false


func _can_adjust_card_number(card: Dictionary, number_index: int, delta: int) -> bool:
	for info in _card_number_infos(card):
		if int(info.get("index", -1)) == number_index:
			return float(info.get("value", 0.0)) + float(delta) >= 0.0
	return false


func _create_upgraded_card_variant(card_name: String, number_index: int, delta: int) -> String:
	var source: Dictionary = card_defs[card_name]
	upgraded_card_serial += 1
	var base_name := _base_card_name(source)
	var upgraded_name := "%s·改%d" % [base_name, upgraded_card_serial]
	while card_defs.has(upgraded_name):
		upgraded_card_serial += 1
		upgraded_name = "%s·改%d" % [base_name, upgraded_card_serial]
	var upgraded := source.duplicate(true)
	upgraded["name"] = upgraded_name
	upgraded["base_name"] = base_name
	upgraded["description"] = _adjust_card_description(str(source.get("description", "")), number_index, delta)
	upgraded["upgrade_source"] = card_name
	upgraded["upgrade_number_index"] = number_index
	upgraded["upgrade_delta"] = delta
	card_defs[upgraded_name] = upgraded
	upgraded_card_defs[upgraded_name] = upgraded.duplicate(true)
	return upgraded_name


func _adjust_card_description(description: String, number_index: int, delta: int) -> String:
	for info in _number_infos_for_text(description):
		if int(info.get("index", -1)) != number_index:
			continue
		var start := int(info.get("start", 0))
		var length := int(info.get("length", 0))
		var next_value := maxf(0.0, float(info.get("value", 0.0)) + float(delta))
		var replacement := _format_card_number(next_value, bool(info.get("is_float", false)))
		return "%s%s%s" % [
			description.substr(0, start),
			replacement,
			description.substr(start + length),
		]
	return description


func _status_text(statuses: Dictionary) -> String:
	if statuses.is_empty():
		return "无状态"
	var keys := statuses.keys()
	keys.sort()
	var pieces := PackedStringArray()
	for key in keys:
		var status := str(key)
		pieces.append("%s%d" % [status, int(statuses[key])])
	return " · ".join(pieces)


func _slime_tooltip(slime: Dictionary) -> String:
	var lines := PackedStringArray()
	lines.append("史莱姆 #%d" % int(slime["id"]))
	lines.append("size %s" % _format_size(float(slime["size"])))
	lines.append("")
	lines.append("状态词条")
	var status_lines := _status_help_lines_for_statuses(slime["statuses"])
	if status_lines.is_empty():
		lines.append("无状态：当前不携带任何状态词条。")
	else:
		lines.append_array(status_lines)
	return "\n".join(lines)


func _card_tooltip(card: Dictionary) -> String:
	var lines := PackedStringArray()
	lines.append(str(card["name"]))
	lines.append(str(card["description"]))
	lines.append("目标：%s" % _card_target_label(card))
	var tags_text := _card_tags_text(card)
	if tags_text != "":
		lines.append("tag：%s" % tags_text)
	lines.append("流程：打完本回合手牌后，触发负面卡与回合状态。")
	var preview := _card_preview(card)
	if preview != "":
		lines.append("")
		lines.append("当前预览")
		lines.append(preview)
	var status_lines := _status_help_lines_for_card(card)
	if not status_lines.is_empty():
		lines.append("")
		lines.append("相关状态词条")
		lines.append_array(status_lines)
	return "\n".join(lines)


func _card_tags_text(card: Dictionary) -> String:
	var tags: Array = card.get("tags", [])
	if tags.is_empty():
		return ""
	var pieces := PackedStringArray()
	for tag in tags:
		pieces.append(str(tag))
	return "、".join(pieces)


func _round_summary_tooltip() -> String:
	var lines := PackedStringArray()
	if upcoming_negative == "" or not card_defs.has(upcoming_negative):
		lines.append("本回合没有待触发负面卡。")
	else:
		var card: Dictionary = card_defs[upcoming_negative]
		lines.append("本回合负面卡：%s" % upcoming_negative)
		lines.append(str(card["description"]))
		var status_lines := _status_help_lines_for_text("%s %s" % [card["name"], card["description"]])
		if not status_lines.is_empty():
			lines.append("")
			lines.append("相关状态词条")
			lines.append_array(status_lines)
	lines.append("")
	lines.append("回合状态：%s" % ("跳过本回合末状态结算" if skip_status_next else "负面卡后结算状态"))
	lines.append("")
	lines.append("回合末预览")
	lines.append(_round_end_preview())
	return "\n".join(lines)


func _card_preview(card: Dictionary) -> String:
	if slimes.is_empty():
		return "当前无存活史莱姆。"
	var card_name := _base_card_name(card)
	var target := _resolve_selected_target()
	var remaining_hand := maxi(hand.size() - 1, 0)
	match card_name:
		"分裂":
			return "目标 #%d 将分裂为 2 个，状态层数守恒分配。" % int(target.get("id", -1))
		"砸砸":
			return "目标 #%d 将分裂为 %d 个，状态层数守恒分配。" % [int(target.get("id", -1)), _card_count_from_indices(card, [0], 4)]
		"胃胀气":
			var gas_layers := _status_layer_count(target["statuses"])
			return "目标 #%d 当前 %d 层状态；将分裂为 %d 等分。" % [
				int(target.get("id", -1)),
				gas_layers,
				maxi(gas_layers, 1),
			]
		"甘露":
			var nectar := _card_number(card, 0, 1.0)
			return "当前 %d 个体，总体积预计 +%s。" % [slimes.size(), _format_size(float(slimes.size()) * nectar)]
		"吞噬":
			return _pair_preview("A=#%d 将吞噬 B=%s。", "A=#%d；需手动指定 B，才会结算。", target)
		"凝聚":
			return _pair_preview("A=#%d 将吞噬 B=%s，随后 A 获得肥胖2。", "A=#%d；需手动指定 B，随后 A 获得肥胖2。", target)
		"光照":
			return _pair_preview("A=#%d 将吞噬 B=%s，随后 A 获得光合作用1。", "A=#%d；需手动指定 B，随后 A 获得光合作用1。", target)
		"抢掠":
			var rob_layers := _card_count_from_indices(card, [0], 1)
			var rob_secondary := _find_slime(pending_secondary_slime_id)
			if not rob_secondary.is_empty() and int(rob_secondary["id"]) != int(target.get("id", -1)):
				return "A=#%d 将吞噬 B=%s，并额外复制其状态各%d层：%s。" % [
					int(target.get("id", -1)),
					_slime_ref_text(rob_secondary),
					rob_layers,
					_status_text(rob_secondary["statuses"]),
				]
			return "A=#%d；需手动指定 B，随后额外复制 B 的状态各%d层。" % [int(target.get("id", -1)), rob_layers]
		"基因剥离":
			return _pair_preview("A=#%d 将一个状态转移给 B=%s。", "A=#%d；需手动指定 B，并可用 API status 指定状态。", target)
		"适者生存":
			return "目标 #%d 获得成长。" % int(target["id"])
		"肥沃养分":
			return "将消灭最大个体 %s，并给其余 %d 个体各加光合作用1。" % [_slime_ref_text(_largest_slime()), maxi(slimes.size() - 1, 0)]
		"绿叶":
			return "需要弃置 %d 张剩余手牌；当前可弃置 %d 张，成功后目标获得光合作用%d。" % [
				_card_count_from_indices(card, [0], 2),
				remaining_hand,
				_card_count_from_indices(card, [1], 3),
			]
		"掠夺":
			var plunder_layers := _status_layer_count(target["statuses"])
			return "将清空目标 #%d 的 %d 层状态，并转为光合作用%d。" % [int(target["id"]), plunder_layers, plunder_layers]
		"置换反应":
			var exchange_loss := _format_size(_card_number_from_indices(card, [1, 0], 5.0))
			var exchange_gain := _format_size(_card_number_from_indices(card, [3, 1], 5.0))
			return _pair_preview(
				"A=#%d size -%s；B=%s 增长 %s。",
				"A=#%d；需手动指定 B，A size -%s 且 B 增长 %s。",
				target,
				[exchange_loss, exchange_gain]
			)
		"喂食":
			var feed_amount := _card_number_from_indices(card, [1, 0], 4.0)
			return "目标 #%d size %s -> %s。" % [int(target["id"]), _format_size(float(target["size"])), _format_size(float(target["size"]) + feed_amount)]
		"王冠":
			return "目标 #%d 增长当前个体数：+%d。" % [int(target["id"]), slimes.size()]
		"孤军":
			var solo_multiplier := _card_number_from_indices(card, [1, 0], 1.5)
			if slimes.size() == 1:
				return "当前满足：#%d size %s -> %s。" % [int(target["id"]), _format_size(float(target["size"])), _format_size(float(target["size"]) * solo_multiplier)]
			return "当前不满足：场上有 %d 个体，需要仅 1 个。" % slimes.size()
		"揉捏":
			var is_stateless := _status_layer_count(target["statuses"]) == 0
			var knead_base := _card_number_from_indices(card, [1, 0], 3.0)
			var knead_bonus := _card_number_from_indices(card, [2, 1], 4.0)
			var amount := knead_base + knead_bonus if is_stateless else knead_base
			return "目标 #%d 当前%s状态，预计 +%s。" % [
				int(target["id"]),
				"无" if is_stateless else "有",
				_format_size(amount),
			]
		"蜕皮":
			var layers := _status_layer_count(target["statuses"])
			var molt_growth := _format_size(_card_number_from_indices(card, [1], 5.0))
			var molt_text := "将移除 1 层并增长 %s" % molt_growth if layers > 0 else "当前无收益"
			return "目标 #%d 当前 %d 层状态；%s。" % [int(target["id"]), layers, molt_text]
		"收割":
			var harvest_size := _card_number(card, 0, 1.0)
			var harvest_growth := _card_number(card, 1, 2.0)
			var count := _count_slimes_at_or_below(harvest_size)
			return "将消灭 %d 个 size<=%s 个体；最大个体预计 +%s。" % [count, _format_size(harvest_size), _format_size(float(count) * harvest_growth)]
		"压榨培养":
			return "将消灭最大个体 %s；其余 %d 个体各 +%s。" % [
				_slime_ref_text(_largest_slime()),
				maxi(slimes.size() - 1, 0),
				_format_size(_card_number(card, 0, 2.0)),
			]
		"超载":
			var overload_layers := _status_layer_count(target["statuses"])
			return "目标 #%d 当前 %d 层状态，预计 +%s。" % [
				int(target["id"]),
				overload_layers,
				_format_size(float(overload_layers) * _card_number_from_indices(card, [1, 0], 2.0)),
			]
		"削肉":
			return "目标 #%d size -%s，并抽 %d 张牌。" % [
				int(target["id"]),
				_format_size(_card_number_from_indices(card, [1, 0], 6.0)),
				_card_count_from_indices(card, [2, 1], 2),
			]
		"复仇":
			return "默认消灭目标 #%d，并从抽牌堆打出 1 张；API 可用 count 指定 x。" % int(target["id"])
		"萌芽":
			return "将创造 %d 个 size%s 个体。" % [
				_card_count_from_indices(card, [0], 2),
				_format_size(_card_number(card, 1, 1.0)),
			]
		"空瓶":
			return "预计抽 %d 张牌。" % (1 + (_card_count_from_indices(card, [1], 1) if slimes.size() == 1 else 0))
		"燃烧":
			return "将弃置 %d 张剩余手牌；所有史莱姆各 +%d。" % [remaining_hand, remaining_hand]
		"感染":
			var status := _dominant_status_name(target)
			return "将从 #%d 复制：%s。" % [int(target["id"]), status if status != "" else "无可复制状态"]
		"诱饵":
			return "将创造 %d 个 size%s / 牺牲%d 个体。" % [
				_card_count_from_indices(card, [0], 1),
				_format_size(_card_number(card, 1, 1.0)),
				_card_count_from_indices(card, [2], 2),
			]
		"临终膨胀":
			var terminal_growth := float(_sacrifice_layer_count()) * _card_number(card, 0, 1.0)
			return "全场当前牺牲层数 %d，目标预计 +%s。" % [_sacrifice_layer_count(), _format_size(terminal_growth)]
		"遗嘱":
			var will_size := _card_number(card, 0, 1.0)
			return "将给 %d 个 size<=%s 个体各加牺牲%d。" % [
				_count_slimes_at_or_below(will_size),
				_format_size(will_size),
				_card_count_from_indices(card, [1], 1),
			]
		"减肥":
			var tagged_count := 0
			for deck_card_name in deck:
				if _card_has_tag(str(deck_card_name), "吞噬"):
					tagged_count += 1
			return "将从抽牌堆打出 %d 张带吞噬 tag 的卡，双目标牌默认以目标吞噬最小可吞噬个体。" % tagged_count
		"引爆":
			return "目标 #%d 将触发一次所有状态：%s。" % [int(target["id"]), _status_text(target["statuses"])]
		"诀别礼":
			return "默认弃置 %d 张剩余手牌，并注入牺牲%d；API 可用 discard_count 指定 x。" % [remaining_hand, remaining_hand]
		"全军赴死":
			return "先创造 %d 个 size%s，再消灭 %d 个携带牺牲的个体。" % [
				_card_count_from_indices(card, [0], 1),
				_format_size(_card_number(card, 1, 4.0)),
				_count_slimes_with_status("牺牲"),
			]
		"异常转移":
			var layers := _status_layer_count(target["statuses"])
			return "目标 #%d 将清空 %d 层状态并转为牺牲%d。" % [int(target["id"]), layers, layers]
		"鲸落":
			return "将消灭最大个体 %s；其余 %d 个体各得牺牲1。" % [_slime_ref_text(_largest_slime()), maxi(slimes.size() - 1, 0)]
		"净化":
			var total_layers := _total_status_layers()
			return "将清除全场 %d 层状态，并创造最多 %d 个 size%s。" % [
				total_layers,
				mini(total_layers * _card_count_from_indices(card, [0], 1), MAX_SLIMES - slimes.size()),
				_format_size(_card_number(card, 1, 1.0)),
			]
		"新生萌芽":
			return "将创造 %d 个 size%s / 光合作用%d 个体。" % [
				_card_count_from_indices(card, [0], 1),
				_format_size(_card_number(card, 1, 1.0)),
				_card_count_from_indices(card, [2], 2),
			]
		"暴饮暴食":
			return "目标 #%d +%s，并获得寄生%d。" % [
				int(target["id"]),
				_format_size(_card_number(card, 0, 8.0)),
				_card_count_from_indices(card, [1], 2),
			]
		"空腹巨兽":
			return "目标 #%d +%s，并获得饥饿1。" % [int(target["id"]), _format_size(_card_number(card, 0, 10.0))]
		"胃袋成长":
			return "目标 #%d 获得胃袋。" % int(target["id"])
		"分裂触媒":
			return "目标 #%d 获得肥胖%d。" % [int(target["id"]), _card_count_from_indices(card, [1, 0], 2)]
		"基因编程":
			return "目标 #%d 获得基因克隆。" % int(target["id"])
		"基因重组":
			return "将消灭目标 #%d，并创造 2 个继承其状态的 size1 个体。" % int(target["id"])
		"镜像":
			return "将复制目标 #%d：size %s，状态 %s。" % [int(target["id"]), _format_size(float(target["size"])), _status_text(target["statuses"])]
		"开窍":
			return "目标 #%d 获得灵感；下次增长时抽 1 张牌。" % int(target["id"])
		"传承":
			return "目标 #%d 获得遗产；死亡时复制自身状态给随机存活个体。" % int(target["id"])
		"哀鸣":
			return "将创造 %d 个 size%s / 挽歌%d 个体。" % [
				_card_count_from_indices(card, [0], 1),
				_format_size(_card_number(card, 1, 4.0)),
				_card_count_from_indices(card, [2], 1),
			]
		"解刨":
			return "目标 #%d 当前 %d 种状态；成功消灭后抽等量牌。" % [int(target["id"]), target["statuses"].size()]
		"同化大法":
			return "将创造 1 个 size%s / 同化%d 个体。" % [
				_format_size(_card_number(card, 0, 3.0)),
				_card_count_from_indices(card, [1], 1),
			]
		"急速":
			return "将创造 1 个 size%s / 迅捷%d 个体，并抽 1 张牌。" % [
				_format_size(_card_number(card, 0, 1.0)),
				_card_count_from_indices(card, [1], 2),
			]
		"基因链反应":
			var total_layers := _total_status_layers()
			return "全场当前 %d 层状态，将创造最多 %d 个 size%s 个体。" % [
				total_layers,
				mini(total_layers * _card_count_from_indices(card, [1], 1), MAX_SLIMES - slimes.size()),
				_format_size(_card_number_from_indices(card, [2], 1.0)),
			]
		"孢子爆发":
			var copied_layers := _status_layer_count(target["statuses"])
			return "将消灭目标 #%d，并随机向其他个体分配最多 %d 层状态。" % [
				int(target["id"]),
				copied_layers * 2,
			]
	return ""


func _pair_preview(with_secondary_format: String, missing_secondary_format: String, primary: Dictionary, extra_values: Array = []) -> String:
	var primary_id := int(primary.get("id", -1))
	var secondary := _find_slime(pending_secondary_slime_id)
	if not secondary.is_empty() and int(secondary["id"]) != primary_id:
		var args: Array = [primary_id]
		if extra_values.size() >= 2:
			args.append(extra_values[0])
			args.append(_slime_ref_text(secondary))
			args.append(extra_values[1])
		else:
			args.append(_slime_ref_text(secondary))
		return with_secondary_format % args
	var missing_args: Array = [primary_id]
	missing_args.append_array(extra_values)
	return missing_secondary_format % missing_args


func _round_end_preview() -> String:
	var lines := PackedStringArray()
	if upcoming_negative != "":
		lines.append("负面卡先触发：%s。" % upcoming_negative)
	if skip_status_next or upcoming_negative == "冬眠":
		lines.append("状态结算将被冬眠跳过。")
		return "\n".join(lines)
	var photosynthesis := _count_slimes_with_status("光合作用")
	var corrosion := _count_slimes_with_status("腐蚀")
	var parasite := _count_slimes_with_status("寄生")
	var hunger := _count_slimes_with_status("饥饿")
	var contagion := _count_slimes_with_status("传染")
	lines.append("状态顺序：腐蚀/寄生 -> 传染 -> 饥饿。")
	if photosynthesis > 0:
		lines.append("光合作用为被动状态：%d 个体增长时会额外增长层数。" % photosynthesis)
	if corrosion + parasite + hunger + contagion == 0:
		lines.append("当前没有会在回合末主动触发的状态。")
	else:
		if corrosion > 0:
			lines.append("腐蚀会触发 %d 个体：扣体积。" % corrosion)
		if parasite > 0:
			lines.append("寄生会触发 %d 个体：扣体积并各创造 1 个 size1。" % parasite)
		if contagion > 0:
			lines.append("传染会尝试复制状态。")
		if hunger > 0:
			lines.append("饥饿会触发 %d 个体：优先吞噬最小可吞噬个体。" % hunger)
	return "\n".join(lines)


func _status_help_lines_for_card(card: Dictionary) -> PackedStringArray:
	var text := "%s %s" % [card["name"], card["description"]]
	var seen := {}
	var result := _status_help_lines_for_text(text, seen)
	if not result.is_empty():
		return result
	var mode := str(card["target_mode"])
	if mode == "single" or mode == "pair" or mode == "state":
		var target := _resolve_selected_target()
		return _status_help_lines_for_statuses(target.get("statuses", {}), seen)
	if str(card["family"]) == "hazard" or text.contains("状态"):
		return _status_help_lines_for_all_slimes(seen)
	return result


func _status_help_lines_for_all_slimes(seen: Dictionary = {}) -> PackedStringArray:
	var result := PackedStringArray()
	for slime in slimes:
		result.append_array(_status_help_lines_for_statuses(slime["statuses"], seen))
	return result


func _status_help_lines_for_statuses(statuses: Dictionary, seen: Dictionary = {}) -> PackedStringArray:
	var result := PackedStringArray()
	if statuses.is_empty():
		return result
	var keys := statuses.keys()
	keys.sort()
	for key in keys:
		var status := str(key)
		if seen.has(status):
			continue
		seen[status] = true
		result.append(_status_help_line(status, int(statuses[key])))
	return result


func _status_help_lines_for_text(text: String, seen: Dictionary = {}) -> PackedStringArray:
	var result := PackedStringArray()
	var keys := STATUS_HELP.keys()
	keys.sort()
	for key in keys:
		var status := str(key)
		if seen.has(status) or not text.contains(status):
			continue
		seen[status] = true
		result.append(_status_help_line(status))
	return result


func _status_help_line(status: String, level: int = 0) -> String:
	var label := status
	if level > 0:
		label = "%s%d" % [status, level]
	var description := str(STATUS_HELP.get(status, "暂无说明。"))
	return "%s：%s" % [label, description]


func _format_size(value: float) -> String:
	if is_equal_approx(value, round(value)):
		return str(int(round(value)))
	return "%.1f" % value


func _card_color(family: String) -> Color:
	return SlimeTheme.card_color(family)


func _stylebox(color: Color, radius: int, border_color: Color = Color.TRANSPARENT, border_width: int = 0) -> StyleBoxFlat:
	return SlimeTheme.stylebox(color, radius, border_color, border_width)


func _apply_button_style(button: Button, normal: Color, hover: Color, font_color: Color) -> void:
	SlimeTheme.apply_button_style(button, normal, hover, font_color)


func _clear_container(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _log(message: String, color: String = "93a8b8") -> void:
	event_log.append(message)
	if log_label != null:
		log_label.append_text("[color=#%s]› %s[/color]\n" % [color, message])


func _run_agent_api() -> void:
	AgentApi.new(self).run()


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
	assert(_complete_selected_reward_for_self_test(0), "随机事件应能解析并完成")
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
	var old_starting_bonus := starting_slime_size_bonus
	assert(_choose_reward(slime_upgrade_event_index), "应能选择初始史莱姆升级事件")
	assert(reward_stage == REWARD_STAGE_SLIME_UPGRADE and reward_choices.size() == 3, "初始史莱姆升级应给出三项候选")
	assert(_choose_reward(0), "应能选择初始体积升级")
	assert(starting_slime_size_bonus > old_starting_bonus, "初始体积升级应持久增加初始体积")
	assert(current_battle_index == upgrade_battle + 1, "第二次事件后应进入下一关")
	assert(is_equal_approx(float(slimes[0]["size"]), 4.0 + starting_slime_size_bonus), "新战斗初始史莱姆应应用体积升级")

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
	assert(_draw_card_to_hand(), "迅捷自测需要能抽 1 张牌")
	assert(is_equal_approx(float(swiftness_subject["size"]), swiftness_before + 2.0), "迅捷应在抽牌时通过 hook 增长")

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
	_run_card_update_self_test()
	print("SLIME_ROUND_DEMO_SMOKE_OK")
	get_tree().quit()
