using Godot;
using SlimeBottle.Data;
using System.Globalization;
using System.Text.RegularExpressions;

namespace SlimeBottle.Content;

public sealed class ContentDatabase
{
	public Dictionary<string, CardDefinition> Cards { get; } = new(StringComparer.Ordinal);
	public Dictionary<string, CardDefinition> Hazards { get; } = new(StringComparer.Ordinal);

	public CardDefinition Card(string name)
	{
		if (!Cards.TryGetValue(name, out var definition) && !TryRebuildUpgradedVariant(name, out definition))
			throw new InvalidOperationException($"Card definition not found: {name}");
		return definition!;
	}

	public CardDefinition Hazard(string name)
	{
		if (!Hazards.TryGetValue(name, out var definition))
			definition = EnsureHazard(name, "");
		return definition;
	}

	public CardDefinition? TryCard(string name)
	{
		if (!Cards.TryGetValue(name, out var definition))
			TryRebuildUpgradedVariant(name, out definition);
		return definition;
	}

	public static ContentDatabase Load(GameRulesConfig config)
	{
		var database = new ContentDatabase();
		database.LoadCards(config.CardCsvPath);
		database.LoadHazards(config.DebuffCsvPath);
		foreach (var hazard in config.NegativeDeck)
			database.EnsureHazard(hazard, "");
		database.EnsureHazard("空", "本回合负面卡为空。");
		return database;
	}

	public static IReadOnlyList<BattleDefinition> LoadBattles(string path)
	{
		var globalPath = ProjectSettings.GlobalizePath(path);
		if (!File.Exists(globalPath))
			return [];

		var battles = new List<BattleDefinition>();
		double? currentTarget = null;
		var hazards = new List<string>();
		foreach (var rawLine in File.ReadAllLines(globalPath))
		{
			var line = rawLine.Trim();
			if (line.StartsWith("## ", StringComparison.Ordinal) && double.TryParse(line[3..].Trim(), out var target))
			{
				Flush();
				currentTarget = target;
				continue;
			}

			var match = Regex.Match(line, @"^\d+\.\s*(.+)$");
			if (match.Success)
				hazards.Add(match.Groups[1].Value.Trim());
		}
		Flush();
		return battles;

		void Flush()
		{
			if (currentTarget is null)
				return;
			battles.Add(new BattleDefinition
			{
				TargetSize = currentTarget.Value,
				Hazards = hazards.ToList()
			});
			hazards.Clear();
		}
	}

	private void LoadCards(string path)
	{
		foreach (var row in LoadRows(path))
		{
			if (row.Length == 0 || row[0].StartsWith("####", StringComparison.Ordinal))
				break;
			if (row.Length < 2)
				continue;

			var name = row[0].Trim();
			if (string.IsNullOrWhiteSpace(name))
				continue;

			var description = row.ElementAtOrDefault(1)?.Trim() ?? "";
			var rarity = row.ElementAtOrDefault(2)?.Trim() ?? "普通";
			var tags = CardMetadata.SplitTags(row.ElementAtOrDefault(3) ?? "");
			var definition = new CardDefinition
			{
				Id = name,
				DisplayName = name,
				StorageName = name,
				Description = description,
				Rarity = string.IsNullOrWhiteSpace(rarity) ? "普通" : rarity,
				Archetype = tags.FirstOrDefault() ?? "",
				Tags = tags,
				TargetMode = CardMetadata.TargetModeFor(name, description, false),
				Exhausts = description.Contains("消耗", StringComparison.Ordinal),
				IsHazard = false
			};
			PopulateNumbers(definition);
			Cards[name] = definition;
		}
	}

	private void LoadHazards(string path)
	{
		foreach (var row in LoadRows(path))
		{
			if (row.Length == 0 || row[0].StartsWith("####", StringComparison.Ordinal))
				break;
			if (row.Length < 1)
				continue;

			var name = row[0].Trim();
			var description = row.ElementAtOrDefault(1)?.Trim() ?? "";
			if (string.IsNullOrWhiteSpace(name))
				continue;

			EnsureHazard(name, description);
			if (name.EndsWith('x'))
			{
				var prefix = name[..^1];
				foreach (var amount in new[] { 1, 2, 3, 4, 6, 8 })
					EnsureHazard($"{prefix}{amount}", description.Replace("x", amount.ToString(), StringComparison.Ordinal));
			}
		}
	}

	private CardDefinition EnsureHazard(string name, string description)
	{
		if (Hazards.TryGetValue(name, out var existing))
		{
			if (!string.IsNullOrWhiteSpace(description) && string.IsNullOrWhiteSpace(existing.Description))
				existing.Description = description;
			return existing;
		}

		var definition = new CardDefinition
		{
			Id = name,
			DisplayName = name,
			StorageName = name,
			Description = description,
			Rarity = "负面",
			Archetype = "负面",
			Tags = ["负面"],
			TargetMode = CardTargetMode.None,
			Exhausts = false,
			IsHazard = true
		};
		Hazards[name] = definition;
		return definition;
	}

