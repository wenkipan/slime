using Godot;
using System;
using SlimeBottle.Runtime;

public partial class TargetingLayer : Control, IUiPanel
{
	private const float MinAimLengthSquared = 16.0f;
	private const string CursorPath = "res://assets/cursors/slime_direction_cursor.svg";
	private const float CursorSvgRenderScale = 3.0f;
	private const float CursorDefaultDirectionAngle = -2.3561945f;
	private static readonly Vector2 CursorHotspot = new(3.2f, 3.2f);

	[ExportGroup("Curve")]
	[Export] public float ArcHeightBase { get; set; } = 72.0f;
	[Export] public float ArcHeightMouseDeltaScale { get; set; } = 0.10f;
	[Export] public float MinArcHeight { get; set; } = 36.0f;
	[Export] public float MaxArcHeight { get; set; } = 126.0f;
	[Export] public float BendStrength { get; set; } = 0.15f;

	[ExportGroup("Dashes")]
	[Export] public int DashSampleCount { get; set; } = 9;
	[Export] public float DashStartT { get; set; } = 0.08f;
	[Export] public float DashEndT { get; set; } = 0.80f;
	[Export] public float DashStartLength { get; set; } = 48.0f;
	[Export] public float DashEndLength { get; set; } = 20.0f;
	[Export] public float DashStartWidth { get; set; } = 23.0f;
	[Export] public float DashEndWidth { get; set; } = 10.0f;
	[Export] public float DashOutlineWidth { get; set; } = 5.0f;
	[Export] public Vector2 DashShadowOffset { get; set; } = new(7.0f, 7.0f);
	[Export] public Color DashFillColor { get; set; } = new(1.0f, 0.831f, 0.192f, 1.0f);
	[Export] public Color DashOutlineColor { get; set; } = new(0.067f, 0.063f, 0.051f, 1.0f);
	[Export] public Color DashShadowColor { get; set; } = new(0.0f, 0.0f, 0.0f, 0.45f);

	[ExportGroup("Cursor")]
	[Export] public float CursorDisplayScale { get; set; } = 1.45f;
	[Export] public float CursorRotationCompensationDegrees { get; set; } = 0.0f;

	private Main _main = null!;
	private Sprite2D _cursorSprite = null!;
	private Vector2 _startPoint;
	private Vector2 _endPoint;
	private Vector2 _cursorDirection = Vector2.Right;
	private float _arcHeight;
	private bool _hasGuide;
	private bool _targetCursorActive;
	private Input.MouseModeEnum? _previousMouseMode;

	public override void _Ready()
	{
		MouseFilter = MouseFilterEnum.Ignore;
		Visible = false;
		CreateCursorSprite();
	}

	public override void _Process(double delta)
	{
		if (_main == null || !Visible || _main.PendingCard() == null)
		{
			ClearGuide();
			return;
		}

		UpdateGuide();
	}

	public override void _Draw()
	{
		if (!_hasGuide)
			return;

		if ((_endPoint - _startPoint).LengthSquared() >= MinAimLengthSquared)
			DrawDashCurve();
	}

	public override void _ExitTree()
	{
		SetTargetCursorActive(false);
	}

	public void InitializePanel(Main main)
	{
		_main = main;
		MouseFilter = MouseFilterEnum.Ignore;
	}

	public void Refresh(GameState state)
	{
		var hasPendingCard = _main.PendingCard() != null;
		Visible = hasPendingCard;
		if (!hasPendingCard)
			ClearGuide();
	}

	private void UpdateGuide()
	{
		var origin = _main.PendingCardAimOrigin();
		if (origin == null)
		{
			ClearGuide();
			return;
		}

		var scale = VisualScale();
		var toLocal = GetGlobalTransformWithCanvas().AffineInverse();
		_startPoint = toLocal * origin.Value;
		_endPoint = toLocal * GetGlobalMousePosition();
		_arcHeight = Mathf.Clamp(
			(_startPoint.Y - _endPoint.Y) * ArcHeightMouseDeltaScale + ArcHeightBase * scale,
			MinArcHeight * scale,
			MaxArcHeight * scale
		);

		if ((_endPoint - _startPoint).LengthSquared() >= MinAimLengthSquared)
			_cursorDirection = VisibleCurveEndDirection();

		_hasGuide = true;
		SetTargetCursorActive(true);
		UpdateCursorSprite();
		QueueRedraw();
	}

