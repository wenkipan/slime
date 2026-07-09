using Godot;
using SlimeBottle.Actions;
using SlimeBottle.Content;
using SlimeBottle.Data;
using SlimeBottle.Hooks;
using SlimeBottle.Runtime;

namespace SlimeBottle.Flow;

public partial class GameEngine : Node
{
	[Signal] public delegate void StateChangedEventHandler();
	[Signal] public delegate void LogEmittedEventHandler(string message);
	[Signal] public delegate void ActionExecutedEventHandler(string actionName);

	private static readonly string[] RewardTagPool = ["增长", "状态", "运转", "吞噬", "分裂", "创造", "消灭", "牺牲", "光合作用", "肥胖"];
	private static readonly RewardKind[][] FirstEventPatterns =
	[
		[RewardKind.GainPack, RewardKind.GainPack, RewardKind.GainPack],
		[RewardKind.GainPack, RewardKind.GainPack, RewardKind.Gold],
		[RewardKind.GainPack, RewardKind.GainPack, RewardKind.Shop],
	];
	private static readonly RewardKind[][] SecondEventPatterns =
	[
		[RewardKind.Shop, RewardKind.Gold, RewardKind.GainPack],
		[RewardKind.Shop, RewardKind.Gold, RewardKind.RandomEvent],
		[RewardKind.Shop, RewardKind.Shop, RewardKind.Gold],
		[RewardKind.RandomEvent, RewardKind.SlimeUpgradePack, RewardKind.Shop],
		[RewardKind.UpgradePack, RewardKind.RemovePack, RewardKind.Shop],
		[RewardKind.SlimeUpgradePack, RewardKind.UpgradePack, RewardKind.RandomEvent],
		[RewardKind.UpgradePack, RewardKind.UpgradePack, RewardKind.RandomEvent],
	];
	private static readonly RewardKind[] RandomEventKinds = [RewardKind.Shop, RewardKind.UpgradePack, RewardKind.RemovePack, RewardKind.Gold, RewardKind.SlimeUpgradePack];
	private static readonly Dictionary<string, int> ShopCardPrices = new(StringComparer.Ordinal)
	{
		["普通"] = 9,
		["稀有"] = 15,
		["罕见"] = 24,
	};
	private static readonly string[] StartingSlimeStatusPool =
	[
		"胃袋", "援军", "胃口", "细胞膜", "灵感", "回馈", "肥沃核心", "不稳定增殖",
		"巨无霸", "膨压", "消化液", "胚胎池", "独居优势", "分泌物", "迟缓代谢",
		"连击触媒", "淬炼", "首餐", "沉淀物", "低温储藏", "代谢", "过量培养",
		"杂质培养", "整备", "蜂群思维", "过度汲取", "激素失调", "献祭召唤",
		"暴食奖励", "狂暴倒数", "迟缓巨兽", "克隆实验", "净化仪式", "弃牌爆破", "献祭图腾",
	];

	private const int ShopCardSlots = 5;
	private const int ShopRemoveBasePrice = 22;
	private const int ShopRemoveIncrement = 10;
	private const int ShopRefreshBasePrice = 4;
	private const int ShopRefreshIncrement = 4;

	private readonly HookBus _hooks = new();
	private ActionExecutor _executor = null!;
	private bool _creatingUnstableBonus;

	public GameRulesConfig Config { get; private set; } = new();
	public ContentDatabase Content { get; private set; } = new();
	public GameState State { get; private set; } = new();

	public void Initialize(GameRulesConfig config, ContentDatabase content)
	{
		Config = config;
		Content = content;
		_executor = new ActionExecutor(_hooks);
		_hooks.Clear();
		_hooks.Register(new StatusHookInterceptor());
	}

	public void StartNewRun(int seed)
	{
		State = new GameState
		{
			Seed = seed,
			Gold = 0,
			CurrentBattleIndex = 0,
			SelectedSlimeId = -1
		};
		State.Rng.Initialize(seed);
		State.RunDeckNames.AddRange(Config.StartingDeck);
		StartBattle(0);
	}

	public void LoadState(GameState state)
	{
		State = state;
		EmitSignal(SignalName.StateChanged);
	}

	public void StartBattle(int battleIndex)
	{
		var battle = Config.Battles.Count > battleIndex ? Config.Battles[battleIndex] : null;
		State.CurrentBattleIndex = battleIndex;
		State.TargetSize = battle?.TargetSize ?? Config.TargetSize;
		State.CurrentRound = 0;
		State.GameOver = false;
		State.AwaitingReward = false;
		State.RewardEventsRemaining = 0;
		State.UpcomingHazard = "空";
		State.RoundHazards.Clear();
		if (battle != null)
			State.RoundHazards.AddRange(battle.Hazards);
		State.DrawPile.Cards.Clear();
		State.Hand.Cards.Clear();
		State.DiscardPile.Cards.Clear();
		State.ExhaustPile.Cards.Clear();
		State.HazardPile.Cards.Clear();
		State.Slimes.Clear();
		State.RewardChoices.Clear();
		State.ShopChoices.Clear();
		State.RewardStage = "type";
		State.RewardContextTag = "";
		State.ShopRefreshCount = 0;
		State.NextSlimeId = 1;
		State.NextCardInstanceId = 1;
		State.SelectedSlimeId = -1;
		State.ResetRoundCounters();
		foreach (var cardName in State.RunDeckNames)
			State.DrawPile.AddBottom(CreateCardInstance(cardName));
		ShufflePile(State.DrawPile, RunRngSet.Shuffle);

		foreach (var hazardName in Config.NegativeDeck)
			State.HazardPile.AddBottom(new CardInstance(State.NextCardInstanceId++, Content.Hazard(hazardName)));
		ShufflePile(State.HazardPile, RunRngSet.Hazard);

		var starter = CreateSlimeDirect(Config.InitialSlimeSize + State.StartingSlimeSizeBonus, State.StartingSlimeStatuses);
		if (starter != null && starter.StatusLevel("献祭图腾") > 0)
			AddStatusDirect(starter, "牺牲", 3, CreateContext());
		Log($"实验开始：第 {State.CurrentBattleIndex + 1} 关，目标体积 {State.TargetSize:0}。");
		StartRound();
	}

	public bool PlayCard(string cardName, int primaryTargetId = -1, int secondaryTargetId = -1, string statusChoice = "", int countChoice = -1)
	{
		if (State.GameOver || State.AwaitingReward)
			return false;
		if (State.PlaysThisRound >= State.MaxPlaysThisRound)
		{
			Log("粘滞限制：本回合不能再出牌。");
			return false;
		}

		var index = State.Hand.Cards.FindIndex(card => card.Name == cardName);
		if (index < 0)
			return false;

		var card = State.Hand.Cards[index];
		primaryTargetId = NormalizePrimaryTarget(primaryTargetId, card.Definition.TargetMode);
		if (!ValidateTargets(card.Definition, primaryTargetId, secondaryTargetId))
			return false;

		State.Hand.Cards.RemoveAt(index);
		State.PlaysThisRound++;
		State.SelectedSlimeId = primaryTargetId > 0 ? primaryTargetId : State.SelectedSlimeId;
		Log($"打出：{card.Name}");

		var context = CreateContext().ForCard(card, primaryTargetId, secondaryTargetId, statusChoice, countChoice);
		ExecuteCardActions(card, context);

		if (card.Exhausts)
			State.ExhaustPile.AddBottom(card);
		else
			State.DiscardPile.AddBottom(card);

		CheckBattleResult();
		EmitSignal(SignalName.StateChanged);
		if (!State.GameOver && !State.AwaitingReward && State.PlaysThisRound >= State.MaxPlaysThisRound && State.Hand.Count > 0)
		{
			Log("粘滞达到上限，剩余手牌被迫弃置。");
			DiscardRemainingHand(-1);
			EndPlayerPhase();
		}
		else if (!State.GameOver && !State.AwaitingReward && State.Hand.Count == 0)
			EndPlayerPhase();
		return true;
	}

