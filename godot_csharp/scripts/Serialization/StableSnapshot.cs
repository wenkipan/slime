using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.Encodings.Web;
using System.Text.Json;
using SlimeBottle.Content;
using SlimeBottle.Data;
using SlimeBottle.Runtime;

namespace SlimeBottle.Serialization;

public static class StableSnapshot
{
	public static readonly JsonSerializerOptions JsonOptions = new()
	{
		Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
		WriteIndented = false
	};

	public static SortedDictionary<string, object?> Export(GameState state)
	{
		return new SortedDictionary<string, object?>(StringComparer.Ordinal)
		{
			["awaiting_reward"] = state.AwaitingReward,
			["consume_triggers_this_round"] = state.ConsumeTriggersThisRound,
			["current_battle_index"] = state.CurrentBattleIndex,
			["current_round"] = state.CurrentRound,
			["discard"] = state.DiscardPile.Names(),
			["draw"] = state.DrawPile.Names(),
			["event_log"] = state.EventLog.ToList(),
			["exhaust"] = state.ExhaustPile.Names(),
			["game_over"] = state.GameOver,
			["gold"] = state.Gold,
			["hand"] = state.Hand.Names(),
			["hazard_pile"] = state.HazardPile.Names(),
			["last_played_card_name"] = state.LastPlayedCardName,
			["max_plays_this_round"] = state.MaxPlaysThisRound,
			["next_card_instance_id"] = state.NextCardInstanceId,
			["next_slime_id"] = state.NextSlimeId,
			["plays_this_round"] = state.PlaysThisRound,
			["reward_choices"] = state.RewardChoices.Select(RewardToObject).ToList(),
			["reward_stage"] = state.RewardStage,
			["reward_context_tag"] = state.RewardContextTag,
			["reward_events_remaining"] = state.RewardEventsRemaining,
			["rng"] = RngToObject(state.Rng),
			["round_hazards"] = state.RoundHazards.ToList(),
			["run_deck"] = state.RunDeckNames.ToList(),
			["seed"] = state.Seed,
			["selected_slime_id"] = state.SelectedSlimeId,
			["shop_choices"] = state.ShopChoices.Select(RewardToObject).ToList(),
			["shop_refresh_count"] = state.ShopRefreshCount,
			["shop_remove_count"] = state.ShopRemoveCount,
			["skip_status_next"] = state.SkipStatusNext,
			["slow_beast_active_ids"] = state.SlowBeastActiveIds.OrderBy(id => id).ToList(),
			["slimes"] = state.Slimes.OrderBy(slime => slime.Id).Select(SlimeToObject).ToList(),
			["slimes_created_this_round"] = state.SlimesCreatedThisRound,
			["slimes_died_this_round"] = state.SlimesDiedThisRound,
			["slimes_grew_this_round"] = state.SlimesGrewThisRound,
			["starting_slime_size_bonus"] = state.StartingSlimeSizeBonus,
			["starting_slime_statuses"] = StringIntDictionaryToObject(state.StartingSlimeStatuses),
			["target_size"] = state.TargetSize,
			["total_size"] = state.TotalSize,
			["upcoming_hazard"] = state.UpcomingHazard
		};
	}

	public static string ToJson(GameState state)
	{
		return JsonSerializer.Serialize(Export(state), JsonOptions);
	}

	public static GameState Import(ContentDatabase content, string json)
	{
		using var document = JsonDocument.Parse(json);
		return Import(content, document.RootElement);
	}

