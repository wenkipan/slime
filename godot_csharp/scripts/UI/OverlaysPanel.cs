using Godot;
using System;
using System.Collections.Generic;
using System.Linq;
using SlimeBottle.Flow;
using SlimeBottle.Runtime;

public partial class OverlaysPanel : Control, IUiPanel
{
	private const string EventIconBasePath = "res://assets/events/";

	private static readonly Vector2 EventChoiceSlotSize = new(232.0f, 248.0f);
	private static readonly Vector2 EventIconButtonSize = new(184.0f, 184.0f);
	private static readonly Vector2 ServiceChoiceSlotSize = new(200.0f, 240.0f);
	private static readonly Vector2 ServiceIconButtonSize = new(144.0f, 144.0f);
	private static readonly Vector2 RewardCardStackSlotSize = new(320.0f, 500.0f);
	private static readonly Vector2 SlimeUpgradeBoardSize = new(272.0f, 176.0f);
	private static readonly Vector2 OverlayCardSize = UiTokens.Size.OverlayCard;
	private static readonly Vector2 OverlayCardSlotSize = UiTokens.Size.OverlayCardSlot;
	private static readonly Vector2 UpgradeCandidateCardSize = UiTokens.Size.OverlayCard;
	private static readonly Vector2 UpgradeCandidateSlotSize = UiTokens.Size.OverlayCardSlot;
	private static readonly Vector2 UpgradeSelectedCardSize = new(356.0f, 492.0f);
	private static readonly Vector2 UpgradeSelectedSlotSize = new(420.0f, 548.0f);
	private static readonly Vector2 UpgradeDimmedCardSize = new(232.0f, 322.0f);
	private static readonly Vector2 UpgradeDimmedSlotSize = new(260.0f, 368.0f);

	[Export] public PackedScene RewardChoiceButtonScene { get; set; } = null!;
	[Export] public PackedScene CardScene { get; set; } = null!;

	private Main _main = null!;
	private CanvasLayer _rewardOverlayLayer = null!;
	private Control _rewardOverlay = null!;
	private ColorRect _rewardOverlayShade = null!;
	private Control _rewardOverlaySurface = null!;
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
	private HBoxContainer _upgradeDeltaPopup = null!;
	private Button _upgradePlusButton = null!;
	private Button _upgradeMinusButton = null!;
	private readonly Dictionary<RewardKind, Texture2D> _eventIcons = new();
	private Tween? _rewardOpenTween;
	private Tween? _deckOpenTween;
	private int _selectedUpgradeDeckIndex = -1;
	private int _hoveredUpgradeNumberIndex = -1;
	private string _rewardBackTooltipText = "";
	private string _rewardSkipTooltipText = "";

	public CanvasLayer RewardOverlay => _rewardOverlayLayer;
	public CanvasLayer DeckOverlay => _deckOverlay;
	public Button DeckOverlayCloseButton => _deckCloseButton;