	public bool ExecuteCardFromEffect(CardInstance card, ActionContext sourceContext)
	{
		if (State.GameOver || State.AwaitingReward)
			return false;

		var primaryTargetId = sourceContext.PrimaryTargetId > 0 ? sourceContext.PrimaryTargetId : State.SelectedSlimeId;
		if (card.Definition.TargetMode != CardTargetMode.None && State.FindSlime(primaryTargetId) == null)
			primaryTargetId = State.Slimes.FirstOrDefault()?.Id ?? -1;
		var secondaryTargetId = sourceContext.SecondaryTargetId;
		if (card.Definition.TargetMode == CardTargetMode.Pair)
		{
			if (State.FindSlime(secondaryTargetId) == null || secondaryTargetId == primaryTargetId)
			{
				var victim = SmallestEdibleSlime(primaryTargetId);
				secondaryTargetId = victim?.Id ?? -1;
			}
			if (secondaryTargetId <= 0)
				Log($"{card.Name} 自动打出时没有可用 B 目标。");
		}

		State.PlaysThisRound++;
		Log($"从抽牌堆打出：{card.Name}");
		var context = sourceContext.ForCard(card, primaryTargetId, secondaryTargetId, sourceContext.StatusChoice, sourceContext.CountChoice);
		if (ValidateTargets(card.Definition, primaryTargetId, secondaryTargetId))
			ExecuteCardActions(card, context);

		if (card.Exhausts)
			State.ExhaustPile.AddBottom(card);
		else
			State.DiscardPile.AddBottom(card);
		CheckBattleResult();
		return true;
	}

	public bool EndPlayerPhase()
	{
		if (State.GameOver || State.AwaitingReward)
			return false;

		var context = CreateContext();
		_executor.NotifyBoundary(TurnBoundary.TurnEndBeforeHazard, context);
		DiscardRemainingHand(-1);

		var hazard = State.UpcomingHazard;
		Log($"负面卡触发：{hazard}");
		var hazardDefinition = Content.Hazard(hazard);
		var hazardCard = new CardInstance(State.NextCardInstanceId++, hazardDefinition);
		_executor.ExecuteMany(CardRecipeFactory.Build(hazardCard), context.ForCard(hazardCard, -1, -1));
		_executor.NotifyBoundary(TurnBoundary.TurnEndAfterHazard, context);

		if (State.SkipStatusNext)
		{
			Log("冬眠：本次状态阶段被跳过。");
			State.SkipStatusNext = false;
		}
		else
			_executor.NotifyBoundary(TurnBoundary.StatusPhase, context);

		CheckBattleResult();
		if (!State.GameOver && !State.AwaitingReward)
		{
			if (State.CurrentRound >= BattleMaxRounds())
				Lose($"{BattleMaxRounds()} 回合后瓶子仍未破裂。");
			else
				StartRound();
		}

		EmitSignal(SignalName.StateChanged);
		return true;
	}

	public bool ChooseReward(int index)
	{
		if (!State.AwaitingReward || index < 0 || index >= State.RewardChoices.Count)
			return false;

		var choice = State.RewardChoices[index];
		switch (choice.Kind)
		{
			case RewardKind.GainPack:
				State.RewardStage = "gain";
				State.RewardContextTag = choice.Tag;
				State.RewardChoices.Clear();
				State.RewardChoices.AddRange(GenerateCardRewardChoices(choice.Tag));
				Log($"打开{TagPrefix(choice.Tag)}卡牌包。");
				EmitSignal(SignalName.StateChanged);
				return true;
			case RewardKind.GainCard when choice.Card != null:
				State.RunDeckNames.Add(choice.Card.Name);
				State.DiscardPile.AddBottom(CreateCardInstance(choice.Card.Name));
				Log($"奖励：获得卡牌 {choice.Card.Name}。");
				AdvanceRewardEvent();
				return true;
			case RewardKind.UpgradePack:
				State.RewardStage = "upgrade";
				State.RewardContextTag = choice.Tag;
				State.RewardChoices.Clear();
				State.RewardChoices.AddRange(GenerateUpgradeChoices(choice.Tag));
				Log($"打开{TagPrefix(choice.Tag)}升级包。");
				EmitSignal(SignalName.StateChanged);
				return true;
			case RewardKind.UpgradeCard:
				choice = ResolveUpgradeChoice(choice);
				if (!ChooseUpgradeReward(choice))
					return false;
				AdvanceRewardEvent();
				return true;
			case RewardKind.RemovePack:
				State.RewardStage = "remove";
				State.RewardChoices.Clear();
				State.RewardChoices.AddRange(GenerateRemoveChoices());
				Log("进入删牌事件。");
				EmitSignal(SignalName.StateChanged);
				return true;
			case RewardKind.RemoveCard:
				if (!ChooseRemoveReward(choice))
					return false;
				AdvanceRewardEvent();
				return true;
			case RewardKind.Shop:
				State.RewardStage = "shop";
				State.RewardContextTag = choice.Tag;
				State.ShopRefreshCount = 0;
				State.RewardChoices.Clear();
				State.RewardChoices.AddRange(GenerateShopChoices(choice.Tag));
				State.ShopChoices.Clear();
				State.ShopChoices.AddRange(State.RewardChoices.Select(CloneRewardChoice));
				Log($"进入{TagPrefix(choice.Tag)}商店。");
				EmitSignal(SignalName.StateChanged);
				return true;
			case RewardKind.ShopCard:
				return BuyShopCard(index, choice);
			case RewardKind.ShopRemoveService:
				State.RewardStage = "shop_remove";
				State.RewardChoices.Clear();
				State.RewardChoices.AddRange(GenerateShopRemoveChoices());
				Log($"进入商店删卡：价格 {ShopRemovePrice()} 金币。");
				EmitSignal(SignalName.StateChanged);
				return true;
			case RewardKind.ShopRemoveCard:
				return BuyShopRemove(choice);
			case RewardKind.ShopRefresh:
				return RefreshShop(choice);
			case RewardKind.ShopLeave:
				Log($"离开商店：剩余金币 {State.Gold}。");
				AdvanceRewardEvent();
				return true;
			case RewardKind.SlimeUpgradePack:
				State.RewardStage = "slime_upgrade";
				State.RewardChoices.Clear();
				State.RewardChoices.AddRange(GenerateSlimeUpgradeChoices());
				Log("进入初始史莱姆升级。");
				EmitSignal(SignalName.StateChanged);
				return true;
			case RewardKind.SlimeUpgrade:
				if (!ChooseSlimeUpgrade(choice))
					return false;
				AdvanceRewardEvent();
				return true;
			case RewardKind.RandomEvent:
				return RevealRandomEvent();
			case RewardKind.Gold:
				State.Gold += choice.Gold;
				Log($"奖励：金币 +{choice.Gold}。");
				AdvanceRewardEvent();
				return true;
			case RewardKind.Skip:
				Log("跳过奖励。");
				AdvanceRewardEvent();
				return true;
		}

		return false;
	}

	public bool SkipReward()
	{
		if (!State.AwaitingReward)
			return false;
		State.RewardChoices.Clear();
		State.RewardChoices.Add(new RewardChoice { Kind = RewardKind.Skip, Label = "跳过" });
		return ChooseReward(0);
	}

	public bool ChooseCardUpgrade(int deckIndex, int numberIndex, int delta)
	{
		if (!State.AwaitingReward || State.RewardStage != "upgrade")
			return false;

		var choice = ResolveUpgradeChoice(new RewardChoice
		{
			Kind = RewardKind.UpgradeCard,
			DeckIndex = deckIndex,
			NumberIndex = numberIndex,
			Delta = delta,
			Tag = State.RewardContextTag
		});
		if (!ChooseUpgradeReward(choice))
			return false;
		AdvanceRewardEvent();
		return true;
	}

	public bool BackReward()
	{
		if (!State.AwaitingReward || State.RewardStage is "type" or "random_event_result")
			return false;

		if (State.RewardStage == "shop")
		{
			Log($"离开商店：剩余金币 {State.Gold}。");
			AdvanceRewardEvent();
			return true;
		}

		if (State.RewardStage == "shop_remove")
		{
			State.RewardStage = "shop";
			State.RewardChoices.Clear();
			State.RewardChoices.AddRange(RefreshShopServicePrices(State.ShopChoices));
			State.ShopChoices.Clear();
			State.ShopChoices.AddRange(State.RewardChoices.Select(CloneRewardChoice));
			Log("返回商店。");
			EmitSignal(SignalName.StateChanged);
			return true;
		}

		GenerateRewardTypeChoices();
		Log("返回奖励类型选择。");
		EmitSignal(SignalName.StateChanged);
		return true;
	}

