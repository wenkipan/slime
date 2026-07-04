using SlimeBottle.Actions;
using SlimeBottle.Flow;
using SlimeBottle.Runtime;

namespace SlimeBottle.Hooks;

public sealed class StatusHookInterceptor : IActionInterceptor
{
	public void OnBeforeAction(GameAction action, ActionContext context)
	{
		if (action is not GrowSlimeAction grow || grow.Amount <= 0.0 || !grow.UseGrowthHooks)
			return;

		var slime = context.Engine.ResolveTarget(grow.Target, context, grow.ExplicitTargetId);
		if (slime == null || !context.Engine.CanTriggerAnyStatus(slime))
			return;

		grow.Amount *= context.State.ActiveCardGrowthMultiplier;
		if (context.State.Slimes.Any(current => context.Engine.CanTriggerStatus(current, "狂暴倒数")))
			grow.Amount *= 1.5;
		if (context.State.SlowBeastActiveIds.Contains(slime.Id))
			grow.Amount += 4.0;
		if (context.Engine.CanTriggerStatus(slime, "光合作用"))
			grow.Amount += slime.StatusLevel("光合作用");
		if (context.Engine.CanTriggerStatus(slime, "洁净") && slime.StatusKindCount() < 3)
			grow.Amount += slime.StatusLevel("洁净");
		if (context.Engine.CanTriggerStatus(slime, "巨无霸") && slime.Size > 30.0)
			grow.Amount *= 1.5;
	}

	public void OnAfterAction(GameAction action, ActionContext context)
	{
		switch (action)
		{
			case GrowSlimeAction grow when grow.Amount > 0.0:
				AfterGrowth(grow, context);
				break;
			case DrawCardsAction draw when draw.Source == DrawCardsAction.SourceCardEffect && context.LastIntResult > 0:
				AfterCardEffectDraw(context.LastIntResult, context);
				break;
			case CreateSlimeAction:
				AfterSlimeCreated(context);
				break;
		}
	}

	public void OnTurnBoundary(TurnBoundary boundary, ActionContext context)
	{
		if (boundary == TurnBoundary.TurnStart)
		{
			ResolveRoundStartStatuses(context);
			return;
		}
		if (boundary != TurnBoundary.StatusPhase)
			return;

		var grewBeforeEndStatuses = context.State.SlimesGrewThisRound;
		var createdBeforeEndStatuses = context.State.SlimesCreatedThisRound;
		var ids = context.State.Slimes.Select(slime => slime.Id).ToArray();
		foreach (var id in ids)
		{
			var slime = context.State.FindSlime(id);
			if (slime != null)
				ResolveDecayStatuses(slime, context);
		}
		context.Engine.RemoveDeadBySize(context);
		ResolveContagion(ids, context);
		ResolveHunger(ids, context);
		ResolveAfterStatusPhaseStatuses(grewBeforeEndStatuses, createdBeforeEndStatuses, context);
	}

