using Godot;
using System;
using SlimeBottle.Runtime;

public partial class TopGoalBar : PanelContainer, IUiPanel
{
	private Main _main = null!;
	private Label _pressureLabel = null!;
	private Label _roundLabel = null!;
	private ProgressBar _sizeProgressBar = null!;

	public void InitializePanel(Main main)
	{
		_main = main;
		_pressureLabel = GetNode<Label>("%PressureLabel");
		_roundLabel = GetNode<Label>("%RoundLabel");
		_sizeProgressBar = GetNode<ProgressBar>("%SizeProgressBar");
	}

	public void Refresh(GameState state)
	{
		double ratio = state.TargetSize > 0 ? state.TotalSize / state.TargetSize : 0;
		double displayPercentage = Math.Min(100.0, ratio * 100.0);
		_pressureLabel.Text = $"总 SIZE {Format(state.TotalSize)} / {state.TargetSize:0.#}（{displayPercentage:0.#}%）";
		_sizeProgressBar.MaxValue = Math.Max(1.0, state.TargetSize);
		_sizeProgressBar.Value = Math.Clamp(state.TotalSize, 0.0, state.TargetSize);
		_roundLabel.Text = $"第 {state.CurrentRound} / {_main.MaxRounds} 回合";
	}

	private static string Format(double value)
	{
		return Math.Abs(value - Math.Round(value)) < 0.001 ? $"{value:0}" : $"{value:0.##}";
	}
}