	public void InitializePanel(Main main)
	{
		_main = main;
		if (RewardChoiceButtonScene == null)
			throw new InvalidOperationException("OverlaysPanel 需要在 tscn 中配置 RewardChoiceButtonScene。");
		if (CardScene == null)
			throw new InvalidOperationException("OverlaysPanel 需要在 tscn 中配置 CardScene。");
		_rewardOverlayLayer = GetNode<CanvasLayer>("%RewardOverlayLayer");
		_rewardOverlay = GetNode<Control>("%RewardOverlay");
		_rewardOverlayShade = GetNode<ColorRect>("%RewardOverlayShade");
		_rewardOverlaySurface = GetNode<Control>("%RewardOverlaySurface");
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
		LoadEventIcons();
		BuildUpgradeDeltaPopup();

		_rewardBackButton.Pressed += () =>
		{
			ResetUpgradeSelection();
			_main.Engine?.BackReward();
			_main.RefreshUi();
		};
		_rewardSkipButton.Pressed += () =>
		{
			ResetUpgradeSelection();
			_main.Engine?.SkipReward();
			_main.RefreshUi();
		};
		_deckCloseButton.Pressed += () => _main.CloseDeckOverlay();
		_main.BindKeywordTooltip(_rewardBackButton, () => _rewardBackTooltipText, false);
		_main.BindKeywordTooltip(_rewardSkipButton, () => _rewardSkipTooltipText, false);
		_main.BindKeywordTooltip(_deckCloseButton, "关闭牌列表\n返回战斗界面。", false);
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
		var wasVisible = _rewardOverlayLayer.Visible;
		_rewardOverlayLayer.Visible = state.AwaitingReward;
		if (!state.AwaitingReward)
		{
			_rewardOpenTween?.Kill();
			_rewardOpenTween = null;
			_main.HideKeywordTooltip();
			return;
		}

		if (!wasVisible)
			CallDeferred(nameof(PlayRewardOpenAnimation));

		Main.Clear(_rewardOverlayChoices);
		_rewardOverlayTitle.Text = RewardTitle(state);
		_rewardOverlaySubtitle.Text = RewardSubtitle(state);
		_rewardBackButton.Visible = state.RewardStage is not ("type" or "random_event_result");
		_rewardBackButton.Text = RewardBackLabel(state.RewardStage);
		_rewardBackTooltipText = RewardBackTooltip(state.RewardStage);
		_rewardBackButton.Disabled = state.GameOver;
		_rewardSkipButton.Visible = state.RewardStage is "gain" or "upgrade";
		_rewardSkipButton.Text = state.RewardStage == "upgrade" ? "跳过升级包" : "跳过卡牌包";
		_rewardSkipTooltipText = RewardSkipTooltip(state.RewardStage);
		_rewardSkipButton.Disabled = state.GameOver;

		if (state.RewardStage == "upgrade")
		{
			RefreshUpgradeChoices(state);
			return;
		}

		ResetUpgradeSelection();
		for (var i = 0; i < state.RewardChoices.Count; i++)
		{
			var choice = state.RewardChoices[i];
			AddRewardChoiceVisual(state, choice, i);
		}
	}

	private void AddRewardChoiceVisual(GameState state, RewardChoice choice, int index)
	{
		var disabled = state.GameOver || !RewardChoiceIsActionable(state, choice);
		switch (choice.Kind)
		{
			case RewardKind.GainCard:
			case RewardKind.RemoveCard:
			case RewardKind.ShopCard:
			case RewardKind.ShopRemoveCard:
				if (choice.Card != null)
				{
					AddCardRewardChoice(choice, index, disabled);
					return;
				}
				break;
			case RewardKind.ShopRemoveService:
			case RewardKind.ShopRefresh:
			case RewardKind.ShopLeave:
				AddServiceChoice(choice, index, disabled);
				return;
			case RewardKind.SlimeUpgrade:
				AddSlimeUpgradeChoice(choice, index, disabled);
				return;
		}

		AddEventChoice(choice, index, disabled);
	}

	private void AddEventChoice(RewardChoice choice, int index, bool disabled)
	{
		var icon = EventIconFor(choice.Kind);
		if (icon == null)
		{
			AddFallbackTextChoice(choice, index, disabled);
			return;
		}

		var slot = new VBoxContainer
		{
			CustomMinimumSize = EventChoiceSlotSize,
			MouseFilter = MouseFilterEnum.Pass,
			Alignment = BoxContainer.AlignmentMode.Center
		};
		slot.AddThemeConstantOverride("separation", UiTokens.Space.Xs);
		_rewardOverlayChoices.AddChild(slot);

		var button = BuildTextureChoiceButton(icon, EventIconButtonSize, disabled);
		_main.BindKeywordTooltip(button, RewardTooltip(choice), true);
		button.Pressed += () => ChooseRewardIndex(index);
		slot.AddChild(button);
		slot.AddChild(BuildChoiceLabel(EventCaption(choice), EventChoiceSlotSize.X, UiTokens.FontSize.BodyLarge));
	}

	private void AddServiceChoice(RewardChoice choice, int index, bool disabled)
	{
		var icon = EventIconFor(choice.Kind);
		if (icon == null)
		{
			AddFallbackTextChoice(choice, index, disabled);
			return;
		}

		var slot = new VBoxContainer
		{
			CustomMinimumSize = ServiceChoiceSlotSize,
			MouseFilter = MouseFilterEnum.Pass,
			Alignment = BoxContainer.AlignmentMode.Center
		};
		slot.AddThemeConstantOverride("separation", UiTokens.Space.Xs);
		_rewardOverlayChoices.AddChild(slot);

		var button = BuildTextureChoiceButton(icon, ServiceIconButtonSize, disabled);
		_main.BindKeywordTooltip(button, RewardTooltip(choice), true);
		button.Pressed += () => ChooseRewardIndex(index);
		slot.AddChild(button);
		slot.AddChild(BuildChoiceLabel(ServiceCaption(choice), ServiceChoiceSlotSize.X, UiTokens.FontSize.Body));
	}

