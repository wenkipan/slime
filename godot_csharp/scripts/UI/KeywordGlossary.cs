using System;
using System.Collections.Generic;
using System.Linq;
using SlimeBottle.Data;
using SlimeBottle.Runtime;

public static class KeywordGlossary
{
	public const string TooltipGlossaryHeader = "词条说明";

	private readonly record struct Entry(string Term, string Definition, string[] Aliases);

	private static readonly Entry[] Entries =
	[
		E("size", "史莱姆体积。总 size 达到关卡目标即可撑破瓶子。"),
		E("count", "当前场上的史莱姆数量。"),
		E("增长", "使 size 增加；会触发“增长时”的状态效果。"),
		E("分裂", "把一个史莱姆拆成多份，size 分摊，状态层数尽量分配给子体。"),
		E("吞噬", "A 获得 B 的 size 和状态，B 被消灭；硬化目标不能被吞噬。"),
		E("创造", "生成新的史莱姆个体。"),
		E("消灭", "移除史莱姆；死亡时状态可能触发。", "死亡"),
		E("消耗", "打出后进入消耗堆，本场战斗不再回到抽牌堆或弃牌堆。"),
		E("弃置", "把手牌放入弃牌堆。", "丢弃", "弃掉"),
		E("抽牌", "从抽牌堆获得手牌；抽牌堆为空时会尝试洗入弃牌堆。", "抽一张", "抽2张", "抽等同"),
		E("运转", "与抽牌、弃牌、从牌堆打出等牌序操作相关的 tag。"),
		E("状态", "史莱姆身上的词条；带数字的状态表示层数。"),
		E("注入", "给史莱姆添加状态；硬化会阻止新增状态。", "获得状态", "携带"),
		E("冷却", "该状态在冷却结束前不会再次触发。"),

		E("光合作用", "增长时，额外增长等同层数的 size。"),
		E("牺牲", "死亡时，所有史莱姆增长等同层数的 size。"),
		E("寄生", "状态阶段：自身 size -层数，并创造 1 个 size1 个体。"),
		E("饥饿", "状态阶段：吞噬若干最小个体；若没有可吞噬目标，自身 size -3×剩余层数。"),
		E("肥胖", "被吞噬时，创造 1 个 size 等同层数的个体。"),
		E("同化", "创造个体时，自身增长等同层数的 size。"),
		E("迅捷", "通过出牌效果每抽 1 张牌，自身增长等同层数的 size。"),
		E("成长", "增长时，随机一个可叠加状态 +1 层。"),
		E("基因克隆", "分裂时，子体完整继承原本的全部状态。"),
		E("遗产", "死亡时，把自身全部状态复制给 1 个随机史莱姆。"),
		E("挽歌", "每当有单位死亡，自身增长等同层数的 size。"),
		E("胃袋", "吞噬时，自身获得肥胖1。"),
		E("灵感", "增长时，每回合首次触发会抽 1 张牌。"),
		E("碎片", "分裂时，额外创造若干 size1 个体。"),
		E("腐蚀", "状态阶段：自身 size -层数。"),
		E("贪婪", "吞噬带状态的个体时，自身增长等同层数的 size。"),
		E("过敏", "每当获得新的其他状态，自身 size -层数。"),
		E("洁净", "身上少于 3 种状态时，增长会额外增加等同层数的 size。"),
		E("硬化", "无法携带更多状态，也无法被吞噬。"),
		E("蒲公英", "受到负面状态时，改为创造 1 个 size1 个体承接该负面状态。"),
		E("传染", "状态阶段：随机把自身 1 个状态复制给另一个史莱姆。"),
		E("巨无霸", "size 大于 30 时，增长额外提供 50% 效果。"),
		E("回响", "下一个作用于此史莱姆的效果触发两次，然后移除此状态。"),
		E("不稳定", "增长效果提高；触发数次后移除并分裂。"),

		E("援军", "回合开始时若场上只有 1 个史莱姆，创造 1 个 size2、牺牲2 的个体。"),
		E("胃口", "被吞噬时抽牌，数量等同层数。"),
		E("细胞膜", "死亡时，随机史莱姆增长若干次 size1。"),
		E("回馈", "每打出 1 张消耗牌，随机史莱姆增长 size1。"),
		E("肥沃核心", "每回合首次获得其他状态时，自身增长 size2。"),
		E("不稳定增殖", "每回合首次创造个体时，额外创造 1 个半 size 的同状态个体。"),
		E("膨压", "第 5 回合开始时，带状态个体按自身总层数增长。"),
		E("消化液", "吞噬无状态个体时，自身增长 size2。"),
		E("胚胎池", "状态阶段结束后，创造 1 个 size1 个体。"),
		E("独居优势", "回合开始时若场上只有 1 个史莱姆，抽 1 张牌。"),
		E("分泌物", "每回合首次抽牌时，随机个体获得牺牲1。"),
		E("迟缓代谢", "状态阶段结束时，若本回合没有增长过，所有史莱姆增长 size1。"),
		E("连击触媒", "连续打出同名牌时，每回合首次创造 1 个 size1、牺牲1 的个体。"),
		E("淬炼", "每失去 1 层状态，自身增长 size1。"),
		E("首餐", "每回合首次打出吞噬牌后，使吞噬者增长 size2。"),
		E("沉淀物", "状态阶段结束时若本回合没有创造过个体，随机个体获得光合作用1。"),
		E("低温储藏", "状态阶段结束时，若自身只有低温储藏层数，则增长 size6。"),
		E("代谢", "状态阶段结束时，若本回合出牌不超过 3 张，所有史莱姆增长 size1。"),
		E("过量培养", "单次增长至少 6 时，每回合首次额外增长 size2。"),
		E("杂质培养", "状态阶段结束时，若自身至少 3 种状态，增长 size3。"),
		E("整备", "第 4 回合开始时，所有 size≥8 的史莱姆增长 size2。"),
		E("蜂群思维", "状态阶段结束时，每个 size1 个体使最大史莱姆增长 size2。"),
		E("过度汲取", "携带者状态效果被压制；抽牌上限 +2。"),
		E("激素失调", "每回合首次增长牌效果翻倍。"),
		E("献祭召唤", "每当有单位死亡，创造 1 个 size1 个体。"),
		E("暴食奖励", "状态阶段结束时，若本回合发生过吞噬，创造 1 个 size5 个体。"),
		E("狂暴倒数", "增长牌额外翻倍，但战斗回合上限 -1。"),
		E("迟缓巨兽", "回合开始时若场上只有 1 个史莱姆，本回合抽牌数 -1。"),
		E("克隆实验", "每场战斗首次打出创造牌时，额外结算 1 次。"),
		E("净化仪式", "每当任意史莱姆失去状态层数，抽等量牌。"),
		E("弃牌爆破", "每弃置 1 张牌，随机史莱姆增长 size2。"),
		E("献祭图腾", "获得时附带牺牲3；第 1 回合抽牌上限 -2。"),
	];

