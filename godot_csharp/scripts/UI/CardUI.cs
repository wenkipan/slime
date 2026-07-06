using Godot;
using SlimeBottle.Runtime;

public partial class CardUI : Control
{
	[Signal] public delegate void CardHoveredEventHandler(CardUI card, bool isHovered);
	[Signal] public delegate void CardButtonDownEventHandler(CardUI card);
	[Signal] public delegate void CardButtonUpEventHandler(CardUI card);
	[Signal] public delegate void CardPressedEventHandler(CardUI card);

	private PanelContainer _cardBackground = null!;
	private CardBorderFlow _borderFlow = null!;
	private Label _typeLabel = null!;
	private Label _nameLabel = null!;
	private RichTextLabel _descLabel = null!;
	private Button _clickShield = null!;
	private StyleBox? _normalPanelStyle;
	private Color _targetModulate = Colors.White;

	public Vector2 TargetPosition { get; set; }
	public float TargetRotation { get; set; }
	public Vector2 TargetScale { get; set; } = Vector2.One;
	public int HandIndex { get; set; }
	public string HoverTooltipText { get; private set; } = "";

	public int CardInstanceId { get; private set; } = -1;
	private bool _isDisabled;
	private bool _hasLayoutTarget;

	public override void _Ready()
	{
		_cardBackground = GetNode<PanelContainer>("%CardBackground");
		_typeLabel = GetNode<Label>("%TypeLabel");
		_nameLabel = GetNode<Label>("%NameLabel");
		_descLabel = GetNode<RichTextLabel>("%DescLabel");
		_clickShield = GetNode<Button>("%ClickShield");
		_normalPanelStyle = _cardBackground.GetThemeStylebox("panel");
		_borderFlow = GetNode<CardBorderFlow>("%CardBorderFlow");
		Resized += RefreshBorderFlowLayout;

		_clickShield.MouseEntered += () => EmitSignal(SignalName.CardHovered, this, true);
		_clickShield.MouseExited += () => EmitSignal(SignalName.CardHovered, this, false);
		_clickShield.ButtonDown += () =>
		{
			if (!_isDisabled)
				EmitSignal(SignalName.CardButtonDown, this);
		};
		_clickShield.ButtonUp += () =>
		{
			if (!_isDisabled)
				EmitSignal(SignalName.CardButtonUp, this);
		};
		_clickShield.Pressed += () =>
		{
			if (!_isDisabled)
				EmitSignal(SignalName.CardPressed, this);
		};

		// 设置 Pivot 为底部中央，让堆叠偏转和悬停拉直时卡牌底部相对稳定
		PivotOffset = new Vector2(Size.X / 2.0f, Size.Y);
		RefreshBorderFlowLayout();
	}

	public override void _Process(double delta)
	{
		// 使用 Lerp 插值进行平滑动效过渡，带来顺滑肉感
		Position = Position.Lerp(TargetPosition, (float)delta * 12.0f);
		Rotation = Mathf.Lerp(Rotation, TargetRotation, (float)delta * 12.0f);
		Scale = Scale.Lerp(TargetScale, (float)delta * 12.0f);
		Modulate = Modulate.Lerp(_targetModulate, (float)delta * 10.0f);
	}

	public void SetLayoutTarget(Vector2 position, float rotation, Vector2 scale)
	{
		TargetPosition = position;
		TargetRotation = rotation;
		TargetScale = scale;

		if (_hasLayoutTarget)
			return;

		Position = TargetPosition;
		Rotation = TargetRotation;
		Scale = TargetScale;
		_hasLayoutTarget = true;
	}

	public void SetInteractiveHeight(float height)
	{
		var clampedHeight = Mathf.Clamp(height, 1.0f, Size.Y);
		_clickShield.AnchorLeft = 0.0f;
		_clickShield.AnchorTop = 0.0f;
		_clickShield.AnchorRight = 1.0f;
		_clickShield.AnchorBottom = 0.0f;
		_clickShield.OffsetLeft = 0.0f;
		_clickShield.OffsetTop = 0.0f;
		_clickShield.OffsetRight = 0.0f;
		_clickShield.OffsetBottom = clampedHeight;
	}

	public void Setup(CardInstance card, bool isPending, bool disabled, string tooltipText)
	{
		CardInstanceId = card.InstanceId;
		HoverTooltipText = tooltipText;

		_typeLabel.Text = Main.CardTypeName(card.Definition);
		_nameLabel.Text = card.Name;
		_descLabel.Text = card.Definition.Description;

		_isDisabled = disabled;
		_clickShield.Disabled = false;
		_clickShield.TooltipText = "";
		_clickShield.MouseDefaultCursorShape = disabled ? CursorShape.Arrow : CursorShape.PointingHand;
		_borderFlow.SetCardSeed(CardInstanceId, HandIndex);
		ApplyVisualState(isPending, disabled);
	}

	public Vector2 AimOriginGlobalPosition()
	{
		return GetGlobalTransformWithCanvas() * new Vector2(Size.X * 0.5f, Size.Y * 0.30f);
	}

	private void ApplyVisualState(bool isPending, bool disabled)
	{
		_targetModulate = disabled && !isPending
			? new Color(0.62f, 0.66f, 0.68f, 0.50f)
			: Colors.White;

		if (_cardBackground == null)
			return;

		_cardBackground.AddThemeStyleboxOverride("panel", _normalPanelStyle);
		_borderFlow.SetMode(isPending
			? CardBorderFlowMode.Pending
			: disabled ? CardBorderFlowMode.Off : CardBorderFlowMode.Usable);
	}

	private void RefreshBorderFlowLayout()
	{
		if (_borderFlow == null)
			return;

		var size = Size;
		if (size.X <= 1.0f || size.Y <= 1.0f)
			size = CustomMinimumSize;
		_borderFlow.RefreshLayout(size);
	}
}