	private void AddCardRewardChoice(RewardChoice choice, int index, bool disabled)
	{
		if (choice.Card == null)
			return;

		var slot = new VBoxContainer
		{
			CustomMinimumSize = RewardCardStackSlotSize,
			MouseFilter = MouseFilterEnum.Pass,
			Alignment = BoxContainer.AlignmentMode.Center
		};
		slot.AddThemeConstantOverride("separation", UiTokens.Space.Xs);
		_rewardOverlayChoices.AddChild(slot);

		var cardSlot = new Control
		{
			CustomMinimumSize = OverlayCardSlotSize,
			MouseFilter = MouseFilterEnum.Pass
		};
		slot.AddChild(cardSlot);

		var cardNode = CardScene.Instantiate<CardUI>();
		cardNode.CustomMinimumSize = OverlayCardSize;
		cardNode.Size = OverlayCardSize;
		cardNode.HandIndex = index;
		cardSlot.AddChild(cardNode);

		var cardPosition = (OverlayCardSlotSize - OverlayCardSize) * 0.5f;
		cardNode.SetLayoutTarget(cardPosition, 0.0f, Vector2.One);
		cardNode.Setup(new CardInstance(-300_000 - index, choice.Card), false, disabled, RewardTooltip(choice));
		cardNode.CardHovered += OnReadonlyCardTooltipHovered;
		cardNode.CardPressed += _ => ChooseRewardIndex(index);

		slot.AddChild(BuildChoiceLabel(CardChoiceCaption(choice), RewardCardStackSlotSize.X, UiTokens.FontSize.Body));
	}

	private void AddSlimeUpgradeChoice(RewardChoice choice, int index, bool disabled)
	{
		var button = new Button
		{
			Text = "",
			CustomMinimumSize = SlimeUpgradeBoardSize,
			FocusMode = FocusModeEnum.None,
			MouseDefaultCursorShape = disabled ? CursorShape.Arrow : CursorShape.PointingHand,
			Disabled = disabled,
			ClipContents = true
		};
		ApplyStickerButtonStyle(button);
		button.Pressed += () => ChooseRewardIndex(index);
		_rewardOverlayChoices.AddChild(button);

		var margin = new MarginContainer
		{
			MouseFilter = MouseFilterEnum.Ignore
		};
		FillParent(margin);
		margin.AddThemeConstantOverride("margin_left", UiTokens.Space.Sm);
		margin.AddThemeConstantOverride("margin_top", UiTokens.Space.Sm - UiTokens.Space.Xxs);
		margin.AddThemeConstantOverride("margin_right", UiTokens.Space.Sm);
		margin.AddThemeConstantOverride("margin_bottom", UiTokens.Space.Sm);
		button.AddChild(margin);

		var box = new VBoxContainer
		{
			MouseFilter = MouseFilterEnum.Ignore
		};
		box.AddThemeConstantOverride("separation", UiTokens.Space.Xs);
		margin.AddChild(box);

		var title = BuildStickerLabel(SlimeUpgradeTitle(choice), UiTokens.FontSize.TitleSmall, true);
		box.AddChild(title);

		var underline = new ColorRect
		{
			CustomMinimumSize = new Vector2(0.0f, 3.0f),
			MouseFilter = MouseFilterEnum.Ignore,
			Color = UiTokens.ColorToken.Ink
		};
		box.AddChild(underline);

		box.AddChild(BuildStickerLabel(SlimeUpgradeBody(choice), UiTokens.FontSize.Body, false));

		var tooltip = SlimeUpgradeTooltip(choice);
		_main.BindKeywordTooltip(button, tooltip, true);
	}

