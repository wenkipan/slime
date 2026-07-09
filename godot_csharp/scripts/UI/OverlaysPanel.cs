using Godot;
using System;
using System.Collections.Generic;
using System.Linq;
using SlimeBottle.Runtime;

public partial class OverlaysPanel : Control, IUiPanel
{
	private const int OverlayCardsPerRow = 5;
	private static readonly Vector2 OverlayCardSize = UiTokens.Size.OverlayCard;
	private static readonly float OverlayCardAspect = CardUI.BaseSize.Y / CardUI.BaseSize.X;

	[Export] public PackedScene CardScene { get; set; } = null!;
	[Export] public PackedScene CardHolderScene { get; set; } = null!;

	private Main _main = null!;
	private CanvasLayer _deckOverlay = null!;
	private Control _deckOverlayRoot = null!;
	private ColorRect _deckOverlayShade = null!;
	private Control _deckOverlaySurface = null!;
	private Control _deckLeadingRail = null!;
	private ScrollContainer _deckScroll = null!;
	private Control _deckScrollbarRail = null!;
	private VScrollBar _deckScrollbar = null!;
	private VScrollBar _internalDeckScrollbar = null!;
	private Label _deckOverlayTitle = null!;
	private Label _deckOverlaySubtitle = null!;
	private GridContainer _deckOverlayCards = null!;
	private Button _deckCloseButton = null!;
	private Tween? _deckOpenTween;
	private Vector2 _deckCardDisplaySize = OverlayCardSize;

	public CanvasLayer DeckOverlay => _deckOverlay;
	public Button DeckOverlayCloseButton => _deckCloseButton;

	public void InitializePanel(Main main)
	{
		_main = main;
		if (CardScene == null || CardHolderScene == null)
			throw new InvalidOperationException("OverlaysPanel 需要在 tscn 中配置 CardScene 和 CardHolderScene。");

		_deckOverlay = GetNode<CanvasLayer>("%DeckOverlay");
		_deckOverlayRoot = GetNode<Control>("%DeckOverlayRoot");
		_deckOverlayShade = GetNode<ColorRect>("%DeckOverlayShade");
		_deckOverlaySurface = GetNode<Control>("%DeckOverlaySurface");
		_deckLeadingRail = GetNode<Control>("%DeckLeadingRail");
		_deckScroll = GetNode<ScrollContainer>("%DeckScroll");
		_deckScrollbarRail = GetNode<Control>("%DeckScrollbarRail");
		_deckScrollbar = GetNode<VScrollBar>("%DeckScrollbar");
		_internalDeckScrollbar = _deckScroll.GetVScrollBar();
		_deckOverlayTitle = GetNode<Label>("%DeckOverlayTitle");
		_deckOverlaySubtitle = GetNode<Label>("%DeckOverlaySubtitle");
		_deckOverlayCards = GetNode<GridContainer>("%DeckOverlayCards");
		_deckCloseButton = GetNode<Button>("%DeckOverlayCloseButton");

		_deckCloseButton.Pressed += () => _main.CloseDeckOverlay();
		_main.BindKeywordTooltip(_deckCloseButton, "关闭牌列表\n返回战斗界面。", false);
		_deckOverlayRoot.GuiInput += OnDeckOverlayRootGuiInput;
		_deckOverlayShade.GuiInput += OnDeckOverlayShadeGuiInput;
		_deckOverlayRoot.Resized += OnDeckOverlayRootResized;
		_internalDeckScrollbar.Changed += SyncDeckScrollbar;
		_internalDeckScrollbar.ValueChanged += OnInternalDeckScrollChanged;
		_deckScrollbar.ValueChanged += OnDeckScrollbarChanged;
		ApplyDeckOverlayLayout();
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
		RefreshDeckOverlay(state);
	}

	public void RefreshDeckOverlay(GameState state)
	{
		if (!_deckOverlay.Visible)
			return;

		ApplyDeckOverlayLayout();
		Main.Clear(_deckOverlayCards);
		var cards = CardsForOverlay(state).ToList();
		_deckOverlayTitle.Text = DeckOverlayTitle();
		_deckOverlaySubtitle.Text = $"共 {cards.Count} 张；仅用于查看，不会改变顺序。";
		for (var i = 0; i < cards.Count; i++)
			AddReadonlyCard(cards[i], i);
		CallDeferred(nameof(SyncDeckScrollbar));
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
		var holder = CardHolderScene.Instantiate<CardHolder>();
		holder.SetDisplaySize(_deckCardDisplaySize);
		_deckOverlayCards.AddChild(holder);

		var cardNode = CardScene.Instantiate<CardUI>();
		cardNode.HandIndex = index;
		holder.SetCard(cardNode);
		cardNode.Setup(card, false, false, KeywordGlossary.AppendCardTooltip(ReadonlyCardTooltip(card), card.Definition), true);
		cardNode.CardHovered += OnReadonlyCardTooltipHovered;
	}

