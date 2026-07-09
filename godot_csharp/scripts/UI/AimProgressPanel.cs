using Godot;
using System;
using SlimeBottle.Runtime;

public partial class AimProgressPanel : Control, IUiPanel
{
	private Label _titleLabel = null!;
	private Label _scoreLabel = null!;
	private Label _currentSizeLabel = null!;
	private Label _targetSizeLabel = null!;
	private Label _progressLabel = null!;
	private ProgressBar _sizeProgressBar = null!;
	private string _tooltipText = "";

	public void InitializePanel(Main main)
	{
		_titleLabel = GetNode<Label>("%AimTitleLabel");
		_scoreLabel = GetNode<Label>("%ScoreLabel");
		_currentSizeLabel = GetNode<Label>("%CurrentSizeLabel");
		_targetSizeLabel = GetNode<Label>("%TargetSizeLabel");
		_progressLabel = GetNode<Label>("%ProgressLabel");
		_sizeProgressBar = GetNode<ProgressBar>("%SizeProgressBar");
		main.BindKeywordTooltip(this, () => _tooltipText);
	}

	public void Refresh(GameState state)
	{
		var ratio = state.TargetSize > 0.0 ? state.TotalSize / state.TargetSize : 0.0;
		var displayPercentage = Math.Min(100.0, ratio * 100.0);

		_titleLabel.Text = "SIZE 目标";
		_scoreLabel.Text = $"{Format(state.TotalSize)} / {Format(state.TargetSize)}";
		_currentSizeLabel.Text = $"当前 SIZE {Format(state.TotalSize)}";
		_targetSizeLabel.Text = $"目标 SIZE {Format(state.TargetSize)}";
		_progressLabel.Text = $"进度 {displayPercentage:0.#}%";
		_sizeProgressBar.MaxValue = Math.Max(1.0, state.TargetSize);
		_sizeProgressBar.Value = Math.Clamp(state.TotalSize, 0.0, state.TargetSize);
		_tooltipText = $"SIZE 目标\n当前 SIZE {Format(state.TotalSize)}。\n目标 SIZE {Format(state.TargetSize)}。";
	}

	private static string Format(double value)
	{
		return Math.Abs(value - Math.Round(value)) < 0.001 ? $"{value:0}" : $"{value:0.##}";
	}
}
