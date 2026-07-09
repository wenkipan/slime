using Godot;
using SlimeBottle.Runtime;

public partial class TopActions : HBoxContainer, IUiPanel
{
	private Main _main = null!;
	private TextureButton _resourceSummaryButton = null!;
	private Label _goldAmountLabel = null!;
	private TextureButton _deckButton = null!;
	private TextureButton _settingsButton = null!;
	private string _resourceSummaryTooltipText = "";

	public void InitializePanel(Main main)
	{
		_main = main;
		_resourceSummaryButton = GetNode<TextureButton>("%ResourceSummaryButton");
		_goldAmountLabel = GetNode<Label>("%GoldAmountLabel");
		_deckButton = GetNode<TextureButton>("%DeckButton");
		_settingsButton = GetNode<TextureButton>("%SettingsButton");

		_deckButton.Pressed += () => _main.OpenDeckOverlay("run");
		_settingsButton.Disabled = false;
		_settingsButton.FocusMode = FocusModeEnum.None;
		_settingsButton.MouseDefaultCursorShape = CursorShape.Arrow;
		UiHoverAnimator.BindRightTilt(_resourceSummaryButton);
		UiHoverAnimator.BindRightTilt(_deckButton);
		_main.BindKeywordTooltip(_resourceSummaryButton, () => _resourceSummaryTooltipText);
		_main.BindKeywordTooltip(_deckButton, "卡组\n查看当前卡组全部卡牌。");
		_main.BindKeywordTooltip(_settingsButton, "设置\n入口预留。", false);
	}

	public void Refresh(GameState state)
	{
		_goldAmountLabel.Text = $"${state.Gold}";
		_resourceSummaryTooltipText = $"金币\n当前金币 {state.Gold}。";
	}

	public void ResetHoverState()
	{
		UiHoverAnimator.ResetRotation(_resourceSummaryButton);
		UiHoverAnimator.ResetRotation(_deckButton);
	}
}
