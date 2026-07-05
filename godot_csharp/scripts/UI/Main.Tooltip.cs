using Godot;
using System;

public partial class Main
{
	private const float KeywordTooltipPadding = 12.0f;
	private const float KeywordTooltipScreenMargin = 10.0f;

	private PanelContainer _keywordTooltipPanel = null!;
	private Label _keywordTooltipLabel = null!;
	private Control? _keywordTooltipAnchor;
	private bool _keywordTooltipPreferRight = true;

	public override void _Process(double delta)
	{
		UpdateKeywordTooltipPosition();
	}

	public void ShowKeywordTooltip(Control anchor, string text, bool preferRight = true)
	{
		if (_keywordTooltipPanel == null || string.IsNullOrWhiteSpace(text))
			return;

		_keywordTooltipAnchor = anchor;
		_keywordTooltipPreferRight = preferRight;
		_keywordTooltipLabel.Text = text;
		_keywordTooltipPanel.Visible = true;
		_keywordTooltipPanel.Size = _keywordTooltipPanel.GetCombinedMinimumSize();
		UpdateKeywordTooltipPosition();
	}

	public void HideKeywordTooltip(Control? anchor = null)
	{
		if (_keywordTooltipPanel == null)
			return;
		if (anchor != null && _keywordTooltipAnchor != anchor)
			return;

		_keywordTooltipAnchor = null;
		_keywordTooltipPanel.Visible = false;
	}

	private void InitializeKeywordTooltipLayer()
	{
		_keywordTooltipLabel = new Label
		{
			AutowrapMode = TextServer.AutowrapMode.WordSmart,
			CustomMinimumSize = new Vector2(360.0f, 0.0f),
			MouseFilter = MouseFilterEnum.Ignore,
			Text = ""
		};
		_keywordTooltipLabel.AddThemeColorOverride("font_color", new Color(0.88f, 0.94f, 0.88f, 1.0f));
		_keywordTooltipLabel.AddThemeFontSizeOverride("font_size", 16);
		_keywordTooltipLabel.AddThemeConstantOverride("line_spacing", 3);

		var panelStyle = new StyleBoxFlat
		{
			BgColor = new Color(0.035f, 0.055f, 0.050f, 0.96f),
			BorderColor = new Color(0.49f, 0.78f, 0.58f, 0.84f),
			ShadowColor = new Color(0.0f, 0.0f, 0.0f, 0.42f),
			ShadowSize = 18,
			ContentMarginLeft = 14.0f,
			ContentMarginTop = 12.0f,
			ContentMarginRight = 14.0f,
			ContentMarginBottom = 12.0f
		};
		panelStyle.SetBorderWidthAll(2);
		panelStyle.SetCornerRadiusAll(8);

		_keywordTooltipPanel = new PanelContainer
		{
			Name = "KeywordTooltip",
			AnchorLeft = 0.0f,
			AnchorTop = 0.0f,
			AnchorRight = 0.0f,
			AnchorBottom = 0.0f,
			MouseFilter = MouseFilterEnum.Ignore,
			Visible = false,
			ZIndex = (int)RenderingServer.CanvasItemZMax
		};
		_keywordTooltipPanel.AddThemeStyleboxOverride("panel", panelStyle);
		_keywordTooltipPanel.AddChild(_keywordTooltipLabel);
		AddChild(_keywordTooltipPanel);
	}

	private void UpdateKeywordTooltipPosition()
	{
		if (_keywordTooltipPanel == null || !_keywordTooltipPanel.Visible)
			return;
		if (_keywordTooltipAnchor == null || !GodotObject.IsInstanceValid(_keywordTooltipAnchor) || !_keywordTooltipAnchor.IsInsideTree())
		{
			HideKeywordTooltip();
			return;
		}

		var viewportSize = GetViewportRect().Size;
		var anchorRect = _keywordTooltipAnchor.GetGlobalRect();
		var tooltipSize = _keywordTooltipPanel.GetCombinedMinimumSize();
		_keywordTooltipPanel.Size = tooltipSize;

		var rightX = anchorRect.End.X + KeywordTooltipPadding;
		var leftX = anchorRect.Position.X - tooltipSize.X - KeywordTooltipPadding;
		var x = _keywordTooltipPreferRight ? rightX : leftX;
		if (x + tooltipSize.X > viewportSize.X - KeywordTooltipScreenMargin)
			x = leftX;
		if (x < KeywordTooltipScreenMargin)
			x = rightX;
		if (x + tooltipSize.X > viewportSize.X - KeywordTooltipScreenMargin)
			x = Mathf.Clamp(anchorRect.Position.X + (anchorRect.Size.X - tooltipSize.X) * 0.5f, KeywordTooltipScreenMargin, Math.Max(KeywordTooltipScreenMargin, viewportSize.X - tooltipSize.X - KeywordTooltipScreenMargin));

		var y = anchorRect.Position.Y + 8.0f;
		y = Mathf.Clamp(y, KeywordTooltipScreenMargin, Math.Max(KeywordTooltipScreenMargin, viewportSize.Y - tooltipSize.Y - KeywordTooltipScreenMargin));
		_keywordTooltipPanel.GlobalPosition = new Vector2(Mathf.Round(x), Mathf.Round(y));
	}
}
