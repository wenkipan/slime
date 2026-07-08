using Godot;
using System;
using System.Collections.Generic;
using System.Linq;
using SlimeBottle.Runtime;

public partial class OverlaysPanel : Control, IUiPanel
{
	private static readonly Vector2 OverlayCardSize = UiTokens.Size.OverlayCard;
	private static readonly Vector2 OverlayCardSlotSize = UiTokens.Size.OverlayCardSlot;

	[Export] public PackedScene RewardChoiceButtonScene { get; set; } = null!;
	[Export] public PackedScene CardScene { get; set; } = null!;

	private Main _main = null!;
	private Control _rewardOverlay = null!;
	private Label _rewardOverlayTitle = null!;
	private Label _rewardOverlaySubtitle = null!;
	private HFlowContainer _rewardOverlayChoices = null!;
	private Button _rewardBackButton = null!;
	private Button _rewardSkipButton = null!;
	private CanvasLayer _deckOverlay = null!;
	private Control _deckOverlayRoot = null!;
	private ColorRect _deckOverlayShade = null!;
	private Control _deckOverlaySurface = null!;
	private Label _deckOverlayTitle = null!;
	private Label _deckOverlaySubtitle = null!;
	private HFlowContainer _deckOverlayCards = null!;
	private Button _deckCloseButton = null!;
	private Tween? _deckOpenTween;

	public Control RewardOverlay => _rewardOverlay;
	public CanvasLayer DeckOverlay => _deckOverlay;
	public Button DeckOverlayCloseButton => _deckCloseButton;

	public void InitializePanel(Main main)
	{
		_main = main;
		if (RewardChoiceButtonScene == null)
			throw new InvalidOperationException("OverlaysPanel 需要在 tscn 中配置 RewardChoiceButtonScene。");
		if (CardScene == null)
			throw new InvalidOperationException("OverlaysPanel 需要在 tscn 中配置 CardScene。");
		_rewardOverlay = GetNode<Control>("%RewardOverlay");
		_rewardOverlayTitle = GetNode<Label>("%RewardOverlayTitle");
		_rewardOverlaySubtitle = GetNode<Label>("%RewardOverlaySubtitle");
		_rewardOverlayChoices = GetNode<HFlowContainer>("%RewardOverlayChoices");
		_rewardBackButton = GetNode<Button>("%RewardBackButton");
		_rewardSkipButton = GetNode<Button>("%RewardSkipButton");
		_deckOverlay = GetNode<CanvasLayer>("%DeckOverlay");
		_deckOverlayRoot = GetNode<Control>("%DeckOverlayRoot");
		_deckOverlayShade = GetNode<ColorRect>("%DeckOverlayShade");
		_deckOverlaySurface = GetNode<Control>("%DeckOverlaySurface");
		_deckOverlayTitle = GetNode<Label>("%DeckOverlayTitle");
		_deckOverlaySubtitle = GetNode<Label>("%DeckOverlaySubtitle");
		_deckOverlayCards = GetNode<HFlowContainer>("%DeckOverlayCards");
		_deckCloseButton = GetNode<Button>("%DeckOverlayCloseButton");

		_rewardBackButton.Pressed += () =>
		{
			_main.Engine?.BackReward();
			_main.RefreshUi();
		};
		_rewardSkipButton.Pressed += () =>
		{
			_main.Engine?.SkipReward();
			_main.RefreshUi();
		};
		_deckCloseButton.Pressed += () => _main.CloseDeckOverlay();
		_deckOverlayRoot.GuiInput += OnDeckOverlayRootGuiInput;
		_deckOverlayShade.GuiInput += OnDeckOverlayShadeGuiInput;
	}

	public override void _UnhandledInput(InputEvent @event)
	{
		if (!_deckOverlay.Visible)
			return;
		if (!@event.IsActionPressed("ui_cancel"))
			return;

		_main.CloseDeckOverlay();
		GetViewport().SetInputAsHandled();
	}

	public void Refresh(GameState state)
	{
		RefreshRewardOverlay(state);
		RefreshDeckOverlay(state);
	}

