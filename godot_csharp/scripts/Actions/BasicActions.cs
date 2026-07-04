using SlimeBottle.Flow;
using SlimeBottle.Runtime;

namespace SlimeBottle.Actions;

public sealed class GrowSlimeAction : GameAction
{
	public TargetRef Target { get; init; } = TargetRef.Primary;
	public int ExplicitTargetId { get; init; } = -1;
	public double Amount { get; set; }
	public bool UseGrowthHooks { get; init; } = true;

	public override void Execute(ActionContext context)
	{
		var slime = context.Engine.ResolveTarget(Target, context, ExplicitTargetId);
		if (slime == null)
			return;
		context.Engine.GrowSlimeDirect(slime, Amount);
		if (slime.Size <= 0.0)
			context.Engine.RemoveDeadBySize(context);
	}
}

public sealed class GrowAllAction : GameAction
{
	public double Amount { get; init; }

	public override void Execute(ActionContext context)
	{
		var ids = context.State.Slimes.Select(slime => slime.Id).ToArray();
		foreach (var id in ids)
		{
			context.Executor.Execute(new GrowSlimeAction
			{
				ActionName = "增长",
				Target = TargetRef.Explicit,
				ExplicitTargetId = id,
				Amount = Amount
			}, context.WithTargets(id));
		}
	}
}

public sealed class ScaleSingleSlimeAction : GameAction
{
	public double Multiplier { get; init; } = 1.0;

	public override void Execute(ActionContext context)
	{
		var slime = context.Engine.ResolveTarget(TargetRef.Primary, context);
		if (slime == null)
			return;
		if (context.State.Slimes.Count != 1)
		{
			context.Engine.Log("孤军需要场上只有 1 个史莱姆。");
			return;
		}

		var delta = slime.Size * (Multiplier - 1.0);
		context.Executor.Execute(new GrowSlimeAction
		{
			ActionName = "孤军增长",
			Target = TargetRef.Explicit,
			ExplicitTargetId = slime.Id,
			Amount = delta
		}, context.WithTargets(slime.Id));
	}
}

public sealed class RubSlimeAction : GameAction
{
	public double FirstGrowth { get; init; } = 3.0;
	public double StatelessBonus { get; init; } = 4.0;

	public override void Execute(ActionContext context)
	{
		var slime = context.Engine.ResolveTarget(TargetRef.Primary, context);
		if (slime == null)
			return;
		var wasStateless = slime.StatusLayerCount() == 0;
		context.Executor.Execute(new GrowSlimeAction
		{
			ActionName = "揉捏增长",
			Target = TargetRef.Explicit,
			ExplicitTargetId = slime.Id,
			Amount = FirstGrowth
		}, context.WithTargets(slime.Id));
		if (wasStateless && context.State.FindSlime(slime.Id) != null)
		{
			context.Executor.Execute(new GrowSlimeAction
			{
				ActionName = "揉捏无状态奖励",
				Target = TargetRef.Explicit,
				ExplicitTargetId = slime.Id,
				Amount = StatelessBonus
			}, context.WithTargets(slime.Id));
		}
	}
}

public sealed class SplitSlimeAction : GameAction
{
	public TargetRef Target { get; init; } = TargetRef.Primary;
	public int ExplicitTargetId { get; init; } = -1;
	public int Parts { get; init; } = 2;

	public override void Execute(ActionContext context)
	{
		var slime = context.Engine.ResolveTarget(Target, context, ExplicitTargetId);
		if (slime == null || Parts < 2)
			return;

		context.Engine.SplitSlime(slime, Parts, context);
	}
}

public sealed class SplitAllSlimesAction : GameAction
{
	public int Parts { get; init; } = 2;

	public override void Execute(ActionContext context)
	{
		var ids = context.State.Slimes.Select(slime => slime.Id).ToArray();
		foreach (var id in ids)
		{
			if (context.State.FindSlime(id) == null)
				continue;
			context.Executor.Execute(new SplitSlimeAction
			{
				ActionName = "全体分裂",
				Target = TargetRef.Explicit,
				ExplicitTargetId = id,
				Parts = Parts
			}, context);
		}
	}
}

