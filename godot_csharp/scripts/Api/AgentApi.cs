using Godot;
using SlimeBottle.Content;
using SlimeBottle.Data;
using SlimeBottle.Flow;
using SlimeBottle.Runtime;
using SlimeBottle.Serialization;
using System.Globalization;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace SlimeBottle.Api;

public sealed class AgentApi
{
	public const string Marker = "SLIME_API_JSON ";
	private static readonly Regex NumberRegex = new(@"-?\d+(?:\.\d+)?", RegexOptions.Compiled);

	private readonly Func<GameEngine> _engineFactory;
	private readonly string[] _args;
	private readonly List<Dictionary<string, object?>> _actionResults = [];
	private readonly List<string> _errors = [];
	private GameEngine _engine = null!;

	public AgentApi(Func<GameEngine> engineFactory, IEnumerable<string> args)
	{
		_engineFactory = engineFactory;
		_args = args.ToArray();
	}

	public int Run()
	{
		_engine = _engineFactory();
		try
		{
			OpenInitialState();
			var actionsPath = ArgValue("api-actions");
			if (!string.IsNullOrWhiteSpace(actionsPath))
				ExecuteActionsFile(actionsPath);

			var savePath = ArgValue("api-save");
			if (!string.IsNullOrWhiteSpace(savePath))
				SaveState(savePath);
		}
		catch (Exception ex)
		{
			_errors.Add(ex.Message);
			GD.PushError(ex.ToString());
		}

		EmitPayload();
		_engine.Free();
		return _errors.Count == 0 ? 0 : 1;
	}

	private void OpenInitialState()
	{
		var loadPath = ArgValue("api-load");
		if (!string.IsNullOrWhiteSpace(loadPath) && File.Exists(HostPath(loadPath)))
		{
			LoadState(loadPath);
			return;
		}

		_engine.StartNewRun(ArgInt("seed", 42));
		var battleNumber = ArgInt("battle", 1);
		if (battleNumber > 1)
			_engine.StartBattle(Math.Max(0, battleNumber - 1));
	}

	private void LoadState(string path)
	{
		var json = File.ReadAllText(HostPath(path));
		_engine.LoadState(StableSnapshot.Import(_engine.Content, json));
	}

	private void SaveState(string path)
	{
		var hostPath = HostPath(path);
		var directory = Path.GetDirectoryName(hostPath);
		if (!string.IsNullOrWhiteSpace(directory))
			Directory.CreateDirectory(directory);
		File.WriteAllText(hostPath, StableSnapshot.ToJson(_engine.State));
	}

	private void ExecuteActionsFile(string path)
	{
		using var document = JsonDocument.Parse(File.ReadAllText(HostPath(path)));
		ExecuteActions(document.RootElement, _actionResults, true);
	}

	private void ExecuteActions(JsonElement root, List<Dictionary<string, object?>> results, bool reportGlobalErrors)
	{
		if (root.ValueKind == JsonValueKind.Object && root.TryGetProperty("actions", out var nestedActions))
		{
			ExecuteActions(nestedActions, results, reportGlobalErrors);
			return;
		}
		if (root.ValueKind == JsonValueKind.Array)
		{
			foreach (var action in root.EnumerateArray())
				results.Add(ExecuteAction(action, reportGlobalErrors));
			return;
		}
		if (root.ValueKind == JsonValueKind.Object)
			results.Add(ExecuteAction(root, reportGlobalErrors));
	}

	private Dictionary<string, object?> ExecuteAction(JsonElement action, bool reportGlobalErrors)
	{
		var type = ReadString(action, "type", "snapshot");
		try
		{
			return type switch
			{
				"snapshot" => Ok(type, "snapshot", new Dictionary<string, object?>
				{
					["state"] = PublicState(),
					["snapshot"] = StableSnapshot.Export(_engine.State),
					["state_hash"] = StableSnapshot.Hash(_engine.State)
				}),
				"legal_actions" => Ok(type, "legal actions", new Dictionary<string, object?> { ["legal_actions"] = LegalActions() }),
				"restart" => ExecuteRestart(action),
				"select" => ExecuteSelect(action),
				"play" => ExecutePlay(action),
				"end" or "end_round" => ExecuteEnd(type),
				"choose_reward" or "reward" => ExecuteReward(type, action),
				"skip_reward" => ExecuteSkipReward(type),
				"back_reward" or "return_reward" => ExecuteBackReward(type),
				"batch_eval" => ExecuteBatchEval(type, action),
				"batch_eval_states" => ExecuteBatchEvalStates(type, action),
				_ => Fail(type, $"unknown action type: {type}", reportGlobalErrors)
			};
		}
		catch (Exception ex)
		{
			return Fail(type, ex.Message, reportGlobalErrors);
		}
	}

