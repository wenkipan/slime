using SlimeBottle.Flow;
using SlimeBottle.Runtime;

namespace SlimeBottle.Actions;

public sealed class CountBasedGrowthAction : GameAction
{
	public TargetRef Target { get; init; } = TargetRef.Primary;

	public override void Execute(ActionContext context)
	{
		var slime = context.Engine.ResolveTarget(Target, context);
		if (slime == null)
			return;
		context.Executor.Execute(new GrowSlimeAction { ActionName = "个数增长", Target = TargetRef.Explicit, ExplicitTargetId = slime.Id, Amount = context.State.Slimes.Count }, context.WithTargets(slime.Id));
	}
}

public sealed class RemoveStatusThenGrowAction : GameAction
{
	public double Growth { get; init; } = 6.0;

	public override void Execute(ActionContext context)
	{
		var slime = context.Engine.ResolveTarget(TargetRef.Primary, context);
		if (slime == null)
			return;
		if (!slime.RemoveOneStatus(context.StatusChoice))
		{
			context.Engine.Log("蜕皮需要目标携带状态。");
			return;
		}
		context.Engine.RemoveStatusLayers(slime, 1);
		context.Executor.Execute(new GrowSlimeAction { ActionName = "蜕皮增长", Target = TargetRef.Explicit, ExplicitTargetId = slime.Id, Amount = Growth }, context.WithTargets(slime.Id));
	}
}

public sealed class HarvestAction : GameAction
{
	public double MaxSize { get; init; } = 1.0;
	public double GrowthPerDeath { get; init; } = 2.0;

	public override void Execute(ActionContext context)
	{
		var ids = context.State.Slimes.Where(slime => slime.Size <= MaxSize).Select(slime => slime.Id).ToArray();
		foreach (var id in ids)
			context.Executor.Execute(new DestroySlimeAction { ActionName = "收割消灭", Target = TargetRef.Explicit, ExplicitTargetId = id }, context);
		var largest = context.State.LargestSlime();
		if (largest != null && ids.Length > 0)
			context.Executor.Execute(new GrowSlimeAction { ActionName = "收割增长", Target = TargetRef.Explicit, ExplicitTargetId = largest.Id, Amount = ids.Length * GrowthPerDeath }, context.WithTargets(largest.Id));
	}
}

public sealed class DestroyLargestAndGrowOthersAction : GameAction
{
	public double Growth { get; init; } = 2.0;

	public override void Execute(ActionContext context)
	{
		var largest = context.State.LargestSlime();
		if (largest == null)
			return;
		context.Executor.Execute(new DestroySlimeAction { ActionName = "消灭最大个体", Target = TargetRef.Explicit, ExplicitTargetId = largest.Id }, context);
		foreach (var slime in context.State.Slimes.ToArray())
			context.Executor.Execute(new GrowSlimeAction { ActionName = "培养增长", Target = TargetRef.Explicit, ExplicitTargetId = slime.Id, Amount = Growth }, context.WithTargets(slime.Id));
	}
}

public sealed class StatusLayerGrowthAction : GameAction
{
	public TargetRef Target { get; init; } = TargetRef.Primary;
	public double Multiplier { get; init; } = 1.0;

	public override void Execute(ActionContext context)
	{
		var slime = context.Engine.ResolveTarget(Target, context);
		if (slime == null)
			return;
		context.Executor.Execute(new GrowSlimeAction { ActionName = "状态层增长", Target = TargetRef.Explicit, ExplicitTargetId = slime.Id, Amount = slime.StatusLayerCount() * Multiplier }, context.WithTargets(slime.Id));
	}
}

public sealed class EmptyBottleAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		var count = context.State.Slimes.Count == 1 ? 2 : 1;
		context.Executor.Execute(new DrawCardsAction { ActionName = "空瓶抽牌", Count = count }, context);
	}
}

public sealed class TerminalSwellingAction : GameAction
{
	public double GrowthPerSacrifice { get; init; } = 2.0;

