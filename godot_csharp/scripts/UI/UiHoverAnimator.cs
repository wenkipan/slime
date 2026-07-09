using Godot;
using System.Collections.Generic;

public static class UiHoverAnimator
{
	private const float StandardHoverTiltDegrees = 15.0f;
	private const double HoverDuration = UiTokens.Motion.Normal;
	private const double ReturnDuration = UiTokens.Motion.Fast;
	private static readonly Dictionary<Control, Tween> ActiveTweens = [];

	public static void BindRightTilt(Control control, float degrees = StandardHoverTiltDegrees)
	{
		BindRightTilt(control, control, degrees);
	}

	public static void BindRightTilt(Control hoverSource, Control target, float degrees = StandardHoverTiltDegrees)
	{
		hoverSource.MouseEntered += () => AnimateRotation(target, degrees, HoverDuration, Tween.TransitionType.Cubic);
		hoverSource.MouseExited += () => AnimateRotation(target, 0.0f, ReturnDuration, Tween.TransitionType.Cubic);
	}

	public static void BindTextScale(Control hoverSource, Control textTarget, float hoverScale = 1.08f)
	{
		hoverSource.MouseEntered += () => AnimateScale(textTarget, Vector2.One * hoverScale, HoverDuration, Tween.TransitionType.Cubic);
		hoverSource.MouseExited += () => AnimateScale(textTarget, Vector2.One, ReturnDuration, Tween.TransitionType.Cubic);
	}

	public static void ResetScale(Control control)
	{
		AnimateScale(control, Vector2.One, ReturnDuration, Tween.TransitionType.Cubic);
	}

	public static void ResetRotation(Control control)
	{
		AnimateRotation(control, 0.0f, ReturnDuration, Tween.TransitionType.Cubic);
	}

	private static void AnimateRotation(Control control, float degrees, double duration, Tween.TransitionType transition)
	{
		PreparePivot(control);
		var tween = RestartTween(control);
		tween.TweenProperty(control, "rotation_degrees", degrees, duration)
			.SetTrans(transition)
			.SetEase(Tween.EaseType.Out);
	}

	private static void AnimateScale(Control control, Vector2 scale, double duration, Tween.TransitionType transition)
	{
		PreparePivot(control);
		var tween = RestartTween(control);
		tween.TweenProperty(control, "scale", scale, duration)
			.SetTrans(transition)
			.SetEase(Tween.EaseType.Out);
	}

	private static Tween RestartTween(Control owner)
	{
		if (ActiveTweens.TryGetValue(owner, out var previous))
			previous.Kill();

		var tween = owner.CreateTween();
		ActiveTweens[owner] = tween;
		tween.Finished += () =>
		{
			if (ActiveTweens.TryGetValue(owner, out var current) && current == tween)
				ActiveTweens.Remove(owner);
		};
		return tween;
	}

	private static void PreparePivot(Control control)
	{
		var size = control.Size;
		if (size.X <= 0.0f || size.Y <= 0.0f)
			size = control.CustomMinimumSize;
		control.PivotOffset = size * 0.5f;
	}
}
