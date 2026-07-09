using Godot;
using System;

public partial class CardHolder : Control
{
	private Control _cardScaleRoot = null!;
	private Vector2 _displaySize = CardUI.BaseSize;

	public CardUI? Card { get; private set; }
	public Vector2 DisplaySize => _displaySize;

	public override void _Ready()
	{
		_cardScaleRoot = GetNode<Control>("%CardScaleRoot");
		ClipContents = false;
		Resized += ApplyCardLayout;
		ApplyCardLayout();
	}

	public void SetDisplaySize(Vector2 size)
	{
		_displaySize = new Vector2(Mathf.Max(1.0f, size.X), Mathf.Max(1.0f, size.Y));
		CustomMinimumSize = _displaySize;
		Size = _displaySize;
		ApplyCardLayout();
	}

	public void SetCard(CardUI card)
	{
		if (Card != null)
			throw new InvalidOperationException("CardHolder 已经包含一张卡牌。");

		Card = card;
		ScaleRoot().AddChild(card);
		card.SetLayoutTarget(Vector2.Zero, 0.0f, Vector2.One);
		ApplyCardLayout();
	}

	private void ApplyCardLayout()
	{
		if (!IsNodeReady() && _cardScaleRoot == null)
			return;

		var scaleRoot = ScaleRoot();
		var scale = Mathf.Min(_displaySize.X / CardUI.BaseSize.X, _displaySize.Y / CardUI.BaseSize.Y);
		var visualSize = CardUI.BaseSize * scale;
		var holderSize = Size.X > 1.0f && Size.Y > 1.0f ? Size : _displaySize;

		scaleRoot.Size = CardUI.BaseSize;
		scaleRoot.CustomMinimumSize = CardUI.BaseSize;
		scaleRoot.PivotOffset = Vector2.Zero;
		scaleRoot.Scale = Vector2.One * scale;
		scaleRoot.Position = (holderSize - visualSize) * 0.5f;
	}

	private Control ScaleRoot()
	{
		return _cardScaleRoot ??= GetNode<Control>("%CardScaleRoot");
	}
}
