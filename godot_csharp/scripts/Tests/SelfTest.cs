using Godot;
using SlimeBottle.Runtime;
using SlimeBottle.Serialization;

namespace SlimeBottle.Tests;

public static class SelfTest
{
	public static bool Run(Main main)
	{
		try
		{
			var firstHash = RunScenario(main);
			var secondHash = RunScenario(main);
			if (firstHash != secondHash)
			{
				GD.PushError($"稳定快照不一致：{firstHash} != {secondHash}");
				return false;
			}

			GD.Print($"SLIME_CSHARP_SNAPSHOT {firstHash}");
			return true;
		}
		catch (Exception ex)
		{
			GD.PushError(ex.ToString());
			return false;
		}
	}

	private static string RunScenario(Main main)
	{
		var hashes = new List<string>
		{
			RunBasicScenario(main),
			RunActionCoverageScenario(main),
			RunRewardProgressionScenario(main),
			RunRewardSystemScenario(main),
			RunSnapshotRoundTripScenario(main)
		};
		return string.Join("|", hashes);
	}

	private static string RunBasicScenario(Main main)
	{
		var engine = main.CreateConfiguredEngine();
		try
		{
			engine.StartNewRun(42);
			Assert(engine.State.Hand.Names().Take(3).SequenceEqual(["分裂", "甘露", "吞噬"]), "首回合保底手牌不正确");

			var initialSlime = engine.State.Slimes.Single().Id;
			Assert(engine.PlayCard("甘露"), "无法打出甘露");
			Assert(engine.State.TotalSize > 4.0, "甘露没有增长");

			Assert(engine.PlayCard("分裂", initialSlime), "无法打出分裂");
			Assert(engine.State.Slimes.Count == 2, "分裂后史莱姆数量不正确");

			var ids = engine.State.Slimes.OrderBy(slime => slime.Id).Select(slime => slime.Id).ToArray();
			Assert(engine.PlayCard("吞噬", ids[0], ids[1]), "无法打出吞噬");
			Assert(engine.State.Slimes.Count == 1, "吞噬后史莱姆数量不正确");
			Assert(!engine.State.GameOver, "基础操作不应直接失败");

			return StableSnapshot.Hash(engine.State);
		}
		finally
		{
			engine.Free();
		}
	}

	private static string RunActionCoverageScenario(Main main)
	{
		var engine = main.CreateConfiguredEngine();
		try
		{
			engine.StartNewRun(7);
			engine.State.TargetSize = 9999.0;
			engine.State.Hand.Cards.Clear();
			var a = engine.State.Slimes.Single();
			var b = engine.CreateSlimeDirect(2.0, new Dictionary<string, int>())!;
			var c = engine.CreateSlimeDirect(1.0, new Dictionary<string, int>())!;
			engine.AddStatusDirect(a, "牺牲", 2, engine.CreateContext());
			engine.AddStatusDirect(a, "光合作用", 1, engine.CreateContext());

			Execute(engine, "感染", a.Id, -1, "牺牲");
			Assert(b.StatusLevel("牺牲") > 0 && c.StatusLevel("牺牲") > 0, "感染没有复制状态");

			Execute(engine, "引爆", a.Id);
			Assert(engine.State.TotalSize > 7.0, "引爆没有触发增长类状态");

			Execute(engine, "基因剥离", a.Id, b.Id, "光合作用");
			Assert(a.StatusLevel("光合作用") == 0 && b.StatusLevel("光合作用") > 0, "基因剥离没有转移状态");

			Execute(engine, "异常转移", b.Id);
			Assert(b.Statuses.Count == 1 && b.StatusLevel("牺牲") > 0, "异常转移没有转换为牺牲");

			Execute(engine, "基因重组", b.Id);
			Assert(engine.State.Slimes.Count >= 4, "基因重组没有创造继承个体");

			var sporeTarget = engine.State.Slimes.First(slime => slime.StatusLayerCount() > 0);
			var beforeLayers = engine.StatusLayerCount();
			Execute(engine, "孢子爆发", sporeTarget.Id);
			Assert(engine.StatusLayerCount() >= beforeLayers, "孢子爆发没有分配状态");

			Assert(engine.State.EventLog.All(line => !line.Contains("尚未补齐", StringComparison.Ordinal)), "仍有卡牌配方占位被触发");
			return StableSnapshot.Hash(engine.State);
		}
		finally
		{
			engine.Free();
		}
	}

