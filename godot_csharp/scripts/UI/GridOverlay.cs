using Godot;

public partial class GridOverlay : Control
{
	[Export] public bool DrawMinorGrid { get; set; } = true;
	[Export] public bool DrawMajorGrid { get; set; } = true;
	[Export] public bool DrawColumns { get; set; } = true;

	public override void _Ready()
	{
		MouseFilter = MouseFilterEnum.Ignore;
		Resized += QueueRedraw;
	}

	public override void _Input(InputEvent @event)
	{
		if (@event is not InputEventKey { Pressed: true, Echo: false, Keycode: Key.F9 })
			return;

		Visible = !Visible;
		QueueRedraw();
	}

	public override void _Draw()
	{
		var size = Size;
		if (size.X <= 0.0f || size.Y <= 0.0f)
			return;

		if (DrawMinorGrid)
			DrawGrid(size, UiTokens.Unit, new Color(0.45f, 0.95f, 1.0f, 0.12f), 1.0f);
		if (DrawMajorGrid)
			DrawGrid(size, UiTokens.Space.Xxl, new Color(0.55f, 1.0f, 0.70f, 0.22f), 1.0f);
		if (DrawColumns)
			DrawColumnGrid(size);
	}

	private void DrawGrid(Vector2 size, int step, Color color, float width)
	{
		for (var x = 0.0f; x <= size.X; x += step)
			DrawLine(new Vector2(x, 0.0f), new Vector2(x, size.Y), color, width);
		for (var y = 0.0f; y <= size.Y; y += step)
			DrawLine(new Vector2(0.0f, y), new Vector2(size.X, y), color, width);
	}

	private void DrawColumnGrid(Vector2 size)
	{
		var grid = UiLayoutMetrics.GridForViewport(size);
		var x = grid.Margin;
		var fill = new Color(0.95f, 0.80f, 0.22f, 0.08f);
		var edge = new Color(1.0f, 0.92f, 0.35f, 0.32f);

		for (var column = 0; column < 12; column++)
		{
			var rect = new Rect2(new Vector2(x, 0.0f), new Vector2(grid.ColumnWidth, size.Y));
			DrawRect(rect, fill, true);
			DrawLine(rect.Position, new Vector2(rect.Position.X, rect.End.Y), edge, 2.0f);
			DrawLine(new Vector2(rect.End.X, rect.Position.Y), rect.End, edge, 2.0f);
			x += grid.ColumnWidth + grid.Gutter;
		}
	}
}
