using Godot;
using SlimeBottle.Runtime;

public partial class RoundStatusPanel : Control, IUiPanel
{
	private Main _main = null!;
	private Label _titleLabel = null!;
	private Label _roundLabel = null!;
	private Label _hazardNameLabel = null!;
	private Label _hazardCopyLabel = null!;
	private string _tooltipText = "";

	public void InitializePanel(Main main)
	{
		_main = main;
		_titleLabel = GetNode<Label>("%RoundTitleLabel");
		_roundLabel = GetNode<Label>("%RoundCounterLabel");
		_hazardNameLabel = GetNode<Label>("%HazardNameLabel");
		_hazardCopyLabel = GetNode<Label>("%HazardCopyLabel");
		_main.BindKeywordTooltip(this, () => _tooltipText);
	}

	public void Refresh(GameState state)
	{
		_titleLabel.Text = "回合";
		_roundLabel.Text = $"第 {state.CurrentRound} / {_main.MaxRounds} 回合";

		if (state.AwaitingReward)
		{
			_hazardNameLabel.Text = $"事件：{Main.RewardStageDisplayName(state.RewardStage)}";
			_hazardCopyLabel.Text = $"金币 {state.Gold}\n当前卡组 {state.RunDeckNames.Count} 张\n每场战斗后连续处理 2 次事件。";
			_tooltipText = "事件阶段\n每场战斗结束后获得金币，并连续处理 2 次非战斗事件。";
			return;
		}

		var hazard = _main.Engine?.Content.Hazard(state.UpcomingHazard);
		_hazardNameLabel.Text = hazard == null ? "结束负面：已结算" : $"结束负面：{hazard.Name}";
		_hazardCopyLabel.Text = hazard == null ? "等待下一回合负面卡。" : hazard.Description;
		_tooltipText = $"回合结束\n结束回合或手牌打空后触发。\n状态阶段：{(state.SkipStatusNext ? "将跳过" : "负面卡后结算")}。";
	}
}
