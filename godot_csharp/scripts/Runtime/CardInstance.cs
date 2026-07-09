using SlimeBottle.Data;

namespace SlimeBottle.Runtime;

public sealed class CardInstance
{
	public CardInstance(int instanceId, CardDefinition definition)
	{
		InstanceId = instanceId;
		Definition = definition;
	}

	public int InstanceId { get; }
	public CardDefinition Definition { get; }
	public Dictionary<int, double> NumberOverrides { get; } = new();

	public string Name => Definition.Name;
	public string SerializedName => Definition.SerializedName;
	public string BaseName => Definition.Id;
	public bool Exhausts => Definition.Exhausts;

	public double NumberAt(int index, double fallback)
	{
		if (NumberOverrides.TryGetValue(index, out var value))
			return value;
		return Definition.NumberAt(index, fallback);
	}

	public bool HasNumberAt(int index)
	{
		return NumberOverrides.ContainsKey(index) || Definition.NumberOverrides.ContainsKey(index);
	}
}
