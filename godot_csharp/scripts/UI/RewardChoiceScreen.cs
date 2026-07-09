using Godot;
using System;
using System.Collections.Generic;
using System.Linq;
using SlimeBottle.Flow;
using SlimeBottle.Runtime;

public partial class RewardChoiceScreen : CanvasLayer, IUiPanel
{
	private const string EventIconBasePath = "res://assets/events/";

	private static readonly Vector2 EventChoiceSlotSize = new(252.0f, 252.0f);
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

	[Export] public PackedScene CardScene { get; set; } = null!;
	[Export] public PackedScene CardHolderScene { get; set; } = null!;

	private Main _main = null!;
	private Control _rewardRoot = null!;
	private ColorRect _rewardShade = null!;
	private Control _rewardSurface = null!;
	private Label _rewardTitle = null!;
	private Label _rewardSubtitle = null!;
	private HFlowContainer _rewardChoices = null!;
	private Button _rewardBackButton = null!;
	private Button _rewardSkipButton = null!;
	private HBoxContainer _upgradeDeltaPopup = null!;
	private Button _upgradePlusButton = null!;
	private Button _upgradeMinusButton = null!;
	private readonly Dictionary<RewardKind, Texture2D> _eventIcons = new();
	private Tween? _openTween;
	private int _selectedUpgradeDeckIndex = -1;
	private int _hoveredUpgradeNumberIndex = -1;
	private string _rewardBackTooltipText = "";
	private string _rewardSkipTooltipText = "";

	public void InitializePanel(Main main)
	{
		_main = main;
		if (CardScene == null || CardHolderScene == null)
			throw new InvalidOperationException("RewardChoiceScreen 需要在 tscn 中配置 CardScene 和 CardHolderScene。");

		_rewardRoot = GetNode<Control>("%RewardRoot");
		_rewardShade = GetNode<ColorRect>("%RewardShade");
		_rewardSurface = GetNode<Control>("%RewardSurface");
		_rewardTitle = GetNode<Label>("%RewardTitle");
		_rewardSubtitle = GetNode<Label>("%RewardSubtitle");
		_rewardChoices = GetNode<HFlowContainer>("%RewardChoices");
		_rewardBackButton = GetNode<Button>("%RewardBackButton");
		_rewardSkipButton = GetNode<Button>("%RewardSkipButton");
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
		_main.BindKeywordTooltip(_rewardBackButton, () => _rewardBackTooltipText, false);
		_main.BindKeywordTooltip(_rewardSkipButton, () => _rewardSkipTooltipText, false);
	}

