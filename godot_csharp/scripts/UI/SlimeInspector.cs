using Godot;
using System;
using System.Linq;
using SlimeBottle.Data;
using SlimeBottle.Runtime;

public partial class SlimeInspector : PanelContainer, IUiPanel
{
	private Main _main = null!;
	private Label _selectedSlimeLetterLabel = null!;
	private Label _selectedSlimeSizeLabel = null!;
	private Label _selectedSlimeStatusLabel = null!;

	public void InitializePanel(Main main)
	{
		_main = main;
		_selectedSlimeLetterLabel = GetNode<Label>("%SelectedSlimeLetterLabel");
		_selectedSlimeSizeLabel = GetNode<Label>("%SelectedSlimeSizeLabel");
		_selectedSlimeStatusLabel = GetNode<Label>("%SelectedSlimeStatusLabel");
	}

	public void Refresh(GameState state)
	{
		var ordered = state.Slimes.OrderBy(slime => slime.Id).ToList();
		var slime = state.FindSlime(state.SelectedSlimeId) ?? ordered.FirstOrDefault();
		if (slime == null)
		{
			_selectedSlimeLetterLabel.Text = "-";
			_selectedSlimeSizeLabel.Text = "SIZE -";
			_selectedSlimeStatusLabel.Text = "状态：无";
			return;
		}

		var index = Math.Max(0, ordered.FindIndex(item => item.Id == slime.Id));
		_selectedSlimeLetterLabel.Text = Main.SlimeLetter(index);
		_selectedSlimeSizeLabel.Text = $"SIZE {Format(slime.Size)}";
		_selectedSlimeStatusLabel.Text = $"状态：{StatusText(slime)}";
	}

	private static string StatusText(SlimeState slime)
	{
		if (slime.Statuses.Count == 0)
			return "无状态";
		return string.Join(" · ", slime.Statuses.OrderBy(entry => entry.Key, StringComparer.Ordinal).Select(entry => $"{entry.Key}{entry.Value}"));
	}

	private static string Format(double value)
	{
		return Math.Abs(value - Math.Round(value)) < 0.001 ? $"{value:0}" : $"{value:0.##}";
	}
}