	private void AdvanceRewardEvent()
	{
		State.AwaitingReward = false;
		State.RewardChoices.Clear();
		State.ShopChoices.Clear();
		State.RewardStage = "type";
		State.RewardContextTag = "";
		State.RewardEventsRemaining = Math.Max(0, State.RewardEventsRemaining - 1);
		if (State.RewardEventsRemaining > 0)
		{
			State.AwaitingReward = true;
			GenerateRewardTypeChoices();
			Log($"继续选择非战斗事件，还剩 {State.RewardEventsRemaining} 次。");
			EmitSignal(SignalName.StateChanged);
			return;
		}

		var nextBattle = State.CurrentBattleIndex + 1;
		if (Config.Battles.Count > 0 && nextBattle >= Config.Battles.Count)
		{
			State.GameOver = true;
			Log("全部关卡完成！瓶子破裂。");
			EmitSignal(SignalName.StateChanged);
			return;
		}

		StartBattle(nextBattle);
		EmitSignal(SignalName.StateChanged);
	}

	public ActionContext CreateContext()
	{
		return new ActionContext(this, State, _executor);
	}

	public SlimeState? ResolveTarget(TargetRef target, ActionContext context, int explicitTargetId = -1)
	{
		return target switch
		{
			TargetRef.Primary => State.FindSlime(context.PrimaryTargetId > 0 ? context.PrimaryTargetId : State.SelectedSlimeId) ?? State.Slimes.FirstOrDefault(),
			TargetRef.Secondary => State.FindSlime(context.SecondaryTargetId),
			TargetRef.Selected => State.FindSlime(State.SelectedSlimeId) ?? State.Slimes.FirstOrDefault(),
			TargetRef.Largest => State.LargestSlime(),
			TargetRef.Smallest => State.SmallestSlime(),
			TargetRef.Explicit => State.FindSlime(explicitTargetId > 0 ? explicitTargetId : context.PrimaryTargetId),
			_ => null
		};
	}

	public SlimeState? SmallestEdibleSlime(int excludedId)
	{
		return State.SmallestSlime(slime => slime.Id != excludedId && !CanTriggerStatus(slime, "硬化"));
	}

	public string DominantStatusName(SlimeState slime)
	{
		return slime.Statuses
			.OrderByDescending(entry => entry.Value)
			.ThenBy(entry => entry.Key, StringComparer.Ordinal)
			.Select(entry => entry.Key)
			.FirstOrDefault() ?? "";
	}

	public int StatusLayerCount()
	{
		return State.Slimes.Sum(slime => slime.StatusLayerCount());
	}

	public bool StatusEffectsSuppressed()
	{
		return State.SkipStatusNext || State.UpcomingHazard == "冬眠";
	}

	public bool CanTriggerStatus(SlimeState slime, string status)
	{
		if (State.FindSlime(slime.Id) == null)
			return false;
		if (slime.StatusLevel(status) <= 0)
			return false;
		if (StatusEffectsSuppressed())
			return false;
		if (status != "过度汲取" && slime.StatusLevel("过度汲取") > 0)
			return false;
		return true;
	}

	public bool CanTriggerAnyStatus(SlimeState slime)
	{
		return State.FindSlime(slime.Id) != null && !StatusEffectsSuppressed() && slime.StatusLevel("过度汲取") <= 0;
	}

	public void RemoveStatusLayers(SlimeState slime, int layers)
	{
		if (layers <= 0)
			return;
		if (slime.StatusLevel("淬炼") > 0)
		{
			CreateContext().Executor.Execute(new GrowSlimeAction
			{
				ActionName = "淬炼增长",
				Target = TargetRef.Explicit,
				ExplicitTargetId = slime.Id,
				Amount = layers
			}, CreateContext().WithTargets(slime.Id));
		}
		foreach (var holder in State.Slimes.Where(current => current.StatusLevel("净化仪式") > 0).ToArray())
		{
			DrawCards(layers, DrawCardsAction.SourceStatus);
			Log($"净化仪式触发：史莱姆 #{holder.Id} 见证失去 {layers} 层状态。");
		}
	}

	public void GrowSlimeDirect(SlimeState slime, double amount)
	{
		if (Math.Abs(amount) < 0.000001)
			return;
		slime.Size += amount;
		if (amount > 0.0)
			State.SlimesGrewThisRound = true;
		Log($"史莱姆 #{slime.Id} size {(amount >= 0 ? "+" : "")}{Format(amount)} => {Format(slime.Size)}。");
	}

	public SlimeState? CreateSlimeDirect(double size, IReadOnlyDictionary<string, int> statuses)
	{
		if (State.Slimes.Count >= GameRulesConfig.MaxSlimes)
		{
			Log("史莱姆数量已达上限，无法继续创造。");
			return null;
		}

		var slime = new SlimeState
		{
			Id = State.NextSlimeId++,
			Size = size
		};
		foreach (var entry in statuses)
		{
			if (entry.Value > 0)
				slime.Statuses[entry.Key] = entry.Value;
		}

		State.Slimes.Add(slime);
		if (State.CurrentRound > 0)
			State.SlimesCreatedThisRound = true;
		if (State.SelectedSlimeId <= 0)
			State.SelectedSlimeId = slime.Id;
		Log($"创造史莱姆 #{slime.Id}，size {Format(size)}。");
		TriggerUnstableProliferation(slime);
		return slime;
	}

	public void AddStatusDirect(SlimeState slime, string status, int amount, ActionContext context)
	{
		if (amount <= 0)
			return;
		if (CanTriggerStatus(slime, "硬化"))
		{
			Log($"硬化：史莱姆 #{slime.Id} 无法获得 {status}。");
			return;
		}
		if (IsHarmfulStatus(status) && CanTriggerStatus(slime, "蒲公英"))
		{
			context.Executor.Execute(new CreateSlimeAction
			{
				ActionName = "蒲公英分离",
				Count = 1,
				Size = 1.0,
				Statuses = new Dictionary<string, int> { [status] = amount }
			}, context);
			return;
		}

		var isNew = !slime.HasStatus(status);
		slime.AddStatus(status, amount);
		Log($"史莱姆 #{slime.Id} 获得状态 {status}{amount}。");

		if (isNew && status != "过敏" && CanTriggerStatus(slime, "过敏"))
		{
			context.Executor.Execute(new GrowSlimeAction
			{
				ActionName = "过敏反应",
				Target = TargetRef.Explicit,
				ExplicitTargetId = slime.Id,
				Amount = -slime.StatusLevel("过敏")
			}, context.WithTargets(slime.Id));
		}

		if (status == "献祭图腾" && isNew)
			AddStatusDirect(slime, "牺牲", 3, context);
		if (status != "肥沃核心" && CanTriggerStatus(slime, "肥沃核心") && slime.UsedStatusThisRound.Add("肥沃核心"))
		{
			context.Executor.Execute(new GrowSlimeAction
			{
				ActionName = "肥沃核心增长",
				Target = TargetRef.Explicit,
				ExplicitTargetId = slime.Id,
				Amount = 2.0
			}, context.WithTargets(slime.Id));
		}
	}

	public void SplitSlime(SlimeState slime, int parts, ActionContext context)
	{
		var fragmentCount = CanTriggerStatus(slime, "碎片") ? slime.StatusLevel("碎片") : 0;
		if (parts < 2 || !State.Slimes.Remove(slime))
			return;

		var childSize = slime.Size / parts;
		var childStatuses = DistributeStatuses(slime, parts);
		var firstChild = -1;
		for (var i = 0; i < parts; i++)
		{
			var before = State.NextSlimeId;
			context.Executor.Execute(new CreateSlimeAction
			{
				ActionName = "分裂创造",
				Count = 1,
				Size = childSize,
				Statuses = childStatuses[i]
			}, context);
			if (firstChild < 0 && State.NextSlimeId > before)
				firstChild = before;
		}
		for (var i = 0; i < fragmentCount; i++)
			context.Executor.Execute(new CreateSlimeAction { ActionName = "碎片创造", Count = 1, Size = 1.0 }, context);

		if (State.SelectedSlimeId == slime.Id && firstChild > 0)
			State.SelectedSlimeId = firstChild;
		Log($"史莱姆 #{slime.Id} 分裂为 {parts} 份。");
	}

