using Godot;
using SlimeBottle.Runtime;

public partial class TopActions : HBoxContainer, IUiPanel
{
	private Main _main = null!;
	private Button _resourceSummaryButton = null!;
	private Button _deckButton = null!;

	public void InitializePanel(Main main)
	{
		_main = main;
		_resourceSummaryButton = GetNode<Button>("%ResourceSummaryButton");
		_deckButton = GetNode<Button>("%DeckButton");

		_deckButton.Pressed += () => _main.OpenDeckOverlay("run");
	}

	public void Refresh(GameState state)
	{
		_resourceSummaryButton.Text = $"${state.Gold}";
		_resourceSummaryButton.TooltipText = $"金币 {state.Gold}";
	}
}