	private static string RunRewardProgressionScenario(Main main)
	{
		var engine = main.CreateConfiguredEngine();
		try
		{
			engine.StartNewRun(11);
			engine.State.TargetSize = engine.State.TotalSize + 1.0;
			Assert(engine.PlayCard("甘露"), "奖励推进场景无法打出甘露");
			Assert(engine.State.AwaitingReward && engine.State.RewardEventsRemaining == 2, "胜利后没有进入两次奖励事件");
			ForceReward(engine, new RewardChoice { Kind = RewardKind.Gold, Label = "测试金币", Gold = 8 });
			Assert(engine.ChooseReward(0), "第一次奖励选择失败");
			Assert(engine.State.AwaitingReward && engine.State.RewardEventsRemaining == 1, "第一次奖励后没有继续事件");
			ForceReward(engine, new RewardChoice { Kind = RewardKind.Gold, Label = "测试金币", Gold = 8 });
			Assert(engine.ChooseReward(0), "第二次奖励选择失败");
			Assert(!engine.State.AwaitingReward && engine.State.CurrentBattleIndex == 1 && engine.State.CurrentRound == 1, "奖励结束后没有进入下一关");
			return StableSnapshot.Hash(engine.State);
		}
		finally
		{
			engine.Free();
		}
	}

	private static string RunRewardSystemScenario(Main main)
	{
		var engine = main.CreateConfiguredEngine();
		try
		{
			engine.StartNewRun(19);
			engine.State.TargetSize = 9999.0;
			var initialDeckCount = engine.State.RunDeckNames.Count;

			engine.State.AwaitingReward = true;
			engine.State.RewardEventsRemaining = 1;
			ForceReward(engine, new RewardChoice { Kind = RewardKind.GainPack, Label = "测试卡包" });
			Assert(engine.ChooseReward(0), "卡牌包入口失败");
			Assert(engine.State.RewardChoices.Any(choice => choice.Kind == RewardKind.GainCard), "卡牌包没有生成卡牌");
			Assert(engine.BackReward(), "卡牌包返回奖励类型失败");
			Assert(engine.State.RewardStage == "type", "卡牌包返回后没有回到奖励类型选择");
			ForceReward(engine, new RewardChoice { Kind = RewardKind.GainPack, Label = "测试卡包" });
			Assert(engine.ChooseReward(0), "卡牌包二次入口失败");
			Assert(engine.ChooseReward(0), "领取卡牌失败");
			Assert(engine.State.RunDeckNames.Count == initialDeckCount + 1, "领取卡牌没有加入卡组");

			engine.State.AwaitingReward = true;
			engine.State.RewardEventsRemaining = 1;
			ForceReward(engine, new RewardChoice { Kind = RewardKind.UpgradePack, Label = "测试升级" });
			Assert(engine.ChooseReward(0), "升级包入口失败");
			var upgradeIndex = engine.State.RewardChoices.FindIndex(choice => choice.Kind == RewardKind.UpgradeCard);
			Assert(upgradeIndex >= 0, "升级包没有生成可升级卡");
			Assert(engine.ChooseReward(upgradeIndex), "升级卡失败");
			Assert(engine.State.RunDeckNames.Any(name => name.Contains('[', StringComparison.Ordinal)), "升级没有写回卡组");

			engine.State.AwaitingReward = true;
			engine.State.RewardEventsRemaining = 1;
			var beforeRemove = engine.State.RunDeckNames.Count;
			ForceReward(engine, new RewardChoice { Kind = RewardKind.RemovePack, Label = "测试删牌" });
			Assert(engine.ChooseReward(0), "删牌入口失败");
			Assert(engine.ChooseReward(0), "删牌失败");
			Assert(engine.State.RunDeckNames.Count == beforeRemove - 1, "删牌没有减少卡组");

			engine.State.AwaitingReward = true;
			engine.State.RewardEventsRemaining = 1;
			engine.State.Gold = 100;
			ForceReward(engine, new RewardChoice { Kind = RewardKind.Shop, Label = "测试商店" });
			Assert(engine.ChooseReward(0), "商店入口失败");
			var shopCardIndex = engine.State.RewardChoices.FindIndex(choice => choice.Kind == RewardKind.ShopCard);
			Assert(shopCardIndex >= 0, "商店没有商品");
			var goldBeforeBuy = engine.State.Gold;
			Assert(engine.ChooseReward(shopCardIndex), "商店购买失败");
			Assert(engine.State.Gold < goldBeforeBuy, "商店购买没有扣金币");
			var refreshIndex = engine.State.RewardChoices.FindIndex(choice => choice.Kind == RewardKind.ShopRefresh);
			Assert(refreshIndex >= 0 && engine.ChooseReward(refreshIndex), "商店刷新失败");
			var removeServiceIndex = engine.State.RewardChoices.FindIndex(choice => choice.Kind == RewardKind.ShopRemoveService);
			Assert(removeServiceIndex >= 0 && engine.ChooseReward(removeServiceIndex), "商店删牌服务入口失败");
			Assert(engine.State.RewardChoices.Any(choice => choice.Kind == RewardKind.ShopRemoveCard), "商店删牌服务没有生成卡组项");
			Assert(engine.BackReward(), "商店删牌服务返回失败");
			Assert(engine.State.RewardStage == "shop" && engine.State.RewardChoices.Any(choice => choice.Kind == RewardKind.ShopRemoveService), "商店删牌返回后没有回到商店");
			removeServiceIndex = engine.State.RewardChoices.FindIndex(choice => choice.Kind == RewardKind.ShopRemoveService);
			Assert(removeServiceIndex >= 0 && engine.ChooseReward(removeServiceIndex), "商店删牌服务二次入口失败");
			Assert(engine.ChooseReward(0), "商店删牌购买失败");
			Assert(engine.State.RewardStage == "shop", "商店删牌后没有回到商店");
			var shopBattleBeforeBack = engine.State.CurrentBattleIndex;
			Assert(engine.BackReward(), "商店返回/离开失败");
			Assert(!engine.State.AwaitingReward && engine.State.CurrentBattleIndex == shopBattleBeforeBack + 1, "商店返回应消耗当前非战斗事件并进入下一关");

			engine.State.AwaitingReward = true;
			engine.State.RewardEventsRemaining = 1;
			ForceReward(engine, new RewardChoice { Kind = RewardKind.SlimeUpgradePack, Label = "测试初始升级" });
			Assert(engine.ChooseReward(0), "初始史莱姆升级入口失败");
			Assert(engine.ChooseReward(0), "初始史莱姆升级选择失败");
			Assert(engine.State.StartingSlimeSizeBonus > 0 || engine.State.StartingSlimeStatuses.Count > 0, "初始史莱姆升级未生效");

			engine.State.AwaitingReward = true;
			engine.State.RewardEventsRemaining = 1;
			ForceReward(engine, new RewardChoice { Kind = RewardKind.RandomEvent, Label = "测试随机事件" });
			Assert(engine.ChooseReward(0), "随机事件揭示失败");
			Assert(engine.State.RewardStage == "random_event_result" && engine.State.RewardChoices.Count == 1, "随机事件没有揭示结果");

			return StableSnapshot.Hash(engine.State);
		}
		finally
		{
			engine.Free();
		}
	}