	public void ConsumeSlime(SlimeState consumer, SlimeState victim, int extraCopiedStatusLayers, ActionContext context)
	{
		if (consumer.Id == victim.Id)
		{
			Log("吞噬需要两个不同目标。");
			return;
		}
		if (CanTriggerStatus(victim, "硬化"))
		{
			Log($"硬化：史莱姆 #{victim.Id} 无法被吞噬。");
			return;
		}

		consumer.Size += victim.Size;
		foreach (var entry in victim.Statuses)
			AddStatusDirect(consumer, entry.Key, entry.Value, context);
		if (extraCopiedStatusLayers > 0)
		{
			foreach (var status in victim.Statuses.Keys.OrderBy(name => name, StringComparer.Ordinal))
				AddStatusDirect(consumer, status, extraCopiedStatusLayers, context);
		}
		State.ConsumeTriggersThisRound++;
		Log($"史莱姆 #{consumer.Id} 吞噬 #{victim.Id}，size => {Format(consumer.Size)}。");

		if (CanTriggerStatus(consumer, "胃袋"))
			AddStatusDirect(consumer, "肥胖", 1, context);
		if (victim.StatusLayerCount() == 0 && CanTriggerStatus(consumer, "消化液"))
		{
			context.Executor.Execute(new GrowSlimeAction
			{
				ActionName = "消化液增长",
				Target = TargetRef.Explicit,
				ExplicitTargetId = consumer.Id,
				Amount = 2.0
			}, context.WithTargets(consumer.Id));
		}
		if (victim.StatusLayerCount() > 0 && CanTriggerStatus(consumer, "贪婪"))
		{
			context.Executor.Execute(new GrowSlimeAction
			{
				ActionName = "贪婪增长",
				Target = TargetRef.Explicit,
				ExplicitTargetId = consumer.Id,
				Amount = consumer.StatusLevel("贪婪")
			}, context.WithTargets(consumer.Id));
		}

		context.Executor.Execute(new DestroySlimeAction
		{
			ActionName = "吞噬消灭",
			Target = TargetRef.Explicit,
			ExplicitTargetId = victim.Id,
			Cause = DeathCause.Consumed,
			ConsumedById = consumer.Id
		}, context);
	}

	public void DestroySlime(SlimeState slime, DeathCause cause, int sacrificeMultiplier, int consumedById, ActionContext context)
	{
		var statusSnapshot = slime.CopyStatuses();
		if (!State.Slimes.Remove(slime))
			return;

		State.SlimesDiedThisRound++;
		Log($"史莱姆 #{slime.Id} 消灭。");

		var deathTriggersSuppressed = StatusEffectsSuppressed();
		var victimStatusEffectsSuppressed = deathTriggersSuppressed || statusSnapshot.GetValueOrDefault("过度汲取") > 0;

		if (!victimStatusEffectsSuppressed && cause == DeathCause.Consumed && statusSnapshot.TryGetValue("肥胖", out var fat) && fat > 0)
		{
			context.Executor.Execute(new CreateSlimeAction
			{
				ActionName = "肥胖残留",
				Count = 1,
				Size = fat,
				Statuses = new Dictionary<string, int>()
			}, context);
		}

		if (!victimStatusEffectsSuppressed && cause == DeathCause.Consumed && statusSnapshot.TryGetValue("胃口", out var appetite) && appetite > 0)
			context.Executor.Execute(new DrawCardsAction { ActionName = "胃口抽牌", Count = appetite, Source = DrawCardsAction.SourceStatus }, context);

		if (!victimStatusEffectsSuppressed && statusSnapshot.TryGetValue("牺牲", out var sacrifice) && sacrifice > 0)
		{
			context.Executor.Execute(new GrowAllAction
			{
				ActionName = "牺牲增长",
				Amount = sacrifice * Math.Max(1, sacrificeMultiplier)
			}, context);
		}

		if (!victimStatusEffectsSuppressed && statusSnapshot.TryGetValue("细胞膜", out var membrane) && membrane > 0)
		{
			for (var i = 0; i < membrane; i++)
			{
				var target = RandomSlime();
				if (target != null)
					context.Executor.Execute(new GrowSlimeAction { ActionName = "细胞膜增长", Target = TargetRef.Explicit, ExplicitTargetId = target.Id, Amount = 1.0 }, context.WithTargets(target.Id));
			}
		}

		if (!victimStatusEffectsSuppressed && statusSnapshot.TryGetValue("遗产", out var legacy) && legacy > 0 && State.Slimes.Count > 0)
		{
			var candidates = State.Slimes.Where(candidate => !CanTriggerStatus(candidate, "硬化")).ToArray();
			if (candidates.Length > 0)
			{
				var index = State.Rng.Bucket(RunRngSet.Status).Range(0, candidates.Length - 1);
				var heir = candidates[index];
				foreach (var entry in statusSnapshot)
					AddStatusDirect(heir, entry.Key, entry.Value, context);
				Log($"遗产：状态复制给史莱姆 #{heir.Id}。");
			}
		}

		if (!deathTriggersSuppressed)
		{
			var elegyTargets = State.Slimes.Where(current => CanTriggerStatus(current, "挽歌")).Select(current => (current.Id, Level: current.StatusLevel("挽歌"))).ToArray();
			foreach (var elegy in elegyTargets)
			{
				context.Executor.Execute(new GrowSlimeAction
				{
					ActionName = "挽歌增长",
					Target = TargetRef.Explicit,
					ExplicitTargetId = elegy.Id,
					Amount = elegy.Level
				}, context.WithTargets(elegy.Id));
			}

			var summonTargets = State.Slimes.Where(current => CanTriggerStatus(current, "献祭召唤")).Select(current => current.Id).ToArray();
			foreach (var _ in summonTargets)
				context.Executor.Execute(new CreateSlimeAction { ActionName = "献祭召唤创造", Count = 1, Size = 1.0 }, context);
		}

		if (State.SelectedSlimeId == slime.Id)
			State.SelectedSlimeId = State.Slimes.FirstOrDefault()?.Id ?? -1;
	}

	public int DrawCards(int count, string source)
	{
		var drawn = 0;
		for (var i = 0; i < count; i++)
		{
			if (State.DrawPile.Count == 0)
				ShuffleDiscardIntoDraw();
			var card = State.DrawPile.DrawTop();
			if (card == null)
				break;
			State.Hand.AddBottom(card);
			drawn++;
		}
		if (drawn > 0)
		{
			Log($"抽牌：{drawn} 张（{source}）。");
			TriggerDrawStatuses(drawn);
		}
		return drawn;
	}

	public int DrawAndExecuteFromDeck(int count, ActionContext context)
	{
		var played = 0;
		for (var i = 0; i < count; i++)
		{
			if (State.DrawPile.Count == 0)
				ShuffleDiscardIntoDraw();
			var card = State.DrawPile.DrawTop();
			if (card == null)
				break;
			if (ExecuteCardFromEffect(card, context))
				played++;
			if (State.GameOver || State.AwaitingReward)
				break;
		}
		return played;
	}

	public int DiscardRemainingHand(int limit)
	{
		var count = limit < 0 ? State.Hand.Count : Math.Min(limit, State.Hand.Count);
		for (var i = 0; i < count; i++)
		{
			var card = State.Hand.DrawTop();
			if (card != null)
				State.DiscardPile.AddBottom(card);
		}
		if (count > 0)
		{
			Log($"弃置剩余手牌：{count} 张。");
			TriggerDiscardStatuses(count);
		}
		return count;
	}

	public void RemoveDeadBySize(ActionContext context)
	{
		var ids = State.Slimes.Where(slime => slime.Size <= 0.0).Select(slime => slime.Id).ToArray();
		foreach (var id in ids)
		{
			context.Executor.Execute(new DestroySlimeAction
			{
				ActionName = "体积归零",
				Target = TargetRef.Explicit,
				ExplicitTargetId = id,
				Cause = DeathCause.Destroyed
			}, context);
		}
	}

	public void Log(string message)
	{
		State.EventLog.Add(message);
		if (State.EventLog.Count > 120)
			State.EventLog.RemoveAt(0);
		EmitSignal(SignalName.LogEmitted, message);
	}

	public void NotifyActionExecuted(string actionName)
	{
		EmitSignal(SignalName.ActionExecuted, actionName);
	}