	private Dictionary<string, object?> ExecuteRestart(JsonElement action)
	{
		var seed = ReadInt(action, "seed", ArgInt("seed", 42));
		_engine.StartNewRun(seed);
		var battleNumber = ReadInt(action, "battle", ArgInt("battle", 1));
		if (battleNumber > 1)
			_engine.StartBattle(Math.Max(0, battleNumber - 1));
		return Ok("restart", $"restarted seed {seed}");
	}

	private Dictionary<string, object?> ExecuteSelect(JsonElement action)
	{
		var slimeId = ReadInt(action, "slime_id", ReadInt(action, "target", -1));
		if (_engine.State.FindSlime(slimeId) == null)
			return Fail("select", $"slime not found: {slimeId}", true);
		_engine.State.SelectedSlimeId = slimeId;
		return Ok("select", $"selected slime #{slimeId}");
	}

	private Dictionary<string, object?> ExecutePlay(JsonElement action)
	{
		var cardName = ReadString(action, "card");
		if (TryProperty(action, "index", out var indexValue) && indexValue.ValueKind == JsonValueKind.Number)
		{
			var index = indexValue.GetInt32();
			if (index < 0 || index >= _engine.State.Hand.Count)
				return Fail("play", $"hand index out of range: {index}", true);
			cardName = _engine.State.Hand.Cards[index].Name;
		}
		if (string.IsNullOrWhiteSpace(cardName))
			return Fail("play", "play action needs card or index", true);

		var target = ReadInt(action, "target", ReadInt(action, "slime_id", -1));
		var targetB = ReadInt(action, "target_b", ReadInt(action, "secondary_target", -1));
		var status = ReadString(action, "status", ReadString(action, "status_choice"));
		var count = ReadInt(action, "count", ReadInt(action, "discard_count", -1));
		var ok = _engine.PlayCard(cardName, target, targetB, status, count);
		return ok ? Ok("play", $"played {cardName}") : Fail("play", $"could not play {cardName}", true);
	}

	private Dictionary<string, object?> ExecuteEnd(string type)
	{
		var ok = _engine.EndPlayerPhase();
		return ok ? Ok(type, "ended round") : Fail(type, "could not end round", true);
	}

	private Dictionary<string, object?> ExecuteReward(string type, JsonElement action)
	{
		var index = FindRewardIndex(action);
		if (index < 0)
			return Fail(type, "reward choice not found", true);
		var label = _engine.State.RewardChoices[index].Label;
		var ok = _engine.ChooseReward(index);
		return ok ? Ok(type, $"chose reward {label}") : Fail(type, $"could not choose reward {index}", true);
	}

	private Dictionary<string, object?> ExecuteSkipReward(string type)
	{
		var ok = _engine.SkipReward();
		return ok ? Ok(type, "skipped reward") : Fail(type, "could not skip reward", true);
	}

	private Dictionary<string, object?> ExecuteBackReward(string type)
	{
		var ok = _engine.BackReward();
		return ok ? Ok(type, "returned reward") : Fail(type, "could not return reward", true);
	}

	private Dictionary<string, object?> ExecuteBatchEval(string type, JsonElement action)
	{
		var baseline = StableSnapshot.ToJson(_engine.State);
		var evaluations = new List<Dictionary<string, object?>>();
		var branches = BatchArray(action, "branches") ?? BatchArray(action, "action_batches") ?? BatchArray(action, "actions");
		if (branches == null)
			return Fail(type, "batch_eval needs branches/actions", true);

		try
		{
			foreach (var branch in branches.Value.EnumerateArray())
			{
				RestoreFromJson(baseline);
				var branchResults = new List<Dictionary<string, object?>>();
				ExecuteActions(branch, branchResults, false);
				evaluations.Add(new Dictionary<string, object?>
				{
					["ok"] = branchResults.All(result => result.TryGetValue("ok", out var ok) && ok is true),
					["actions"] = branchResults,
					["score"] = EvaluateCurrentState(),
					["state_hash"] = StableSnapshot.Hash(_engine.State),
					["state"] = PublicState()
				});
			}
		}
		finally
		{
			RestoreFromJson(baseline);
		}

		return Ok(type, $"evaluated {evaluations.Count} branches", new Dictionary<string, object?> { ["evaluations"] = evaluations });
	}

