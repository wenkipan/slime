extends RefCounted

const GROW_SLIME := "grow_slime"
const GROW_SLIME_BY_ID := "grow_slime_by_id"
const GROW_ALL := "grow_all"
const CREATE_SLIME := "create_slime"
const CREATE_SLIME_COPIES := "create_slime_copies"
const ADD_STATUS := "add_status"
const DRAW_CARDS := "draw_cards"
const DESTROY_SLIME := "destroy_slime"
const DISCARD_REMAINING_HAND := "discard_remaining_hand"


static func apply(game, effect: Dictionary):
	match str(effect.get("op", "")):
		GROW_SLIME:
			grow_slime(game, effect.get("slime", {}), float(effect.get("amount", 0.0)))
		GROW_SLIME_BY_ID:
			grow_slime_by_id(game, int(effect.get("slime_id", -1)), float(effect.get("amount", 0.0)))
		GROW_ALL:
			grow_all(game, float(effect.get("amount", 0.0)))
		CREATE_SLIME:
			return create_slime(game, float(effect.get("size", 1.0)), effect.get("statuses", {}))
		CREATE_SLIME_COPIES:
			return create_slime_copies(
				game,
				int(effect.get("count", 1)),
				float(effect.get("size", 1.0)),
				effect.get("statuses", {})
			)
		ADD_STATUS:
			return add_status(
				game,
				effect.get("slime", {}),
				str(effect.get("status", "")),
				int(effect.get("amount", 1))
			)
		DRAW_CARDS:
			return draw_cards(game, int(effect.get("count", 1)))
		DESTROY_SLIME:
			return destroy_slime(game, effect.get("slime", {}), int(effect.get("sacrifice_multiplier", 1)))
		DISCARD_REMAINING_HAND:
			return discard_remaining_hand(game, int(effect.get("limit", -1)))
	return null


static func grow_slime(game, slime: Dictionary, amount: float) -> void:
	if game == null:
		return
	game._grow_slime(slime, amount)


static func grow_slime_by_id(game, slime_id: int, amount: float) -> void:
	if game == null:
		return
	grow_slime(game, game._find_slime(slime_id), amount)


static func grow_all(game, amount: float) -> void:
	if game == null:
		return
	game._grow_all(amount)


static func create_slime(game, slime_size: float, statuses: Dictionary) -> Dictionary:
	if game == null:
		return {}
	return game._create_slime(slime_size, statuses)


static func create_slime_copies(game, count: int, slime_size: float, statuses: Dictionary) -> int:
	if game == null:
		return 0
	return game._create_slime_copies(count, slime_size, statuses)


static func add_status(game, slime: Dictionary, status: String, amount: int = 1) -> bool:
	if game == null:
		return false
	return game._add_status(slime, status, amount)


static func draw_cards(game, count: int) -> int:
	if game == null:
		return 0
	return game._draw_cards_to_hand(count, game.DRAW_SOURCE_CARD_EFFECT)


static func destroy_slime(game, slime: Dictionary, sacrifice_multiplier: int = 1) -> bool:
	if game == null:
		return false
	return game._destroy_slime(slime, sacrifice_multiplier)


static func discard_remaining_hand(game, limit: int = -1) -> int:
	if game == null:
		return 0
	return game._discard_remaining_hand(limit)
