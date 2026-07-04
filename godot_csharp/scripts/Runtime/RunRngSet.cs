namespace SlimeBottle.Runtime;

public sealed class RunRngSet
{
	public const string Shuffle = "shuffle";
	public const string Reward = "reward";
	public const string Hazard = "hazard";
	public const string Effect = "effect";
	public const string Status = "status";

	private readonly Dictionary<string, SeededRng> _buckets = new(StringComparer.Ordinal);

	public void Initialize(int seed)
	{
		_buckets.Clear();
		Add(seed, Shuffle);
		Add(seed, Reward);
		Add(seed, Hazard);
		Add(seed, Effect);
		Add(seed, Status);
	}

	public SeededRng Bucket(string name)
	{
		if (!_buckets.TryGetValue(name, out var rng))
			throw new InvalidOperationException($"RNG bucket is not registered: {name}");
		return rng;
	}

	public void RestoreBucket(string name, ulong state, ulong counter)
	{
		if (!_buckets.TryGetValue(name, out var rng))
			_buckets[name] = rng = new SeededRng(name, state);
		rng.Restore(state, counter);
	}

	public IReadOnlyDictionary<string, SeededRng> Buckets => _buckets;

	private void Add(int seed, string name)
	{
		_buckets[name] = new SeededRng(name, HashSeed(seed, name));
	}

	private static ulong HashSeed(int seed, string name)
	{
		unchecked
		{
			ulong hash = 1469598103934665603UL;
			foreach (var b in BitConverter.GetBytes(seed))
			{
				hash ^= b;
				hash *= 1099511628211UL;
			}

			foreach (var ch in name)
			{
				hash ^= ch;
				hash *= 1099511628211UL;
			}

			return hash;
		}
	}
}