	public static GameState Import(ContentDatabase content, JsonElement root)
	{
		if (root.ValueKind == JsonValueKind.Object && root.TryGetProperty("state", out var nestedState) && nestedState.ValueKind == JsonValueKind.Object)
			root = nestedState;
		if (root.ValueKind != JsonValueKind.Object)
			throw new InvalidOperationException("state snapshot must be a JSON object.");

		var state = new GameState
		{
			Seed = ReadInt(root, "seed"),
			CurrentRound = ReadInt(root, "current_round"),
			CurrentBattleIndex = ReadInt(root, "current_battle_index"),
			TargetSize = ReadDouble(root, "target_size"),
			Gold = ReadInt(root, "gold"),
			RewardEventsRemaining = ReadInt(root, "reward_events_remaining"),
			RewardStage = ReadString(root, "reward_stage", "type"),
			RewardContextTag = ReadString(root, "reward_context_tag"),
			GameOver = ReadBool(root, "game_over"),
			AwaitingReward = ReadBool(root, "awaiting_reward"),
			SkipStatusNext = ReadBool(root, "skip_status_next"),
			PlaysThisRound = ReadInt(root, "plays_this_round"),
			MaxPlaysThisRound = ReadInt(root, "max_plays_this_round", int.MaxValue),
			SlimesDiedThisRound = ReadInt(root, "slimes_died_this_round"),
			SlimesGrewThisRound = ReadBool(root, "slimes_grew_this_round"),
			SlimesCreatedThisRound = ReadBool(root, "slimes_created_this_round"),
			ConsumeTriggersThisRound = ReadInt(root, "consume_triggers_this_round"),
			UpcomingHazard = ReadString(root, "upcoming_hazard", "空"),
			LastPlayedCardName = ReadString(root, "last_played_card_name"),
			SelectedSlimeId = ReadInt(root, "selected_slime_id", -1),
			NextSlimeId = ReadInt(root, "next_slime_id", 1),
			NextCardInstanceId = ReadInt(root, "next_card_instance_id", 1),
			StartingSlimeSizeBonus = ReadDouble(root, "starting_slime_size_bonus")
		};

		state.Rng.Initialize(state.Seed);
		RestoreRng(state, root);
		ReadStringList(root, "round_hazards", state.RoundHazards);
		ReadStringList(root, "run_deck", state.RunDeckNames);
		ReadStringList(root, "event_log", state.EventLog);
		foreach (var cardName in state.RunDeckNames)
			content.Card(cardName);
		ReadStringIntDictionary(root, "starting_slime_statuses", state.StartingSlimeStatuses);
		ReadIntSet(root, "slow_beast_active_ids", state.SlowBeastActiveIds);
		ReadSlimes(root, state);

		var instanceId = 1;
		instanceId = ReadPile(root, "draw", state.DrawPile, content, false, instanceId);
		instanceId = ReadPile(root, "hand", state.Hand, content, false, instanceId);
		instanceId = ReadPile(root, "discard", state.DiscardPile, content, false, instanceId);
		instanceId = ReadPile(root, "exhaust", state.ExhaustPile, content, false, instanceId);
		instanceId = ReadPile(root, "hazard_pile", state.HazardPile, content, true, instanceId);
		state.NextCardInstanceId = Math.Max(state.NextCardInstanceId, instanceId);

		ReadRewards(root, "reward_choices", state.RewardChoices, content);
		ReadRewards(root, "shop_choices", state.ShopChoices, content);
		return state;
	}

	public static string ToStableString(object? value)
	{
		return value switch
		{
			null => "null",
			string text => Quote(text),
			bool flag => flag ? "true" : "false",
			int number => number.ToString(CultureInfo.InvariantCulture),
			long number => number.ToString(CultureInfo.InvariantCulture),
			ulong number => number.ToString(CultureInfo.InvariantCulture),
			double number => number.ToString("0.######", CultureInfo.InvariantCulture),
			float number => number.ToString("0.######", CultureInfo.InvariantCulture),
			IDictionary<string, object?> dictionary => DictionaryToStableString(dictionary),
			IEnumerable<string> strings => "[" + string.Join(",", strings.Select(Quote)) + "]",
			IEnumerable<int> ints => "[" + string.Join(",", ints.Select(item => item.ToString(CultureInfo.InvariantCulture))) + "]",
			IEnumerable<object?> list => "[" + string.Join(",", list.Select(ToStableString)) + "]",
			_ => Quote(value.ToString() ?? "")
		};
	}

	public static string Hash(GameState state)
	{
		var snapshot = Export(state);
		snapshot.Remove("event_log");
		var stable = ToStableString(snapshot);
		var bytes = SHA256.HashData(Encoding.UTF8.GetBytes(stable));
		return Convert.ToHexString(bytes).ToLowerInvariant();
	}

	private static SortedDictionary<string, object?> SlimeToObject(SlimeState slime)
	{
		return new SortedDictionary<string, object?>(StringComparer.Ordinal)
		{
			["id"] = slime.Id,
			["size"] = slime.Size,
			["status_cooldowns"] = slime.StatusCooldowns.OrderBy(entry => entry.Key, StringComparer.Ordinal).ToDictionary(entry => entry.Key, entry => (object?)entry.Value, StringComparer.Ordinal),
			["statuses"] = slime.Statuses.OrderBy(entry => entry.Key, StringComparer.Ordinal).ToDictionary(entry => entry.Key, entry => (object?)entry.Value, StringComparer.Ordinal),
			["used_status_this_battle"] = slime.UsedStatusThisBattle.OrderBy(name => name, StringComparer.Ordinal).ToList(),
			["used_status_this_round"] = slime.UsedStatusThisRound.OrderBy(name => name, StringComparer.Ordinal).ToList()
		};
	}