	private Dictionary<string, object?> ExecuteBatchEvalStates(string type, JsonElement action)
	{
		if (!TryProperty(action, "states", out var states) || states.ValueKind != JsonValueKind.Array)
			return Fail(type, "batch_eval_states needs states", true);
		var baseline = StableSnapshot.ToJson(_engine.State);
		var evaluations = new List<Dictionary<string, object?>>();
		try
		{
			foreach (var stateElement in states.EnumerateArray())
			{
				_engine.LoadState(StableSnapshot.Import(_engine.Content, stateElement));
				evaluations.Add(new Dictionary<string, object?>
				{
					["score"] = EvaluateCurrentState(),
					["state_hash"] = StableSnapshot.Hash(_engine.State),
					["state"] = PublicState()
				});
			}
		}
		finally
		{
			RestoreFromJson(baseline);
		}
		return Ok(type, $"evaluated {evaluations.Count} states", new Dictionary<string, object?> { ["evaluations"] = evaluations });
	}

	private int FindRewardIndex(JsonElement action)
	{
		if (!_engine.State.AwaitingReward)
			return -1;

		var desiredNumber = ReadInt(action, "number_index", int.MinValue);
		var desiredDelta = ReadInt(action, "delta", int.MinValue);
		var cardName = ReadString(action, "card");
		var rewardType = ReadString(action, "reward_type", ReadString(action, "kind", ReadString(action, "type_filter")));

		if (TryProperty(action, "index", out var indexValue) && indexValue.ValueKind == JsonValueKind.Number)
		{
			var index = indexValue.GetInt32();
			if (RewardChoiceMatches(index, cardName, rewardType, desiredNumber, desiredDelta))
				return index;
			var choice = index >= 0 && index < _engine.State.RewardChoices.Count ? _engine.State.RewardChoices[index] : null;
			if (choice?.Card != null)
				cardName = choice.Card.Name;
		}

		for (var i = 0; i < _engine.State.RewardChoices.Count; i++)
		{
			if (RewardChoiceMatches(i, cardName, rewardType, desiredNumber, desiredDelta))
				return i;
		}
		return -1;
	}

	private bool RewardChoiceMatches(int index, string cardName, string rewardType, int desiredNumber, int desiredDelta)
	{
		if (index < 0 || index >= _engine.State.RewardChoices.Count)
			return false;
		var choice = _engine.State.RewardChoices[index];
		if (!string.IsNullOrWhiteSpace(cardName) && choice.Card?.Name != cardName && choice.Label != cardName)
			return false;
		if (!string.IsNullOrWhiteSpace(rewardType) && !RewardKindMatches(choice.Kind, rewardType))
			return false;
		if (desiredNumber != int.MinValue && choice.NumberIndex != desiredNumber)
			return false;
		if (desiredDelta != int.MinValue && choice.Delta != desiredDelta)
			return false;
		return true;
	}

	private List<Dictionary<string, object?>> LegalActions()
	{
		if (_engine.State.GameOver)
			return [];
		return _engine.State.AwaitingReward ? LegalRewardActions() : LegalCombatActions();
	}

