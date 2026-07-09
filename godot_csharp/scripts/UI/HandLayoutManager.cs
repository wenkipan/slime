using Godot;
using System.Collections.Generic;

public partial class HandLayoutManager : Control
{
	private const int RestingCardZStride = 10;

	[Export] public float StackVisibleWidthRatio { get; set; } = 0.60f;
	[Export] public float RestViewportHeightRatio { get; set; } = 0.25f;
	[Export] public float HoverViewportHeightRatio { get; set; } = 0.33f;
	[Export] public float ArcHeight { get; set; } = 12.0f;
	[Export] public float MaxRotationAngle { get; set; } = 7.0f;
	[Export] public float BottomInset { get; set; } = 4.0f;
	[Export] public float HoverPadding { get; set; } = 16.0f;
	[Export] public float MinCardScale { get; set; } = 0.50f;
	[Export] public float MaxCardScale { get; set; } = 2.00f;
	[Export] public float SelectedScaleBoost { get; set; } = 1.10f;
	[Export] public float SelectedDownOffset { get; set; } = 18.0f;

	private CardUI? _hoveredCard;
	private CardUI? _pressedCard;
	private readonly Dictionary<CardUI, Vector2> _restingPositions = [];
	private int _selectedCardInstanceId = -1;
	private ulong _pressedUntilMsec;
	private bool _pressedButtonHeld;
	private bool _hoverEnabled = true;

	public bool HoverEnabled
	{
		get => _hoverEnabled;
		set
		{
			if (_hoverEnabled == value)
				return;
			_hoverEnabled = value;
			if (!_hoverEnabled)
				ClearHoverState();
		}
	}

	public int SelectedCardInstanceId
	{
		get => _selectedCardInstanceId;
		set
		{
			if (_selectedCardInstanceId == value)
				return;
			_selectedCardInstanceId = value;
			_hoveredCard = null;
			if (_pressedCard != null && _pressedCard.CardInstanceId != value)
				_pressedCard = null;
			UpdateCardLayout();
		}
	}

	public override void _Ready()
	{
		ClipContents = false;
		Resized += UpdateCardLayout;
	}

	public override void _Process(double delta)
	{
		if (_hoverEnabled)
			RefreshHoverFromMouse();
		else
			ClearHoverState();
		RefreshPressPulse();
	}

	public void OnCardHovered(CardUI card, bool isHovered)
	{
		if (!_hoverEnabled || _selectedCardInstanceId >= 0)
			return;
		SetHoveredCard(isHovered ? card : null);
	}

	public void OnCardButtonDown(CardUI card)
	{
		if (!_hoverEnabled)
			return;

		_pressedCard = card;
		_pressedButtonHeld = true;
		_pressedUntilMsec = Time.GetTicksMsec() + 85;
		UpdateCardLayout();
	}

	public void OnCardButtonUp(CardUI card)
	{
		if (!_hoverEnabled)
			return;

		if (_pressedCard == card)
		{
			_pressedButtonHeld = false;
			RefreshPressPulse();
		}
	}

	public void ClearHoverState()
	{
		if (_hoveredCard == null && _pressedCard == null && !_pressedButtonHeld)
			return;

		_hoveredCard = null;
		_pressedCard = null;
		_pressedButtonHeld = false;
		UpdateCardLayout();
	}