	private static void ResolveRoundStartStatuses(ActionContext context)
	{
		if (context.State.Slimes.Count == 1)
		{
			foreach (var holder in context.State.Slimes.Where(slime => context.Engine.CanTriggerStatus(slime, "迟缓巨兽")))
				context.State.SlowBeastActiveIds.Add(holder.Id);
			foreach (var holder in context.State.Slimes.Where(slime => context.Engine.CanTriggerStatus(slime, "独居优势")))
				context.Executor.Execute(new DrawCardsAction { ActionName = "独居优势抽牌", Count = 1, Source = DrawCardsAction.SourceStatus }, context.WithTargets(holder.Id));
		}

		if (context.State.CurrentRound == 2)
		{
			foreach (var holder in context.State.Slimes.Where(slime => context.Engine.CanTriggerStatus(slime, "援军")).ToArray())
				context.Executor.Execute(new CreateSlimeAction { ActionName = "援军创造", Count = 1, Size = 2.0, Statuses = new Dictionary<string, int> { ["牺牲"] = 2 } }, context.WithTargets(holder.Id));
		}

		if (context.State.CurrentRound == 4 && context.State.Slimes.Any(slime => context.Engine.CanTriggerStatus(slime, "整备")))
		{
			foreach (var slime in context.State.Slimes.Where(slime => slime.Size >= 8.0).ToArray())
				context.Executor.Execute(new GrowSlimeAction { ActionName = "整备增长", Target = TargetRef.Explicit, ExplicitTargetId = slime.Id, Amount = 2.0 }, context.WithTargets(slime.Id));
		}

		if (context.State.CurrentRound == 5 && context.State.Slimes.Any(slime => context.Engine.CanTriggerStatus(slime, "膨压")))
		{
			foreach (var slime in context.State.Slimes.Where(slime => slime.StatusLayerCount() > 0).ToArray())
				context.Executor.Execute(new GrowSlimeAction { ActionName = "膨压增长", Target = TargetRef.Explicit, ExplicitTargetId = slime.Id, Amount = slime.StatusLayerCount() }, context.WithTargets(slime.Id));
		}
	}

	private static void AfterGrowth(GrowSlimeAction grow, ActionContext context)
	{
		var slime = context.Engine.ResolveTarget(grow.Target, context, grow.ExplicitTargetId);
		if (slime == null)
			return;

		if (context.Engine.CanTriggerStatus(slime, "成长") && slime.Statuses.Count > 0)
		{
			var keys = slime.Statuses.Keys.Where(SlimeState.StatusCanStack).OrderBy(name => name, StringComparer.Ordinal).ToList();
			if (keys.Count > 0)
			{
				for (var i = 0; i < slime.StatusLevel("成长"); i++)
				{
					var index = context.State.Rng.Bucket(RunRngSet.Status).Range(0, keys.Count - 1);
					slime.AddStatus(keys[index], 1);
					context.Engine.Log($"成长：史莱姆 #{slime.Id} 的 {keys[index]} +1。");
				}
			}
		}

		if (context.Engine.CanTriggerStatus(slime, "灵感") && UseOnce(slime, "灵感"))
		{
			context.Executor.Execute(new DrawCardsAction
			{
				ActionName = "灵感抽牌",
				Count = 1,
				Source = DrawCardsAction.SourceStatus
			}, context.WithTargets(slime.Id));
		}

		if (grow.Amount >= 6.0 && context.Engine.CanTriggerStatus(slime, "过量培养") && UseOnce(slime, "过量培养"))
		{
			context.Executor.Execute(new GrowSlimeAction
			{
				ActionName = "过量培养增长",
				Target = TargetRef.Explicit,
				ExplicitTargetId = slime.Id,
				Amount = 2.0
			}, context.WithTargets(slime.Id));
		}
	}

	private static void AfterCardEffectDraw(int count, ActionContext context)
	{
		var triggers = context.State.Slimes
			.Where(slime => context.Engine.CanTriggerStatus(slime, "迅捷"))
			.Select(slime => (slime.Id, Growth: slime.StatusLevel("迅捷") * count))
			.ToArray();

		foreach (var trigger in triggers)
		{
			context.Executor.Execute(new GrowSlimeAction
			{
				ActionName = "迅捷增长",
				Target = TargetRef.Explicit,
				ExplicitTargetId = trigger.Id,
				Amount = trigger.Growth
			}, context.WithTargets(trigger.Id));
		}
	}

	private static void AfterSlimeCreated(ActionContext context)
	{
		var created = context.LastCreatedSlimeIds.ToHashSet();
		if (created.Count == 0)
			return;

		var triggers = context.State.Slimes
			.Where(slime => !created.Contains(slime.Id) && context.Engine.CanTriggerStatus(slime, "同化"))
			.Select(slime => (slime.Id, Growth: slime.StatusLevel("同化") * created.Count))
			.ToArray();

		foreach (var trigger in triggers)
		{
			context.Executor.Execute(new GrowSlimeAction
			{
				ActionName = "同化增长",
				Target = TargetRef.Explicit,
				ExplicitTargetId = trigger.Id,
				Amount = trigger.Growth
			}, context.WithTargets(trigger.Id));
		}
	}