	private void StartRound()
	{
		State.CurrentRound++;
		State.ResetRoundCounters();
		TickStatusCooldowns();
		State.UpcomingHazard = DrawHazardName();
		State.MaxPlaysThisRound = StickyLimit(State.UpcomingHazard);
		Log($"第 {State.CurrentRound} 回合开始。可见负面卡：{State.UpcomingHazard}。");
		if (State.MaxPlaysThisRound != int.MaxValue)
			Log($"粘滞生效：本回合最多打出 {State.MaxPlaysThisRound} 张牌。");

		var context = CreateContext();
		_executor.NotifyBoundary(TurnBoundary.TurnStart, context);
		var drawLimit = CurrentRoundDrawLimit();
		if (State.CurrentRound == 1)
			DrawOpeningHand(drawLimit);
		DrawCards(Math.Max(0, drawLimit - State.Hand.Count), DrawCardsAction.SourceRoundStart);
		EmitSignal(SignalName.StateChanged);
	}

	private void DrawOpeningHand(int drawLimit)
	{
		foreach (var cardName in Config.OpeningHand)
		{
			if (State.Hand.Count >= drawLimit)
				return;
			var card = State.DrawPile.RemoveFirstByName(cardName) ?? CreateCardInstance(cardName);
			State.Hand.AddBottom(card);
			TriggerDrawStatuses(1);
		}
	}

	private int CurrentRoundDrawLimit()
	{
		var limit = Config.CardsPerRound;
		limit += CountTriggeringStatusHolders("过度汲取") * 2;
		if (State.CurrentRound == 1)
			limit -= CountTriggeringStatusHolders("献祭图腾") * 2;
		return Math.Max(0, limit);
	}

	private int CountTriggeringStatusHolders(string status)
	{
		return State.Slimes.Count(slime => CanTriggerStatus(slime, status));
	}

	private static int StickyLimit(string cardName)
	{
		if (!cardName.StartsWith("粘滞", StringComparison.Ordinal))
			return int.MaxValue;
		return int.TryParse(cardName["粘滞".Length..], out var limit) ? limit : int.MaxValue;
	}

	private int BattleMaxRounds()
	{
		return Math.Max(1, Config.MaxRounds - (State.Slimes.Any(slime => CanTriggerStatus(slime, "狂暴倒数")) ? 1 : 0));
	}

	private string DrawHazardName()
	{
		var hazardIndex = State.CurrentRound - 1;
		if (hazardIndex >= 0 && hazardIndex < State.RoundHazards.Count)
			return State.RoundHazards[hazardIndex];

		if (State.HazardPile.Count == 0)
		{
			foreach (var hazardName in Config.NegativeDeck)
				State.HazardPile.AddBottom(new CardInstance(State.NextCardInstanceId++, Content.Hazard(hazardName)));
			ShufflePile(State.HazardPile, RunRngSet.Hazard);
		}

		return State.HazardPile.DrawTop()?.Name ?? "空";
	}

	private bool ValidateTargets(CardDefinition definition, int primaryTargetId, int secondaryTargetId)
	{
		if (definition.TargetMode is CardTargetMode.Single or CardTargetMode.State)
		{
			if (State.FindSlime(primaryTargetId) == null)
			{
				Log($"{definition.Name} 需要 1 个有效目标。");
				return false;
			}
		}
		if (definition.TargetMode == CardTargetMode.Pair)
		{
			if (State.FindSlime(primaryTargetId) == null || State.FindSlime(secondaryTargetId) == null || primaryTargetId == secondaryTargetId)
			{
				Log($"{definition.Name} 需要 2 个不同目标。");
				return false;
			}
		}
		return true;
	}

	private int NormalizePrimaryTarget(int requestedTargetId, CardTargetMode mode)
	{
		return requestedTargetId;
	}

	private CardInstance CreateCardInstance(string cardName)
	{
		return new CardInstance(State.NextCardInstanceId++, Content.Card(cardName));
	}

	private void ShuffleDiscardIntoDraw()
	{
		while (State.DiscardPile.Count > 0)
		{
			var card = State.DiscardPile.DrawTop();
			if (card != null)
				State.DrawPile.AddBottom(card);
		}
		ShufflePile(State.DrawPile, RunRngSet.Shuffle);
	}

	private void ShufflePile(CardPileState pile, string bucketName)
	{
		var rng = State.Rng.Bucket(bucketName);
		for (var i = pile.Cards.Count - 1; i > 0; i--)
		{
			var j = rng.Range(0, i);
			(pile.Cards[i], pile.Cards[j]) = (pile.Cards[j], pile.Cards[i]);
		}
	}

	private List<Dictionary<string, int>> DistributeStatuses(SlimeState slime, int parts)
	{
		var result = Enumerable.Range(0, parts).Select(_ => new Dictionary<string, int>(StringComparer.Ordinal)).ToList();
		if (slime.HasStatus("基因克隆"))
		{
			for (var i = 0; i < parts; i++)
			{
				foreach (var entry in slime.Statuses)
					result[i][entry.Key] = entry.Value;
			}
			return result;
		}

		foreach (var entry in slime.Statuses.OrderBy(entry => entry.Key, StringComparer.Ordinal))
		{
			for (var layer = 0; layer < entry.Value; layer++)
			{
				var child = result[layer % parts];
				child[entry.Key] = child.TryGetValue(entry.Key, out var current) ? current + 1 : 1;
			}
		}
		return result;
	}

	private void CheckBattleResult()
	{
		if (State.GameOver || State.AwaitingReward)
			return;
		if (State.TotalSize >= State.TargetSize)
		{
			CompleteBattle();
			return;
		}
		if (State.Slimes.Count == 0)
			Lose("全部史莱姆死亡。");
	}

	private void CompleteBattle()
	{
		State.Gold += GameRulesConfig.GoldPerBattle;
		Log($"胜利：总体积 {Format(State.TotalSize)} / {Format(State.TargetSize)}，金币 +{GameRulesConfig.GoldPerBattle}。");
		if (Config.Battles.Count > 0 && State.CurrentBattleIndex >= Config.Battles.Count - 1)
		{
			State.GameOver = true;
			Log("全部关卡完成！瓶子破裂。");
			return;
		}
		State.AwaitingReward = true;
		State.RewardEventsRemaining = GameRulesConfig.RewardEventsAfterBattle;
		GenerateRewardTypeChoices();
	}

	private void GenerateRewardTypeChoices()
	{
		State.RewardChoices.Clear();
		State.RewardStage = "type";
		State.RewardContextTag = "";
		var patterns = State.RewardEventsRemaining >= 2 ? FirstEventPatterns : SecondEventPatterns;
		var pattern = patterns[State.Rng.Bucket(RunRngSet.Reward).Range(0, patterns.Length - 1)];
		foreach (var kind in pattern)
		{
			var choice = MakeRewardTypeChoice(kind, State.RewardChoices);
			if (choice != null)
				State.RewardChoices.Add(choice);
		}

		foreach (var fallback in new[] { RewardKind.GainPack, RewardKind.Gold, RewardKind.Shop, RewardKind.UpgradePack, RewardKind.RemovePack, RewardKind.SlimeUpgradePack })
		{
			if (State.RewardChoices.Count >= 3)
				break;
			var choice = MakeRewardTypeChoice(fallback, State.RewardChoices);
			if (choice != null)
				State.RewardChoices.Add(choice);
		}
		State.RewardChoices.Add(new RewardChoice { Kind = RewardKind.Skip, Label = "跳过" });
	}

	private RewardChoice? MakeRewardTypeChoice(RewardKind kind, IReadOnlyList<RewardChoice> existing)
	{
		if (!RewardKindCanResolve(kind, ""))
			return null;
		var tag = RewardKindUsesTag(kind) ? RollRewardTag(kind, existing) : "";
		if (RewardKindUsesTag(kind) && tag == "" && existing.Any(choice => choice.Kind == kind && choice.Tag == ""))
			return null;

		return kind switch
		{
			RewardKind.GainPack => new RewardChoice { Kind = kind, Tag = tag, Label = $"{TagPrefix(tag)}卡牌包", Description = "生成 3 张卡牌，选择 1 张加入卡组。" },
			RewardKind.UpgradePack => new RewardChoice { Kind = kind, Tag = tag, Label = $"{TagPrefix(tag)}升级包", Description = "从卡组中选择 1 张可升级卡，调整一个数字。" },
			RewardKind.RemovePack => new RewardChoice { Kind = kind, Label = "删牌", Description = "从当前卡组移除 1 张牌。" },
			RewardKind.Shop => new RewardChoice { Kind = kind, Tag = tag, Label = $"{TagPrefix(tag)}商店", Description = "购买卡牌、刷新或付费删卡。" },
			RewardKind.SlimeUpgradePack => new RewardChoice { Kind = kind, Label = "初始史莱姆升级", Description = "强化之后每场战斗的初始史莱姆。" },
			RewardKind.RandomEvent => new RewardChoice { Kind = kind, Label = "随机事件", Description = "揭示一个商店、升级、删牌、金币或初始史莱姆升级事件。" },
			RewardKind.Gold => new RewardChoice { Kind = kind, Label = $"获得金币 +{GameRulesConfig.GoldPerEvent}", Gold = GameRulesConfig.GoldPerEvent },
			_ => null
		};
	}