	public override void Execute(ActionContext context)
	{
		var target = context.Engine.ResolveTarget(TargetRef.Primary, context);
		if (target == null)
			return;
		var sacrificeLayers = context.State.Slimes.Sum(slime => slime.StatusLevel("牺牲"));
		context.Executor.Execute(new GrowSlimeAction { ActionName = "临终膨胀增长", Target = TargetRef.Explicit, ExplicitTargetId = target.Id, Amount = sacrificeLayers * GrowthPerSacrifice }, context.WithTargets(target.Id));
	}
}

public sealed class GrantStatusBySizeAction : GameAction
{
	public double MaxSize { get; init; }
	public string Status { get; init; } = "";
	public int Amount { get; init; } = 1;

	public override void Execute(ActionContext context)
	{
		foreach (var slime in context.State.Slimes.Where(slime => slime.Size <= MaxSize).ToArray())
			context.Executor.Execute(new AddStatusAction { ActionName = "按体积注入状态", Target = TargetRef.Explicit, ExplicitTargetId = slime.Id, Status = Status, Amount = Amount }, context.WithTargets(slime.Id));
	}
}

public sealed class DestroyWithStatusAction : GameAction
{
	public string Status { get; init; } = "";

	public override void Execute(ActionContext context)
	{
		var ids = context.State.Slimes.Where(slime => slime.StatusLevel(Status) > 0).Select(slime => slime.Id).ToArray();
		foreach (var id in ids)
			context.Executor.Execute(new DestroySlimeAction { ActionName = "按状态消灭", Target = TargetRef.Explicit, ExplicitTargetId = id }, context);
	}
}

public sealed class WhaleFallAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		var largest = context.State.LargestSlime();
		if (largest == null)
			return;
		var id = largest.Id;
		context.Executor.Execute(new DestroySlimeAction { ActionName = "鲸落消灭", Target = TargetRef.Explicit, ExplicitTargetId = id }, context);
		foreach (var slime in context.State.Slimes.ToArray())
			context.Executor.Execute(new AddStatusAction { ActionName = "鲸落牺牲", Target = TargetRef.Explicit, ExplicitTargetId = slime.Id, Status = "牺牲", Amount = 1 }, context.WithTargets(slime.Id));
	}
}

public sealed class PurifyAllAction : GameAction
{
	public double CreatedSize { get; init; } = 1.0;

	public override void Execute(ActionContext context)
	{
		var removed = 0;
		foreach (var slime in context.State.Slimes)
		{
			removed += slime.StatusLayerCount();
			slime.Statuses.Clear();
		}
		if (removed > 0)
			context.Executor.Execute(new CreateSlimeAction { ActionName = "净化创造", Count = removed, Size = CreatedSize }, context);
	}
}

public sealed class FertileNutrientsAction : GameAction
{
	public int Photosynthesis { get; init; } = 1;

	public override void Execute(ActionContext context)
	{
		var largest = context.State.LargestSlime();
		if (largest == null)
			return;
		context.Executor.Execute(new DestroySlimeAction { ActionName = "肥沃养分消灭", Target = TargetRef.Explicit, ExplicitTargetId = largest.Id }, context);
		foreach (var slime in context.State.Slimes.ToArray())
			context.Executor.Execute(new AddStatusAction { ActionName = "肥沃养分光合作用", Target = TargetRef.Explicit, ExplicitTargetId = slime.Id, Status = "光合作用", Amount = Photosynthesis }, context.WithTargets(slime.Id));
	}
}

public sealed class MirrorSlimeAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		var slime = context.Engine.ResolveTarget(TargetRef.Primary, context);
		if (slime == null)
			return;
		context.Executor.Execute(new CreateSlimeAction { ActionName = "镜像创造", Count = 1, Size = slime.Size, Statuses = slime.CopyStatuses() }, context);
	}
}

public sealed class GeneChainReactionAction : GameAction
{
	public double Size { get; init; } = 1.0;

	public override void Execute(ActionContext context)
	{
		var count = context.State.Slimes.Sum(slime => slime.StatusLayerCount());
		if (count > 0)
			context.Executor.Execute(new CreateSlimeAction { ActionName = "基因链创造", Count = count, Size = Size }, context);
	}
}

public sealed class SkipStatusAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		context.State.SkipStatusNext = true;
	}
}