	private List<Dictionary<string, object?>> LegalCombatActions()
	{
		var result = new List<Dictionary<string, object?>>();
		var state = _engine.State;
		var canPlay = state.PlaysThisRound < state.MaxPlaysThisRound;
		for (var index = 0; index < state.Hand.Cards.Count && canPlay; index++)
		{
			var card = state.Hand.Cards[index];
			var baseAction = new Dictionary<string, object?>
			{
				["type"] = "play",
				["index"] = index,
				["card"] = card.Name,
				["label"] = $"打出 {card.Name}"
			};
			switch (card.Definition.TargetMode)
			{
				case CardTargetMode.None:
					AppendCountVariants(result, baseAction, card);
					break;
				case CardTargetMode.Single:
					foreach (var slime in state.Slimes.OrderBy(slime => slime.Id))
						AppendCountVariants(result, WithTarget(baseAction, slime.Id, -1, ""), card);
					break;
				case CardTargetMode.State:
					foreach (var slime in state.Slimes.OrderBy(slime => slime.Id))
					{
						var statuses = slime.Statuses.Keys.OrderBy(name => name, StringComparer.Ordinal).ToArray();
						if (statuses.Length == 0)
							result.Add(WithTarget(baseAction, slime.Id, -1, ""));
						foreach (var status in statuses)
							result.Add(WithTarget(baseAction, slime.Id, -1, status));
					}
					break;
				case CardTargetMode.Pair:
					foreach (var primary in state.Slimes.OrderBy(slime => slime.Id))
					foreach (var secondary in state.Slimes.OrderBy(slime => slime.Id))
					{
						if (primary.Id == secondary.Id)
							continue;
						var statuses = card.BaseName == "基因剥离"
							? primary.Statuses.Keys.OrderBy(name => name, StringComparer.Ordinal).DefaultIfEmpty("").ToArray()
							: new[] { "" };
						foreach (var status in statuses)
							result.Add(WithTarget(baseAction, primary.Id, secondary.Id, status));
					}
					break;
			}
		}
		if (state.Hand.Count > 0)
			result.Add(new Dictionary<string, object?> { ["type"] = "end_round", ["label"] = "结束回合" });
		return result;
	}

	private List<Dictionary<string, object?>> LegalRewardActions()
	{
		var result = new List<Dictionary<string, object?>>();
		for (var i = 0; i < _engine.State.RewardChoices.Count; i++)
		{
			var choice = _engine.State.RewardChoices[i];
			if (!RewardChoiceIsActionable(choice))
				continue;
			var action = new Dictionary<string, object?>
			{
				["type"] = "choose_reward",
				["index"] = i,
				["kind"] = RewardKindName(choice.Kind),
				["label"] = choice.Label
			};
			if (choice.Card != null)
				action["card"] = choice.Card.Name;
			if (choice.NumberIndex >= 0)
				action["number_index"] = choice.NumberIndex;
			if (choice.Delta != 0)
				action["delta"] = choice.Delta;
			result.Add(action);
		}
		if (_engine.State.RewardStage is not ("type" or "random_event_result"))
			result.Add(new Dictionary<string, object?> { ["type"] = "back_reward", ["label"] = "返回" });
		result.Add(new Dictionary<string, object?> { ["type"] = "skip_reward", ["label"] = "跳过奖励" });
		return result;
	}

	private bool RewardChoiceIsActionable(RewardChoice choice)
	{
		return choice.Kind switch
		{
			RewardKind.ShopCard or RewardKind.ShopRemoveCard or RewardKind.ShopRefresh => _engine.State.Gold >= choice.Price && !choice.Sold,
			RewardKind.ShopRemoveService => _engine.State.Gold >= choice.Price,
			_ => true
		};
	}

	private void AppendCountVariants(List<Dictionary<string, object?>> result, Dictionary<string, object?> action, CardInstance card)
	{
		switch (card.BaseName)
		{
			case "复仇":
				var maxCount = Math.Min(Math.Max(_engine.State.Slimes.Count, 1), 5);
				for (var count = 1; count <= maxCount; count++)
				{
					var variant = CopyAction(action);
					variant["count"] = count;
					variant["label"] = $"{action["label"]} / x{count}";
					result.Add(variant);
				}
				break;
			case "诀别礼":
				var remainingAfterPlay = Math.Max(0, _engine.State.Hand.Count - 1);
				if (remainingAfterPlay <= 0)
				{
					result.Add(action);
					break;
				}
				for (var count = 1; count <= remainingAfterPlay; count++)
				{
					var variant = CopyAction(action);
					variant["count"] = count;
					variant["discard_count"] = count;
					variant["label"] = $"{action["label"]} / 弃{count}";
					result.Add(variant);
				}
				break;
			default:
				result.Add(action);
				break;
		}
	}

	private static Dictionary<string, object?> WithTarget(Dictionary<string, object?> source, int primary, int secondary, string status)
	{
		var action = CopyAction(source);
		action["target"] = primary;
		action["label"] = $"{source["label"]} -> #{primary}";
		if (secondary > 0)
		{
			action["target_b"] = secondary;
			action["label"] = $"{action["label"]} / #{secondary}";
		}
		if (!string.IsNullOrWhiteSpace(status))
		{
			action["status"] = status;
			action["label"] = $"{action["label"]} / {status}";
		}
		return action;
	}