	private static void ResolveDecayStatuses(SlimeState slime, ActionContext context)
	{
		if (context.Engine.CanTriggerStatus(slime, "腐蚀") && UseOnce(slime, "腐蚀"))
		{
			context.Executor.Execute(new GrowSlimeAction
			{
				ActionName = "腐蚀",
				Target = TargetRef.Explicit,
				ExplicitTargetId = slime.Id,
				Amount = -slime.StatusLevel("腐蚀")
			}, context.WithTargets(slime.Id));
		}

		if (context.State.FindSlime(slime.Id) == null)
			return;

		if (context.Engine.CanTriggerStatus(slime, "寄生") && UseOnce(slime, "寄生"))
		{
			var level = slime.StatusLevel("寄生");
			context.Executor.Execute(new GrowSlimeAction { ActionName = "寄生损耗", Target = TargetRef.Explicit, ExplicitTargetId = slime.Id, Amount = -level }, context.WithTargets(slime.Id));
			context.Executor.Execute(new CreateSlimeAction { ActionName = "寄生创造", Count = 1, Size = 1.0 }, context);
		}
	}

	private static void ResolveContagion(int[] snapshotIds, ActionContext context)
	{
		foreach (var slimeId in snapshotIds)
		{
			var slime = context.State.FindSlime(slimeId);
			if (slime == null || !context.Engine.CanTriggerStatus(slime, "传染") || !UseOnce(slime, "传染"))
				continue;
			var transferable = slime.Statuses.Keys
				.Where(status => status != "硬化" && slime.StatusLevel(status) > 0)
				.OrderBy(status => status, StringComparer.Ordinal)
				.ToArray();
			if (transferable.Length == 0 || context.State.Slimes.Count < 2)
				continue;
			var otherIds = context.State.Slimes.Where(other => other.Id != slimeId).Select(other => other.Id).ToArray();
			if (otherIds.Length == 0)
				continue;
			var status = transferable[context.State.Rng.Bucket(RunRngSet.Status).Range(0, transferable.Length - 1)];
			var target = context.State.FindSlime(otherIds[context.State.Rng.Bucket(RunRngSet.Status).Range(0, otherIds.Length - 1)]);
			if (target != null)
				context.Executor.Execute(new AddStatusAction { ActionName = "传染复制", Target = TargetRef.Explicit, ExplicitTargetId = target.Id, Status = status, Amount = 1 }, context.WithTargets(target.Id));
		}
	}

	private static void ResolveHunger(int[] snapshotIds, ActionContext context)
	{
		foreach (var slimeId in snapshotIds)
		{
			var slime = context.State.FindSlime(slimeId);
			if (slime == null || !context.Engine.CanTriggerStatus(slime, "饥饿") || !UseOnce(slime, "饥饿"))
				continue;
			var hunger = slime.StatusLevel("饥饿");
			for (var i = 0; i < hunger; i++)
			{
				var victim = context.State.SmallestSlime(candidate => candidate.Id != slime.Id && !context.Engine.CanTriggerStatus(candidate, "硬化"));
				if (victim == null)
				{
					context.Executor.Execute(new GrowSlimeAction
					{
						ActionName = "饥饿反噬",
						Target = TargetRef.Explicit,
						ExplicitTargetId = slime.Id,
						Amount = -3.0 * (hunger - i)
					}, context.WithTargets(slime.Id));
					break;
				}
				context.Executor.Execute(new ConsumeSlimeAction
				{
					ActionName = "饥饿吞噬",
					Consumer = TargetRef.Primary,
					Victim = TargetRef.Secondary
				}, context.WithTargets(slime.Id, victim.Id));
				if (context.State.FindSlime(slimeId) == null)
					break;
			}
		}
	}

