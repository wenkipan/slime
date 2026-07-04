using Godot;
using SlimeBottle.Runtime;

public partial class ResourcePanel : PanelContainer, IUiPanel
{
	private Main _main = null!;
	private Label _goldLabel = null!;
	private Label _pileLabel = null!;
	private Button _exhaustPileButton = null!;

	public void InitializePanel(Main main)
	{
		_main = main;
		_goldLabel = GetNode<Label>("%GoldValueLabel");
		_pileLabel = GetNode<Label>("%RunDeckValueLabel");
		_exhaustPileButton = GetNode<Button>("%ExhaustPileButton");

		_exhaustPileButton.Pressed += () => _main.OpenDeckOverlay("exhaust");
	}

	public void Refresh(GameState state)
	{
		_pileLabel.Text = state.RunDeckNames.Count.ToString();
		_goldLabel.Text = state.Gold.ToString();
	}
}
