using Godot;

public static class UiTokens
{
	public const int Unit = 8;

	public static class Space
	{
		public const int None = 0;
		public const int Xxs = 4;
		public const int Xs = 8;
		public const int Sm = 16;
		public const int Md = 24;
		public const int Lg = 32;
		public const int Xl = 48;
		public const int Xxl = 64;
		public const int Xxxl = 96;
	}

	public static class Size
	{
		public const int IconButton = 64;
		public const int PileButton = 128;
		public static readonly Vector2 EndTurnButton = new(240.0f, 120.0f);
		public const int ActionButtonMinHeight = 40;
		public const int ButtonMinHeight = 48;
		public static readonly Vector2 RewardChoice = new(232.0f, 148.0f);
		public static readonly Vector2 OverlayCard = new(288.0f, 400.0f);
		public static readonly Vector2 OverlayCardSlot = new(320.0f, 448.0f);
		public const int TooltipWidth = 384;
		public const int TooltipPrimaryWidth = 336;
		public const int TooltipGlossaryWidth = 304;
		public const int CardRenderPadding = 56;
	}

	public static class FontSize
	{
		public const int Caption = 13;
		public const int BodySmall = 15;
		public const int Body = 16;
		public const int BodyLarge = 18;
		public const int TitleSmall = 20;
		public const int Title = 24;
		public const int Display = 32;
		public const int Count = 36;
	}

	public static class Radius
	{
		public const int Sm = 4;
		public const int Md = 8;
		public const int Lg = 16;
		public const int Xl = 24;
		public const int Pill = 999;
	}

	public static class Motion
	{
		public const double Fast = 0.08;
		public const double Normal = 0.12;
		public const double Panel = 0.16;
	}

	public static class Shadow
	{
		public static readonly Color KeywordTooltipColor = new(0.045f, 0.038f, 0.032f, 0.42f);
		public static readonly Vector2 KeywordTooltipOffset = new(8.0f, 8.0f);
		public const int KeywordTooltipSize = 4;
	}

	public static class ThemeType
	{
		public static readonly StringName OverlayPanel = "OverlayPanel";
		public static readonly StringName TooltipPanel = "TooltipPanel";
		public static readonly StringName OverlayButton = "OverlayButton";
		public static readonly StringName DangerButton = "DangerButton";
		public static readonly StringName SkipButton = "SkipButton";
		public static readonly StringName RewardChoiceButton = "RewardChoiceButton";
		public static readonly StringName SlimeButton = "SlimeButton";
		public static readonly StringName OverlayTitleLabel = "OverlayTitleLabel";
		public static readonly StringName OverlaySubtitleLabel = "OverlaySubtitleLabel";
		public static readonly StringName MutedLabel = "MutedLabel";
		public static readonly StringName GoldAmountLabel = "GoldAmountLabel";
		public static readonly StringName PileCountLabel = "PileCountLabel";
		public static readonly StringName EndRoundLabel = "EndRoundLabel";
		public static readonly StringName TooltipLabel = "TooltipLabel";
	}

	public static class ColorToken
	{
		public static readonly Color Ink = new(0.047f, 0.039f, 0.031f, 1.0f);
		public static readonly Color Paper = new(1.0f, 0.96f, 0.85f, 1.0f);
		public static readonly Color Text = new(0.902f, 0.957f, 0.933f, 1.0f);
		public static readonly Color Muted = new(0.568f, 0.663f, 0.706f, 1.0f);
		public static readonly Color Panel = new(0.043f, 0.086f, 0.098f, 0.98f);
		public static readonly Color PanelRaised = new(0.122f, 0.216f, 0.282f, 1.0f);
		public static readonly Color PanelHover = new(0.176f, 0.263f, 0.345f, 1.0f);
		public static readonly Color PanelPressed = new(0.047f, 0.094f, 0.133f, 1.0f);
		public static readonly Color Border = new(0.224f, 0.329f, 0.431f, 1.0f);
		public static readonly Color BorderStrong = new(0.357f, 0.529f, 0.592f, 1.0f);
		public static readonly Color Gold = new(0.957f, 0.788f, 0.365f, 1.0f);
		public static readonly Color Danger = new(0.376f, 0.255f, 0.286f, 1.0f);
		public static readonly Color Skip = new(0.290f, 0.247f, 0.141f, 1.0f);
		public static readonly Color Slime = new(0.176f, 0.573f, 0.365f, 0.94f);
		public static readonly Color SlimeHover = new(0.294f, 0.749f, 0.475f, 0.98f);
		public static readonly Color SlimePressed = new(0.133f, 0.408f, 0.275f, 1.0f);
	}

	public static int AlignToGrid(float value, int unit = Unit)
	{
		return Mathf.RoundToInt(value / unit) * unit;
	}

	public static int ScaleToGrid(float value, float scale, int min = Unit, int unit = Unit)
	{
		return Mathf.Max(min, AlignToGrid(value * scale, unit));
	}

	public static Vector2 AlignToGrid(Vector2 value)
	{
		return new Vector2(AlignToGrid(value.X), AlignToGrid(value.Y));
	}
}