	public void Refresh(GameState state)
	{
		var wasVisible = Visible;
		Visible = state.AwaitingReward;
		if (!state.AwaitingReward)
		{
			_openTween?.Kill();
			_openTween = null;
			_main.HideKeywordTooltip();
			return;
		}

		if (!wasVisible)
			CallDeferred(nameof(PlayOpenAnimation));

		Main.Clear(_rewardChoices);
		_rewardTitle.Text = RewardTitle(state);
		_rewardSubtitle.Text = RewardSubtitle(state);
		_rewardBackButton.Visible = state.RewardStage is not ("type" or "random_event_result");
		_rewardBackButton.Text = RewardBackLabel(state.RewardStage);
		_rewardBackTooltipText = RewardBackTooltip(state.RewardStage);
		_rewardBackButton.Disabled = state.GameOver;

		var hasSkipAction = state.RewardChoices.Any(choice => choice.Kind == RewardKind.Skip)
			|| state.RewardStage is "gain" or "upgrade" or "slime_upgrade";
		_rewardSkipButton.Visible = hasSkipAction;
		_rewardSkipButton.Text = RewardSkipLabel(state.RewardStage);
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
			if (choice.Kind == RewardKind.Skip)
				continue;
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
			MouseFilter = Control.MouseFilterEnum.Pass,
			Alignment = BoxContainer.AlignmentMode.Center
		};
		slot.AddThemeConstantOverride("separation", UiTokens.Space.Xs);
		_rewardChoices.AddChild(slot);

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
			MouseFilter = Control.MouseFilterEnum.Pass,
			Alignment = BoxContainer.AlignmentMode.Center
		};
		slot.AddThemeConstantOverride("separation", UiTokens.Space.Xs);
		_rewardChoices.AddChild(slot);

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
			MouseFilter = Control.MouseFilterEnum.Pass,
			Alignment = BoxContainer.AlignmentMode.Center
		};
		slot.AddThemeConstantOverride("separation", UiTokens.Space.Xs);
		_rewardChoices.AddChild(slot);

		var cardSlot = new Control
		{
			CustomMinimumSize = OverlayCardSlotSize,
			MouseFilter = Control.MouseFilterEnum.Pass
		};
		slot.AddChild(cardSlot);

		var cardHolder = CardHolderScene.Instantiate<CardHolder>();
		cardHolder.SetDisplaySize(OverlayCardSize);
		cardHolder.Position = (OverlayCardSlotSize - OverlayCardSize) * 0.5f;
		cardSlot.AddChild(cardHolder);

		var cardNode = CardScene.Instantiate<CardUI>();
		cardNode.HandIndex = index;
		cardHolder.SetCard(cardNode);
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
			FocusMode = Control.FocusModeEnum.None,
			MouseDefaultCursorShape = disabled ? Control.CursorShape.Arrow : Control.CursorShape.PointingHand,
			Disabled = disabled,
			ClipContents = true
		};
		ApplyStickerButtonStyle(button);
		button.Pressed += () => ChooseRewardIndex(index);
		_rewardChoices.AddChild(button);

		var margin = new MarginContainer
		{
			MouseFilter = Control.MouseFilterEnum.Ignore
		};
		FillParent(margin);
		margin.AddThemeConstantOverride("margin_left", UiTokens.Space.Sm);
		margin.AddThemeConstantOverride("margin_top", UiTokens.Space.Sm - UiTokens.Space.Xxs);
		margin.AddThemeConstantOverride("margin_right", UiTokens.Space.Sm);
		margin.AddThemeConstantOverride("margin_bottom", UiTokens.Space.Sm);
		button.AddChild(margin);

		var box = new VBoxContainer
		{
			MouseFilter = Control.MouseFilterEnum.Ignore
		};
		box.AddThemeConstantOverride("separation", UiTokens.Space.Xs);
		margin.AddChild(box);

		var title = BuildStickerLabel(SlimeUpgradeTitle(choice), UiTokens.FontSize.TitleSmall, true);
		box.AddChild(title);

		var underline = new ColorRect
		{
			CustomMinimumSize = new Vector2(0.0f, 3.0f),
			MouseFilter = Control.MouseFilterEnum.Ignore,
			Color = UiTokens.ColorToken.Ink
		};
		box.AddChild(underline);

		box.AddChild(BuildStickerLabel(SlimeUpgradeBody(choice), UiTokens.FontSize.Body, false));

		var tooltip = SlimeUpgradeTooltip(choice);
		_main.BindKeywordTooltip(button, tooltip, true);
	}

	private void AddFallbackTextChoice(RewardChoice choice, int index, bool disabled)
	{
		var button = new Button
		{
			Text = RewardButtonText(choice),
			CustomMinimumSize = UiTokens.Size.RewardChoice,
			FocusMode = Control.FocusModeEnum.None,
			ThemeTypeVariation = UiTokens.ThemeType.RewardChoiceButton,
			AutowrapMode = TextServer.AutowrapMode.WordSmart,
			Disabled = disabled
		};
		_main.BindKeywordTooltip(button, RewardTooltip(choice), true);
		button.Pressed += () => ChooseRewardIndex(index);
		_rewardChoices.AddChild(button);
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
			FocusMode = Control.FocusModeEnum.None,
			MouseDefaultCursorShape = disabled ? Control.CursorShape.Arrow : Control.CursorShape.PointingHand,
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
			MouseFilter = Control.MouseFilterEnum.Ignore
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
			MouseFilter = Control.MouseFilterEnum.Ignore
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
		control.GrowHorizontal = Control.GrowDirection.Both;
		control.GrowVertical = Control.GrowDirection.Both;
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

		foreach (var choice in choices)
			AddUpgradeCardChoice(choice, state.RewardChoices.IndexOf(choice), state.GameOver);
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
			MouseFilter = Control.MouseFilterEnum.Pass
		};
		_rewardChoices.AddChild(slot);

		var cardHolder = CardHolderScene.Instantiate<CardHolder>();
		cardHolder.SetDisplaySize(cardSize);
		cardHolder.Position = (slotSize - cardSize) * 0.5f;
		slot.AddChild(cardHolder);

		var cardNode = CardScene.Instantiate<CardUI>();
		cardNode.HandIndex = index;
		cardHolder.SetCard(cardNode);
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
				Refresh(currentState);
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
			MouseFilter = Control.MouseFilterEnum.Stop
		};
		_upgradeDeltaPopup.AddThemeConstantOverride("separation", UiTokens.Space.Xs);

		_upgradePlusButton = BuildUpgradeDeltaButton("+1");
		_upgradeMinusButton = BuildUpgradeDeltaButton("-1");
		_upgradePlusButton.Pressed += () => ApplyUpgradeDelta(1);
		_upgradeMinusButton.Pressed += () => ApplyUpgradeDelta(-1);
		_upgradeDeltaPopup.AddChild(_upgradePlusButton);
		_upgradeDeltaPopup.AddChild(_upgradeMinusButton);
		_rewardRoot.AddChild(_upgradeDeltaPopup);
	}

	private static Button BuildUpgradeDeltaButton(string text)
	{
		return new Button
		{
			Text = text,
			CustomMinimumSize = new Vector2(52.0f, 40.0f),
			FocusMode = Control.FocusModeEnum.None,
			ThemeTypeVariation = UiTokens.ThemeType.OverlayButton,
			MouseDefaultCursorShape = Control.CursorShape.PointingHand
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
		var viewportSize = GetViewport().GetVisibleRect().Size;
		var x = anchorRect.End.X + UiTokens.Space.Xs;
		if (x + popupSize.X > viewportSize.X - UiTokens.Space.Sm)
			x = anchorRect.Position.X - popupSize.X - UiTokens.Space.Xs;
		x = Mathf.Clamp(x, UiTokens.Space.Sm, Math.Max(UiTokens.Space.Sm, viewportSize.X - popupSize.X - UiTokens.Space.Sm));
		var y = anchorRect.Position.Y + (anchorRect.Size.Y - popupSize.Y) * 0.5f;
		y = Mathf.Clamp(y, UiTokens.Space.Sm, Math.Max(UiTokens.Space.Sm, viewportSize.Y - popupSize.Y - UiTokens.Space.Sm));

		var localPosition = _rewardRoot.GetGlobalTransformWithCanvas().AffineInverse() * new Vector2(Mathf.Round(x), Mathf.Round(y));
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

	private void OnReadonlyCardTooltipHovered(CardUI card, bool isHovered)
	{
		if (isHovered)
			_main.ShowKeywordTooltip(card, card.HoverTooltipText, true);
		else
			_main.HideKeywordTooltip(card);
	}

	private void PlayOpenAnimation()
	{
		if (!Visible)
			return;

		_openTween?.Kill();
		_rewardRoot.Modulate = new Color(1.0f, 1.0f, 1.0f, 0.0f);
		_rewardSurface.PivotOffset = _rewardSurface.Size * 0.5f;
		_rewardSurface.Scale = new Vector2(0.985f, 0.985f);
		_rewardShade.Modulate = new Color(1.0f, 1.0f, 1.0f, 0.0f);

		_openTween = CreateTween();
		_openTween.SetParallel();
		_openTween.TweenProperty(_rewardRoot, "modulate", Colors.White, UiTokens.Motion.Normal)
			.SetTrans(Tween.TransitionType.Sine)
			.SetEase(Tween.EaseType.Out);
		_openTween.TweenProperty(_rewardShade, "modulate", Colors.White, UiTokens.Motion.Normal)
			.SetTrans(Tween.TransitionType.Sine)
			.SetEase(Tween.EaseType.Out);
		_openTween.TweenProperty(_rewardSurface, "scale", Vector2.One, UiTokens.Motion.Panel)
			.SetTrans(Tween.TransitionType.Cubic)
			.SetEase(Tween.EaseType.Out);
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

	private static string RewardSkipLabel(string rewardStage)
	{
		return rewardStage switch
		{
			"gain" => "跳过卡牌包",
			"upgrade" => "跳过升级包",
			"slime_upgrade" => "跳过强化",
			_ => "跳过事件"
		};
	}

	private static string RewardSkipTooltip(string rewardStage)
	{
		return rewardStage switch
		{
			"upgrade" => "跳过升级包\n放弃本次卡牌升级。",
			"gain" => "跳过卡牌包\n放弃本次卡牌奖励。",
			"slime_upgrade" => "跳过强化\n放弃本次初始史莱姆强化。",
			_ => "跳过事件\n放弃本次非战斗事件。"
		};
	}
}