	private void OnDeckOverlayRootResized()
	{
		if (!_deckOverlay.Visible || _main.Engine == null)
		{
			ApplyDeckOverlayLayout();
			return;
		}

		RefreshDeckOverlay(_main.Engine.State);
	}

	private void ApplyDeckOverlayLayout()
	{
		if (_deckOverlaySurface == null || _deckLeadingRail == null || _deckScroll == null || _deckScrollbarRail == null || _deckOverlayCards == null)
			return;

		var viewportSize = _deckOverlayRoot.Size;
		if (viewportSize.X <= 0.0f || viewportSize.Y <= 0.0f)
			viewportSize = _main.GetViewportRect().Size;
		if (viewportSize.X <= 0.0f || viewportSize.Y <= 0.0f)
			return;

		var grid = UiLayoutMetrics.GridForViewport(viewportSize);
		var surfaceWidth = grid.Span(12);
		var surfaceLeft = grid.Margin;
		_deckOverlaySurface.AnchorLeft = 0.0f;
		_deckOverlaySurface.AnchorRight = 0.0f;
		_deckOverlaySurface.OffsetLeft = surfaceLeft;
		_deckOverlaySurface.OffsetRight = surfaceLeft + surfaceWidth;
		var surfaceVerticalMargin = UiTokens.AlignToGrid(Mathf.Max(UiTokens.Space.Xl, grid.Margin * 2.0f));
		_deckOverlaySurface.AnchorTop = 0.0f;
		_deckOverlaySurface.AnchorBottom = 0.0f;
		_deckOverlaySurface.OffsetTop = surfaceVerticalMargin;
		_deckOverlaySurface.OffsetBottom = viewportSize.Y - surfaceVerticalMargin;

		var sideReserve = grid.Span(1) + grid.Gutter;
		var gap = Math.Max(UiTokens.Space.Xs, Mathf.RoundToInt(grid.Gutter));
		var cardBandWidth = grid.Span(OverlayCardsPerRow * 2);
		var cardWidth = Math.Max(1.0f, (cardBandWidth - gap * (OverlayCardsPerRow - 1)) / OverlayCardsPerRow);
		var cardHeight = cardWidth * OverlayCardAspect;

		_deckCardDisplaySize = new Vector2(cardWidth, cardHeight);
		_deckLeadingRail.CustomMinimumSize = new Vector2(sideReserve, 0.0f);
		_deckScrollbarRail.CustomMinimumSize = new Vector2(sideReserve, 0.0f);
		_deckScroll.CustomMinimumSize = new Vector2(cardBandWidth, 0.0f);
		_deckOverlayCards.CustomMinimumSize = new Vector2(cardBandWidth, 0.0f);
		_deckOverlayCards.Columns = OverlayCardsPerRow;
		_deckOverlayCards.AddThemeConstantOverride("h_separation", gap);
		_deckOverlayCards.AddThemeConstantOverride("v_separation", gap);

		foreach (var holder in _deckOverlayCards.GetChildren().OfType<CardHolder>())
			holder.SetDisplaySize(_deckCardDisplaySize);
		CallDeferred(nameof(SyncDeckScrollbar));
	}

	private void SyncDeckScrollbar()
	{
		if (_deckScrollbar == null || _internalDeckScrollbar == null)
			return;

		_deckScrollbar.MinValue = _internalDeckScrollbar.MinValue;
		_deckScrollbar.MaxValue = _internalDeckScrollbar.MaxValue;
		_deckScrollbar.Page = _internalDeckScrollbar.Page;
		_deckScrollbar.Step = _internalDeckScrollbar.Step;
		_deckScrollbar.SetValueNoSignal(_internalDeckScrollbar.Value);
		_deckScrollbar.Visible = _internalDeckScrollbar.MaxValue > _internalDeckScrollbar.Page + 0.5;
	}

	private void OnInternalDeckScrollChanged(double value)
	{
		_deckScrollbar.SetValueNoSignal(value);
	}

	private void OnDeckScrollbarChanged(double value)
	{
		_deckScroll.ScrollVertical = Mathf.RoundToInt(value);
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