	private SortedDictionary<string, object?> PublicState()
	{
		var state = _engine.State;
		return new SortedDictionary<string, object?>(StringComparer.Ordinal)
		{
			["awaiting_reward"] = state.AwaitingReward,
			["battle"] = state.CurrentBattleIndex + 1,
			["current_battle_index"] = state.CurrentBattleIndex,
			["current_round"] = state.CurrentRound,
			["deck_count"] = state.DrawPile.Count,
			["discard"] = state.DiscardPile.Cards.Select(card => card.Name).ToList(),
			["discard_count"] = state.DiscardPile.Count,
			["draw"] = state.DrawPile.Cards.Select(card => card.Name).ToList(),
			["exhaust"] = state.ExhaustPile.Cards.Select(card => card.Name).ToList(),
			["game_over"] = state.GameOver,
			["gold"] = state.Gold,
			["hand"] = state.Hand.Cards.Select((card, index) => PublicCard(card.Definition, state.PlaysThisRound >= state.MaxPlaysThisRound, index)).ToList(),
			["max_plays_this_round"] = state.MaxPlaysThisRound,
			["max_rounds"] = _engine.Config.MaxRounds,
			["plays_this_round"] = state.PlaysThisRound,
			["recent_log"] = state.EventLog.TakeLast(12).ToList(),
			["result"] = state.EventLog.LastOrDefault() ?? "",
			["reward_choices"] = PublicRewardChoices(),
			["reward_context_tag"] = state.RewardContextTag,
			["reward_events_remaining"] = state.RewardEventsRemaining,
			["reward_stage"] = state.RewardStage,
			["round_hazards"] = state.RoundHazards.ToList(),
			["run_deck"] = state.RunDeckNames.Select(name => _engine.Content.TryCard(name)?.Name ?? name).ToList(),
			["score"] = EvaluateCurrentState(),
			["selected_slime_id"] = state.SelectedSlimeId,
			["skip_status_next"] = state.SkipStatusNext,
			["slime_count"] = state.Slimes.Count,
			["slimes"] = state.Slimes.OrderBy(slime => slime.Id).Select(PublicSlime).ToList(),
			["starting_slime_size_bonus"] = state.StartingSlimeSizeBonus,
			["starting_slime_statuses"] = state.StartingSlimeStatuses.OrderBy(entry => entry.Key, StringComparer.Ordinal).ToDictionary(entry => entry.Key, entry => entry.Value, StringComparer.Ordinal),
			["state_hash"] = StableSnapshot.Hash(state),
			["target_size"] = state.TargetSize,
			["total_size"] = state.TotalSize,
			["upcoming_negative"] = PublicCard(_engine.Content.Hazard(state.UpcomingHazard), false, -1)
		};
	}

	private List<Dictionary<string, object?>> PublicRewardChoices()
	{
		var result = new List<Dictionary<string, object?>>();
		for (var i = 0; i < _engine.State.RewardChoices.Count; i++)
		{
			var choice = _engine.State.RewardChoices[i];
			var item = new Dictionary<string, object?>
			{
				["index"] = i,
				["kind"] = RewardKindName(choice.Kind),
				["name"] = choice.Label,
				["description"] = choice.Description,
				["tag"] = choice.Tag,
				["price"] = choice.Price,
				["affordable"] = _engine.State.Gold >= choice.Price,
				["sold"] = choice.Sold,
				["deck_index"] = choice.DeckIndex,
				["number_index"] = choice.NumberIndex,
				["delta"] = choice.Delta,
				["gold"] = choice.Gold,
				["upgrade_kind"] = choice.UpgradeKind,
				["status"] = choice.Status,
				["amount"] = choice.Amount,
				["size_amount"] = choice.SizeAmount
			};
			if (choice.Card != null)
			{
				item["card_name"] = choice.Card.Name;
				item["card"] = PublicCard(choice.Card, false, -1);
				foreach (var entry in PublicCard(choice.Card, false, i))
					item.TryAdd(entry.Key, entry.Value);
			}
			result.Add(item);
		}
		return result;
	}