	private void AddFallbackTextChoice(RewardChoice choice, int index, bool disabled)
	{
		var button = RewardChoiceButtonScene.Instantiate<Button>();
		button.Text = RewardButtonText(choice);
		_main.BindKeywordTooltip(button, RewardTooltip(choice), true);
		button.Disabled = disabled;
		button.Pressed += () => ChooseRewardIndex(index);
		_rewardOverlayChoices.AddChild(button);
	}

	private void ChooseRewardIndex(int index)
	{
		ResetUpgradeSelection();
		_main.Engine?.ChooseReward(index);
		_main.RefreshUi();
	}

	private TextureButton BuildTextureChoiceButton(Texture2D icon, Vector2 size, bool disabled)
	{
		var button = new TextureButton
		{
			CustomMinimumSize = size,
			TextureNormal = icon,
			TexturePressed = icon,
			TextureHover = icon,
			TextureDisabled = icon,
			IgnoreTextureSize = true,
			StretchMode = TextureButton.StretchModeEnum.KeepAspectCentered,
			FocusMode = FocusModeEnum.None,
			MouseDefaultCursorShape = disabled ? CursorShape.Arrow : CursorShape.PointingHand,
			Disabled = disabled
		};
		button.MouseEntered += () =>
		{
			if (!button.Disabled)
				button.Modulate = new Color(1.0f, 0.98f, 0.82f, 1.0f);
		};
		button.MouseExited += () => button.Modulate = button.Disabled ? DisabledModulate() : Colors.White;
		button.Modulate = disabled ? DisabledModulate() : Colors.White;
		return button;
	}

	private static Label BuildChoiceLabel(string text, float width, int fontSize)
	{
		var label = new Label
		{
			Text = text,
			CustomMinimumSize = new Vector2(width, 0.0f),
			HorizontalAlignment = HorizontalAlignment.Center,
			AutowrapMode = TextServer.AutowrapMode.WordSmart,
			ThemeTypeVariation = UiTokens.ThemeType.OverlaySubtitleLabel,
			MouseFilter = MouseFilterEnum.Ignore
		};
		label.AddThemeFontSizeOverride("font_size", fontSize);
		return label;
	}

	private static Label BuildStickerLabel(string text, int fontSize, bool title)
	{
		var label = new Label
		{
			Text = text,
			HorizontalAlignment = HorizontalAlignment.Left,
			AutowrapMode = TextServer.AutowrapMode.WordSmart,
			MouseFilter = MouseFilterEnum.Ignore
		};
		label.AddThemeColorOverride("font_color", title ? UiTokens.ColorToken.Ink : new Color(0.086f, 0.067f, 0.047f, 1.0f));
		label.AddThemeFontSizeOverride("font_size", fontSize);
		return label;
	}

	private static void FillParent(Control control)
	{
		control.AnchorLeft = 0.0f;
		control.AnchorTop = 0.0f;
		control.AnchorRight = 1.0f;
		control.AnchorBottom = 1.0f;
		control.GrowHorizontal = GrowDirection.Both;
		control.GrowVertical = GrowDirection.Both;
		control.OffsetLeft = 0.0f;
		control.OffsetTop = 0.0f;
		control.OffsetRight = 0.0f;
		control.OffsetBottom = 0.0f;
	}

	private void RefreshUpgradeChoices(GameState state)
	{
		HideUpgradeDeltaPopup();
		var choices = state.RewardChoices
			.Where(choice => choice.Kind == RewardKind.UpgradeCard && choice.Card != null)
			.ToList();
		if (_selectedUpgradeDeckIndex >= 0 && choices.All(choice => choice.DeckIndex != _selectedUpgradeDeckIndex))
			ResetUpgradeSelection();

		for (var i = 0; i < choices.Count; i++)
			AddUpgradeCardChoice(choices[i], i, state.GameOver);
	}