	private bool RewardKindCanResolve(RewardKind kind, string tag)
	{
		return kind switch
		{
			RewardKind.GainPack => CandidateRewardCards("", tag).Count > 0,
			RewardKind.UpgradePack => UpgradeCandidates(tag).Count > 0,
			RewardKind.RemovePack => State.RunDeckNames.Count > 0,
			RewardKind.Shop => CandidateRewardCards("", tag).Count > 0,
			RewardKind.RandomEvent => RandomEventKinds.Any(candidate => candidate != RewardKind.RandomEvent && RewardKindCanResolve(candidate, "")),
			RewardKind.Gold or RewardKind.SlimeUpgradePack => true,
			_ => false
		};
	}

	private static bool RewardKindUsesTag(RewardKind kind)
	{
		return kind is RewardKind.GainPack or RewardKind.UpgradePack or RewardKind.Shop;
	}

	private string RollRewardTag(RewardKind kind, IReadOnlyList<RewardChoice> existing)
	{
		var tags = RewardTagPool.Where(tag => RewardKindCanResolve(kind, tag)).ToList();
		while (tags.Count > 0)
		{
			var index = State.Rng.Bucket(RunRngSet.Reward).Range(0, tags.Count - 1);
			var tag = tags[index];
			tags.RemoveAt(index);
			if (!existing.Any(choice => choice.Kind == kind && choice.Tag == tag))
				return tag;
		}
		return "";
	}

	private List<RewardChoice> GenerateCardRewardChoices(string tag)
	{
		var choices = new List<RewardChoice>();
		var used = new HashSet<string>(StringComparer.Ordinal);
		var attempts = 0;
		while (choices.Count < 3 && attempts < 120)
		{
			attempts++;
			var rarity = RollRewardRarity();
			var pool = CandidateRewardCards(rarity, tag);
			if (pool.Count == 0)
				pool = CandidateRewardCards("", tag);
			if (pool.Count == 0 && tag != "")
				pool = CandidateRewardCards("", "");
			if (pool.Count == 0)
				break;
			var card = pool[State.Rng.Bucket(RunRngSet.Reward).Range(0, pool.Count - 1)];
			if (!used.Add(card.Name))
				continue;
			choices.Add(new RewardChoice
			{
				Kind = RewardKind.GainCard,
				Label = $"获得卡牌：{card.Name}",
				Card = card,
				Tag = tag
			});
		}
		choices.Add(new RewardChoice { Kind = RewardKind.Skip, Label = "跳过" });
		return choices;
	}

	private List<CardDefinition> CandidateRewardCards(string rarity, string tag)
	{
		return Content.Cards.Values
			.Where(card => !card.IsHazard && card.Id == card.Name)
			.Where(card => rarity == "" || card.Rarity == rarity)
			.Where(card => tag == "" || card.HasTag(tag))
			.OrderBy(card => card.Name, StringComparer.Ordinal)
			.ToList();
	}

	private string RollRewardRarity()
	{
		var battleNumber = State.CurrentBattleIndex + 1;
		var roll = State.Rng.Bucket(RunRngSet.Reward).Range(1, 100);
		if (battleNumber <= 3)
			return roll <= 80 ? "普通" : "稀有";
		if (battleNumber <= 6)
			return roll <= 60 ? "普通" : "稀有";
		if (battleNumber <= 8)
			return roll <= 30 ? "普通" : roll <= 90 ? "稀有" : "罕见";
		return roll <= 30 ? "普通" : roll <= 80 ? "稀有" : "罕见";
	}

	private List<RewardChoice> GenerateUpgradeChoices(string tag)
	{
		var candidates = UpgradeCardCandidates(tag);
		var choices = new List<RewardChoice>();
		while (choices.Count < 3 && candidates.Count > 0)
		{
			var index = State.Rng.Bucket(RunRngSet.Reward).Range(0, candidates.Count - 1);
			choices.Add(candidates[index]);
			candidates.RemoveAt(index);
		}
		choices.Add(new RewardChoice { Kind = RewardKind.Skip, Label = "跳过" });
		return choices;
	}

	private List<RewardChoice> UpgradeCandidates(string tag)
	{
		return UpgradeCardCandidates(tag);
	}

	private List<RewardChoice> UpgradeCardCandidates(string tag)
	{
		var result = new List<RewardChoice>();
		for (var i = 0; i < State.RunDeckNames.Count; i++)
		{
			var definition = Content.TryCard(State.RunDeckNames[i]);
			if (definition == null || definition.NumberOverrides.Count == 0)
				continue;
			if (tag != "" && !definition.HasTag(tag))
				continue;
			var supportedNumbers = SupportedUpgradeNumberIndices(definition);
			if (supportedNumbers.Count == 0)
				continue;

			result.Add(new RewardChoice
			{
				Kind = RewardKind.UpgradeCard,
				Label = $"升级 {definition.Name}",
				Card = definition,
				DeckIndex = i,
				NumberIndex = -1,
				Delta = 1,
				Tag = tag
			});
		}
		return result;
	}

	public static IReadOnlyList<int> SupportedUpgradeNumberIndices(CardDefinition definition)
	{
		var count = definition.NumberOverrides.Count;
		int[] raw = definition.Id switch
		{
			"甘露" => [0],
			"喂食" => count > 1 ? [1] : [0],
			"孤军" => count > 1 ? [1] : [0],
			"揉捏" => count > 2 ? [1, 2] : [0, 1],
			"砸砸" => [0],
			"浇水" => [0, 1],
			"蜕皮" => count > 1 ? [1] : [0],
			"紧急避险" => [0],
			"收割" => [0, 1],
			"压榨培养" => [0],
			"置换反应" => count > 3 ? [1, 3] : [0, 1],
			"超载" => count > 1 ? [1] : [0],
			"削肉" => count > 2 ? [1, 2] : [0, 1],
			"萌芽" => [0, 1],
			"空瓶" => count > 1 ? [1] : [0],
			"感染" => [0],
			"诱饵" => [0, 1, 2],
			"临终膨胀" => [0],
			"遗嘱" => [0, 1],
			"引爆" => [0],
			"全军赴死" => [0, 1],
			"鲸落" => [0],
			"净化" => [0, 1],
			"新生萌芽" => count > 2 ? [0, 1, 2] : Enumerable.Range(0, count).ToArray(),
			"光照" => count > 1 ? [1] : [0],
			"肥沃养分" => [0],
			"绿叶" => [0, 1],
			"抢掠" => [0],
			"暴饮暴食" => [0, 1],
			"空腹巨兽" => [0],
			"分裂触媒" => count > 1 ? [1] : [0],
			"凝聚" => [0],
			"基因重组" => count > 2 ? [1, 2] : [0, 1],
			"哀鸣" => count > 2 ? [0, 1, 2] : Enumerable.Range(0, count).ToArray(),
			"同化大法" => count > 1 ? [0, 1] : [0],
			"急速" => [0, 1],
			"基因链反应" => count > 2 ? [1, 2] : Enumerable.Range(0, count).ToArray(),
			_ => []
		};
		return raw.Where(index => definition.NumberOverrides.ContainsKey(index)).ToList();
	}

	private RewardChoice ResolveUpgradeChoice(RewardChoice choice)
	{
		if (choice.NumberIndex >= 0)
			return choice;
		if (choice.DeckIndex < 0 || choice.DeckIndex >= State.RunDeckNames.Count)
			return choice;

		var source = Content.TryCard(State.RunDeckNames[choice.DeckIndex]);
		if (source == null)
			return choice;

		var numberIndex = SupportedUpgradeNumberIndices(source).FirstOrDefault(-1);
		return new RewardChoice
		{
			Kind = RewardKind.UpgradeCard,
			Label = choice.Label,
			Description = choice.Description,
			Tag = choice.Tag,
			Card = source,
			DeckIndex = choice.DeckIndex,
			NumberIndex = numberIndex,
			Delta = choice.Delta == 0 ? 1 : choice.Delta
		};
	}

