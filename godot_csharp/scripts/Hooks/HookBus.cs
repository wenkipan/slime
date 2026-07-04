using SlimeBottle.Actions;
using SlimeBottle.Flow;

namespace SlimeBottle.Hooks;

public sealed class HookBus
{
	private readonly List<IActionInterceptor> _interceptors = [];

	public void Register(IActionInterceptor interceptor)
	{
		if (!_interceptors.Contains(interceptor))
			_interceptors.Add(interceptor);
	}

	public void Clear()
	{
		_interceptors.Clear();
	}

	public void Before(GameAction action, ActionContext context)
	{
		foreach (var interceptor in _interceptors)
		{
			interceptor.OnBeforeAction(action, context);
			if (action.Cancelled)
				return;
		}
	}

	public void After(GameAction action, ActionContext context)
	{
		foreach (var interceptor in _interceptors)
			interceptor.OnAfterAction(action, context);
	}

	public void TurnBoundary(TurnBoundary boundary, ActionContext context)
	{
		foreach (var interceptor in _interceptors)
			interceptor.OnTurnBoundary(boundary, context);
	}
}
