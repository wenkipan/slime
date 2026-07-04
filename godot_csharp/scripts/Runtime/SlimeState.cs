namespace SlimeBottle.Runtime;

public sealed class SlimeState
{
	private static readonly HashSet<string> NonStackingStatuses = new(StringComparer.Ordinal)
	{
		"硬化", "胃袋", "成长", "基因克隆", "灵感", "遗产", "蒲公英", "突触", "巨无霸",
		"近朱者赤", "幽灵", "膨胀爆发", "易碎", "回响", "不稳定",
		"援军", "胃口", "细胞膜", "回馈", "肥沃核心", "不稳定增殖", "膨压", "消化液",
		"胚胎池", "独居优势", "分泌物", "迟缓代谢", "连击触媒", "淬炼", "首餐",
		"沉淀物", "低温储藏", "代谢", "过量培养", "杂质培养", "整备", "蜂群思维",
		"过度汲取", "激素失调", "献祭召唤", "暴食奖励", "狂暴倒数", "迟缓巨兽",
		"克隆实验", "净化仪式", "弃牌爆破", "献祭图腾",
	};

	public int Id { get; init; }
	public double Size { get; set; }
	public Dictionary<string, int> Statuses { get; } = new();
	public Dictionary<string, int> StatusCooldowns { get; } = new();
	public HashSet<string> UsedStatusThisRound { get; } = new();
	public HashSet<string> UsedStatusThisBattle { get; } = new();

	public int StatusLevel(string status)
	{
		return Statuses.TryGetValue(status, out var level) ? level : 0;
	}

	public int StatusLayerCount()
	{
		var total = 0;
		foreach (var value in Statuses.Values)
			total += value;
		return total;
	}

	public int StatusKindCount()
	{
		return Statuses.Count;
	}

	public bool HasStatus(string status)
	{
		return StatusLevel(status) > 0;
	}

	public void AddStatus(string status, int amount)
	{
		if (amount <= 0)
			return;

		Statuses[status] = NonStackingStatuses.Contains(status) ? 1 : StatusLevel(status) + amount;
	}

	public static bool StatusCanStack(string status)
	{
		return !NonStackingStatuses.Contains(status);
	}

	public bool RemoveOneStatus(string? preferred = null)
	{
		if (Statuses.Count == 0)
			return false;

		var status = preferred;
		if (string.IsNullOrWhiteSpace(status) || !Statuses.ContainsKey(status))
			status = Statuses.Keys.OrderBy(name => name, StringComparer.Ordinal).First();

		Statuses[status] -= 1;
		if (Statuses[status] <= 0)
			Statuses.Remove(status);
		return true;
	}

	public Dictionary<string, int> CopyStatuses()
	{
		return Statuses.ToDictionary(entry => entry.Key, entry => entry.Value);
	}
}