public sealed class DeathJudgementAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		if (context.State.SlimesDiedThisRound <= 0)
			return;
		foreach (var slime in context.State.Slimes.ToArray())
			context.Executor.Execute(new GrowSlimeAction { ActionName = "死亡审判", Target = TargetRef.Explicit, ExplicitTargetId = slime.Id, Amount = -1.0 }, context.WithTargets(slime.Id));
	}
}

public sealed class UnimplementedCardAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		context.Engine.Log($"{ActionName} 的 C# Action 配方尚未补齐。");
	}
}

public sealed class ExactDiscardThenStatusAction : GameAction
{
	public int RequiredCount { get; init; } = 1;
	public string Status { get; init; } = "";
	public int Amount { get; init; } = 1;

	public override void Execute(ActionContext context)
	{
		var target = context.Engine.ResolveTarget(TargetRef.Primary, context);
		if (target == null)
			return;
		if (context.State.Hand.Count < RequiredCount)
		{
			context.Engine.Log($"{ActionName} 需要弃置 {RequiredCount} 张剩余手牌。");
			return;
		}
		context.Executor.Execute(new DiscardRemainingHandAction { ActionName = "精确弃牌", Limit = RequiredCount }, context);
		context.Executor.Execute(new AddStatusAction { ActionName = $"{ActionName}注入", Target = TargetRef.Explicit, ExplicitTargetId = target.Id, Status = Status, Amount = Amount }, context.WithTargets(target.Id));
	}
}

public sealed class FarewellGiftAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		var target = context.Engine.ResolveTarget(TargetRef.Primary, context);
		if (target == null)
			return;
		var limit = context.CountChoice > 0 ? context.CountChoice : -1;
		context.Executor.Execute(new DiscardRemainingHandAction { ActionName = "诀别礼弃牌", Limit = limit }, context);
		if (context.LastIntResult <= 0)
		{
			context.Engine.Log("诀别礼没有可弃置的剩余手牌。");
			return;
		}
		context.Executor.Execute(new AddStatusAction { ActionName = "诀别礼牺牲", Target = TargetRef.Explicit, ExplicitTargetId = target.Id, Status = "牺牲", Amount = context.LastIntResult }, context.WithTargets(target.Id));
	}
}

public sealed class InfectFromTargetAction : GameAction
{
	public int Amount { get; init; } = 1;

	public override void Execute(ActionContext context)
	{
		var source = context.Engine.ResolveTarget(TargetRef.Primary, context);
		if (source == null)
			return;
		var status = string.IsNullOrWhiteSpace(context.StatusChoice) ? context.Engine.DominantStatusName(source) : context.StatusChoice;
		if (string.IsNullOrWhiteSpace(status) || source.StatusLevel(status) <= 0)
		{
			context.Engine.Log("感染没有可复制的状态。");
			return;
		}
		foreach (var slime in context.State.Slimes.Where(slime => slime.Id != source.Id).ToArray())
			context.Executor.Execute(new AddStatusAction { ActionName = "感染注入", Target = TargetRef.Explicit, ExplicitTargetId = slime.Id, Status = status, Amount = Amount }, context.WithTargets(slime.Id));
	}
}

public sealed class TransferStatusAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		var source = context.Engine.ResolveTarget(TargetRef.Primary, context);
		var receiver = context.Engine.ResolveTarget(TargetRef.Secondary, context);
		if (source == null || receiver == null)
			return;
		if (context.Engine.CanTriggerStatus(receiver, "硬化"))
		{
			context.Engine.Log("基因剥离的 B 目标无法携带更多状态。");
			return;
		}
		var status = string.IsNullOrWhiteSpace(context.StatusChoice) ? context.Engine.DominantStatusName(source) : context.StatusChoice;
		var amount = source.StatusLevel(status);
		if (string.IsNullOrWhiteSpace(status) || amount <= 0)
		{
			context.Engine.Log("基因剥离没有可转移的状态。");
			return;
		}
		context.Executor.Execute(new AddStatusAction { ActionName = "基因剥离注入", Target = TargetRef.Explicit, ExplicitTargetId = receiver.Id, Status = status, Amount = amount }, context.WithTargets(receiver.Id));
		source.Statuses.Remove(status);
		context.Engine.RemoveStatusLayers(source, amount);
		context.Engine.Log($"基因剥离将 {status}{amount} 从 #{source.Id} 转移到 #{receiver.Id}。");
	}
}

public sealed class ConvertStatusesToSacrificeAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		var target = context.Engine.ResolveTarget(TargetRef.Primary, context);
		if (target == null)
			return;
		var layers = target.StatusLayerCount();
		if (layers <= 0)
		{
			context.Engine.Log("异常转移需要目标携带状态。");
			return;
		}
		target.Statuses.Clear();
		context.Engine.RemoveStatusLayers(target, layers);
		context.Executor.Execute(new AddStatusAction { ActionName = "异常转移牺牲", Target = TargetRef.Explicit, ExplicitTargetId = target.Id, Status = "牺牲", Amount = layers }, context.WithTargets(target.Id));
	}
}

public sealed class PlunderStatusesIntoPhotosynthesisAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		var target = context.Engine.ResolveTarget(TargetRef.Primary, context);
		if (target == null)
			return;
		var layers = target.StatusLayerCount();
		if (layers <= 0)
		{
			context.Engine.Log("掠夺需要目标携带状态。");
			return;
		}
		target.Statuses.Clear();
		context.Engine.RemoveStatusLayers(target, layers);
		context.Executor.Execute(new AddStatusAction { ActionName = "掠夺光合作用", Target = TargetRef.Explicit, ExplicitTargetId = target.Id, Status = "光合作用", Amount = layers }, context.WithTargets(target.Id));
	}
}

public sealed class RecombineGenesAction : GameAction
{
	public int CreatedCount { get; init; } = 2;
	public double CreatedSize { get; init; } = 1.0;

	public override void Execute(ActionContext context)
	{
		var target = context.Engine.ResolveTarget(TargetRef.Primary, context);
		if (target == null)
			return;
		var statuses = target.CopyStatuses();
		context.Executor.Execute(new DestroySlimeAction { ActionName = "基因重组消灭", Target = TargetRef.Explicit, ExplicitTargetId = target.Id }, context);
		context.Executor.Execute(new CreateSlimeAction { ActionName = "基因重组创造", Count = CreatedCount, Size = CreatedSize, Statuses = statuses }, context);
	}
}

public sealed class DissectAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		var target = context.Engine.ResolveTarget(TargetRef.Primary, context);
		if (target == null)
			return;
		var statusTypes = target.StatusKindCount();
		if (statusTypes <= 0)
		{
			context.Engine.Log("解刨需要目标携带至少 1 种状态。");
			return;
		}
		context.Executor.Execute(new DestroySlimeAction { ActionName = "解刨消灭", Target = TargetRef.Explicit, ExplicitTargetId = target.Id }, context);
		context.Executor.Execute(new DrawCardsAction { ActionName = "解刨抽牌", Count = statusTypes }, context);
	}
}

public sealed class RevengeAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		var count = Math.Max(1, context.CountChoice);
		var targetIds = new List<int>();
		var target = context.Engine.ResolveTarget(TargetRef.Primary, context);
		if (target != null)
			targetIds.Add(target.Id);
		foreach (var slime in context.State.Slimes)
		{
			if (targetIds.Count >= count)
				break;
			if (!targetIds.Contains(slime.Id))
				targetIds.Add(slime.Id);
		}

		var destroyed = 0;
		foreach (var id in targetIds)
		{
			if (destroyed >= count)
				break;
			if (context.State.FindSlime(id) == null)
				continue;
			context.Executor.Execute(new DestroySlimeAction { ActionName = "复仇消灭", Target = TargetRef.Explicit, ExplicitTargetId = id }, context);
			destroyed++;
		}
		if (destroyed > 0)
			context.Engine.DrawAndExecuteFromDeck(destroyed, context);
		else
			context.Engine.Log("复仇没有成功消灭目标。");
	}
}

