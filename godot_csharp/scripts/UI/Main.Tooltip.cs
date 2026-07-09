using Godot;
using System;

public partial class Main
{
	private const float KeywordTooltipPadding = UiTokens.Space.Sm;
	private const float KeywordTooltipScreenMargin = UiTokens.Space.Sm;
	private const int KeywordTooltipLayerIndex = 100;
	private const string KeywordTooltipScenePath = "res://scenes/ui/keyword_tooltip.tscn";

	private KeywordTooltipPanel _keywordTooltipPanel = null!;
	private Control? _keywordTooltipAnchor;
	private bool _keywordTooltipPreferRight = true;

	public override void _Process(double delta)
	{
		UpdateKeywordTooltipPosition();
		UpdateUiSnapshotCapture();
	}

	public void ShowKeywordTooltip(Control anchor, string text, bool preferRight = true)
	{
		if (_keywordTooltipPanel == null || string.IsNullOrWhiteSpace(text))
			return;

		_keywordTooltipAnchor = anchor;
		_keywordTooltipPreferRight = preferRight;
		_keywordTooltipPanel.SetContent(text);
		_keywordTooltipPanel.Visible = true;
		_keywordTooltipPanel.Size = _keywordTooltipPanel.GetCombinedMinimumSize();
		UpdateKeywordTooltipPosition();
	}

	public void BindKeywordTooltip(Control control, string text, bool preferRight = true)
	{
		BindKeywordTooltip(control, () => text, preferRight);
	}

	public void BindKeywordTooltip(Control control, Func<string> textProvider, bool preferRight = true)
	{
		control.TooltipText = "";
		if (control.MouseFilter == MouseFilterEnum.Ignore)
			control.MouseFilter = MouseFilterEnum.Pass;

		control.MouseEntered += () =>
		{
			var text = textProvider();
			if (string.IsNullOrWhiteSpace(text))
			{
				HideKeywordTooltip(control);
				return;
			}

			ShowKeywordTooltip(control, text, preferRight);
		};
		control.MouseExited += () => HideKeywordTooltip(control);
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
		var tooltipScene = GD.Load<PackedScene>(KeywordTooltipScenePath);
		if (tooltipScene == null)
			throw new InvalidOperationException($"无法加载悬停提示场景：{KeywordTooltipScenePath}");

		var tooltipLayer = new CanvasLayer
		{
			Name = "KeywordTooltipLayer",
			Layer = KeywordTooltipLayerIndex
		};
		AddChild(tooltipLayer);

		_keywordTooltipPanel = tooltipScene.Instantiate<KeywordTooltipPanel>();
		_keywordTooltipPanel.Name = "KeywordTooltip";
		_keywordTooltipPanel.AnchorLeft = 0.0f;
		_keywordTooltipPanel.AnchorTop = 0.0f;
		_keywordTooltipPanel.AnchorRight = 0.0f;
		_keywordTooltipPanel.AnchorBottom = 0.0f;
		_keywordTooltipPanel.MouseFilter = MouseFilterEnum.Ignore;
		_keywordTooltipPanel.Visible = false;
		_keywordTooltipPanel.ZIndex = (int)RenderingServer.CanvasItemZMax;
		tooltipLayer.AddChild(_keywordTooltipPanel);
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

		var y = anchorRect.Position.Y + UiTokens.Space.Xs;
		y = Mathf.Clamp(y, KeywordTooltipScreenMargin, Math.Max(KeywordTooltipScreenMargin, viewportSize.Y - tooltipSize.Y - KeywordTooltipScreenMargin));
		_keywordTooltipPanel.GlobalPosition = new Vector2(Mathf.Round(x), Mathf.Round(y));
	}
}
