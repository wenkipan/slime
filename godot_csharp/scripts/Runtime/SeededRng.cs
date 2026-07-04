namespace SlimeBottle.Runtime;

public sealed class SeededRng
{
	private const ulong FallbackState = 0x9E3779B97F4A7C15UL;

	public SeededRng(string name, ulong state)
	{
		Name = name;
		State = state == 0 ? FallbackState : state;
	}

	public string Name { get; }
	public ulong State { get; private set; }
	public ulong Counter { get; private set; }

	public uint NextUInt()
	{
		var x = State;
		x ^= x >> 12;
		x ^= x << 25;
		x ^= x >> 27;
		State = x;
		Counter++;
		return (uint)((x * 2685821657736338717UL) >> 32);
	}

	public int Range(int minInclusive, int maxInclusive)
	{
		if (maxInclusive < minInclusive)
			throw new ArgumentOutOfRangeException(nameof(maxInclusive));

		var span = (uint)(maxInclusive - minInclusive + 1);
		return minInclusive + (int)(NextUInt() % span);
	}

	public double Unit()
	{
		return NextUInt() / (double)uint.MaxValue;
	}

	public void Restore(ulong state, ulong counter)
	{
		State = state == 0 ? FallbackState : state;
		Counter = counter;
	}
}