	private static SortedDictionary<string, object?> RewardToObject(RewardChoice choice)
	{
		return new SortedDictionary<string, object?>(StringComparer.Ordinal)
		{
			["card"] = choice.Card?.SerializedName ?? "",
			["amount"] = choice.Amount,
			["deck_index"] = choice.DeckIndex,
			["delta"] = choice.Delta,
			["description"] = choice.Description,
			["gold"] = choice.Gold,
			["kind"] = choice.Kind.ToString(),
			["label"] = choice.Label,
			["number_index"] = choice.NumberIndex,
			["price"] = choice.Price,
			["size_amount"] = choice.SizeAmount,
			["sold"] = choice.Sold,
			["status"] = choice.Status,
			["tag"] = choice.Tag,
			["upgrade_kind"] = choice.UpgradeKind
		};
	}

	private static SortedDictionary<string, object?> RngToObject(RunRngSet rngSet)
	{
		var result = new SortedDictionary<string, object?>(StringComparer.Ordinal);
		foreach (var entry in rngSet.Buckets.OrderBy(entry => entry.Key, StringComparer.Ordinal))
		{
			result[entry.Key] = new SortedDictionary<string, object?>(StringComparer.Ordinal)
			{
				["counter"] = entry.Value.Counter,
				["state"] = entry.Value.State
			};
		}
		return result;
	}

	private static SortedDictionary<string, object?> StringIntDictionaryToObject(IReadOnlyDictionary<string, int> dictionary)
	{
		return new SortedDictionary<string, object?>(dictionary.OrderBy(entry => entry.Key, StringComparer.Ordinal).ToDictionary(entry => entry.Key, entry => (object?)entry.Value, StringComparer.Ordinal), StringComparer.Ordinal);
	}

	private static int ReadPile(JsonElement root, string key, CardPileState pile, ContentDatabase content, bool hazard, int instanceId)
	{
		pile.Cards.Clear();
		if (!TryProperty(root, key, out var list) || list.ValueKind != JsonValueKind.Array)
			return instanceId;

		foreach (var item in list.EnumerateArray())
		{
			var name = item.GetString() ?? "";
			if (name == "")
				continue;
			var definition = hazard ? content.Hazard(name) : content.Card(name);
			pile.AddBottom(new CardInstance(instanceId++, definition));
		}
		return instanceId;
	}

	private static void ReadSlimes(JsonElement root, GameState state)
	{
		state.Slimes.Clear();
		if (!TryProperty(root, "slimes", out var slimes) || slimes.ValueKind != JsonValueKind.Array)
			return;

		foreach (var item in slimes.EnumerateArray())
		{
			if (item.ValueKind != JsonValueKind.Object)
				continue;
			var slime = new SlimeState
			{
				Id = ReadInt(item, "id"),
				Size = ReadDouble(item, "size")
			};
			ReadStringIntDictionary(item, "statuses", slime.Statuses);
			ReadStringIntDictionary(item, "status_cooldowns", slime.StatusCooldowns);
			ReadStringSet(item, "used_status_this_round", slime.UsedStatusThisRound);
			ReadStringSet(item, "used_status_this_battle", slime.UsedStatusThisBattle);
			state.Slimes.Add(slime);
		}
	}

	private static void RestoreRng(GameState state, JsonElement root)
	{
		if (!TryProperty(root, "rng", out var rng) || rng.ValueKind != JsonValueKind.Object)
			return;
		foreach (var bucket in rng.EnumerateObject())
		{
			var bucketState = ReadUInt64(bucket.Value, "state");
			var counter = ReadUInt64(bucket.Value, "counter");
			state.Rng.RestoreBucket(bucket.Name, bucketState, counter);
		}
	}