	private void RefreshRewardOverlay(GameState state)
	{
		_rewardOverlay.Visible = state.AwaitingReward;
		if (!state.AwaitingReward)
			return;

		Main.Clear(_rewardOverlayChoices);
		_rewardOverlayTitle.Text = RewardTitle(state);
		_rewardOverlaySubtitle.Text = RewardSubtitle(state);
		_rewardBackButton.Visible = state.RewardStage is not ("type" or "random_event_result");
		_rewardBackButton.Text = RewardBackLabel(state.RewardStage);
		_rewardBackButton.TooltipText = RewardBackTooltip(state.RewardStage);
		_rewardBackButton.Disabled = state.GameOver;
		_rewardSkipButton.Visible = state.RewardStage is "gain" or "upgrade";
		_rewardSkipButton.Text = state.RewardStage == "upgrade" ? "跳过升级包" : "跳过卡牌包";
		_rewardSkipButton.Disabled = state.GameOver;

		for (var i = 0; i < state.RewardChoices.Count; i++)
		{
			var choice = state.RewardChoices[i];
			var index = i;
			var button = RewardChoiceButtonScene.Instantiate<Button>();
			button.Text = RewardButtonText(choice);
			button.TooltipText = RewardTooltip(choice);
			button.Disabled = state.GameOver || !RewardChoiceIsActionable(state, choice);
			button.Pressed += () =>
			{
				_main.Engine?.ChooseReward(index);
				_main.RefreshUi();
			};
			_rewardOverlayChoices.AddChild(button);
		}
	}

	public void RefreshDeckOverlay(GameState state)
	{
		if (!_deckOverlay.Visible)
			return;

		Main.Clear(_deckOverlayCards);
		var cards = CardsForOverlay(state).ToList();
		_deckOverlayTitle.Text = DeckOverlayTitle();
		_deckOverlaySubtitle.Text = $"共 {cards.Count} 张；仅用于查看，不会改变顺序。";
		for (var i = 0; i < cards.Count; i++)
			AddReadonlyCard(cards[i], i);
	}

	public void OpenDeckOverlay(GameState state)
	{
		_deckOverlay.Visible = true;
		RefreshDeckOverlay(state);
		CallDeferred(nameof(PlayDeckOpenAnimation));
	}

	public void CloseDeckOverlay()
	{
		_deckOpenTween?.Kill();
		_deckOpenTween = null;
		_deckOverlay.Visible = false;
		_main.HideKeywordTooltip();
	}

	private IEnumerable<CardInstance> CardsForOverlay(GameState state)
	{
		var engine = _main.Engine;
		if (engine == null)
			yield break;

		switch (_main.DeckOverlayMode)
		{
			case "draw":
				foreach (var card in state.DrawPile.Cards)
					yield return card;
				yield break;
			case "discard":
				foreach (var card in state.DiscardPile.Cards)
					yield return card;
				yield break;
			case "exhaust":
				foreach (var card in state.ExhaustPile.Cards)
					yield return card;
				yield break;
		}

		for (var i = 0; i < state.RunDeckNames.Count; i++)
		{
			var definition = engine.Content.TryCard(state.RunDeckNames[i]);
			if (definition != null)
				yield return new CardInstance(-100_000 - i, definition);
		}
	}

	private void AddReadonlyCard(CardInstance card, int index)
	{
		var slot = new Control
		{
			CustomMinimumSize = OverlayCardSlotSize,
			MouseFilter = MouseFilterEnum.Pass
		};
		_deckOverlayCards.AddChild(slot);

		var cardNode = CardScene.Instantiate<CardUI>();
		cardNode.CustomMinimumSize = OverlayCardSize;
		cardNode.Size = OverlayCardSize;
		cardNode.HandIndex = index;
		slot.AddChild(cardNode);

		var cardPosition = (OverlayCardSlotSize - OverlayCardSize) * 0.5f;
		cardNode.SetLayoutTarget(cardPosition, 0.0f, Vector2.One);
		cardNode.Setup(card, false, false, KeywordGlossary.AppendCardTooltip(ReadonlyCardTooltip(card), card.Definition), true);
		cardNode.CardHovered += OnReadonlyCardTooltipHovered;
	}

	private void OnReadonlyCardTooltipHovered(CardUI card, bool isHovered)
	{
		if (isHovered)
			_main.ShowKeywordTooltip(card, card.HoverTooltipText, true);
		else
			_main.HideKeywordTooltip(card);
	}

	private void OnDeckOverlayShadeGuiInput(InputEvent @event)
	{
		if (@event is not InputEventMouseButton mouse)
			return;
		if (!mouse.Pressed || (mouse.ButtonIndex != MouseButton.Left && mouse.ButtonIndex != MouseButton.Right))
			return;

		_main.CloseDeckOverlay();
		_deckOverlayShade.AcceptEvent();
	}

	private void OnDeckOverlayRootGuiInput(InputEvent @event)
	{
		if (@event is not InputEventMouseButton mouse)
			return;
		if (!mouse.Pressed || (mouse.ButtonIndex != MouseButton.Left && mouse.ButtonIndex != MouseButton.Right))
			return;

		_main.CloseDeckOverlay();
		_deckOverlayRoot.AcceptEvent();
	}