	public void UpdateCardLayout()
	{
		var cards = GetCardsInHandOrder();
		if (_hoveredCard != null && !cards.Contains(_hoveredCard))
			_hoveredCard = null;
		if (_pressedCard != null && !cards.Contains(_pressedCard))
			_pressedCard = null;

		int count = cards.Count;
		if (count == 0)
		{
			_restingPositions.Clear();
			return;
		}

		var cardSize = cards[0].Size;
		var cardWidth = cardSize.X;
		var cardHeight = cardSize.Y;
		var viewportHeight = Mathf.Max(1.0f, GetViewportRect().Size.Y);
		var stackVisibleWidth = Mathf.Clamp(StackVisibleWidthRatio, 0.25f, 1.0f);
		var restRatio = Mathf.Clamp(RestViewportHeightRatio, 0.10f, 0.45f);
		var hoverRatio = Mathf.Clamp(HoverViewportHeightRatio, restRatio, 0.55f);
		var restVisibleHeight = viewportHeight * restRatio;
		var hoverHeight = viewportHeight * hoverRatio;

		var cardScale = CalculateCardScale(cardWidth, cardHeight, count, stackVisibleWidth, hoverHeight);
		var scaledCardWidth = cardWidth * cardScale;
		var scaledCardHeight = cardHeight * cardScale;
		restVisibleHeight = Mathf.Min(restVisibleHeight, scaledCardHeight);
		var step = scaledCardWidth * stackVisibleWidth;
		var totalWidth = scaledCardWidth + step * (count - 1);
		if (count > 1 && totalWidth > Size.X)
		{
			step = Mathf.Max(scaledCardWidth * 0.25f, (Size.X - scaledCardWidth) / (count - 1));
			totalWidth = scaledCardWidth + step * (count - 1);
		}

		var startX = (Size.X - totalWidth) / 2.0f;
		var restY = Size.Y - restVisibleHeight - BottomInset;
		var hoverY = Size.Y - scaledCardHeight - BottomInset;
		_restingPositions.Clear();

		for (int i = 0; i < count; i++)
		{
			var card = cards[i];
			var t = count > 1 ? (float)i / (count - 1) : 0.5f;
			var centerFactor = t - 0.5f;
			var restVisualTopLeft = new Vector2(startX + step * i, restY + ArcHeight * 4.0f * centerFactor * centerFactor);
			var targetScale = Vector2.One * cardScale;
			var restPosition = LayoutPositionFromVisualTopLeft(card, restVisualTopLeft, targetScale);
			var targetPosition = restPosition;
			var targetRotation = Mathf.DegToRad(Mathf.Lerp(-MaxRotationAngle, MaxRotationAngle, t));
			var visibleHeight = Mathf.Clamp(Size.Y - restVisualTopLeft.Y, 1.0f, scaledCardHeight);
			var isSelected = card.CardInstanceId == _selectedCardInstanceId;
			var isPressed = card == _pressedCard;

			_restingPositions[card] = restPosition;
			card.ZIndex = i * RestingCardZStride;

			if (isPressed)
			{
				var pressTopLeft = isSelected
					? new Vector2(restVisualTopLeft.X, hoverY + SelectedDownOffset * 1.45f)
					: new Vector2(restVisualTopLeft.X, restY);
				targetPosition = LayoutPositionFromVisualTopLeft(card, pressTopLeft, targetScale);
				targetRotation = 0.0f;
				card.ZIndex = isSelected ? 2200 : 1200;
				visibleHeight = scaledCardHeight;
			}
			else if (isSelected)
			{
				var selectedScale = targetScale * Mathf.Max(1.0f, SelectedScaleBoost);
				var selectedVisualTopLeft = new Vector2(restVisualTopLeft.X, hoverY + SelectedDownOffset);
				targetPosition = LayoutPositionFromVisualTopLeft(card, selectedVisualTopLeft, selectedScale);
				targetRotation = 0.0f;
				targetScale = selectedScale;
				card.ZIndex = 2000;
				visibleHeight = scaledCardHeight;
			}
			else if (_selectedCardInstanceId < 0 && card == _hoveredCard)
			{
				var hoverVisualTopLeft = new Vector2(restVisualTopLeft.X, hoverY);
				targetPosition = LayoutPositionFromVisualTopLeft(card, hoverVisualTopLeft, targetScale);
				targetRotation = 0.0f;
				card.ZIndex = 1000;
				visibleHeight = scaledCardHeight;
			}

			card.SetInteractiveHeight(visibleHeight / Mathf.Max(cardScale, 0.001f));
			card.SetLayoutTarget(targetPosition, targetRotation, targetScale);
		}
	}