	private static void ReadRewards(JsonElement root, string key, List<RewardChoice> target, ContentDatabase content)
	{
		target.Clear();
		if (!TryProperty(root, key, out var list) || list.ValueKind != JsonValueKind.Array)
			return;

		foreach (var item in list.EnumerateArray())
		{
			if (item.ValueKind != JsonValueKind.Object)
				continue;
			var cardName = ReadString(item, "card");
			target.Add(new RewardChoice
			{
				Kind = Enum.TryParse<RewardKind>(ReadString(item, "kind"), out var kind) ? kind : RewardKind.Skip,
				Label = ReadString(item, "label"),
				Description = ReadString(item, "description"),
				Tag = ReadString(item, "tag"),
				Card = cardName == "" ? null : content.TryCard(cardName),
				DeckIndex = ReadInt(item, "deck_index", -1),
				NumberIndex = ReadInt(item, "number_index", -1),
				Delta = ReadInt(item, "delta", 1),
				Gold = ReadInt(item, "gold"),
				Price = ReadInt(item, "price"),
				Sold = ReadBool(item, "sold"),
				UpgradeKind = ReadString(item, "upgrade_kind"),
				Status = ReadString(item, "status"),
				Amount = ReadInt(item, "amount", 1),
				SizeAmount = ReadDouble(item, "size_amount")
			});
		}
	}

	private static void ReadStringList(JsonElement root, string key, ICollection<string> target)
	{
		target.Clear();
		if (!TryProperty(root, key, out var list) || list.ValueKind != JsonValueKind.Array)
			return;
		foreach (var item in list.EnumerateArray())
		{
			var value = item.GetString();
			if (!string.IsNullOrWhiteSpace(value))
				target.Add(value);
		}
	}

	private static void ReadStringSet(JsonElement root, string key, ISet<string> target)
	{
		target.Clear();
		if (!TryProperty(root, key, out var list) || list.ValueKind != JsonValueKind.Array)
			return;
		foreach (var item in list.EnumerateArray())
		{
			var value = item.GetString();
			if (!string.IsNullOrWhiteSpace(value))
				target.Add(value);
		}
	}

	private static void ReadIntSet(JsonElement root, string key, ISet<int> target)
	{
		target.Clear();
		if (!TryProperty(root, key, out var list) || list.ValueKind != JsonValueKind.Array)
			return;
		foreach (var item in list.EnumerateArray())
		{
			if (item.ValueKind == JsonValueKind.Number)
				target.Add(item.GetInt32());
		}
	}

	private static void ReadStringIntDictionary(JsonElement root, string key, IDictionary<string, int> target)
	{
		target.Clear();
		if (!TryProperty(root, key, out var dictionary) || dictionary.ValueKind != JsonValueKind.Object)
			return;
		foreach (var entry in dictionary.EnumerateObject())
		{
			if (entry.Value.ValueKind == JsonValueKind.Number)
				target[entry.Name] = entry.Value.GetInt32();
		}
	}

	private static bool TryProperty(JsonElement root, string key, out JsonElement value)
	{
		if (root.ValueKind == JsonValueKind.Object && root.TryGetProperty(key, out value))
			return true;
		value = default;
		return false;
	}

	private static string ReadString(JsonElement root, string key, string fallback = "")
	{
		return TryProperty(root, key, out var value) && value.ValueKind == JsonValueKind.String ? value.GetString() ?? fallback : fallback;
	}

	private static int ReadInt(JsonElement root, string key, int fallback = 0)
	{
		if (!TryProperty(root, key, out var value) || value.ValueKind != JsonValueKind.Number)
			return fallback;
		return value.TryGetInt32(out var integer) ? integer : (int)Math.Round(value.GetDouble());
	}

	private static ulong ReadUInt64(JsonElement root, string key, ulong fallback = 0)
	{
		if (!TryProperty(root, key, out var value) || value.ValueKind != JsonValueKind.Number)
			return fallback;
		return value.TryGetUInt64(out var integer) ? integer : (ulong)Math.Max(0.0, value.GetDouble());
	}

	private static double ReadDouble(JsonElement root, string key, double fallback = 0.0)
	{
		return TryProperty(root, key, out var value) && value.ValueKind == JsonValueKind.Number ? value.GetDouble() : fallback;
	}

	private static bool ReadBool(JsonElement root, string key, bool fallback = false)
	{
		return TryProperty(root, key, out var value) && (value.ValueKind == JsonValueKind.True || value.ValueKind == JsonValueKind.False) ? value.GetBoolean() : fallback;
	}

	private static string DictionaryToStableString(IDictionary<string, object?> dictionary)
	{
		return "{" + string.Join(",", dictionary.OrderBy(entry => entry.Key, StringComparer.Ordinal).Select(entry => $"{Quote(entry.Key)}:{ToStableString(entry.Value)}")) + "}";
	}

	private static string Quote(string text)
	{
		return "\"" + text.Replace("\\", "\\\\", StringComparison.Ordinal).Replace("\"", "\\\"", StringComparison.Ordinal) + "\"";
	}
}
