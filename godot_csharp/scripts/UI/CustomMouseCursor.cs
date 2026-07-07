using Godot;

internal static class CustomMouseCursor
{
	private const string CursorPath = "res://assets/cursors/slime_direction_cursor.svg";
	private const float SvgScale = 1.0f;

	private static readonly Vector2 Hotspot = new(3.2f, 3.2f);
	private static ImageTexture? _texture;

	public static void Apply()
	{
		if (!DisplayServer.HasFeature(DisplayServer.Feature.CustomCursorShape))
			return;

		var texture = _texture ??= LoadCursorTexture();
		if (texture == null)
			return;

		Input.SetCustomMouseCursor(texture, Input.CursorShape.Arrow, Hotspot);
		Input.SetCustomMouseCursor(texture, Input.CursorShape.PointingHand, Hotspot);
	}

	private static ImageTexture? LoadCursorTexture()
	{
		var svg = Godot.FileAccess.GetFileAsString(CursorPath);
		if (string.IsNullOrEmpty(svg))
		{
			GD.PushWarning($"无法加载鼠标 SVG：{CursorPath}");
			return null;
		}

		var image = new Image();
		var error = image.LoadSvgFromString(svg, SvgScale);
		if (error != Error.Ok)
		{
			GD.PushWarning($"鼠标 SVG 解析失败：{CursorPath} ({error})");
			return null;
		}

		return ImageTexture.CreateFromImage(image);
	}
}
