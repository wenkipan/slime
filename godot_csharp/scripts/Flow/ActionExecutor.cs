using SlimeBottle.Actions;
using SlimeBottle.Hooks;

namespace SlimeBottle.Flow;

public sealed class ActionExecutor
{
	private readonly HookBus _hooks;

	public ActionExecutor(HookBus hooks)
	{
		_hooks = hooks;
	}

	public void Execute(GameAction action, ActionContext context)
	{
		action.Cancelled = false;
		context.CurrentAction = action;
		_hooks.Before(action, context);
		if (action.Cancelled)
		{
			context.Engine.Log($"动作取消：{action}");
			return;
		}

		action.Execute(context);
		_hooks.After(action, context);
		context.Engine.NotifyActionExecuted(action.ToString());
	}

	public void ExecuteMany(IEnumerable<GameAction> actions, ActionContext context)
	{
		foreach (var action in actions)
			Execute(action, context);
	}

	public void NotifyBoundary(TurnBoundary boundary, ActionContext context)
	{
		_hooks.TurnBoundary(boundary, context);
	}
}
