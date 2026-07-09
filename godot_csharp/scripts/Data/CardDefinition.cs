using Godot;

namespace SlimeBottle.Data;

public enum CardTargetMode
{
	None,
	Single,
	Pair,
	State
}

[GlobalClass]
public partial class CardDefinition : Resource
{
	[Export] public string Id { get; set; } = "";
	[Export] public string DisplayName { get; set; } = "";
	[Export] public string StorageName { get; set; } = "";
	[Export(PropertyHint.MultilineText)] public string Description { get; set; } = "";
	[Export] public string Rarity { get; set; } = "普通";
	[Export] public string Archetype { get; set; } = "";
	[Export] public string[] Tags { get; set; } = [];
	[Export] public CardTargetMode TargetMode { get; set; } = CardTargetMode.None;
	[Export] public bool Exhausts { get; set; }
	[Export] public bool IsHazard { get; set; }
	public int UpgradeCount { get; set; }
	public Dictionary<int, double> NumberOverrides { get; } = new();

	public string Name => string.IsNullOrWhiteSpace(DisplayName) ? Id : DisplayName;
	public string SerializedName => string.IsNullOrWhiteSpace(StorageName) ? Name : StorageName;

	public double NumberAt(int index, double fallback)
	{
		return NumberOverrides.TryGetValue(index, out var value) ? value : fallback;
	}

	public CardDefinition CloneVariant(string displayName, string storageName, int upgradeCount)
	{
		var clone = new CardDefinition
		{
			Id = Id,
			DisplayName = displayName,
			StorageName = storageName,
			Description = Description,
			Rarity = Rarity,
			Archetype = Archetype,
			Tags = Tags.ToArray(),
			TargetMode = TargetMode,
			Exhausts = Exhausts,
			IsHazard = IsHazard,
			UpgradeCount = upgradeCount
		};
		foreach (var entry in NumberOverrides)
			clone.NumberOverrides[entry.Key] = entry.Value;
		return clone;
	}

	public bool HasTag(string tag)
	{
		foreach (var current in Tags)
		{
			if (current == tag)
				return true;
		}

		return false;
	}
}
