using Godot;
using SlimeBottle.Data;
using SlimeBottle.Runtime;

public partial class HazardPanel : PanelContainer, IUiPanel
{
	private Main _main = null!;
	private Label _negativeCardLabel = null!;
	private Label _hazardCopyLabel = null!;

	public void InitializePanel(Main main)
	{
		_main = main;
		_negativeCardLabel = GetNode<Label>("%NegativeCardLabel");
		_hazardCopyLabel = GetNode<Label>("%HazardCopy");
	}

	public void Refresh(GameState state)
	{
		if (state.AwaitingReward)
		{
			_negativeCardLabel.Text = $"非战斗事件：{Main.RewardStageDisplayName(state.RewardStage)}";
			_hazardCopyLabel.Text = $"金币 {state.Gold}\n当前卡组 {state.RunDeckNames.Count} 张\n每场战斗后连续处理 2 次事件。";
			_negativeCardLabel.TooltipText = "每场战斗结束后获得金币，并连续处理 2 次非战斗事件。";
			return;
		}

		var engine = _main.Engine;
		var hazard = engine?.Content.Hazard(state.UpcomingHazard);
		_negativeCardLabel.Text = hazard == null ? "负面卡：已结算" : $"负面卡：{hazard.Name}";
		_hazardCopyLabel.Text = hazard == null
			? "等待下一回合负面卡。"
			: hazard.Description;
		_negativeCardLabel.TooltipText = $"负面卡会在结束回合或手牌打空后触发。\n状态阶段：{(state.SkipStatusNext ? "将跳过" : "负面卡后结算")}";
	}
}