	private void AddUpgradeCardChoice(RewardChoice choice, int index, bool disabled)
	{
		if (choice.Card == null)
			return;

		var hasSelection = _selectedUpgradeDeckIndex >= 0;
		var selected = choice.DeckIndex == _selectedUpgradeDeckIndex;
		var slotSize = selected
			? UpgradeSelectedSlotSize
			: hasSelection ? UpgradeDimmedSlotSize : UpgradeCandidateSlotSize;
		var cardSize = selected
			? UpgradeSelectedCardSize
			: hasSelection ? UpgradeDimmedCardSize : UpgradeCandidateCardSize;

		var slot = new Control
		{
			CustomMinimumSize = slotSize,
			MouseFilter = MouseFilterEnum.Pass
		};
		_rewardOverlayChoices.AddChild(slot);

		var cardNode = CardScene.Instantiate<CardUI>();
		cardNode.CustomMinimumSize = cardSize;
		cardNode.Size = cardSize;
		cardNode.HandIndex = index;
		slot.AddChild(cardNode);

		var cardPosition = (slotSize - cardSize) * 0.5f;
		cardNode.SetLayoutTarget(cardPosition, 0.0f, Vector2.One);
		var card = new CardInstance(-200_000 - choice.DeckIndex, choice.Card);
		var upgradeableNumbers = selected
			? GameEngine.SupportedUpgradeNumberIndices(choice.Card)
			: Array.Empty<int>();
		cardNode.Setup(card, false, disabled, "", false, upgradeableNumbers);
		cardNode.CardPressed += _ =>
		{
			if (disabled)
				return;
			_selectedUpgradeDeckIndex = choice.DeckIndex;
			_hoveredUpgradeNumberIndex = -1;
			var currentState = _main.Engine?.State;
			if (currentState != null)
				RefreshRewardOverlay(currentState);
		};
		if (selected)
			cardNode.UpgradeNumberHovered += OnUpgradeNumberHovered;
	}

	private void BuildUpgradeDeltaPopup()
	{
		_upgradeDeltaPopup = new HBoxContainer
		{
			Name = "UpgradeDeltaPopup",
			Visible = false,
			ZIndex = 100,
			MouseFilter = MouseFilterEnum.Stop
		};
		_upgradeDeltaPopup.AddThemeConstantOverride("separation", UiTokens.Space.Xs);

		_upgradePlusButton = BuildUpgradeDeltaButton("+1");
		_upgradeMinusButton = BuildUpgradeDeltaButton("-1");
		_upgradePlusButton.Pressed += () => ApplyUpgradeDelta(1);
		_upgradeMinusButton.Pressed += () => ApplyUpgradeDelta(-1);
		_upgradeDeltaPopup.AddChild(_upgradePlusButton);
		_upgradeDeltaPopup.AddChild(_upgradeMinusButton);
		_rewardOverlay.AddChild(_upgradeDeltaPopup);
	}

	private static Button BuildUpgradeDeltaButton(string text)
	{
		return new Button
		{
			Text = text,
			CustomMinimumSize = new Vector2(52.0f, 40.0f),
			FocusMode = FocusModeEnum.None,
			ThemeTypeVariation = UiTokens.ThemeType.OverlayButton,
			MouseDefaultCursorShape = CursorShape.PointingHand
		};
	}

	private void OnUpgradeNumberHovered(CardUI card, int numberIndex, Control anchor)
	{
		_hoveredUpgradeNumberIndex = numberIndex;
		ShowUpgradeDeltaPopup(anchor);
	}

	private void ShowUpgradeDeltaPopup(Control anchor)
	{
		var engine = _main.Engine;
		if (engine == null || _selectedUpgradeDeckIndex < 0 || _hoveredUpgradeNumberIndex < 0)
			return;
		if (_selectedUpgradeDeckIndex >= engine.State.RunDeckNames.Count)
			return;

		var definition = engine.Content.TryCard(engine.State.RunDeckNames[_selectedUpgradeDeckIndex]);
		if (definition == null)
			return;

		var current = definition.NumberAt(_hoveredUpgradeNumberIndex, 0.0);
		_upgradePlusButton.Disabled = engine.State.GameOver;
		_upgradeMinusButton.Disabled = engine.State.GameOver || current <= 0.0;
		_upgradeDeltaPopup.Visible = true;
		var popupSize = _upgradeDeltaPopup.GetCombinedMinimumSize();
		_upgradeDeltaPopup.Size = popupSize;

		var anchorRect = anchor.GetGlobalRect();
		var viewportSize = GetViewportRect().Size;
		var x = anchorRect.End.X + UiTokens.Space.Xs;
		if (x + popupSize.X > viewportSize.X - UiTokens.Space.Sm)
			x = anchorRect.Position.X - popupSize.X - UiTokens.Space.Xs;
		x = Mathf.Clamp(x, UiTokens.Space.Sm, Math.Max(UiTokens.Space.Sm, viewportSize.X - popupSize.X - UiTokens.Space.Sm));
		var y = anchorRect.Position.Y + (anchorRect.Size.Y - popupSize.Y) * 0.5f;
		y = Mathf.Clamp(y, UiTokens.Space.Sm, Math.Max(UiTokens.Space.Sm, viewportSize.Y - popupSize.Y - UiTokens.Space.Sm));

		var localPosition = _rewardOverlay.GetGlobalTransformWithCanvas().AffineInverse() * new Vector2(Mathf.Round(x), Mathf.Round(y));
		_upgradeDeltaPopup.Position = localPosition;
	}

