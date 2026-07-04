using SlimeBottle.Flow;

namespace SlimeBottle.Actions;

public abstract class GameAction
{
	public string ActionName { get; init; } = "";
	public bool Cancelled { get; set; }

	public abstract void Execute(ActionContext context);

	public override string ToString()
	{
		return string.IsNullOrWhiteSpace(ActionName) ? GetType().Name : ActionName;
	}
}

public enum TargetRef
{
	Primary,
	Secondary,
	Selected,
	Largest,
	Smallest,
	Explicit
}

public enum DeathCause
{
	Destroyed,
	Consumed,
	Hazard
}