	private static string RunSnapshotRoundTripScenario(Main main)
	{
		var engine = main.CreateConfiguredEngine();
		var imported = main.CreateConfiguredEngine();
		try
		{
			engine.StartNewRun(123);
			engine.State.TargetSize = 9999.0;
			var slime = engine.State.Slimes.Single();
			engine.AddStatusDirect(slime, "光合作用", 1, engine.CreateContext());
			slime.StatusCooldowns["光合作用"] = 2;
			engine.State.StartingSlimeSizeBonus = 2.0;
			engine.State.StartingSlimeStatuses["胃袋"] = 1;
			var upgraded = engine.Content.CreateUpgradedVariant(engine.Content.Card("喂食"), 1, 1);
			Assert(upgraded.Name == "喂食[+1]", "升级卡标题没有使用累计升级次数");
			Assert(Math.Abs(upgraded.NumberAt(1, 4.0) - 5.0) < 0.000001, "升级卡数字没有直接写入定义");
			engine.State.RunDeckNames[0] = upgraded.SerializedName;
			engine.State.DiscardPile.AddBottom(new CardInstance(engine.State.NextCardInstanceId++, upgraded));

			var json = StableSnapshot.ToJson(engine.State);
			imported.LoadState(StableSnapshot.Import(imported.Content, json));
			Assert(StableSnapshot.Hash(engine.State) == StableSnapshot.Hash(imported.State), "快照导入后 hash 不一致");
			Assert(imported.Content.TryCard(upgraded.SerializedName) != null, "升级卡变体没有从快照名恢复");
			Assert(imported.State.StartingSlimeStatuses.GetValueOrDefault("胃袋") == 1, "初始史莱姆状态没有恢复");
			Assert(imported.State.Slimes.Single().StatusCooldowns.GetValueOrDefault("光合作用") == 2, "状态冷却没有恢复");

			var target = engine.State.Slimes.Single().Id;
			Assert(engine.PlayCard("分裂", target), "原状态导入续玩前无法打出分裂");
			Assert(imported.PlayCard("分裂", target), "导入状态无法续玩同一张牌");
			Assert(StableSnapshot.Hash(engine.State) == StableSnapshot.Hash(imported.State), "导入后续玩结果不一致");
			return StableSnapshot.Hash(imported.State);
		}
		finally
		{
			imported.Free();
			engine.Free();
		}
	}

	private static void Execute(SlimeBottle.Flow.GameEngine engine, string cardName, int primary = -1, int secondary = -1, string statusChoice = "")
	{
		var card = new CardInstance(engine.State.NextCardInstanceId++, engine.Content.Card(cardName));
		var context = engine.CreateContext().ForCard(card, primary, secondary, statusChoice);
		Assert(engine.ExecuteCardFromEffect(card, context), $"执行 {cardName} 失败");
	}

	private static void ForceReward(SlimeBottle.Flow.GameEngine engine, RewardChoice choice)
	{
		engine.State.RewardChoices.Clear();
		engine.State.RewardChoices.Add(choice);
		engine.State.AwaitingReward = true;
	}

	private static void Assert(bool condition, string message)
	{
		if (!condition)
			throw new InvalidOperationException(message);
	}
}
