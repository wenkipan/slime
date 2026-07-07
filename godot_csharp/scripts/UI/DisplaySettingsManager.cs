using Godot;

public enum DisplayAspectSetting
{
	Auto,
	FourByThree,
	SixteenByTen,
	SixteenByNine,
	TwentyOneByNine
}

public partial class DisplaySettingsManager : Node
{
	private static readonly Vector2I FourByThreeSize = new(1680, 1260);
	private static readonly Vector2I SixteenByTenSize = new(1920, 1200);
	private static readonly Vector2I SixteenByNineSize = new(1920, 1080);
	private static readonly Vector2I TwentyOneByNineSize = new(2580, 1080);

	private const float MinSupportedRatio = 4.0f / 3.0f;
	private const float UltraWideRatio = 21.5f / 9.0f;

	[Export] public DisplayAspectSetting AspectSetting { get; set; } = DisplayAspectSetting.Auto;
	[Export] public bool StartFullscreen { get; set; } = false;
	[Export] public bool AllowWindowResize { get; set; } = true;
	[Export] public Vector2I MinWindowSize { get; set; } = new(1024, 720);

	private Window? _window;

	public override void _Ready()
	{
		_window = GetWindow();
		if (_window == null)
			return;

		CustomMouseCursor.Apply();
		DisplayServer.WindowSetMinSize(MinWindowSize);
		_window.Unresizable = !AllowWindowResize;
		_window.Connect(Viewport.SignalName.SizeChanged, Callable.From(ApplyContentScale));
		SetFullscreen(StartFullscreen);
		ApplyContentScale();
	}

	public override void _Input(InputEvent @event)
	{
		if (@event is InputEventKey { Pressed: true, Echo: false, Keycode: Key.F11 })
		{
			ToggleFullscreen();
		}
	}

	public void ToggleFullscreen()
	{
		var isFullscreen = DisplayServer.WindowGetMode() == DisplayServer.WindowMode.Fullscreen;
		SetFullscreen(!isFullscreen);
	}

	public void SetFullscreen(bool fullscreen)
	{
		DisplayServer.WindowSetMode(fullscreen ? DisplayServer.WindowMode.Fullscreen : DisplayServer.WindowMode.Windowed);
		ApplyContentScale();
	}

	public void SetAspectSetting(DisplayAspectSetting aspectSetting)
	{
		AspectSetting = aspectSetting;
		ApplyContentScale();
	}

	private void ApplyContentScale()
	{
		if (_window == null)
			return;

		if (AspectSetting != DisplayAspectSetting.Auto)
		{
			_window.ContentScaleAspect = Window.ContentScaleAspectEnum.Keep;
			_window.ContentScaleSize = SizeForAspect(AspectSetting);
			return;
		}

		var size = _window.Size;
		if (size.Y <= 0)
			size = SixteenByNineSize;

		var ratio = size.X / (float)size.Y;
		if (ratio > UltraWideRatio)
		{
			_window.ContentScaleAspect = Window.ContentScaleAspectEnum.KeepWidth;
			_window.ContentScaleSize = TwentyOneByNineSize;
		}
		else if (ratio < MinSupportedRatio)
		{
			_window.ContentScaleAspect = Window.ContentScaleAspectEnum.KeepHeight;
			_window.ContentScaleSize = FourByThreeSize;
		}
		else
		{
			_window.ContentScaleAspect = Window.ContentScaleAspectEnum.Expand;
			_window.ContentScaleSize = SixteenByNineSize;
		}
	}

	private static Vector2I SizeForAspect(DisplayAspectSetting aspectSetting)
	{
		return aspectSetting switch
		{
			DisplayAspectSetting.FourByThree => FourByThreeSize,
			DisplayAspectSetting.SixteenByTen => SixteenByTenSize,
			DisplayAspectSetting.SixteenByNine => SixteenByNineSize,
			DisplayAspectSetting.TwentyOneByNine => TwentyOneByNineSize,
			_ => SixteenByNineSize
		};
	}
}
