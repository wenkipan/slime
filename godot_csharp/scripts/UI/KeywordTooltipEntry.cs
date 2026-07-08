using Godot;

public partial class KeywordTooltipEntry : VBoxContainer
{
	private static readonly Color[] DotAccents =
	[
		new(0.02f, 0.55f, 0.58f, 0.42f),
		new(0.95f, 0.23f, 0.34f, 0.36f),
		new(0.96f, 0.79f, 0.20f, 0.42f),
		new(0.25f, 0.70f, 0.36f, 0.38f)
	];

	private Label? _termLabel;
	private Label? _definitionLabel;
	private TextureRect? _dotTexture;

	public override void _Ready()
	{
		BindNodes();
	}

	public void SetEntry(string term, string definition, int index)
	{
		BindNodes();
		if (_termLabel == null || _definitionLabel == null || _dotTexture == null)
			return;

		_termLabel.Text = term;
		_definitionLabel.Text = definition;
		_dotTexture.Modulate = DotAccents[Mathf.PosMod(index, DotAccents.Length)];
	}

	private void BindNodes()
	{
		if (_termLabel != null)
			return;

		_termLabel = GetNodeOrNull<Label>("Margin/Row/TextStack/TermLabel");
		_definitionLabel = GetNodeOrNull<Label>("Margin/Row/TextStack/DefinitionLabel");
		_dotTexture = GetNodeOrNull<TextureRect>("Margin/Row/DotTexture");
	}
}
