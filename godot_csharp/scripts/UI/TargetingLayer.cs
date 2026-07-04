using Godot;
using SlimeBottle.Runtime;

public partial class TargetingLayer : Control, IUiPanel
{
	private Main _main = null!;

	public override void _Ready()
	{
		MouseFilter = MouseFilterEnum.Ignore;
		Visible = false;
	}

	public override void _Process(double delta)
	{
		if (Visible)
			QueueRedraw();
	}

	public override void _Draw()
	{
		if (_main == null)
			return;

		var pendingCard = _main.PendingCard();
		var origin = _main.PendingCardAimOrigin();
		if (pendingCard == null || origin == null)
			return;

		var toLocal = GetGlobalTransformWithCanvas().AffineInverse();
		var start = toLocal * origin.Value;
		var end = toLocal * GetGlobalMousePosition();
		var vector = end - start;
		if (vector.LengthSquared() < 16.0f)
			return;

		DrawLine(start, end, new Color(0.10f, 0.80f, 1.0f, 0.22f), 18.0f, true);
		DrawLine(start, end, new Color(0.32f, 0.92f, 1.0f, 0.68f), 7.0f, true);
		DrawLine(start, end, new Color(0.86f, 1.0f, 1.0f, 0.92f), 2.0f, true);
		DrawCircle(start, 12.0f, new Color(0.25f, 1.0f, 0.80f, 0.45f));
		DrawCircle(end, 8.0f, new Color(0.44f, 0.93f, 1.0f, 0.52f));

		var direction = vector.Normalized();
		var side = new Vector2(-direction.Y, direction.X);
		var arrowTip = end;
		var arrowBase = end - direction * 22.0f;
		var points = new Vector2[]
		{
			arrowTip,
			arrowBase + side * 9.0f,
			arrowBase - side * 9.0f
		};
		DrawColoredPolygon(points, new Color(0.70f, 0.98f, 1.0f, 0.72f));
	}

	public void InitializePanel(Main main)
	{
		_main = main;
		MouseFilter = MouseFilterEnum.Ignore;
	}

	public void Refresh(GameState state)
	{
		Visible = _main.PendingCard() != null;
		QueueRedraw();
	}
}