	private static Dictionary<string, object?> PublicCard(CardDefinition card, bool disabled, int index)
	{
		return new Dictionary<string, object?>
		{
			["index"] = index,
			["name"] = card.Name,
			["description"] = PublicCardDescription(card),
			["target_mode"] = TargetModeName(card.TargetMode),
			["family"] = card.Archetype,
			["rarity"] = card.Rarity,
			["tags"] = card.Tags.ToList(),
			["exhaust"] = card.Exhausts,
			["disabled"] = disabled
		};
	}

	private static string PublicCardDescription(CardDefinition card)
	{
		var matches = NumberRegex.Matches(card.Description);
		if (matches.Count == 0)
			return card.Description;

		var builder = new StringBuilder();
		var cursor = 0;
		for (var i = 0; i < matches.Count; i++)
		{
			var match = matches[i];
			builder.Append(card.Description[cursor..match.Index]);
			var fallback = double.TryParse(match.Value, NumberStyles.Float, CultureInfo.InvariantCulture, out var parsed)
				? parsed
				: 0.0;
			builder.Append(FormatNumber(card.NumberAt(i, fallback)));
			cursor = match.Index + match.Length;
		}
		builder.Append(card.Description[cursor..]);
		return builder.ToString();
	}

	private static string FormatNumber(double value)
	{
		return Math.Abs(value % 1.0) < 0.000001
			? ((int)Math.Round(value)).ToString(CultureInfo.InvariantCulture)
			: value.ToString("0.##", CultureInfo.InvariantCulture);
	}

	private static SortedDictionary<string, object?> PublicSlime(SlimeState slime)
	{
		return new SortedDictionary<string, object?>(StringComparer.Ordinal)
		{
			["id"] = slime.Id,
			["size"] = slime.Size,
			["statuses"] = slime.Statuses.OrderBy(entry => entry.Key, StringComparer.Ordinal).ToDictionary(entry => entry.Key, entry => entry.Value, StringComparer.Ordinal),
			["status_cooldowns"] = slime.StatusCooldowns.OrderBy(entry => entry.Key, StringComparer.Ordinal).ToDictionary(entry => entry.Key, entry => entry.Value, StringComparer.Ordinal),
			["used_status_this_battle"] = slime.UsedStatusThisBattle.OrderBy(name => name, StringComparer.Ordinal).ToList(),
			["used_status_this_round"] = slime.UsedStatusThisRound.OrderBy(name => name, StringComparer.Ordinal).ToList()
		};
	}

	private double EvaluateCurrentState()
	{
		var state = _engine.State;
		var target = Math.Max(state.TargetSize, 1.0);
		var score = 1000.0 * state.TotalSize / target;
		score += state.Gold * 1.5;
		score += state.Slimes.Count * 3.0;
		score += Math.Max(0, _engine.Config.MaxRounds - state.CurrentRound) * 8.0;
		foreach (var slime in state.Slimes)
		{
			score += slime.StatusLevel("光合作用") * 8.0;
			score += slime.StatusLevel("同化") * 6.0;
			score += slime.StatusLevel("迅捷") * 5.0;
			score += slime.StatusLevel("牺牲") * 3.0;
			score -= slime.StatusLevel("腐蚀") * 8.0;
			score -= slime.StatusLevel("寄生") * 4.0;
			score -= slime.StatusLevel("饥饿") * 4.0;
			score -= slime.StatusLevel("过敏") * 6.0;
		}
		if (state.AwaitingReward)
			score += 100000.0;
		if (state.GameOver)
			score += state.TotalSize >= state.TargetSize ? 200000.0 : -100000.0;
		return score;
	}

	private void RestoreFromJson(string snapshotJson)
	{
		_engine.LoadState(StableSnapshot.Import(_engine.Content, snapshotJson));
	}

	private void EmitPayload()
	{
		var payload = new SortedDictionary<string, object?>(StringComparer.Ordinal)
		{
			["ok"] = _errors.Count == 0,
			["errors"] = _errors.ToList(),
			["actions"] = _actionResults,
			["legal_actions"] = LegalActions(),
			["score"] = EvaluateCurrentState(),
			["state"] = PublicState(),
			["state_hash"] = StableSnapshot.Hash(_engine.State)
		};
		GD.Print($"{Marker}{JsonSerializer.Serialize(payload, StableSnapshot.JsonOptions)}");
	}