public sealed class ConsumeSlimeAction : GameAction
{
	public TargetRef Consumer { get; init; } = TargetRef.Primary;
	public TargetRef Victim { get; init; } = TargetRef.Secondary;
	public int ExtraCopiedStatusLayers { get; init; }

	public override void Execute(ActionContext context)
	{
		var consumer = context.Engine.ResolveTarget(Consumer, context);
		var victim = context.Engine.ResolveTarget(Victim, context);
		if (consumer == null || victim == null)
			return;
		context.Engine.ConsumeSlime(consumer, victim, ExtraCopiedStatusLayers, context);
	}
}

public sealed class MergeAllAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		while (context.State.Slimes.Count > 1)
		{
			var consumer = context.State.LargestSlime();
			var victim = context.State.SmallestSlime(slime => consumer == null || slime.Id != consumer.Id);
			if (consumer == null || victim == null)
				return;

			context.Executor.Execute(new ConsumeSlimeAction
			{
				ActionName = "融合吞噬",
				Consumer = TargetRef.Primary,
				Victim = TargetRef.Secondary
			}, context.WithTargets(consumer.Id, victim.Id));
		}
	}
}

public sealed class CreateSlimeAction : GameAction
{
	public int Count { get; init; } = 1;
	public double Size { get; init; } = 1.0;
	public Dictionary<string, int> Statuses { get; init; } = new();

	public override void Execute(ActionContext context)
	{
		context.LastCreatedSlimeIds.Clear();
		for (var i = 0; i < Count; i++)
		{
			var slime = context.Engine.CreateSlimeDirect(Size, Statuses);
			if (slime != null)
				context.LastCreatedSlimeIds.Add(slime.Id);
		}
	}
}

public sealed class AddStatusAction : GameAction
{
	public TargetRef Target { get; init; } = TargetRef.Primary;
	public int ExplicitTargetId { get; init; } = -1;
	public string Status { get; init; } = "";
	public int Amount { get; init; } = 1;

	public override void Execute(ActionContext context)
	{
		var slime = context.Engine.ResolveTarget(Target, context, ExplicitTargetId);
		if (slime == null || string.IsNullOrWhiteSpace(Status))
			return;
		context.Engine.AddStatusDirect(slime, Status, Amount, context);
	}
}

public sealed class AddStatusAllAction : GameAction
{
	public string Status { get; init; } = "";
	public int Amount { get; init; } = 1;

	public override void Execute(ActionContext context)
	{
		var ids = context.State.Slimes.Select(slime => slime.Id).ToArray();
		foreach (var id in ids)
		{
			context.Executor.Execute(new AddStatusAction
			{
				ActionName = "全体注入状态",
				Target = TargetRef.Explicit,
				ExplicitTargetId = id,
				Status = Status,
				Amount = Amount
			}, context.WithTargets(id));
		}
	}
}

public sealed class DestroySlimeAction : GameAction
{
	public TargetRef Target { get; init; } = TargetRef.Primary;
	public int ExplicitTargetId { get; init; } = -1;
	public DeathCause Cause { get; init; } = DeathCause.Destroyed;
	public int SacrificeMultiplier { get; init; } = 1;
	public int ConsumedById { get; init; } = -1;

	public override void Execute(ActionContext context)
	{
		var slime = context.Engine.ResolveTarget(Target, context, ExplicitTargetId);
		if (slime == null)
			return;
		context.Engine.DestroySlime(slime, Cause, SacrificeMultiplier, ConsumedById, context);
	}
}

public sealed class DrawCardsAction : GameAction
{
	public const string SourceCardEffect = "card_effect";
	public const string SourceRoundStart = "round_start";
	public const string SourceStatus = "status";

	public int Count { get; init; } = 1;
	public string Source { get; init; } = SourceCardEffect;

	public override void Execute(ActionContext context)
	{
		context.LastIntResult = context.Engine.DrawCards(Count, Source);
	}
}

