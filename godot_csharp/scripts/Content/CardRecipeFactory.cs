using System.Text.RegularExpressions;
using SlimeBottle.Actions;
using SlimeBottle.Data;
using SlimeBottle.Runtime;

namespace SlimeBottle.Content;

public static class CardRecipeFactory
{
	public static IReadOnlyList<GameAction> Build(CardInstance card)
	{
		var definition = card.Definition;
		var name = definition.Id;
		return name switch
		{
			"空" => [],
			"分裂" => [new SplitSlimeAction { ActionName = "分裂", Target = TargetRef.Primary, Parts = 2 }],
			"甘露" => [new GrowAllAction { ActionName = "甘露增长", Amount = N(card, 0, 1.0) }],
			"吞噬" => [new ConsumeSlimeAction { ActionName = "吞噬", Consumer = TargetRef.Primary, Victim = TargetRef.Secondary }],
			"融合" => [new MergeAllAction { ActionName = "融合" }],
			"喂食" => [new GrowSlimeAction { ActionName = "喂食", Target = TargetRef.Primary, Amount = N(card, [1, 0], 4.0) }],
			"王冠" => [new CountBasedGrowthAction { ActionName = "王冠", Target = TargetRef.Primary }],
			"孤军" => [new ScaleSingleSlimeAction { ActionName = "孤军", Multiplier = N(card, [1, 0], 1.5) }],
			"揉捏" => [new RubSlimeAction { ActionName = "揉捏", FirstGrowth = N(card, [1, 0], 3.0), StatelessBonus = N(card, [2, 1], 4.0) }],
			"砸砸" => [new SplitSlimeAction { ActionName = "砸砸", Target = TargetRef.Primary, Parts = C(card, 0, 4) }],
			"浇水" => Repeat(C(card, 1, 3), () => new GrowSlimeAction { ActionName = "浇水", Target = TargetRef.Primary, Amount = N(card, 0, 2.0) }),
			"蜕皮" => [new RemoveStatusThenGrowAction { ActionName = "蜕皮", Growth = N(card, [1, 0], 6.0) }],
			"紧急避险" => [new DestroySlimeAction { ActionName = "紧急避险消灭", Target = TargetRef.Primary }, new DrawCardsAction { ActionName = "紧急避险抽牌", Count = C(card, [0], 1) }],
			"收割" => [new HarvestAction { ActionName = "收割", MaxSize = N(card, 0, 1.0), GrowthPerDeath = N(card, 1, 2.0) }],
			"压榨培养" => [new DestroyLargestAndGrowOthersAction { ActionName = "压榨培养", Growth = N(card, 0, 2.0) }],
			"置换反应" => [new GrowSlimeAction { ActionName = "置换反应削减", Target = TargetRef.Primary, Amount = -N(card, [1, 0], 7.0) }, new GrowSlimeAction { ActionName = "置换反应增长", Target = TargetRef.Secondary, Amount = N(card, [3, 1], 7.0) }],
			"超载" => [new StatusLayerGrowthAction { ActionName = "超载", Target = TargetRef.Primary, Multiplier = N(card, [1, 0], 3.0) }],
			"削肉" => [new GrowSlimeAction { ActionName = "削肉", Target = TargetRef.Primary, Amount = -N(card, [1, 0], 6.0) }, new DrawCardsAction { ActionName = "削肉抽牌", Count = C(card, [2, 1], 2) }],
			"复仇" => [new RevengeAction { ActionName = "复仇" }],
			"萌芽" => [new CreateSlimeAction { ActionName = "萌芽", Count = C(card, 0, 2), Size = N(card, 1, 2.0) }],
			"空瓶" => [new EmptyBottleAction { ActionName = "空瓶" }],
			"燃烧" => [new DiscardThenGrowAllAction { ActionName = "燃烧" }],
			"感染" => [new InfectFromTargetAction { ActionName = "感染", Amount = 1 }],
			"诱饵" => [new CreateSlimeAction { ActionName = "诱饵", Count = C(card, 0, 1), Size = N(card, 1, 2.0), Statuses = new Dictionary<string, int> { ["牺牲"] = C(card, 2, 2) } }],
			"临终膨胀" => [new TerminalSwellingAction { ActionName = "临终膨胀", GrowthPerSacrifice = N(card, 0, 2.0) }],
			"遗嘱" => [new GrantStatusBySizeAction { ActionName = "遗嘱", MaxSize = N(card, [0], 1.0), Status = "牺牲", Amount = C(card, [1], 1) }],
			"减肥" => [new DietAction { ActionName = "减肥" }],
			"引爆" => [new TriggerStatusesOnceAction { ActionName = "引爆" }],
			"诀别礼" => [new FarewellGiftAction { ActionName = "诀别礼" }],
			"全军赴死" => [new CreateSlimeAction { ActionName = "全军赴死创造", Count = C(card, 0, 1), Size = N(card, 1, 4.0) }, new DestroyWithStatusAction { ActionName = "全军赴死消灭", Status = "牺牲" }],
			"异常转移" => [new ConvertStatusesToSacrificeAction { ActionName = "异常转移" }],
			"鲸落" => [new WhaleFallAction { ActionName = "鲸落" }],
			"净化" => [new PurifyAllAction { ActionName = "净化", CreatedSize = N(card, [1, 0], 1.0) }],
			"新生萌芽" => [new CreateSlimeAction { ActionName = "新生萌芽", Count = C(card, 0, 1), Size = N(card, 1, 1.0), Statuses = new Dictionary<string, int> { ["光合作用"] = C(card, 2, 2) } }],
			"肥沃养分" => [new FertileNutrientsAction { ActionName = "肥沃养分", Photosynthesis = C(card, 0, 1) }],
			"绿叶" => [new ExactDiscardThenStatusAction { ActionName = "绿叶", RequiredCount = C(card, [0], 2), Status = "光合作用", Amount = C(card, [1], 3) }],
			"光照" => [new LightAction { ActionName = "光照", Photosynthesis = C(card, [1, 0], 2) }],
			"掠夺" => [new PlunderStatusesIntoPhotosynthesisAction { ActionName = "掠夺" }],
			"抢掠" => [new ConsumeSlimeAction { ActionName = "抢掠", Consumer = TargetRef.Primary, Victim = TargetRef.Secondary, ExtraCopiedStatusLayers = C(card, [0], 1) }],
			"暴饮暴食" => [new GrowSlimeAction { ActionName = "暴饮暴食增长", Target = TargetRef.Primary, Amount = N(card, 0, 8.0) }, new AddStatusAction { ActionName = "暴饮暴食寄生", Target = TargetRef.Primary, Status = "寄生", Amount = C(card, 1, 2) }],
			"空腹巨兽" => [new GrowSlimeAction { ActionName = "空腹巨兽增长", Target = TargetRef.Primary, Amount = N(card, 0, 10.0) }, new AddStatusAction { ActionName = "空腹巨兽饥饿", Target = TargetRef.Primary, Status = "饥饿", Amount = 1 }],
			"适者生存" => [new AddStatusAction { ActionName = "适者生存", Target = TargetRef.Primary, Status = "成长", Amount = 1 }],
			"胃袋成长" => [new AddStatusAction { ActionName = "胃袋成长", Target = TargetRef.Primary, Status = "胃袋", Amount = 1 }],
			"分裂触媒" => [new AddStatusAction { ActionName = "分裂触媒", Target = TargetRef.Primary, Status = "肥胖", Amount = C(card, [1, 0], 2) }],
			"凝聚" => [new ConsumeSlimeAction { ActionName = "凝聚吞噬", Consumer = TargetRef.Primary, Victim = TargetRef.Secondary }, new AddStatusAction { ActionName = "凝聚肥胖", Target = TargetRef.Primary, Status = "肥胖", Amount = C(card, [0], 2) }],
			"基因编程" => [new AddStatusAction { ActionName = "基因编程", Target = TargetRef.Primary, Status = "基因克隆", Amount = 1 }],
			"基因剥离" => [new TransferStatusAction { ActionName = "基因剥离" }],
			"基因重组" => [new RecombineGenesAction { ActionName = "基因重组", CreatedCount = C(card, 1, 2), CreatedSize = N(card, 2, 1.0) }],
			"镜像" => [new MirrorSlimeAction { ActionName = "镜像" }],
			"开窍" => [new AddStatusAction { ActionName = "开窍", Target = TargetRef.Primary, Status = "灵感", Amount = 1 }],
			"传承" => [new AddStatusAction { ActionName = "传承", Target = TargetRef.Primary, Status = "遗产", Amount = 1 }],
			"哀鸣" => [new CreateSlimeAction { ActionName = "哀鸣", Count = C(card, 0, 1), Size = N(card, 1, 4.0), Statuses = new Dictionary<string, int> { ["挽歌"] = C(card, 2, 1) } }],
			"解刨" => [new DissectAction { ActionName = "解刨" }],
			"同化大法" => [new CreateSlimeAction { ActionName = "同化大法", Count = 1, Size = N(card, [0], 3.0), Statuses = new Dictionary<string, int> { ["同化"] = C(card, [1], 1) } }],
			"急速" => [new CreateSlimeAction { ActionName = "急速创造", Count = 1, Size = N(card, 0, 1.0), Statuses = new Dictionary<string, int> { ["迅捷"] = C(card, 1, 2) } }, new DrawCardsAction { ActionName = "急速抽牌", Count = 1 }],
			"基因链反应" => [new GeneChainReactionAction { ActionName = "基因链反应", Size = N(card, [2, 1], 1.0) }],
			"孢子爆发" => [new SporeBurstAction { ActionName = "孢子爆发" }],
			"胃胀气" => [new SplitByStatusLayersAction { ActionName = "胃胀气" }],
			_ when name.StartsWith("削弱", StringComparison.Ordinal) => [new WeakenRandomSlimesAction { ActionName = name, Amount = AmountSuffix(name, 2) }],
			_ when name.StartsWith("侵蚀", StringComparison.Ordinal) => [new GrowAllAction { ActionName = name, Amount = -AmountSuffix(name, 1) }],
			"裂变" => [new SplitAllSlimesAction { ActionName = "裂变", Parts = 2 }],
			"虚无" => [new DestroySlimeAction { ActionName = "虚无", Target = TargetRef.Smallest, Cause = DeathCause.Hazard }],
			_ when name.StartsWith("粘滞", StringComparison.Ordinal) => [],
			"衰变" => [new HalveAllSlimesAction { ActionName = "衰变" }],
			"溢出" => [new OverflowSplitAction { ActionName = "溢出", Threshold = 6.0 }],
			"冬眠" => [new SkipStatusAction { ActionName = "冬眠" }],
			"饥荒" => [new AddStatusAllAction { ActionName = "饥荒", Status = "饥饿", Amount = 1 }],
			"拍扁" => [new FlattenSizesAction { ActionName = "拍扁" }],
			"瘟疫" => [new AddStatusAllAction { ActionName = "瘟疫", Status = "寄生", Amount = 2 }],
			"坍缩" => [new SwapLargestSmallestStatusesAction { ActionName = "坍缩" }],
			"死亡审判" => [new DeathJudgementAction { ActionName = "死亡审判" }],
			"大浪淘沙" => [new DestroyBySizeAction { ActionName = "大浪淘沙", MaxSize = 2.0 }],
			"过敏" => [new AddStatusAllAction { ActionName = "过敏", Status = "过敏", Amount = 2 }],
			"石化" => [new AddStatusAction { ActionName = "石化", Target = TargetRef.Largest, Status = "硬化", Amount = 1 }],
			_ => [new UnimplementedCardAction { ActionName = name }]
		};
	}

	private static List<GameAction> Repeat(int count, Func<GameAction> actionFactory)
	{
		var actions = new List<GameAction>();
		for (var i = 0; i < count; i++)
			actions.Add(actionFactory());
		return actions;
	}

	private static int AmountSuffix(string name, int fallback)
	{
		var match = Regex.Match(name, @"(\d+)$");
		return match.Success ? int.Parse(match.Value) : fallback;
	}

	private static double N(CardInstance card, int index, double fallback)
	{
		return card.NumberAt(index, fallback);
	}

	private static int C(CardInstance card, int index, int fallback)
	{
		return Math.Max(0, (int)Math.Round(N(card, index, fallback)));
	}

	private static double N(CardInstance card, int[] indices, double fallback)
	{
		foreach (var index in indices)
		{
			if (card.HasNumberAt(index))
				return N(card, index, fallback);
		}
		return fallback;
	}

	private static int C(CardInstance card, int[] indices, int fallback)
	{
		return Math.Max(0, (int)Math.Round(N(card, indices, fallback)));
	}
}