	private Dictionary<string, object?> Ok(string type, string message, Dictionary<string, object?>? extra = null)
	{
		var result = new Dictionary<string, object?>
		{
			["ok"] = true,
			["type"] = type,
			["message"] = message
		};
		if (extra != null)
		{
			foreach (var entry in extra)
				result[entry.Key] = entry.Value;
		}
		return result;
	}

	private Dictionary<string, object?> Fail(string type, string message, bool reportGlobalErrors)
	{
		if (reportGlobalErrors)
			_errors.Add(message);
		return new Dictionary<string, object?>
		{
			["ok"] = false,
			["type"] = type,
			["message"] = message
		};
	}

	private JsonElement? BatchArray(JsonElement root, string key)
	{
		return TryProperty(root, key, out var value) && value.ValueKind == JsonValueKind.Array ? value : null;
	}

	private string? ArgValue(string name)
	{
		var full = $"--{name}";
		var prefix = $"{full}=";
		foreach (var arg in _args)
		{
			if (arg.StartsWith(prefix, StringComparison.Ordinal))
				return arg[prefix.Length..];
		}
		return null;
	}

	private int ArgInt(string name, int fallback)
	{
		var raw = ArgValue(name);
		return int.TryParse(raw, out var value) ? value : fallback;
	}

	private static string HostPath(string path)
	{
		return path.StartsWith("res://", StringComparison.Ordinal) ? ProjectSettings.GlobalizePath(path) : path;
	}

	private static bool RewardKindMatches(RewardKind kind, string raw)
	{
		var query = NormalizeToken(raw);
		var current = NormalizeToken(kind.ToString());
		if (query == current || query == NormalizeToken(RewardKindName(kind)))
			return true;
		return query switch
		{
			"gain" => kind is RewardKind.GainPack or RewardKind.GainCard,
			"upgrade" => kind is RewardKind.UpgradePack or RewardKind.UpgradeCard,
			"remove" => kind is RewardKind.RemovePack or RewardKind.RemoveCard,
			"shop" => kind is RewardKind.Shop or RewardKind.ShopCard or RewardKind.ShopRemoveService or RewardKind.ShopRemoveCard or RewardKind.ShopRefresh or RewardKind.ShopLeave,
			"slimeupgrade" => kind is RewardKind.SlimeUpgradePack or RewardKind.SlimeUpgrade,
			"random" or "randomevent" => kind == RewardKind.RandomEvent,
			"gold" => kind == RewardKind.Gold,
			"skip" => kind == RewardKind.Skip,
			_ => false
		};
	}

	private static string RewardKindName(RewardKind kind)
	{
		return kind switch
		{
			RewardKind.GainPack => "gain_pack",
			RewardKind.GainCard => "gain_card",
			RewardKind.UpgradePack => "upgrade_pack",
			RewardKind.UpgradeCard => "upgrade_card",
			RewardKind.RemovePack => "remove_pack",
			RewardKind.RemoveCard => "remove_card",
			RewardKind.Shop => "shop",
			RewardKind.ShopCard => "shop_card",
			RewardKind.ShopRemoveService => "shop_remove_service",
			RewardKind.ShopRemoveCard => "shop_remove_card",
			RewardKind.ShopRefresh => "shop_refresh",
			RewardKind.ShopLeave => "shop_leave",
			RewardKind.SlimeUpgradePack => "slime_upgrade_pack",
			RewardKind.SlimeUpgrade => "slime_upgrade",
			RewardKind.RandomEvent => "random_event",
			RewardKind.Gold => "gold",
			RewardKind.Skip => "skip",
			_ => NormalizeToken(kind.ToString())
		};
	}

	private static string TargetModeName(CardTargetMode mode)
	{
		return mode switch
		{
			CardTargetMode.Single => "single",
			CardTargetMode.Pair => "pair",
			CardTargetMode.State => "state",
			_ => "none"
		};
	}

	private static string NormalizeToken(string value)
	{
		return value.Replace("_", "", StringComparison.Ordinal)
			.Replace("-", "", StringComparison.Ordinal)
			.Replace(" ", "", StringComparison.Ordinal)
			.ToLowerInvariant();
	}

	private static Dictionary<string, object?> CopyAction(Dictionary<string, object?> source)
	{
		return new Dictionary<string, object?>(source, StringComparer.Ordinal);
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
}
