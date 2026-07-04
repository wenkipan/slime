using SlimeBottle.Data;

namespace SlimeBottle.Content;

public static class CardMetadata
{
	private static readonly Dictionary<string, CardTargetMode> TargetModes = new(StringComparer.Ordinal)
	{
		["分裂"] = CardTargetMode.Single,
		["甘露"] = CardTargetMode.None,
		["吞噬"] = CardTargetMode.Pair,
		["融合"] = CardTargetMode.None,
		["喂食"] = CardTargetMode.Single,
		["王冠"] = CardTargetMode.Single,
		["孤军"] = CardTargetMode.Single,
		["揉捏"] = CardTargetMode.Single,
		["砸砸"] = CardTargetMode.Single,
		["浇水"] = CardTargetMode.Single,
		["蜕皮"] = CardTargetMode.Single,
		["紧急避险"] = CardTargetMode.Single,
		["收割"] = CardTargetMode.None,
		["压榨培养"] = CardTargetMode.None,
		["置换反应"] = CardTargetMode.Pair,
		["超载"] = CardTargetMode.Single,
		["削肉"] = CardTargetMode.Single,
		["复仇"] = CardTargetMode.Single,
		["萌芽"] = CardTargetMode.None,
		["空瓶"] = CardTargetMode.None,
		["燃烧"] = CardTargetMode.None,
		["感染"] = CardTargetMode.State,
		["诱饵"] = CardTargetMode.None,
		["临终膨胀"] = CardTargetMode.Single,
		["遗嘱"] = CardTargetMode.None,
		["减肥"] = CardTargetMode.Single,
		["引爆"] = CardTargetMode.Single,
		["诀别礼"] = CardTargetMode.Single,
		["全军赴死"] = CardTargetMode.None,
		["异常转移"] = CardTargetMode.Single,
		["鲸落"] = CardTargetMode.None,
		["净化"] = CardTargetMode.None,
		["新生萌芽"] = CardTargetMode.None,
		["肥沃养分"] = CardTargetMode.None,
		["绿叶"] = CardTargetMode.Single,
		["抢掠"] = CardTargetMode.Pair,
		["暴饮暴食"] = CardTargetMode.Single,
		["空腹巨兽"] = CardTargetMode.Single,
		["适者生存"] = CardTargetMode.Single,
		["胃袋成长"] = CardTargetMode.Single,
		["分裂触媒"] = CardTargetMode.Single,
		["凝聚"] = CardTargetMode.Pair,
		["基因编程"] = CardTargetMode.Single,
		["基因剥离"] = CardTargetMode.Pair,
		["基因重组"] = CardTargetMode.Single,
		["镜像"] = CardTargetMode.Single,
		["开窍"] = CardTargetMode.Single,
		["传承"] = CardTargetMode.Single,
		["哀鸣"] = CardTargetMode.None,
		["解刨"] = CardTargetMode.Single,
		["同化大法"] = CardTargetMode.None,
		["急速"] = CardTargetMode.None,
		["基因链反应"] = CardTargetMode.None,
		["孢子爆发"] = CardTargetMode.Single
	};

	public static CardTargetMode TargetModeFor(string cardName, string description, bool isHazard)
	{
		if (isHazard)
			return CardTargetMode.None;
		if (TargetModes.TryGetValue(cardName, out var targetMode))
			return targetMode;
		if (description.Contains("指定1个目标吞噬1个目标", StringComparison.Ordinal) ||
		    description.Contains("另1个目标", StringComparison.Ordinal))
			return CardTargetMode.Pair;
		if (description.Contains("目标", StringComparison.Ordinal) || description.Contains("所选", StringComparison.Ordinal))
			return CardTargetMode.Single;
		return CardTargetMode.None;
	}

	public static string[] SplitTags(string raw)
	{
		return raw.Split([',', '，'], StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
	}
}