	private void PlayDeckOpenAnimation()
	{
		if (!_deckOverlay.Visible)
			return;

		_deckOpenTween?.Kill();
		_deckOverlayRoot.Modulate = new Color(1.0f, 1.0f, 1.0f, 0.0f);
		_deckOverlaySurface.PivotOffset = _deckOverlaySurface.Size * 0.5f;
		_deckOverlaySurface.Scale = new Vector2(0.97f, 0.97f);

		_deckOpenTween = CreateTween();
		_deckOpenTween.SetParallel();
		_deckOpenTween.TweenProperty(_deckOverlayRoot, "modulate", Colors.White, UiTokens.Motion.Normal)
			.SetTrans(Tween.TransitionType.Sine)
			.SetEase(Tween.EaseType.Out);
		_deckOpenTween.TweenProperty(_deckOverlaySurface, "scale", Vector2.One, UiTokens.Motion.Panel)
			.SetTrans(Tween.TransitionType.Cubic)
			.SetEase(Tween.EaseType.Out);
	}

	private static string ReadonlyCardTooltip(CardInstance card)
	{
		var pieces = new List<string>
		{
			card.Name,
			card.Definition.Description,
			$"目标：{Main.CardTargetLabel(card.Definition.TargetMode)}"
		};
		var tags = Main.TagsText(card.Definition);
		if (!string.IsNullOrWhiteSpace(tags))
			pieces.Add($"tag：{tags}");
		return string.Join("\n", pieces);
	}

	private static string RewardTitle(GameState state)
	{
		return state.RewardStage switch
		{
			"random_event_result" => "随机事件 · 结果已揭示",
			"gain" => "选择 1 张加入卡组",
			"upgrade" => "选择 1 张升级",
			"remove" => "选择 1 张移除",
			"shop" => "商店",
			"shop_remove" => "商店 · 移除卡牌",
			"slime_upgrade" => "初始史莱姆强化",
			_ => $"第 {state.CurrentBattleIndex + 1} 关突破 · 非战斗事件"
		};
	}

	private static string RewardSubtitle(GameState state)
	{
		return state.RewardStage switch
		{
			"shop" => $"当前金币 {state.Gold}；购买卡牌、删牌服务或刷新商品。",
			"shop_remove" => $"当前金币 {state.Gold}；选择要移除的卡牌。",
			"gain" or "upgrade" or "remove" => $"当前金币 {state.Gold}，卡组 {state.RunDeckNames.Count} 张。",
			"random_event_result" => "点击结果卡以触发本次随机事件。",
			_ => $"还剩 {state.RewardEventsRemaining} 次非战斗事件；当前金币 {state.Gold}，卡组 {state.RunDeckNames.Count} 张。"
		};
	}

	private static string RewardButtonText(RewardChoice choice)
	{
		var lines = new List<string> { choice.Label };
		if (choice.Price > 0)
			lines[0] += choice.Sold ? "（已售）" : $"（{choice.Price} 金）";
		if (!string.IsNullOrWhiteSpace(choice.Description))
			lines.Add(choice.Description);
		if (choice.Card != null && string.IsNullOrWhiteSpace(choice.Description))
			lines.Add(choice.Card.Description);
		return string.Join("\n", lines);
	}

	private static string RewardTooltip(RewardChoice choice)
	{
		var lines = new List<string> { choice.Label };
		if (!string.IsNullOrWhiteSpace(choice.Description))
			lines.Add(choice.Description);
		if (choice.Card != null)
		{
			lines.Add("");
			lines.Add(choice.Card.Description);
			var tags = Main.TagsText(choice.Card);
			if (!string.IsNullOrWhiteSpace(tags))
				lines.Add($"tag：{tags}");
		}
		var text = string.Join("\n", lines);
		return choice.Card == null ? text : KeywordGlossary.AppendCardTooltip(text, choice.Card);
	}

	private static bool RewardChoiceIsActionable(GameState state, RewardChoice choice)
	{
		return choice.Kind switch
		{
			RewardKind.ShopCard or RewardKind.ShopRemoveCard or RewardKind.ShopRefresh => state.Gold >= choice.Price && !choice.Sold,
			RewardKind.ShopRemoveService => state.Gold >= choice.Price,
			_ => true
		};
	}

	private static string RewardBackLabel(string rewardStage)
	{
		return rewardStage switch
		{
			"shop" => "离开商店",
			"shop_remove" => "返回商店",
			_ => "返回事件选择"
		};
	}

	private static string RewardBackTooltip(string rewardStage)
	{
		return rewardStage switch
		{
			"shop" => "结束商店奖励并进入下一关",
			"shop_remove" => "返回商店商品列表",
			_ => "返回本次非战斗事件三选一"
		};
	}

	private string DeckOverlayTitle()
	{
		return _main.DeckOverlayMode switch
		{
			"draw" => "抽牌堆",
			"discard" => "弃牌堆",
			"exhaust" => "消耗堆",
			_ => "当前卡组"
		};
	}
}