	private void ClearGuide()
	{
		if (!_hasGuide && !_targetCursorActive)
			return;

		_hasGuide = false;
		SetTargetCursorActive(false);
		QueueRedraw();
	}

	private void CreateCursorSprite()
	{
		_cursorSprite = new Sprite2D
		{
			Name = "TargetCursor",
			Centered = false,
			Offset = -CursorHotspot * CursorSvgRenderScale,
			Texture = LoadCursorTexture(),
			TextureFilter = TextureFilterEnum.LinearWithMipmaps,
			Visible = false,
			ZIndex = 20
		};
		AddChild(_cursorSprite);
	}

	private void DrawDashCurve()
	{
		var scale = VisualScale();
		var count = Math.Max(DashSampleCount, 3);
		var startT = Mathf.Clamp(DashStartT, 0.0f, 0.98f);
		var endT = Mathf.Clamp(DashEndT, startT + 0.01f, 0.98f);

		for (var index = count - 1; index >= 0; index--)
		{
			var t = count == 1
				? startT
				: Mathf.Lerp(startT, endT, index / (float)(count - 1));
			var frame = FrameAt(t);
			var perspective = SmoothStep(0.0f, 1.0f, t);
			var length = Mathf.Lerp(DashStartLength, DashEndLength, perspective) * scale;
			var width = Mathf.Lerp(DashStartWidth, DashEndWidth, perspective) * scale;
			var outline = Mathf.Max(DashOutlineWidth * scale, 1.0f);
			var shadowOffset = DashShadowOffset * scale;

			DrawRotatedRect(frame.Point + shadowOffset, frame.Tangent, length + outline * 2.8f, width + outline * 2.8f, DashShadowColor);
			DrawRotatedRect(frame.Point, frame.Tangent, length + outline * 2.0f, width + outline * 2.0f, DashOutlineColor);
			DrawRotatedRect(frame.Point, frame.Tangent, length, width, DashFillColor);
		}
	}

	private void UpdateCursorSprite()
	{
		if (_cursorSprite.Texture == null)
			return;

		_cursorSprite.Position = _endPoint;
		_cursorSprite.Rotation = SafeDirection(_cursorDirection).Angle()
			- CursorDefaultDirectionAngle
			- Mathf.DegToRad(CursorRotationCompensationDegrees);
		_cursorSprite.Scale = Vector2.One * (CursorDisplayScale * VisualScale() / CursorSvgRenderScale);
	}

	private (Vector2 Point, Vector2 Tangent, Vector2 Normal) FrameAt(float t)
	{
		var controls = ControlPoints();
		var point = CubicBezier(controls.Start, controls.Control1, controls.Control2, controls.End, t);
		var tangent = CubicBezierDerivative(controls.Start, controls.Control1, controls.Control2, controls.End, t).Normalized();
		if (tangent == Vector2.Zero)
			tangent = SafeDirection(_endPoint - _startPoint);

		return (point, tangent, new Vector2(-tangent.Y, tangent.X));
	}

	private (Vector2 Start, Vector2 Control1, Vector2 Control2, Vector2 End) ControlPoints()
	{
		var distance = Mathf.Max(_startPoint.DistanceTo(_endPoint), 1.0f);
		var direction = (_endPoint - _startPoint) / distance;
		var normal = new Vector2(-direction.Y, direction.X);
		var side = normal * distance * BendStrength;
		var lift = Vector2.Up * Mathf.Clamp(_arcHeight, 8.0f, 260.0f);
		var control1 = _startPoint + direction * distance * 0.33f + lift * 0.78f + side;
		var control2 = _endPoint - direction * distance * 0.24f + lift * 0.26f - side * 0.46f;
		return (_startPoint, control1, control2, _endPoint);
	}

