extends RefCounted


static func refresh_all(game) -> void:
	game._refresh_header()
	game._refresh_slimes()
	game._refresh_hand()
	game._refresh_round_info()
	game._refresh_reward_overlay()
	game._refresh_deck_overlay()
