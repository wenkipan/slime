using Godot;

namespace SlimeBottle.Runtime;

public partial class GameState : Resource
{
	public int Seed { get; set; }
	public int CurrentRound { get; set; }
	public int CurrentBattleIndex { get; set; }
	public double TargetSize { get; set; }
	public int Gold { get; set; }
	public int RewardEventsRemaining { get; set; }
	public string RewardStage { get; set; } = "type";
	public string RewardContextTag { get; set; } = "";
	public bool GameOver { get; set; }
	public bool AwaitingReward { get; set; }
	public bool SkipStatusNext { get; set; }
	public int PlaysThisRound { get; set; }
	public int MaxPlaysThisRound { get; set; } = int.MaxValue;
	public int SlimesDiedThisRound { get; set; }
	public bool SlimesGrewThisRound { get; set; }
	public bool SlimesCreatedThisRound { get; set; }
	public int ConsumeTriggersThisRound { get; set; }
	public string UpcomingHazard { get; set; } = "空";
	public List<string> RoundHazards { get; } = [];
	public string LastPlayedCardName { get; set; } = "";
	public int SelectedSlimeId { get; set; } = -1;
	public int NextSlimeId { get; set; } = 1;
	public int NextCardInstanceId { get; set; } = 1;
	public double ActiveCardGrowthMultiplier { get; set; } = 1.0;
	public double StartingSlimeSizeBonus { get; set; }
	public Dictionary<string, int> StartingSlimeStatuses { get; } = new();
	public HashSet<int> SlowBeastActiveIds { get; } = new();

	public RunRngSet Rng { get; } = new();
	public CardPileState DrawPile { get; } = new("draw");
	public CardPileState Hand { get; } = new("hand");
	public CardPileState DiscardPile { get; } = new("discard");
	public CardPileState ExhaustPile { get; } = new("exhaust");
	public CardPileState HazardPile { get; } = new("hazard");
	public List<SlimeState> Slimes { get; } = [];
	public List<string> RunDeckNames { get; } = [];
	public List<RewardChoice> RewardChoices { get; } = [];
	public List<RewardChoice> ShopChoices { get; } = [];
	public List<string> EventLog { get; } = [];
	public int ShopRemoveCount { get; set; }
	public int ShopRefreshCount { get; set; }

	public double TotalSize => Slimes.Sum(slime => Math.Max(0.0, slime.Size));

	public SlimeState? FindSlime(int id)
	{
		return Slimes.FirstOrDefault(slime => slime.Id == id);
	}

	public SlimeState? LargestSlime()
	{
		return Slimes.OrderByDescending(slime => slime.Size).ThenBy(slime => slime.Id).FirstOrDefault();
	}

	public SlimeState? SmallestSlime(Func<SlimeState, bool>? predicate = null)
	{
		var source = predicate == null ? Slimes : Slimes.Where(predicate);
		return source.OrderBy(slime => slime.Size).ThenBy(slime => slime.Id).FirstOrDefault();
	}

	public void ResetRoundCounters()
	{
		PlaysThisRound = 0;
		MaxPlaysThisRound = int.MaxValue;
		SlimesDiedThisRound = 0;
		SlimesGrewThisRound = false;
		SlimesCreatedThisRound = false;
		ConsumeTriggersThisRound = 0;
		LastPlayedCardName = "";
		SkipStatusNext = false;
		ActiveCardGrowthMultiplier = 1.0;
		SlowBeastActiveIds.Clear();
		foreach (var slime in Slimes)
			slime.UsedStatusThisRound.Clear();
	}
}