public sealed class DiscardRemainingHandAction : GameAction
{
	public int Limit { get; init; } = -1;

	public override void Execute(ActionContext context)
	{
		context.LastIntResult = context.Engine.DiscardRemainingHand(Limit);
	}
}

public sealed class DiscardThenGrowAllAction : GameAction
{
	public int Limit { get; init; } = -1;

	public override void Execute(ActionContext context)
	{
		context.Executor.Execute(new DiscardRemainingHandAction
		{
			ActionName = "弃置手牌",
			Limit = Limit
		}, context);
		if (context.LastIntResult > 0)
		{
			context.Executor.Execute(new GrowAllAction
			{
				ActionName = "弃牌增长",
				Amount = context.LastIntResult
			}, context);
		}
	}
}

public sealed class SetMaxPlaysAction : GameAction
{
	public int MaxPlays { get; init; }

	public override void Execute(ActionContext context)
	{
		context.State.MaxPlaysThisRound = Math.Min(context.State.MaxPlaysThisRound, MaxPlays);
		context.Engine.Log($"粘滞：本回合最多打出 {context.State.MaxPlaysThisRound} 张牌。");
	}
}

public sealed class WeakenRandomSlimesAction : GameAction
{
	public int Amount { get; init; }

	public override void Execute(ActionContext context)
	{
		for (var i = 0; i < Amount && context.State.Slimes.Count > 0; i++)
		{
			var index = context.State.Rng.Bucket(RunRngSet.Effect).Range(0, context.State.Slimes.Count - 1);
			var slime = context.State.Slimes[index];
			slime.Size -= 1.0;
			context.Engine.Log($"削弱：史莱姆 #{slime.Id} size -1。");
		}
		context.Engine.RemoveDeadBySize(context);
	}
}

public sealed class HalveAllSlimesAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		foreach (var slime in context.State.Slimes)
			slime.Size = Math.Floor(slime.Size * 0.5);
		context.Engine.RemoveDeadBySize(context);
	}
}

public sealed class OverflowSplitAction : GameAction
{
	public double Threshold { get; init; } = 6.0;

	public override void Execute(ActionContext context)
	{
		var ids = context.State.Slimes.Where(slime => slime.Size >= Threshold).Select(slime => slime.Id).ToArray();
		foreach (var id in ids)
			context.Executor.Execute(new SplitSlimeAction { ActionName = "溢出分裂", Target = TargetRef.Explicit, ExplicitTargetId = id, Parts = 2 }, context);
	}
}

public sealed class FlattenSizesAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		if (context.State.Slimes.Count == 0)
			return;
		var average = context.State.TotalSize / context.State.Slimes.Count;
		foreach (var slime in context.State.Slimes)
			slime.Size = average;
		context.Engine.Log("拍扁：所有史莱姆重新平均分配 size。");
	}
}

public sealed class SwapLargestSmallestStatusesAction : GameAction
{
	public override void Execute(ActionContext context)
	{
		var largest = context.State.LargestSlime();
		var smallest = context.State.SmallestSlime();
		if (largest == null || smallest == null || largest.Id == smallest.Id)
			return;

		var largestStatuses = largest.CopyStatuses();
		largest.Statuses.Clear();
		foreach (var entry in smallest.CopyStatuses())
			largest.Statuses[entry.Key] = entry.Value;
		smallest.Statuses.Clear();
		foreach (var entry in largestStatuses)
			smallest.Statuses[entry.Key] = entry.Value;
		context.Engine.Log("坍缩：最大和最小史莱姆交换状态。");
	}
}

public sealed class DestroyBySizeAction : GameAction
{
	public double MaxSize { get; init; }

	public override void Execute(ActionContext context)
	{
		var ids = context.State.Slimes.Where(slime => slime.Size <= MaxSize).Select(slime => slime.Id).ToArray();
		foreach (var id in ids)
			context.Executor.Execute(new DestroySlimeAction { ActionName = "按体积消灭", Target = TargetRef.Explicit, ExplicitTargetId = id, Cause = DeathCause.Hazard }, context.WithTargets(id));
	}
}
