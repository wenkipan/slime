extends RefCounted

const EffectPrimitives = preload("res://scripts/core/effect_primitives.gd")


static func execute(game, card: Dictionary) -> void:
	if game == null:
		return
	var card_name: String = str(game._base_card_name(card))
	var target: Dictionary = game._resolve_selected_target()
	match card_name:
		"分裂":
			game._split_slime(target, 2)
		"甘露":
			EffectPrimitives.grow_all(game, game._card_number(card, 0, 1.0))
		"吞噬":
			game._consume_chosen_with(target)
		"喂食":
			EffectPrimitives.grow_slime(game, target, game._card_number_from_indices(card, [1, 0], 4.0))
		"王冠":
			EffectPrimitives.grow_slime(game, target, float(game.slimes.size()))
		"孤军":
			if game.slimes.size() == 1 and not target.is_empty():
				target["size"] = float(target["size"]) * game._card_number_from_indices(card, [1, 0], 1.5)
			else:
				game._log("孤军需要场上只有 1 个史莱姆。", "93a8b8")
		"揉捏":
			if not target.is_empty():
				var target_id: int = int(target["id"])
				var was_stateless: bool = int(game._status_layer_count(target["statuses"])) == 0
				EffectPrimitives.grow_slime(game, target, game._card_number_from_indices(card, [1, 0], 3.0))
				if was_stateless:
					EffectPrimitives.grow_slime(game, game._find_slime(target_id), game._card_number_from_indices(card, [2, 1], 4.0))
		"砸砸":
			game._split_slime(target, game._card_count_from_indices(card, [0], 4))
		"浇水":
			for index in range(game._card_count_from_indices(card, [1], 3)):
				EffectPrimitives.grow_slime(game, target, game._card_number(card, 0, 2.0))
		"胃胀气":
			game._split_by_status_layers(target)
		"融合":
			game._merge_all()
		"紧急避险":
			game._destroy_target_and_draw(target, game._card_count_from_indices(card, [0], 1))
		"收割":
			game._harvest_size_one(game._card_number(card, 0, 1.0), game._card_number(card, 1, 2.0))
		"压榨培养":
			game._destroy_largest_and_grow_others(game._card_number(card, 0, 2.0))
		"置换反应":
			game._exchange_reaction(
				target,
				game._card_number_from_indices(card, [1, 0], 5.0),
				game._card_number_from_indices(card, [3, 1], 5.0)
			)
		"超载":
			game._overload_target(target, game._card_number_from_indices(card, [1, 0], 2.0))
		"削肉":
			game._shear_target(
				target,
				game._card_number_from_indices(card, [1, 0], 6.0),
				game._card_count_from_indices(card, [2, 1], 2)
			)
		"复仇":
			game._revenge_from_target(target)
		"萌芽":
			EffectPrimitives.create_slime_copies(game, game._card_count_from_indices(card, [0], 2), game._card_number(card, 1, 1.0), {})
		"空瓶":
			EffectPrimitives.draw_cards(game, 1 + (game._card_count_from_indices(card, [1], 1) if game.slimes.size() == 1 else 0))
		"燃烧":
			var burned_cards: int = int(EffectPrimitives.discard_remaining_hand(game))
			if burned_cards > 0:
				EffectPrimitives.grow_all(game, float(burned_cards))
			else:
				game._log("燃烧没有可弃置的剩余手牌。", "93a8b8")
		"感染":
			game._infect_from_target(target, game._card_count_from_indices(card, [0], 1))
		"诱饵":
			EffectPrimitives.create_slime_copies(
				game,
				game._card_count_from_indices(card, [0], 1),
				game._card_number(card, 1, 1.0),
				{"牺牲": game._card_count_from_indices(card, [2], 2)}
			)
		"临终膨胀":
			game._terminal_swelling(target, game._card_number(card, 0, 1.0))
		"遗嘱":
			game._grant_sacrifice_to_size_one(game._card_number(card, 0, 1.0), game._card_count_from_indices(card, [1], 1))
		"减肥":
			game._play_all_consume_from_deck(target)
		"引爆":
			for index in range(game._card_count_from_indices(card, [0], 1)):
				game._trigger_all_statuses_once(target)
		"诀别礼":
			var farewell_cards: int = int(game._discard_remaining_hand(game.pending_discard_count))
			if farewell_cards > 0:
				EffectPrimitives.add_status(game, target, "牺牲", farewell_cards)
			else:
				game._log("诀别礼没有可弃置的剩余手牌。", "93a8b8")
		"全军赴死":
			EffectPrimitives.create_slime_copies(game, game._card_count_from_indices(card, [0], 1), game._card_number(card, 1, 1.0), {})
			game._destroy_all_with_status("牺牲")
		"异常转移":
			game._convert_statuses_to_sacrifice(target)
		"鲸落":
			game._whale_fall(game._card_count_from_indices(card, [0], 1))
		"净化":
			game._purify_all(game._card_count_from_indices(card, [0], 1), game._card_number(card, 1, 1.0))
		"新生萌芽":
			EffectPrimitives.create_slime_copies(
				game,
				game._card_count_from_indices(card, [0], 1),
				game._card_number(card, 1, 1.0),
				{"光合作用": game._card_count_from_indices(card, [2], 2)}
			)
		"光照":
			if game._consume_chosen_with(target):
				EffectPrimitives.add_status(game, target, "光合作用", game._card_count_from_indices(card, [1, 0], 1))
		"肥沃养分":
			game._fertile_nutrients(game._card_count_from_indices(card, [0], 1))
		"绿叶":
			if game._discard_exact_remaining_hand(game._card_count_from_indices(card, [0], 2), "绿叶"):
				EffectPrimitives.add_status(game, target, "光合作用", game._card_count_from_indices(card, [1], 2))
		"掠夺":
			game._plunder_statuses_into_photosynthesis(target)
		"抢掠":
			game._rob_chosen_with(target, game._card_count_from_indices(card, [0], 1))
		"暴饮暴食":
			EffectPrimitives.grow_slime(game, target, game._card_number(card, 0, 8.0))
			EffectPrimitives.add_status(game, target, "寄生", game._card_count_from_indices(card, [1], 2))
		"空腹巨兽":
			EffectPrimitives.grow_slime(game, target, game._card_number(card, 0, 10.0))
			EffectPrimitives.add_status(game, target, "饥饿", 1)
		"适者生存":
			EffectPrimitives.add_status(game, target, "成长", 1)
		"胃袋成长":
			EffectPrimitives.add_status(game, target, "胃袋", 1)
		"分裂触媒":
			EffectPrimitives.add_status(game, target, "肥胖", game._card_count_from_indices(card, [1, 0], 2))
		"蜕皮":
			if game._remove_one_status(target):
				EffectPrimitives.grow_slime(game, target, game._card_number_from_indices(card, [1], 5.0))
			else:
				game._log("蜕皮需要目标携带状态。", "93a8b8")
		"凝聚":
			if game._consume_chosen_with(target):
				EffectPrimitives.add_status(game, target, "肥胖", game._card_count_from_indices(card, [0], 2))
		"基因编程":
			EffectPrimitives.add_status(game, target, "基因克隆", 1)
		"基因剥离":
			game._transfer_status_to_secondary(target)
		"基因重组":
			game._recombine_genes(
				target,
				game._card_count_from_indices(card, [1, 0], 2),
				game._card_number_from_indices(card, [2, 1], 1.0)
			)
		"镜像":
			if not target.is_empty():
				EffectPrimitives.create_slime(game, float(target["size"]), target["statuses"])
		"开窍":
			EffectPrimitives.add_status(game, target, "灵感", 1)
		"传承":
			EffectPrimitives.add_status(game, target, "遗产", 1)
		"哀鸣":
			EffectPrimitives.create_slime_copies(
				game,
				game._card_count_from_indices(card, [0], 1),
				game._card_number(card, 1, 1.0),
				{"挽歌": game._card_count_from_indices(card, [2], 1)}
			)
		"解刨":
			game._dissect_target(target)
		"同化大法":
			EffectPrimitives.create_slime_copies(
				game,
				1,
				game._card_number(card, 0, 3.0),
				{"同化": game._card_count_from_indices(card, [1], 1)}
			)
		"急速":
			EffectPrimitives.create_slime_copies(
				game,
				1,
				game._card_number(card, 0, 1.0),
				{"迅捷": game._card_count_from_indices(card, [1], 2)}
			)
			EffectPrimitives.draw_cards(game, 1)
		"基因链反应":
			game._gene_chain_reaction(
				game._card_count_from_indices(card, [1], 1),
				game._card_number_from_indices(card, [2], 1.0)
			)
		"孢子爆发":
			game._spore_burst(target)
		"空":
			game._log("本回合负面卡为空。", "93a8b8")
		"裂变":
			game._split_all_slimes()
		"削弱2", "削弱4", "削弱6", "削弱8":
			game._weaken_random_slimes(game._hazard_amount(card_name))
		"侵蚀1", "侵蚀2", "侵蚀3":
			game._erode_all(game._hazard_amount(card_name))
		"虚无":
			EffectPrimitives.destroy_slime(game, game._smallest_slime())
		"粘滞3":
			pass
		"衰变":
			for slime in game.slimes:
				slime["size"] = floor(float(slime["size"]) * 0.5)
		"溢出":
			var overflow_ids: Array[int] = []
			for slime in game.slimes:
				if float(slime["size"]) >= 6.0:
					overflow_ids.append(int(slime["id"]))
			for slime_id in overflow_ids:
				game._split_slime(game._find_slime(slime_id), 2)
		"大浪淘沙":
			game._destroy_slimes_by_size(2.0)
		"冬眠":
			game.skip_status_next = true
		"饥荒":
			for slime in game.slimes:
				EffectPrimitives.add_status(game, slime, "饥饿", 1)
		"拍扁":
			game._flatten_sizes()
		"瘟疫":
			for slime in game.slimes:
				EffectPrimitives.add_status(game, slime, "寄生", 2)
		"坍缩":
			game._swap_largest_and_smallest_statuses()
		"反噬":
			for slime in game.slimes:
				slime["size"] = float(slime["size"]) - float(game._status_layer_count(slime["statuses"]))
		"死亡审判":
			game._death_judgement()
		"过敏":
			for slime in game.slimes:
				EffectPrimitives.add_status(game, slime, "过敏", 2)
		"石化":
			EffectPrimitives.add_status(game, game._largest_slime(), "硬化", 1)