	public CardDefinition CreateUpgradedVariant(CardDefinition source, int numberIndex, int delta)
	{
		var current = source.NumberAt(numberIndex, 0.0);
		var next = Math.Max(0.0, current + delta);
		var actualDelta = next - current;
		if (Math.Abs(actualDelta) < 0.000001)
			return source;

		var upgradeCount = Math.Max(0, source.UpgradeCount) + 1;
		var displayName = $"{source.Id}[+{upgradeCount}]";
		var variant = source.CloneVariant(displayName, "", upgradeCount);
		variant.NumberOverrides[numberIndex] = next;
		variant.StorageName = BuildUpgradedStorageName(variant);
		Cards[variant.SerializedName] = variant;
		Cards[displayName] = variant;
		return variant;
	}

	private bool TryRebuildUpgradedVariant(string name, out CardDefinition? definition)
	{
		definition = null;
		if (TryRebuildDetailedUpgradedVariant(name, out definition))
			return true;

		var firstBracket = name.IndexOf('[', StringComparison.Ordinal);
		if (firstBracket <= 0)
			return false;

		var baseName = name[..firstBracket];
		if (!Cards.TryGetValue(baseName, out var current))
			return false;

		var suffix = name[firstBracket..];
		var matches = Regex.Matches(suffix, @"\[(\d+)([+-]\d+(?:\.\d+)?)\]");
		if (matches.Count == 0 || string.Concat(matches.Select(match => match.Value)) != suffix)
			return false;

		foreach (Match match in matches)
		{
			var numberIndex = int.Parse(match.Groups[1].Value, CultureInfo.InvariantCulture) - 1;
			var delta = int.Parse(match.Groups[2].Value, CultureInfo.InvariantCulture);
			if (numberIndex < 0)
				return false;
			current = CreateUpgradedVariant(current, numberIndex, delta);
		}

		definition = current;
		current.StorageName = name;
		Cards[name] = definition;
		return true;
	}

	private bool TryRebuildDetailedUpgradedVariant(string name, out CardDefinition? definition)
	{
		definition = null;
		var match = Regex.Match(name, @"^(.+)\[\+(\d+)\]\{([^}]*)\}$");
		if (!match.Success)
			return false;

		var baseName = match.Groups[1].Value;
		if (!Cards.TryGetValue(baseName, out var source))
			return false;

		var upgradeCount = int.Parse(match.Groups[2].Value, CultureInfo.InvariantCulture);
		var displayName = $"{source.Id}[+{upgradeCount}]";
		var variant = source.CloneVariant(displayName, name, upgradeCount);
		var payload = match.Groups[3].Value;
		if (!string.IsNullOrWhiteSpace(payload))
		{
			foreach (var piece in payload.Split(';', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries))
			{
				var valueMatch = Regex.Match(piece, @"^(\d+)=(-?\d+(?:\.\d+)?)$");
				if (!valueMatch.Success)
					return false;
				var numberIndex = int.Parse(valueMatch.Groups[1].Value, CultureInfo.InvariantCulture) - 1;
				var value = double.Parse(valueMatch.Groups[2].Value, CultureInfo.InvariantCulture);
				if (numberIndex < 0)
					return false;
				variant.NumberOverrides[numberIndex] = value;
			}
		}

		definition = variant;
		Cards[name] = variant;
		Cards[displayName] = variant;
		return true;
	}

	private string BuildUpgradedStorageName(CardDefinition variant)
	{
		if (!Cards.TryGetValue(variant.Id, out var source))
			return variant.Name;

		var changes = variant.NumberOverrides
			.OrderBy(entry => entry.Key)
			.Where(entry => Math.Abs(entry.Value - source.NumberAt(entry.Key, entry.Value)) > 0.000001)
			.Select(entry => $"{entry.Key + 1}={FormatNumber(entry.Value)}")
			.ToList();
		return $"{variant.Id}[+{variant.UpgradeCount}]{{{string.Join(";", changes)}}}";
	}

	private static void PopulateNumbers(CardDefinition definition)
	{
		var matches = Regex.Matches(definition.Description, @"-?\d+(?:\.\d+)?");
		for (var i = 0; i < matches.Count; i++)
		{
			if (double.TryParse(matches[i].Value, out var value))
				definition.NumberOverrides[i] = value;
		}
	}

	private static string FormatNumber(double value)
	{
		return Math.Abs(value % 1.0) < 0.000001
			? ((int)Math.Round(value)).ToString(CultureInfo.InvariantCulture)
			: value.ToString("0.######", CultureInfo.InvariantCulture);
	}

	private static List<string[]> LoadRows(string godotPath)
	{
		var path = ProjectSettings.GlobalizePath(godotPath);
		if (!File.Exists(path))
			throw new FileNotFoundException($"Content file not found: {godotPath}", path);
		return CsvRows.Parse(File.ReadAllText(path));
	}
}