	private static void ResolveAfterStatusPhaseStatuses(bool grewBeforeEndStatuses, bool createdBeforeEndStatuses, ActionContext context)
	{
		if (!createdBeforeEndStatuses)
		{
			foreach (var holder in context.State.Slimes.Where(slime => context.Engine.CanTriggerStatus(slime, "沉淀物")).ToArray())
			{
				var target = RandomSlime(context);
				if (target != null)
					context.Executor.Execute(new AddStatusAction { ActionName = "沉淀物光合作用", Target = TargetRef.Explicit, ExplicitTargetId = target.Id, Status = "光合作用", Amount = 1 }, context.WithTargets(target.Id));
			}
		}

		foreach (var holder in context.State.Slimes.Where(slime => context.Engine.CanTriggerStatus(slime, "胚胎池")).ToArray())
			context.Executor.Execute(new CreateSlimeAction { ActionName = "胚胎池创造", Count = 1, Size = 1.0 }, context.WithTargets(holder.Id));

		foreach (var holder in context.State.Slimes.Where(slime => context.Engine.CanTriggerStatus(slime, "低温储藏")).ToArray())
		{
			if (holder.StatusLayerCount() == holder.StatusLevel("低温储藏"))
				context.Executor.Execute(new GrowSlimeAction { ActionName = "低温储藏增长", Target = TargetRef.Explicit, ExplicitTargetId = holder.Id, Amount = 6.0 }, context.WithTargets(holder.Id));
		}

		if (context.State.PlaysThisRound <= 3 && context.State.Slimes.Any(slime => context.Engine.CanTriggerStatus(slime, "代谢")))
			context.Executor.Execute(new GrowAllAction { ActionName = "代谢全体增长", Amount = 1.0 }, context);

		if (!grewBeforeEndStatuses && context.State.Slimes.Any(slime => context.Engine.CanTriggerStatus(slime, "迟缓代谢")))
			context.Executor.Execute(new GrowAllAction { ActionName = "迟缓代谢全体增长", Amount = 1.0 }, context);

		foreach (var holder in context.State.Slimes.Where(slime => context.Engine.CanTriggerStatus(slime, "杂质培养") && slime.StatusKindCount() >= 3).ToArray())
			context.Executor.Execute(new GrowSlimeAction { ActionName = "杂质培养增长", Target = TargetRef.Explicit, ExplicitTargetId = holder.Id, Amount = 3.0 }, context.WithTargets(holder.Id));

		var sizeOneCount = context.State.Slimes.Count(slime => Math.Abs(slime.Size - 1.0) < 0.000001);
		if (sizeOneCount > 0 && context.State.Slimes.Any(slime => context.Engine.CanTriggerStatus(slime, "蜂群思维")))
		{
			var largest = context.State.LargestSlime();
			if (largest != null)
				context.Executor.Execute(new GrowSlimeAction { ActionName = "蜂群思维增长", Target = TargetRef.Explicit, ExplicitTargetId = largest.Id, Amount = sizeOneCount * 2.0 }, context.WithTargets(largest.Id));
		}

		if (context.State.ConsumeTriggersThisRound >= 3)
		{
			foreach (var holder in context.State.Slimes.Where(slime => context.Engine.CanTriggerStatus(slime, "暴食奖励")).ToArray())
				context.Executor.Execute(new CreateSlimeAction { ActionName = "暴食奖励创造", Count = 1, Size = 5.0 }, context.WithTargets(holder.Id));
		}
	}

	private static SlimeState? RandomSlime(ActionContext context)
	{
		if (context.State.Slimes.Count == 0)
			return null;
		var index = context.State.Rng.Bucket(RunRngSet.Status).Range(0, context.State.Slimes.Count - 1);
		return context.State.Slimes[index];
	}

	private static bool UseOnce(SlimeState slime, string status)
	{
		return slime.UsedStatusThisRound.Add(status);
	}
}