	private void ApplyUpgradeDelta(int delta)
	{
		if (_selectedUpgradeDeckIndex < 0 || _hoveredUpgradeNumberIndex < 0)
			return;
		var engine = _main.Engine;
		if (engine == null)
			return;

		if (engine.ChooseCardUpgrade(_selectedUpgradeDeckIndex, _hoveredUpgradeNumberIndex, delta))
		{
			ResetUpgradeSelection();
			_main.RefreshUi();
		}
	}

	private void ResetUpgradeSelection()
	{
		_selectedUpgradeDeckIndex = -1;
		_hoveredUpgradeNumberIndex = -1;
		HideUpgradeDeltaPopup();
	}

	private void HideUpgradeDeltaPopup()
	{
		if (_upgradeDeltaPopup != null)
			_upgradeDeltaPopup.Visible = false;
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

	private void LoadEventIcons()
	{
		_eventIcons.Clear();
		LoadEventIcon(RewardKind.GainPack, "cardpak.png");
		LoadEventIcon(RewardKind.UpgradePack, "update.png");
		LoadEventIcon(RewardKind.RemovePack, "delete.png");
		LoadEventIcon(RewardKind.Shop, "shop.png");
		LoadEventIcon(RewardKind.SlimeUpgradePack, "slimeupdate.png");
		LoadEventIcon(RewardKind.RandomEvent, "rand.png");
		LoadEventIcon(RewardKind.Gold, "getgold.png");
		LoadEventIcon(RewardKind.Skip, "arrow_right.svg");
		LoadEventIcon(RewardKind.ShopRemoveService, "delete.png");
		LoadEventIcon(RewardKind.ShopRefresh, "refresh.svg");
		LoadEventIcon(RewardKind.ShopLeave, "arrow_right.svg");
	}

	private void LoadEventIcon(RewardKind kind, string fileName)
	{
		var texture = GD.Load<Texture2D>($"{EventIconBasePath}{fileName}");
		if (texture != null)
			_eventIcons[kind] = texture;
	}

	private Texture2D? EventIconFor(RewardKind kind)
	{
		return _eventIcons.TryGetValue(kind, out var icon) ? icon : null;
	}

	private void PlayRewardOpenAnimation()
	{
		if (!_rewardOverlayLayer.Visible)
			return;

		_rewardOpenTween?.Kill();
		_rewardOverlay.Modulate = new Color(1.0f, 1.0f, 1.0f, 0.0f);
		_rewardOverlaySurface.PivotOffset = _rewardOverlaySurface.Size * 0.5f;
		_rewardOverlaySurface.Scale = new Vector2(0.97f, 0.97f);
		_rewardOverlayShade.Modulate = new Color(1.0f, 1.0f, 1.0f, 0.0f);

		_rewardOpenTween = CreateTween();
		_rewardOpenTween.SetParallel();
		_rewardOpenTween.TweenProperty(_rewardOverlay, "modulate", Colors.White, UiTokens.Motion.Normal)
			.SetTrans(Tween.TransitionType.Sine)
			.SetEase(Tween.EaseType.Out);
		_rewardOpenTween.TweenProperty(_rewardOverlayShade, "modulate", Colors.White, UiTokens.Motion.Normal)
			.SetTrans(Tween.TransitionType.Sine)
			.SetEase(Tween.EaseType.Out);
		_rewardOpenTween.TweenProperty(_rewardOverlaySurface, "scale", Vector2.One, UiTokens.Motion.Panel)
			.SetTrans(Tween.TransitionType.Cubic)
			.SetEase(Tween.EaseType.Out);
	}

	private static string EventCaption(RewardChoice choice)
	{
		return choice.Kind == RewardKind.Gold && choice.Gold > 0 ? $"金币 +{choice.Gold}" : choice.Label;
	}

	private static string ServiceCaption(RewardChoice choice)
	{
		if (choice.Kind == RewardKind.ShopLeave)
			return "离开商店";
		if (choice.Price > 0)
			return $"{choice.Label.Split(" - ", StringSplitOptions.None)[0]}\n{choice.Price} 金币";
		return choice.Label;
	}

	private static string CardChoiceCaption(RewardChoice choice)
	{
		return choice.Kind switch
		{
			RewardKind.GainCard => "加入卡组",
			RewardKind.RemoveCard => "移除",
			RewardKind.ShopCard => choice.Sold ? "已售" : $"{choice.Price} 金币",
			RewardKind.ShopRemoveCard => $"{choice.Price} 金币",
			_ => choice.Label
		};
	}

	private static string SlimeUpgradeTitle(RewardChoice choice)
	{
		return choice.UpgradeKind == "size" ? "初始体积" : choice.Status;
	}

	private static string SlimeUpgradeBody(RewardChoice choice)
	{
		if (choice.UpgradeKind == "size")
			return $"之后每场战斗的初始史莱姆 size +{choice.SizeAmount:0.##}。";
		return $"之后每场战斗的初始史莱姆获得 {choice.Status}{Math.Max(1, choice.Amount)}。";
	}

	private static string SlimeUpgradeTooltip(RewardChoice choice)
	{
		var baseText = $"{SlimeUpgradeTitle(choice)}\n{SlimeUpgradeBody(choice)}";
		if (choice.UpgradeKind != "status" || string.IsNullOrWhiteSpace(choice.Status))
			return baseText;

		var slime = new SlimeState { Size = 1.0 };
		slime.Statuses[choice.Status] = Math.Max(1, choice.Amount);
		return KeywordGlossary.AppendSlimeTooltip(baseText, slime);
	}

	private static Color DisabledModulate()
	{
		return new Color(0.58f, 0.62f, 0.62f, 0.62f);
	}

	private static void ApplyStickerButtonStyle(Button button)
	{
		button.AddThemeStyleboxOverride("normal", BuildStickerStyle(new Color(0.973f, 0.918f, 0.761f, 0.98f)));
		button.AddThemeStyleboxOverride("hover", BuildStickerStyle(new Color(1.0f, 0.948f, 0.790f, 1.0f)));
		button.AddThemeStyleboxOverride("pressed", BuildStickerStyle(new Color(0.910f, 0.835f, 0.650f, 1.0f)));
		button.AddThemeStyleboxOverride("disabled", BuildStickerStyle(new Color(0.780f, 0.746f, 0.650f, 0.76f)));
		button.AddThemeStyleboxOverride("focus", new StyleBoxEmpty());
	}

	private static StyleBoxFlat BuildStickerStyle(Color background)
	{
		return new StyleBoxFlat
		{
			BgColor = background,
			BorderWidthLeft = 4,
			BorderWidthTop = 4,
			BorderWidthRight = 4,
			BorderWidthBottom = 4,
			BorderColor = UiTokens.ColorToken.Ink,
			CornerRadiusTopLeft = UiTokens.Radius.Md,
			CornerRadiusTopRight = UiTokens.Radius.Md,
			CornerRadiusBottomRight = UiTokens.Radius.Md,
			CornerRadiusBottomLeft = UiTokens.Radius.Md,
			ShadowColor = UiTokens.Shadow.KeywordTooltipColor,
			ShadowSize = UiTokens.Shadow.KeywordTooltipSize,
			ShadowOffset = UiTokens.Shadow.KeywordTooltipOffset,
			AntiAliasing = true
		};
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
			"shop" => "离开商店\n结束商店奖励并进入下一关。",
			"shop_remove" => "返回商店\n返回商店商品列表。",
			_ => "返回事件选择\n返回本次非战斗事件三选一。"
		};
	}

	private static string RewardSkipTooltip(string rewardStage)
	{
		return rewardStage == "upgrade"
			? "跳过升级包\n放弃本次卡牌升级。"
			: "跳过卡牌包\n放弃本次卡牌奖励。";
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
