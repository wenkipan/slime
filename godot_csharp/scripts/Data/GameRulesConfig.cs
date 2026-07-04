namespace SlimeBottle.Data;

public sealed class GameRulesConfig
{
	public int MaxRounds { get; init; } = 5;
	public int CardsPerRound { get; init; } = 5;
	public double TargetSize { get; init; } = 25.0;
	public double InitialSlimeSize { get; init; } = 4.0;
	public string CardCsvPath { get; init; } = "res://../card.csv";
	public string DebuffCsvPath { get; init; } = "res://../debuff.csv";
	public string MapPath { get; init; } = "res://../map.md";
	public IReadOnlyList<string> StartingDeck { get; init; } = [];
	public IReadOnlyList<string> OpeningHand { get; init; } = [];
	public IReadOnlyList<string> NegativeDeck { get; init; } = [];
	public IReadOnlyList<BattleDefinition> Battles { get; init; } = [];

	public const int GoldPerBattle = 10;
	public const int GoldPerEvent = 8;
	public const int RewardEventsAfterBattle = 2;
	public const int MaxSlimes = 32;
}
