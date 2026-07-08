using Godot;
using System;

public readonly struct UiGridSpec
{
	public UiGridSpec(float margin, float gutter, float columnWidth)
	{
		Margin = margin;
		Gutter = gutter;
		ColumnWidth = columnWidth;
	}

	public float Margin { get; }
	public float Gutter { get; }
	public float ColumnWidth { get; }

	public float Span(int columns)
	{
		return columns <= 0 ? 0.0f : ColumnWidth * columns + Gutter * (columns - 1);
	}
}

public readonly struct UiLayoutFrame
{
	public UiLayoutFrame(
		float horizontalScale,
		float verticalScale,
		float uiScale,
		int stageGap,
		int mainGap,
		int columnGap,
		int topActionGap,
		float leftWidth,
		float aimHeight,
		float rightWidth,
		float roundWidth,
		float roundHeight,
		float handHeight,
		float actionSize,
		float workbenchShadeInset,
		UiGridSpec grid)
	{
		HorizontalScale = horizontalScale;
		VerticalScale = verticalScale;
		UiScale = uiScale;
		StageGap = stageGap;
		MainGap = mainGap;
		ColumnGap = columnGap;
		TopActionGap = topActionGap;
		LeftWidth = leftWidth;
		AimHeight = aimHeight;
		RightWidth = rightWidth;
		RoundWidth = roundWidth;
		RoundHeight = roundHeight;
		HandHeight = handHeight;
		ActionSize = actionSize;
		WorkbenchShadeInset = workbenchShadeInset;
		Grid = grid;
	}

	public float HorizontalScale { get; }
	public float VerticalScale { get; }
	public float UiScale { get; }
	public int StageGap { get; }
	public int MainGap { get; }
	public int ColumnGap { get; }
	public int TopActionGap { get; }
	public float LeftWidth { get; }
	public float AimHeight { get; }
	public float RightWidth { get; }
	public float RoundWidth { get; }
	public float RoundHeight { get; }
	public float HandHeight { get; }
	public float ActionSize { get; }
	public float WorkbenchShadeInset { get; }
	public UiGridSpec Grid { get; }
}

public static class UiLayoutMetrics
{
	private static readonly Vector2 BaseSize = new(1920.0f, 1080.0f);

	public static UiLayoutFrame ForViewport(Vector2 viewportSize)
	{
		if (viewportSize.X <= 0.0f || viewportSize.Y <= 0.0f)
			viewportSize = BaseSize;

		var horizontalScale = Mathf.Clamp(viewportSize.X / BaseSize.X, 0.62f, 1.15f);
		var verticalScale = Mathf.Clamp(viewportSize.Y / BaseSize.Y, 0.70f, 1.12f);
		var uiScale = Mathf.Clamp(Mathf.Min(horizontalScale, verticalScale), 0.72f, 1.08f);
		var grid = GridForViewport(viewportSize);

		var stageGap = UiTokens.ScaleToGrid(UiTokens.Space.Sm, uiScale);
		var mainGap = UiTokens.ScaleToGrid(UiTokens.Space.Md, uiScale);
		var columnGap = UiTokens.ScaleToGrid(UiTokens.Space.Sm, uiScale);
		var topActionGap = UiTokens.ScaleToGrid(UiTokens.Space.Sm, uiScale);

		var leftWidth = Snap(Mathf.Clamp(grid.Span(4), 328.0f, 544.0f));
		var aimHeight = Snap(leftWidth * 635.0f / 931.0f);
		var rightWidth = Snap(Mathf.Clamp(grid.Span(2), 208.0f, 296.0f));
		var roundWidth = Snap(Mathf.Clamp(rightWidth, 208.0f, 296.0f));
		var roundHeight = Snap(roundWidth * 652.0f / 485.0f);
		var handHeight = Snap(Mathf.Clamp(256.0f * verticalScale, 192.0f, 304.0f));
		var actionSize = Snap(Mathf.Clamp(UiTokens.Size.IconButton * uiScale, 48.0f, 80.0f));
		var workbenchShadeInset = handHeight + UiTokens.ScaleToGrid(UiTokens.Space.Md, uiScale);

		return new UiLayoutFrame(
			horizontalScale,
			verticalScale,
			uiScale,
			stageGap,
			mainGap,
			columnGap,
			topActionGap,
			leftWidth,
			aimHeight,
			rightWidth,
			roundWidth,
			roundHeight,
			handHeight,
			actionSize,
			workbenchShadeInset,
			grid);
	}

	public static UiGridSpec GridForViewport(Vector2 viewportSize)
	{
		var margin = viewportSize.X >= 1440.0f ? UiTokens.Space.Lg : UiTokens.Space.Sm;
		var gutter = viewportSize.X >= 1440.0f ? UiTokens.Space.Md : UiTokens.Space.Sm;
		var contentWidth = Math.Max(1.0f, viewportSize.X - margin * 2.0f);
		var columnWidth = (contentWidth - gutter * 11.0f) / 12.0f;
		return new UiGridSpec(margin, gutter, columnWidth);
	}

	private static float Snap(float value)
	{
		return UiTokens.AlignToGrid(value);
	}
}
