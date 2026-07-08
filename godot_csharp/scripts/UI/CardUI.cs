using Godot;
using SlimeBottle.Runtime;

	public partial class CardUI : Control
	{
		private const float RenderScale = 2.0f;
		private const float RenderPadding = UiTokens.Size.CardRenderPadding;

	[Signal] public delegate void CardHoveredEventHandler(CardUI card, bool isHovered);
	[Signal] public delegate void CardButtonDownEventHandler(CardUI card);
	[Signal] public delegate void CardButtonUpEventHandler(CardUI card);
	[Signal] public delegate void CardPressedEventHandler(CardUI card);

	private SubViewport _cardRenderViewport = null!;
	private Control _cardRenderRoot = null!;
	private TextureRect _cardTexture = null!;
	private PanelContainer _cardBackground = null!;
	private CardBorderFlow _borderFlow = null!;
	private Label _typeLabel = null!;
	private Label _nameLabel = null!;
	private RichTextLabel _descLabel = null!;
	private Button _clickShield = null!;
	private StyleBox? _normalPanelStyle;
	private StyleBox? _handPanelStyle;
	private Color _targetModulate = Colors.White;

	public Vector2 TargetPosition { get; set; }
	public float TargetRotation { get; set; }
	public Vector2 TargetScale { get; set; } = Vector2.One;
	public int HandIndex { get; set; }
	public string HoverTooltipText { get; private set; } = "";

	public int CardInstanceId { get; private set; } = -1;
	private bool _isDisabled;
	private bool _isReadOnly;
	private bool _hasLayoutTarget;

	public override void _Ready()
	{
		_cardRenderViewport = GetNode<SubViewport>("%CardRenderViewport");
		_cardRenderRoot = GetNode<Control>("%CardRenderRoot");
		_cardTexture = GetNode<TextureRect>("%CardTexture");
		_cardBackground = GetNode<PanelContainer>("%CardBackground");
		_typeLabel = GetNode<Label>("%TypeLabel");
		_nameLabel = GetNode<Label>("%NameLabel");
		_descLabel = GetNode<RichTextLabel>("%DescLabel");
		_clickShield = GetNode<Button>("%ClickShield");
		_normalPanelStyle = _cardBackground.GetThemeStylebox("panel");
		_handPanelStyle = BuildHandCardStyle(_normalPanelStyle);
		_borderFlow = GetNode<CardBorderFlow>("%CardBorderFlow");
		_cardTexture.Texture = _cardRenderViewport.GetTexture();
		_cardTexture.ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize;
		_cardTexture.StretchMode = TextureRect.StretchModeEnum.Scale;
		_cardTexture.TextureFilter = TextureFilterEnum.LinearWithMipmaps;
		Resized += RefreshRenderLayout;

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
		RefreshRenderLayout();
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

	public void Setup(CardInstance card, bool isPending, bool disabled, string tooltipText, bool readOnly = false)
	{
		CardInstanceId = card.InstanceId;
		HoverTooltipText = tooltipText;

		_typeLabel.Text = Main.CardTypeName(card.Definition);
		_nameLabel.Text = card.Name;
		_descLabel.Text = card.Definition.Description;

		_isDisabled = disabled || readOnly;
		_isReadOnly = readOnly;
		_clickShield.Disabled = false;
		_clickShield.TooltipText = "";
		_clickShield.MouseDefaultCursorShape = disabled || readOnly ? CursorShape.Arrow : CursorShape.PointingHand;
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
			? new Color(0.62f, 0.66f, 0.68f, 1.0f)
			: Colors.White;

		if (_cardBackground == null)
			return;

		_cardBackground.AddThemeStyleboxOverride("panel", _isReadOnly ? _normalPanelStyle : _handPanelStyle);
		_borderFlow.SetMode(CardBorderFlowMode.Off);
	}

	private static StyleBox? BuildHandCardStyle(StyleBox? source)
	{
		if (source?.Duplicate() is not StyleBoxFlat style)
			return source;

		style.ShadowColor = UiTokens.Shadow.KeywordTooltipColor;
		style.ShadowSize = UiTokens.Shadow.KeywordTooltipSize;
		style.ShadowOffset = UiTokens.Shadow.KeywordTooltipOffset;
		return style;
	}

	private void RefreshRenderLayout()
	{
		if (_cardRenderViewport == null || _cardRenderRoot == null || _cardTexture == null)
			return;

		var size = CardVisualSize();
		var paddedSize = size + Vector2.One * RenderPadding * 2.0f;
		_cardRenderViewport.Size = new Vector2I(CeilToInt(paddedSize.X * RenderScale), CeilToInt(paddedSize.Y * RenderScale));
		_cardRenderRoot.Position = Vector2.One * RenderPadding * RenderScale;
		_cardRenderRoot.Scale = Vector2.One * RenderScale;
		_cardRenderRoot.Size = size;
		_cardRenderRoot.CustomMinimumSize = size;

		_cardTexture.Position = -Vector2.One * RenderPadding;
		_cardTexture.Size = paddedSize;
		_cardTexture.CustomMinimumSize = Vector2.Zero;

		RefreshBorderFlowLayout(size);
	}

	private Vector2 CardVisualSize()
	{
		var size = Size;
		if (size.X <= 1.0f || size.Y <= 1.0f)
			size = CustomMinimumSize;
		return size;
	}

	private void RefreshBorderFlowLayout(Vector2 size)
	{
		if (_borderFlow == null)
			return;

		_borderFlow.RefreshLayout(size);
	}

	private static int CeilToInt(float value)
	{
		return (int)Mathf.Ceil(value);
	}
}
