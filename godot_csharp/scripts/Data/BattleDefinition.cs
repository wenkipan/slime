namespace SlimeBottle.Data;

public sealed class BattleDefinition
{
	public double TargetSize { get; init; }
	public IReadOnlyList<string> Hazards { get; init; } = [];
}