	private bool ChooseUpgradeReward(RewardChoice choice)
	{
		if (choice.DeckIndex < 0 || choice.DeckIndex >= State.RunDeckNames.Count)
			return false;
		var source = Content.TryCard(State.RunDeckNames[choice.DeckIndex]);
		if (source == null)
			return false;
		if (!SupportedUpgradeNumberIndices(source).Contains(choice.NumberIndex))
			return false;
		if (choice.Delta < 0 && source.NumberAt(choice.NumberIndex, 0.0) <= 0.0)
			return false;
		var upgraded = Content.CreateUpgradedVariant(source, choice.NumberIndex, choice.Delta);
		State.RunDeckNames[choice.DeckIndex] = upgraded.SerializedName;
		Log($"升级卡牌：{source.Name} -> {upgraded.Name}。");
		return true;
	}

	private List<RewardChoice> GenerateRemoveChoices()
	{
		return State.RunDeckNames
			.Select((name, index) =>
			{
				var card = Content.TryCard(name);
				return new RewardChoice { Kind = RewardKind.RemoveCard, Label = $"移除 {card?.Name ?? name}", Card = card, DeckIndex = index };
			})
			.ToList();
	}

	private bool ChooseRemoveReward(RewardChoice choice)
	{
		if (choice.DeckIndex < 0 || choice.DeckIndex >= State.RunDeckNames.Count)
			return false;
		var removed = State.RunDeckNames[choice.DeckIndex];
		State.RunDeckNames.RemoveAt(choice.DeckIndex);
		Log($"删卡：移除 {removed}。");
		return true;
	}

	private List<RewardChoice> GenerateShopChoices(string tag)
	{
		var choices = new List<RewardChoice>();
		var used = new HashSet<string>(StringComparer.Ordinal);
		var attempts = 0;
		while (choices.Count < ShopCardSlots && attempts < 180)
		{
			attempts++;
			var pool = CandidateRewardCards(RollRewardRarity(), tag);
			if (pool.Count == 0)
				pool = CandidateRewardCards("", tag);
			if (pool.Count == 0 && tag != "")
				pool = CandidateRewardCards("", "");
			if (pool.Count == 0)
				break;
			var card = pool[State.Rng.Bucket(RunRngSet.Reward).Range(0, pool.Count - 1)];
			if (!used.Add(card.Name))
				continue;
			choices.Add(new RewardChoice { Kind = RewardKind.ShopCard, Label = $"{card.Name} - {ShopCardPrice(card)} 金币", Card = card, Price = ShopCardPrice(card), Tag = tag });
		}
		choices.Add(new RewardChoice { Kind = RewardKind.ShopRemoveService, Label = $"删卡服务 - {ShopRemovePrice()} 金币", Price = ShopRemovePrice() });
		choices.Add(new RewardChoice { Kind = RewardKind.ShopRefresh, Label = $"刷新商品 - {ShopRefreshPrice()} 金币", Price = ShopRefreshPrice() });
		choices.Add(new RewardChoice { Kind = RewardKind.ShopLeave, Label = "离开商店" });
		return choices;
	}

	private bool BuyShopCard(int index, RewardChoice choice)
	{
		if (choice.Card == null || choice.Sold)
			return false;
		if (State.Gold < choice.Price)
		{
			Log($"金币不足：购买 {choice.Card.Name} 需要 {choice.Price}，当前 {State.Gold}。");
			return false;
		}
		State.Gold -= choice.Price;
		State.RunDeckNames.Add(choice.Card.Name);
		choice.Sold = true;
		choice.Label = $"{choice.Card.Name} - 已售";
		State.RewardChoices[index] = choice;
		State.ShopChoices.Clear();
		State.ShopChoices.AddRange(State.RewardChoices.Select(CloneRewardChoice));
		Log($"商店购买：{choice.Card.Name}，花费 {choice.Price}。");
		EmitSignal(SignalName.StateChanged);
		return true;
	}

	private List<RewardChoice> GenerateShopRemoveChoices()
	{
		var price = ShopRemovePrice();
		return State.RunDeckNames
			.Select((name, index) =>
			{
				var card = Content.TryCard(name);
				return new RewardChoice { Kind = RewardKind.ShopRemoveCard, Label = $"移除 {card?.Name ?? name} - {price} 金币", Card = card, DeckIndex = index, Price = price };
			})
			.ToList();
	}

	private bool BuyShopRemove(RewardChoice choice)
	{
		if (choice.DeckIndex < 0 || choice.DeckIndex >= State.RunDeckNames.Count)
			return false;
		if (State.Gold < choice.Price)
		{
			Log($"金币不足：删卡需要 {choice.Price}，当前 {State.Gold}。");
			return false;
		}
		State.Gold -= choice.Price;
		State.ShopRemoveCount++;
		var removed = State.RunDeckNames[choice.DeckIndex];
		State.RunDeckNames.RemoveAt(choice.DeckIndex);
		Log($"商店删卡：移除 {removed}，花费 {choice.Price}。");
		State.RewardStage = "shop";
		State.RewardChoices.Clear();
		State.RewardChoices.AddRange(RefreshShopServicePrices(State.ShopChoices));
		State.ShopChoices.Clear();
		State.ShopChoices.AddRange(State.RewardChoices.Select(CloneRewardChoice));
		EmitSignal(SignalName.StateChanged);
		return true;
	}

	private bool RefreshShop(RewardChoice choice)
	{
		if (State.Gold < choice.Price)
		{
			Log($"金币不足：刷新需要 {choice.Price}，当前 {State.Gold}。");
			return false;
		}
		State.Gold -= choice.Price;
		State.ShopRefreshCount++;
		State.RewardChoices.Clear();
		State.RewardChoices.AddRange(GenerateShopChoices(State.RewardContextTag));
		State.ShopChoices.Clear();
		State.ShopChoices.AddRange(State.RewardChoices.Select(CloneRewardChoice));
		Log($"商店刷新：花费 {choice.Price}。");
		EmitSignal(SignalName.StateChanged);
		return true;
	}

	private List<RewardChoice> RefreshShopServicePrices(IEnumerable<RewardChoice> choices)
	{
		var result = choices.Select(CloneRewardChoice).ToList();
		foreach (var choice in result)
		{
			if (choice.Kind == RewardKind.ShopRemoveService)
			{
				choice.Price = ShopRemovePrice();
				choice.Label = $"删卡服务 - {choice.Price} 金币";
			}
			if (choice.Kind == RewardKind.ShopRefresh)
			{
				choice.Price = ShopRefreshPrice();
				choice.Label = $"刷新商品 - {choice.Price} 金币";
			}
		}
		return result;
	}

	private List<RewardChoice> GenerateSlimeUpgradeChoices()
	{
		var choices = new List<RewardChoice>
		{
			new() { Kind = RewardKind.SlimeUpgrade, Label = "初始体积 +2", UpgradeKind = "size", SizeAmount = 2.0 }
		};
		var available = StartingSlimeStatusPool.Where(status => !State.StartingSlimeStatuses.ContainsKey(status)).ToList();
		while (choices.Count < 3 && available.Count > 0)
		{
			var index = State.Rng.Bucket(RunRngSet.Reward).Range(0, available.Count - 1);
			var status = available[index];
			available.RemoveAt(index);
			choices.Add(new RewardChoice { Kind = RewardKind.SlimeUpgrade, Label = $"初始状态：{status}", UpgradeKind = "status", Status = status, Amount = 1 });
		}
		choices.Add(new RewardChoice { Kind = RewardKind.Skip, Label = "跳过" });
		return choices;
	}

	private bool ChooseSlimeUpgrade(RewardChoice choice)
	{
		if (choice.UpgradeKind == "size")
		{
			State.StartingSlimeSizeBonus += choice.SizeAmount;
			Log($"初始史莱姆升级：体积 +{choice.SizeAmount:0.##}。");
			return true;
		}
		if (choice.UpgradeKind == "status" && choice.Status != "")
		{
			State.StartingSlimeStatuses[choice.Status] = State.StartingSlimeStatuses.GetValueOrDefault(choice.Status) + Math.Max(1, choice.Amount);
			Log($"初始史莱姆升级：获得 {choice.Status}{State.StartingSlimeStatuses[choice.Status]}。");
			return true;
		}
		return false;
	}

