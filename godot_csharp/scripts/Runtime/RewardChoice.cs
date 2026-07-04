using SlimeBottle.Data;

namespace SlimeBottle.Runtime;

public enum RewardKind
{
	GainPack,
	GainCard,
	UpgradePack,
	UpgradeCard,
	RemovePack,
	RemoveCard,
	Shop,
	ShopCard,
	ShopRemoveService,
	ShopRemoveCard,
	ShopRefresh,
	ShopLeave,
	SlimeUpgradePack,
	SlimeUpgrade,
	RandomEvent,
	Gold,
	Skip
}

public sealed class RewardChoice
{
	public RewardKind Kind { get; set; }
	public string Label { get; set; } = "";
	public string Description { get; set; } = "";
	public string Tag { get; set; } = "";
	public CardDefinition? Card { get; set; }
	public int DeckIndex { get; set; } = -1;
	public int NumberIndex { get; set; } = -1;
	public int Delta { get; set; } = 1;
	public int Gold { get; set; }
	public int Price { get; set; }
	public bool Sold { get; set; }
	public string UpgradeKind { get; set; } = "";
	public string Status { get; set; } = "";
	public int Amount { get; set; } = 1;
	public double SizeAmount { get; set; }
}