	private Vector2 EndTangent()
	{
		var frame = FrameAt(0.965f);
		var tangent = (_endPoint - frame.Point).Normalized();
		return tangent == Vector2.Zero ? frame.Tangent : tangent;
	}

	private Vector2 VisibleCurveEndDirection()
	{
		var endT = Mathf.Clamp(DashEndT, 0.02f, 0.98f);
		var frame = FrameAt(endT);
		var direction = (_endPoint - frame.Point).Normalized();
		return direction == Vector2.Zero ? EndTangent() : direction;
	}

	private void DrawRotatedRect(Vector2 center, Vector2 tangent, float length, float width, Color color)
	{
		DrawColoredPolygon(RectanglePolygon(center, tangent, length, width), color);
	}

	private static Vector2[] RectanglePolygon(Vector2 center, Vector2 tangent, float length, float width)
	{
		var direction = SafeDirection(tangent);
		var normal = new Vector2(-direction.Y, direction.X);
		var halfLength = direction * Mathf.Max(length, 1.0f) * 0.5f;
		var halfWidth = normal * Mathf.Max(width, 1.0f) * 0.5f;
		return
		[
			center - halfLength - halfWidth,
			center + halfLength - halfWidth,
			center + halfLength + halfWidth,
			center - halfLength + halfWidth
		];
	}

	private float VisualScale()
	{
		var viewportSize = GetViewportRect().Size;
		if (viewportSize.X <= 0.0f || viewportSize.Y <= 0.0f)
			return 1.0f;

		return Mathf.Clamp(Mathf.Min(viewportSize.X / 1920.0f, viewportSize.Y / 1080.0f), 0.62f, 1.15f);
	}

	private void SetTargetCursorActive(bool active)
	{
		if (_targetCursorActive == active)
			return;

		if (active)
		{
			if (_cursorSprite.Texture == null)
				return;

			_previousMouseMode = Input.MouseMode;
			Input.MouseMode = Input.MouseModeEnum.Hidden;
			_cursorSprite.Visible = true;
			_targetCursorActive = true;
			return;
		}

		if (_previousMouseMode.HasValue)
			Input.MouseMode = _previousMouseMode.Value;
		if (_cursorSprite != null)
			_cursorSprite.Visible = false;
		_previousMouseMode = null;
		_targetCursorActive = false;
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
		var error = image.LoadSvgFromString(svg, CursorSvgRenderScale);
		if (error != Error.Ok)
		{
			GD.PushWarning($"鼠标 SVG 解析失败：{CursorPath} ({error})");
			return null;
		}

		return ImageTexture.CreateFromImage(image);
	}

	private static Vector2 CubicBezier(Vector2 p0, Vector2 p1, Vector2 p2, Vector2 p3, float t)
	{
		var u = 1.0f - t;
		var tt = t * t;
		var uu = u * u;
		return p0 * (uu * u)
			+ p1 * (3.0f * uu * t)
			+ p2 * (3.0f * u * tt)
			+ p3 * (tt * t);
	}

	private static Vector2 CubicBezierDerivative(Vector2 p0, Vector2 p1, Vector2 p2, Vector2 p3, float t)
	{
		var u = 1.0f - t;
		return (p1 - p0) * (3.0f * u * u)
			+ (p2 - p1) * (6.0f * u * t)
			+ (p3 - p2) * (3.0f * t * t);
	}

	private static Vector2 SafeDirection(Vector2 value)
	{
		var normalized = value.Normalized();
		return normalized == Vector2.Zero ? Vector2.Right : normalized;
	}

	private static float SmoothStep(float edge0, float edge1, float value)
	{
		if (Mathf.IsEqualApprox(edge0, edge1))
			return value >= edge1 ? 1.0f : 0.0f;

		var t = Mathf.Clamp((value - edge0) / (edge1 - edge0), 0.0f, 1.0f);
		return t * t * (3.0f - 2.0f * t);
	}
}
