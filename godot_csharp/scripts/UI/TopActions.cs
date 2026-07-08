using Godot;
using SlimeBottle.Runtime;

public partial class TopActions : HBoxContainer, IUiPanel
{
	private Main _main = null!;
	private TextureButton _resourceSummaryButton = null!;
	private Label _goldAmountLabel = null!;
	private TextureButton _deckButton = null!;
	private TextureButton _settingsButton = null!;

	public void InitializePanel(Main main)
	{
		_main = main;
		_resourceSummaryButton = GetNode<TextureButton>("%ResourceSummaryButton");
		_goldAmountLabel = GetNode<Label>("%GoldAmountLabel");
		_deckButton = GetNode<TextureButton>("%DeckButton");
		_settingsButton = GetNode<TextureButton>("%SettingsButton");

		_deckButton.Pressed += () => _main.OpenDeckOverlay("run");
		UiHoverAnimator.BindRightTilt(_resourceSummaryButton);
		UiHoverAnimator.BindRightTilt(_deckButton);
		UiHoverAnimator.BindRightTilt(_settingsButton, 45.0f);
	}

	public void Refresh(GameState state)
	{
		_goldAmountLabel.Text = $"${state.Gold}";
		_resourceSummaryButton.TooltipText = $"金币 {state.Gold}";
	}
}