public sealed class DietAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		var eater = context.Engine.ResolveTarget(TargetRef.Primary, context);
		if (eater == null)
			return;
		var cards = context.State.DrawPile.RemoveWhere(card => card.Definition.HasTag("吞噬"));
		if (cards.Count == 0)
		{
			context.Engine.Log("减肥没有在抽牌堆中找到带吞噬 tag 的卡。");
			return;
		}
		foreach (var card in cards)
		{
			if (context.State.FindSlime(eater.Id) == null)
				break;
			context.Engine.ExecuteCardFromEffect(card, context.WithTargets(eater.Id));
			if (context.State.GameOver || context.State.AwaitingReward)
				break;
		}
	}
}

public sealed class TriggerStatusesOnceAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		if (context.Engine.StatusEffectsSuppressed())
		{
			context.Engine.Log("冬眠生效：引爆未触发状态效果。");
			return;
		}
		var target = context.Engine.ResolveTarget(TargetRef.Primary, context);
		if (target == null)
			return;
		var statuses = target.CopyStatuses();
		if (statuses.Count == 0)
		{
			context.Engine.Log("引爆需要目标携带状态。");
			return;
		}

		if (statuses.TryGetValue("光合作用", out var photosynthesis) && context.Engine.CanTriggerStatus(target, "光合作用"))
			context.Executor.Execute(new GrowSlimeAction { ActionName = "引爆光合作用", Target = TargetRef.Explicit, ExplicitTargetId = target.Id, Amount = photosynthesis, UseGrowthHooks = false }, context.WithTargets(target.Id));
		if (statuses.TryGetValue("牺牲", out var sacrifice) && context.Engine.CanTriggerStatus(target, "牺牲"))
			context.Executor.Execute(new GrowAllAction { ActionName = "引爆牺牲", Amount = sacrifice }, context);
		if (statuses.TryGetValue("灵感", out var inspiration) && inspiration > 0 && context.Engine.CanTriggerStatus(target, "灵感"))
			context.Executor.Execute(new DrawCardsAction { ActionName = "引爆灵感", Count = 1, Source = DrawCardsAction.SourceStatus }, context);
		if (statuses.TryGetValue("遗产", out var legacy) && legacy > 0 && context.Engine.CanTriggerStatus(target, "遗产"))
			CopyStatusesToRandomSurvivor(statuses, target.Id, context);
		if (statuses.TryGetValue("挽歌", out var elegy) && context.Engine.CanTriggerStatus(target, "挽歌"))
			context.Executor.Execute(new GrowSlimeAction { ActionName = "引爆挽歌", Target = TargetRef.Explicit, ExplicitTargetId = target.Id, Amount = elegy }, context.WithTargets(target.Id));
		if (statuses.TryGetValue("肥胖", out var obesity) && context.Engine.CanTriggerStatus(target, "肥胖"))
			context.Executor.Execute(new CreateSlimeAction { ActionName = "引爆肥胖", Count = 1, Size = obesity }, context);
		if (statuses.TryGetValue("胃袋", out var stomach) && stomach > 0 && context.Engine.CanTriggerStatus(target, "胃袋"))
			context.Executor.Execute(new AddStatusAction { ActionName = "引爆胃袋", Target = TargetRef.Explicit, ExplicitTargetId = target.Id, Status = "肥胖", Amount = 1 }, context.WithTargets(target.Id));
		if (statuses.TryGetValue("洁净", out var clean) && context.Engine.CanTriggerStatus(target, "洁净") && target.StatusKindCount() < 3)
			context.Executor.Execute(new GrowSlimeAction { ActionName = "引爆洁净", Target = TargetRef.Explicit, ExplicitTargetId = target.Id, Amount = clean }, context.WithTargets(target.Id));
		if (statuses.TryGetValue("腐蚀", out var corrosion) && context.Engine.CanTriggerStatus(target, "腐蚀"))
			context.Executor.Execute(new GrowSlimeAction { ActionName = "引爆腐蚀", Target = TargetRef.Explicit, ExplicitTargetId = target.Id, Amount = -corrosion }, context.WithTargets(target.Id));
		if (statuses.TryGetValue("寄生", out var parasite) && context.Engine.CanTriggerStatus(target, "寄生"))
		{
			context.Executor.Execute(new GrowSlimeAction { ActionName = "引爆寄生", Target = TargetRef.Explicit, ExplicitTargetId = target.Id, Amount = -parasite }, context.WithTargets(target.Id));
			context.Executor.Execute(new CreateSlimeAction { ActionName = "引爆寄生创造", Count = 1, Size = 1.0 }, context);
		}
		if (statuses.TryGetValue("饥饿", out var hunger) && context.Engine.CanTriggerStatus(target, "饥饿"))
		{
			for (var i = 0; i < hunger; i++)
			{
				var victim = context.Engine.SmallestEdibleSlime(target.Id);
				if (victim == null)
				{
					context.Executor.Execute(new GrowSlimeAction { ActionName = "引爆饥饿反噬", Target = TargetRef.Explicit, ExplicitTargetId = target.Id, Amount = -3.0 * (hunger - i) }, context.WithTargets(target.Id));
					break;
				}
				context.Executor.Execute(new ConsumeSlimeAction { ActionName = "引爆饥饿吞噬", Consumer = TargetRef.Primary, Victim = TargetRef.Secondary }, context.WithTargets(target.Id, victim.Id));
			}
		}
	}

	private static void CopyStatusesToRandomSurvivor(Dictionary<string, int> statuses, int excludedId, ActionContext context)
	{
		var candidates = context.State.Slimes.Where(slime => slime.Id != excludedId && !context.Engine.CanTriggerStatus(slime, "硬化")).ToArray();
		if (candidates.Length == 0)
			return;
		var index = context.State.Rng.Bucket(RunRngSet.Status).Range(0, candidates.Length - 1);
		var receiver = candidates[index];
		foreach (var entry in statuses)
			context.Engine.AddStatusDirect(receiver, entry.Key, entry.Value, context);
	}
}

