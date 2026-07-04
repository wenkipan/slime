using SlimeBottle.Actions;
using SlimeBottle.Flow;

namespace SlimeBottle.Hooks;

public enum TurnBoundary
{
	TurnStart,
	TurnEndBeforeHazard,
	TurnEndAfterHazard,
	StatusPhase
}

public interface IActionInterceptor
{
	void OnBeforeAction(GameAction action, ActionContext context) { }
	void OnAfterAction(GameAction action, ActionContext context) { }
	void OnTurnBoundary(TurnBoundary boundary, ActionContext context) { }
}