	private float CalculateCardScale(float cardWidth, float cardHeight, int count, float stackVisibleWidth, float desiredHoverHeight)
	{
		var availableWidth = Mathf.Max(1.0f, Size.X - HoverPadding * 2.0f);
		var desiredScale = desiredHoverHeight / Mathf.Max(cardHeight, 1.0f);
		var denseWidthUnits = cardWidth + cardWidth * 0.25f * (count - 1);
		var widthScale = availableWidth / Mathf.Max(denseWidthUnits, 1.0f);
		var minScale = Mathf.Clamp(MinCardScale, 0.40f, MaxCardScale);
		var maxScale = Mathf.Max(minScale, MaxCardScale);
		return Mathf.Clamp(Mathf.Min(desiredScale, widthScale), minScale, maxScale);
	}

	private List<CardUI> GetCardsInHandOrder()
	{
		var cards = new List<CardUI>();
		foreach (var child in GetChildren())
		{
			if (child is CardUI cardUI && cardUI.Visible)
				cards.Add(cardUI);
		}

		cards.Sort((left, right) => left.HandIndex.CompareTo(right.HandIndex));
		return cards;
	}

	private void RefreshHoverFromMouse()
	{
		if (_selectedCardInstanceId >= 0)
		{
			SetHoveredCard(null);
			return;
		}

		var cards = GetCardsInHandOrder();
		if (cards.Count == 0)
		{
			SetHoveredCard(null);
			return;
		}

		var mousePosition = GetGlobalMousePosition();
		CardUI? hovered = null;
		for (var i = cards.Count - 1; i >= 0; i--)
		{
			var card = cards[i];
			if (RestingCardVisibleRect(card).Grow(HoverPadding).HasPoint(mousePosition))
			{
				hovered = card;
				break;
			}
		}

		if (hovered == null && _hoveredCard != null && HoveredCardRect(_hoveredCard).Grow(HoverPadding).HasPoint(mousePosition))
			hovered = _hoveredCard;

		SetHoveredCard(hovered);
	}

	private void RefreshPressPulse()
	{
		if (_pressedCard == null || _pressedButtonHeld || Time.GetTicksMsec() < _pressedUntilMsec)
			return;

		_pressedCard = null;
		UpdateCardLayout();
	}

	private Rect2 RestingCardVisibleRect(CardUI card)
	{
		var position = _restingPositions.TryGetValue(card, out var restingPosition)
			? restingPosition
			: card.TargetPosition;
		var scaledSize = new Vector2(card.Size.X * card.TargetScale.X, card.Size.Y * card.TargetScale.Y);
		var topLeft = GetGlobalRect().Position + position + ScaledTopLeftOffset(card);
		var visibleHeight = Mathf.Clamp(GetGlobalRect().End.Y - topLeft.Y, 0.0f, scaledSize.Y);
		return new Rect2(topLeft, new Vector2(scaledSize.X, visibleHeight));
	}

	private Rect2 HoveredCardRect(CardUI card)
	{
		var scaledSize = new Vector2(card.Size.X * card.TargetScale.X, card.Size.Y * card.TargetScale.Y);
		return new Rect2(GetGlobalRect().Position + card.TargetPosition + ScaledTopLeftOffset(card), scaledSize);
	}

	private static Vector2 ScaledTopLeftOffset(CardUI card)
	{
		return new Vector2(
			card.Size.X * (1.0f - card.TargetScale.X) * 0.5f,
			card.Size.Y * (1.0f - card.TargetScale.Y)
		);
	}

	private static Vector2 LayoutPositionFromVisualTopLeft(CardUI card, Vector2 visualTopLeft, Vector2 scale)
	{
		var offset = new Vector2(
			card.Size.X * (1.0f - scale.X) * 0.5f,
			card.Size.Y * (1.0f - scale.Y)
		);
		return visualTopLeft - offset;
	}

	private void SetHoveredCard(CardUI? card)
	{
		if (_hoveredCard == card)
			return;

		_hoveredCard = card;
		UpdateCardLayout();
	}
}
