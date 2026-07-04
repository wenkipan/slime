using SlimeBottle.Actions;
using SlimeBottle.Runtime;

namespace SlimeBottle.Flow;

public sealed class ActionContext
{
	public ActionContext(GameEngine engine, GameState state, ActionExecutor executor)
	{
		Engine = engine;
		State = state;
		Executor = executor;
	}

	public GameEngine Engine { get; }
	public GameState State { get; }
	public ActionExecutor Executor { get; }
	public CardInstance? Card { get; init; }
	public int PrimaryTargetId { get; init; } = -1;
	public int SecondaryTargetId { get; init; } = -1;
	public string StatusChoice { get; init; } = "";
	public int CountChoice { get; init; } = -1;
	public GameAction? CurrentAction { get; set; }
	public int LastIntResult { get; set; }
	public List<int> LastCreatedSlimeIds { get; } = [];

	public ActionContext ForCard(CardInstance? card, int primaryTargetId, int secondaryTargetId, string statusChoice = "", int countChoice = -1)
	{
		return new ActionContext(Engine, State, Executor)
		{
			Card = card,
			PrimaryTargetId = primaryTargetId,
			SecondaryTargetId = secondaryTargetId,
			StatusChoice = statusChoice,
			CountChoice = countChoice
		};
	}

	public ActionContext WithTargets(int primaryTargetId, int secondaryTargetId = -1)
	{
		return new ActionContext(Engine, State, Executor)
		{
			Card = Card,
			PrimaryTargetId = primaryTargetId,
			SecondaryTargetId = secondaryTargetId,
			StatusChoice = StatusChoice,
			CountChoice = CountChoice
		};
	}
}