public sealed class SporeBurstAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		var target = context.Engine.ResolveTarget(TargetRef.Primary, context);
		if (target == null)
			return;
		var statuses = target.CopyStatuses();
		context.Executor.Execute(new DestroySlimeAction { ActionName = "孢子爆发消灭", Target = TargetRef.Explicit, ExplicitTargetId = target.Id }, context);
		if (statuses.Count == 0)
		{
			context.Engine.Log("孢子爆发目标没有状态可分配。");
			return;
		}

		foreach (var entry in statuses.OrderBy(entry => entry.Key, StringComparer.Ordinal))
		{
			for (var i = 0; i < entry.Value * 2; i++)
			{
				var receivers = context.State.Slimes.Where(slime => !context.Engine.CanTriggerStatus(slime, "硬化")).ToArray();
				if (receivers.Length == 0)
					return;
				var index = context.State.Rng.Bucket(RunRngSet.Status).Range(0, receivers.Length - 1);
				context.Engine.AddStatusDirect(receivers[index], entry.Key, 1, context);
			}
		}
	}
}

public sealed class SplitByStatusLayersAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		var target = context.Engine.ResolveTarget(TargetRef.Primary, context);
		if (target == null)
			return;
		var layers = target.StatusLayerCount();
		if (layers < 2)
		{
			context.Engine.Log("胃胀气需要目标至少携带 2 层状态。");
			return;
		}
		context.Executor.Execute(new SplitSlimeAction { ActionName = "胃胀气分裂", Target = TargetRef.Explicit, ExplicitTargetId = target.Id, Parts = layers }, context);
	}
}

public sealed class LightAction : GameAction
{
	public int Photosynthesis { get; init; } = 2;

	public override void Execute(ActionContext context)
	{
		var target = context.Engine.ResolveTarget(TargetRef.Primary, context);
		if (target == null)
			return;
		var victim = context.Engine.SmallestEdibleSlime(target.Id);
		if (victim == null)
		{
			context.Engine.Log("光照没有可吞噬的目标。");
			return;
		}
		context.Executor.Execute(new ConsumeSlimeAction { ActionName = "光照吞噬", Consumer = TargetRef.Primary, Victim = TargetRef.Secondary }, context.WithTargets(target.Id, victim.Id));
		context.Executor.Execute(new AddStatusAction { ActionName = "光照光合作用", Target = TargetRef.Explicit, ExplicitTargetId = target.Id, Status = "光合作用", Amount = Photosynthesis }, context.WithTargets(target.Id));
	}
}