	private bool RevealRandomEvent()
	{
		var candidates = RandomEventKinds.Where(kind => RewardKindCanResolve(kind, "")).ToList();
		if (candidates.Count == 0)
			return false;
		var kind = candidates[State.Rng.Bucket(RunRngSet.Reward).Range(0, candidates.Count - 1)];
		var choice = MakeRewardTypeChoice(kind, []);
		if (choice == null)
			return false;
		State.RewardStage = "random_event_result";
		State.RewardChoices.Clear();
		State.RewardChoices.Add(choice);
		Log($"随机事件揭示：{choice.Label}。");
		EmitSignal(SignalName.StateChanged);
		return true;
	}

	private int ShopCardPrice(CardDefinition card)
	{
		return ShopCardPrices.GetValueOrDefault(card.Rarity, ShopCardPrices["普通"]);
	}

	private int ShopRemovePrice()
	{
		return ShopRemoveBasePrice + State.ShopRemoveCount * ShopRemoveIncrement;
	}

	private int ShopRefreshPrice()
	{
		return ShopRefreshBasePrice + State.ShopRefreshCount * ShopRefreshIncrement;
	}

	private static string TagPrefix(string tag)
	{
		return tag == "" ? "" : $"{tag}";
	}

	private static RewardChoice CloneRewardChoice(RewardChoice choice)
	{
		return new RewardChoice
		{
			Kind = choice.Kind,
			Label = choice.Label,
			Description = choice.Description,
			Tag = choice.Tag,
			Card = choice.Card,
			DeckIndex = choice.DeckIndex,
			NumberIndex = choice.NumberIndex,
			Delta = choice.Delta,
			Gold = choice.Gold,
			Price = choice.Price,
			Sold = choice.Sold,
			UpgradeKind = choice.UpgradeKind,
			Status = choice.Status,
			Amount = choice.Amount,
			SizeAmount = choice.SizeAmount
		};
	}

	private void Lose(string reason)
	{
		State.GameOver = true;
		Log($"失败：{reason}");
	}

	private static string Format(double value)
	{
		return Math.Abs(value % 1.0) < 0.000001 ? ((int)Math.Round(value)).ToString() : value.ToString("0.##");
	}

	private void ExecuteCardActions(CardInstance card, ActionContext context)
	{
		var previousMultiplier = State.ActiveCardGrowthMultiplier;
		State.ActiveCardGrowthMultiplier = GrowthMultiplierForCard(card);
		var casts = 1 + CloneExperimentExtraCasts(card);
		for (var i = 0; i < casts; i++)
		{
			if (i > 0)
				Log($"克隆实验触发：{card.Name} 的效果额外结算 1 次。");
			_executor.ExecuteMany(CardRecipeFactory.Build(card), context);
		}
		State.ActiveCardGrowthMultiplier = previousMultiplier;
		if (card.Definition.HasTag("吞噬"))
			TriggerFirstMeal(context.PrimaryTargetId);
		if (card.Exhausts)
			TriggerExhaustFeedback();
		if (!string.IsNullOrWhiteSpace(State.LastPlayedCardName) && State.LastPlayedCardName == card.Name)
			TriggerComboCatalyst();
		State.LastPlayedCardName = card.Name;
	}

	private double GrowthMultiplierForCard(CardInstance card)
	{
		if (!card.Definition.HasTag("增长"))
			return 1.0;
		var multiplier = 1.0;
		foreach (var holder in State.Slimes.Where(slime => CanTriggerStatus(slime, "激素失调") && slime.UsedStatusThisRound.Add("激素失调")))
		{
			multiplier *= 2.0;
			Log($"激素失调触发：史莱姆 #{holder.Id} 使首张增长牌效果翻倍。");
		}
		return multiplier;
	}

	private int CloneExperimentExtraCasts(CardInstance card)
	{
		if (!card.Definition.HasTag("创造"))
			return 0;
		var extra = 0;
		foreach (var holder in State.Slimes.Where(slime => CanTriggerStatus(slime, "克隆实验") && slime.UsedStatusThisBattle.Add("克隆实验")))
			extra++;
		return extra;
	}

	private void TriggerFirstMeal(int eaterId)
	{
		var eater = State.FindSlime(eaterId);
		if (eater == null)
			return;
		foreach (var holder in State.Slimes.Where(slime => CanTriggerStatus(slime, "首餐") && slime.UsedStatusThisRound.Add("首餐")).ToArray())
		{
			_executor.Execute(new GrowSlimeAction { ActionName = "首餐增长", Target = TargetRef.Explicit, ExplicitTargetId = eater.Id, Amount = 2.0 }, CreateContext().WithTargets(eater.Id));
			Log($"首餐触发：史莱姆 #{holder.Id} 使吞噬者增长2。");
		}
	}

	private void TriggerExhaustFeedback()
	{
		foreach (var holder in State.Slimes.Where(slime => CanTriggerStatus(slime, "回馈")).ToArray())
		{
			var target = RandomSlime();
			if (target != null)
				_executor.Execute(new GrowSlimeAction { ActionName = "回馈增长", Target = TargetRef.Explicit, ExplicitTargetId = target.Id, Amount = 1.0 }, CreateContext().WithTargets(target.Id));
		}
	}

	private void TriggerComboCatalyst()
	{
		foreach (var holder in State.Slimes.Where(slime => CanTriggerStatus(slime, "连击触媒") && slime.UsedStatusThisRound.Add("连击触媒")).ToArray())
			_executor.Execute(new CreateSlimeAction { ActionName = "连击触媒创造", Count = 1, Size = 1.0, Statuses = new Dictionary<string, int> { ["牺牲"] = 1 } }, CreateContext().WithTargets(holder.Id));
	}

	private void TriggerDiscardStatuses(int count)
	{
		for (var i = 0; i < count; i++)
		{
			foreach (var holder in State.Slimes.Where(slime => CanTriggerStatus(slime, "弃牌爆破")).ToArray())
			{
				var target = RandomSlime();
				if (target != null)
					_executor.Execute(new GrowSlimeAction { ActionName = "弃牌爆破", Target = TargetRef.Explicit, ExplicitTargetId = target.Id, Amount = 2.0 }, CreateContext().WithTargets(target.Id));
			}
		}
	}

	private void TriggerDrawStatuses(int count)
	{
		for (var i = 0; i < count; i++)
		{
			foreach (var holder in State.Slimes.Where(slime => CanTriggerStatus(slime, "分泌物") && slime.UsedStatusThisRound.Add("分泌物")).ToArray())
			{
				var target = RandomSlime();
				if (target != null)
				{
					_executor.Execute(new AddStatusAction
					{
						ActionName = "分泌物牺牲",
						Target = TargetRef.Explicit,
						ExplicitTargetId = target.Id,
						Status = "牺牲",
						Amount = 1
					}, CreateContext().WithTargets(target.Id));
					Log($"分泌物触发：史莱姆 #{holder.Id} 使随机个体获得牺牲1。");
				}
			}
		}
	}

	private void TriggerUnstableProliferation(SlimeState created)
	{
		if (_creatingUnstableBonus || State.CurrentRound <= 0 || created.Size <= 0.0)
			return;
		var bonusSize = created.Size * 0.5;
		var createdStatuses = created.CopyStatuses();
		foreach (var holder in State.Slimes.Where(slime => slime.Id != created.Id && CanTriggerStatus(slime, "不稳定增殖") && slime.UsedStatusThisRound.Add("不稳定增殖")).ToArray())
		{
			_creatingUnstableBonus = true;
			var extra = CreateSlimeDirect(bonusSize, createdStatuses);
			_creatingUnstableBonus = false;
			if (extra != null)
				Log($"不稳定增殖触发：史莱姆 #{holder.Id} 额外创造 size{Format(bonusSize)} 同状态个体。");
		}
	}

	private SlimeState? RandomSlime()
	{
		if (State.Slimes.Count == 0)
			return null;
		var index = State.Rng.Bucket(RunRngSet.Effect).Range(0, State.Slimes.Count - 1);
		return State.Slimes[index];
	}

	private void TickStatusCooldowns()
	{
		foreach (var slime in State.Slimes)
		{
			foreach (var status in slime.StatusCooldowns.Keys.ToArray())
			{
				var remaining = slime.StatusCooldowns[status] - 1;
				if (remaining > 0)
					slime.StatusCooldowns[status] = remaining;
				else
					slime.StatusCooldowns.Remove(status);
			}
		}
	}

	private static bool IsHarmfulStatus(string status)
	{
		return status is "寄生" or "饥饿" or "传染" or "腐蚀" or "过敏";
	}
}