	public static string AppendCardTooltip(string baseText, CardDefinition definition)
	{
		var searchText = string.Join("\n", new[] { definition.Name, definition.Description, string.Join("\n", definition.Tags) });
		var terms = definition.Tags.Concat(definition.Exhausts ? ["消耗"] : Array.Empty<string>());
		return AppendGlossary(baseText, MatchingLines(searchText, terms, 7));
	}

	public static string AppendSlimeTooltip(string baseText, SlimeState slime)
	{
		var terms = slime.Statuses.Keys.Concat(["状态"]);
		return AppendGlossary(baseText, MatchingLines("", terms, 10));
	}

	private static string AppendGlossary(string baseText, IReadOnlyList<string> lines)
	{
		if (lines.Count == 0)
			return baseText;
		return $"{baseText}\n\n{TooltipGlossaryHeader}\n{string.Join("\n", lines)}";
	}

	private static IReadOnlyList<string> MatchingLines(string searchText, IEnumerable<string> explicitTerms, int maxEntries)
	{
		var terms = explicitTerms.Where(term => !string.IsNullOrWhiteSpace(term)).ToHashSet(StringComparer.Ordinal);
		var lines = new List<string>();
		foreach (var entry in Entries)
		{
			if (!Matches(entry, searchText, terms))
				continue;
			lines.Add($"{entry.Term}：{entry.Definition}");
			if (lines.Count >= maxEntries)
				break;
		}
		return lines;
	}

	private static bool Matches(Entry entry, string searchText, HashSet<string> explicitTerms)
	{
		if (explicitTerms.Contains(entry.Term) || entry.Aliases.Any(explicitTerms.Contains))
			return true;
		if (ContainsTerm(searchText, entry.Term))
			return true;
		return entry.Aliases.Any(alias => ContainsTerm(searchText, alias));
	}

	private static bool ContainsTerm(string text, string term)
	{
		return text.Contains(term, term == "size" || term == "count" ? StringComparison.OrdinalIgnoreCase : StringComparison.Ordinal);
	}

	private static Entry E(string term, string definition, params string[] aliases)
	{
		return new Entry(term, definition, aliases);
	}
}
