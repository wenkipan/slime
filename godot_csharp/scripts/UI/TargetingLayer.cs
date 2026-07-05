using Godot;
using System;
using SlimeBottle.Runtime;

public partial class TargetingLayer : Control, IUiPanel
{
	private const int MinCurveSegments = 36;
	private const int MaxCurveSegments = 72;
	private const float MouseFollowSpeed = 20.0f;
	private const float PullStraightDistance = 760.0f;
	private const float ArrowTipLeadNear = 22.0f;
	private const float ArrowTipLeadFar = 14.0f;
	private const float ArrowFinLengthNear = 92.0f;
	private const float ArrowFinLengthFar = 66.0f;
	private const float ArrowFinSpreadNear = 54.0f;
	private const float ArrowFinSpreadFar = 38.0f;
	private const int ArrowSpineSampleCount = 8;
	private const int ArrowFinSegmentCount = 8;

	private const string TargetLineShader = """
shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec4 glow_color : source_color = vec4(0.12, 0.64, 1.0, 0.44);
uniform vec4 core_color : source_color = vec4(0.78, 1.0, 1.0, 0.92);
uniform float texture_power = 0.72;
uniform float core_power = 2.65;
uniform float start_fade = 0.055;
uniform float end_fade = 0.018;
uniform float flow_speed = 0.28;
uniform float flow_frequency = 3.0;
uniform float flow_width = 0.18;
uniform float flow_strength = 0.34;

void fragment() {
	float center_distance = abs(UV.y * 2.0 - 1.0);
	float edge_basis = clamp(1.0 - center_distance, 0.0, 1.0);
	vec2 brush_uv = vec2(UV.x - TIME * flow_speed, UV.y);
	float brush = texture(TEXTURE, brush_uv).r;
	float soft_mask = pow(brush, texture_power);
	float core_mask = pow(brush, core_power);
	float glow = soft_mask * pow(edge_basis, 0.35);
	float core = core_mask * pow(edge_basis, 4.0);
	float start_alpha = smoothstep(0.0, start_fade, UV.x);
	float end_alpha = 1.0 - smoothstep(1.0 - end_fade, 1.0, UV.x);
	float fade = start_alpha * end_alpha;

	float flow_phase = abs(fract(UV.x * flow_frequency - TIME * (flow_speed * 2.2)) - 0.5);
	float flow = 1.0 - smoothstep(0.0, flow_width, flow_phase);
	float flow_energy = core * flow * flow_strength;

	vec3 rgb = glow_color.rgb * glow + core_color.rgb * (core + flow_energy);
	float alpha = glow_color.a * glow + core_color.a * (core + flow_energy);
	COLOR = vec4(rgb, alpha * fade);
}
""";

	private const string ArrowStrokeShader = """
shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec4 glow_color : source_color = vec4(0.10, 0.68, 1.0, 0.54);
uniform vec4 core_color : source_color = vec4(0.82, 1.0, 1.0, 0.95);
uniform float texture_power = 0.62;
uniform float core_power = 2.55;
uniform float flow_speed = 0.34;
uniform float flow_frequency = 2.6;
uniform float flow_width = 0.22;
uniform float flow_strength = 0.42;

void fragment() {
	float center_distance = abs(UV.y * 2.0 - 1.0);
	float edge_basis = clamp(1.0 - center_distance, 0.0, 1.0);
	vec2 brush_uv = vec2(UV.x - TIME * flow_speed, UV.y);
	float brush = texture(TEXTURE, brush_uv).r;
	float soft_mask = pow(brush, texture_power) * pow(edge_basis, 0.40);
	float core_mask = pow(brush, core_power) * pow(edge_basis, 3.2);
	float start_fade = smoothstep(0.0, 0.18, UV.x);
	float tip_energy = smoothstep(0.50, 1.0, UV.x) * pow(edge_basis, 1.55);
	float flow_phase = abs(fract(UV.x * flow_frequency - TIME * (flow_speed * 2.4)) - 0.5);
	float flow = 1.0 - smoothstep(0.0, flow_width, flow_phase);
	float energy = core_mask * (1.0 + flow * flow_strength) + tip_energy * 0.36;

	vec3 rgb = glow_color.rgb * soft_mask + core_color.rgb * energy;
	float alpha = glow_color.a * soft_mask + core_color.a * energy;
	COLOR = vec4(rgb, alpha * start_fade);
}
""";

	private Main _main = null!;
	private Line2D _targetLine = null!;
	private Line2D _arrowSpine = null!;
	private Line2D _arrowLeftFin = null!;
	private Line2D _arrowRightFin = null!;
	private Vector2 _renderMouseGlobal;
	private bool _hasRenderMouseGlobal;

	public override void _Ready()
	{
		MouseFilter = MouseFilterEnum.Ignore;
		Visible = false;
		CreateLineNodes();
	}

	public override void _Process(double delta)
	{
		if (!Visible || _main.PendingCard() == null || _main.PendingCardAimOrigin() == null)
		{
			_hasRenderMouseGlobal = false;
			ClearLinePoints();
			return;
		}

		var mouseGlobal = GetGlobalMousePosition();
		if (!_hasRenderMouseGlobal)
		{
			_renderMouseGlobal = mouseGlobal;
			_hasRenderMouseGlobal = true;
		}
		else
		{
			var follow = 1.0f - MathF.Exp(-MouseFollowSpeed * (float)delta);
			_renderMouseGlobal = _renderMouseGlobal.Lerp(mouseGlobal, follow);
		}

		UpdateLinePoints();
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
		{
			_hasRenderMouseGlobal = false;
			ClearLinePoints();
		}
	}

	private void CreateLineNodes()
	{
		_targetLine = CreateTargetLine();
		_arrowSpine = CreateArrowStroke("TargetArrowSpine", BuildArrowSpineWidthCurve(), 1);
		_arrowLeftFin = CreateArrowStroke("TargetArrowLeftFin", BuildArrowFinWidthCurve(), 2);
		_arrowRightFin = CreateArrowStroke("TargetArrowRightFin", BuildArrowFinWidthCurve(), 2);
		AddChild(_targetLine);
		AddChild(_arrowSpine);
		AddChild(_arrowLeftFin);
		AddChild(_arrowRightFin);
	}

	private static Line2D CreateTargetLine()
	{
		var shader = new Shader { Code = TargetLineShader };
		var material = new ShaderMaterial { Shader = shader };
		material.SetShaderParameter("glow_color", new Color(0.08f, 0.60f, 1.0f, 0.40f));
		material.SetShaderParameter("core_color", new Color(0.76f, 1.0f, 1.0f, 0.92f));
		material.SetShaderParameter("texture_power", 0.70f);
		material.SetShaderParameter("core_power", 2.50f);
		material.SetShaderParameter("flow_speed", 0.26f);
		material.SetShaderParameter("flow_frequency", 2.8f);
		material.SetShaderParameter("flow_width", 0.18f);
		material.SetShaderParameter("flow_strength", 0.34f);

		return new Line2D
		{
			Name = "TargetLine",
			Antialiased = false,
			BeginCapMode = Line2D.LineCapMode.Round,
			EndCapMode = Line2D.LineCapMode.None,
			JointMode = Line2D.LineJointMode.Round,
			RoundPrecision = 16,
			Texture = GD.Load<Texture2D>("res://assets/textures/target_beam_brush_fibers.png"),
			TextureMode = Line2D.LineTextureMode.Stretch,
			TextureRepeat = TextureRepeatEnum.Enabled,
			Width = 96.0f,
			WidthCurve = BuildWidthCurve(),
			Material = material,
			DefaultColor = Colors.White
		};
	}

	private static Line2D CreateArrowStroke(string name, Curve widthCurve, int zIndex)
	{
		var shader = new Shader { Code = ArrowStrokeShader };
		var material = new ShaderMaterial { Shader = shader };
		material.SetShaderParameter("glow_color", new Color(0.08f, 0.66f, 1.0f, 0.58f));
		material.SetShaderParameter("core_color", new Color(0.84f, 1.0f, 1.0f, 0.95f));
		material.SetShaderParameter("texture_power", 0.60f);
		material.SetShaderParameter("core_power", 2.45f);
		material.SetShaderParameter("flow_speed", 0.34f);
		material.SetShaderParameter("flow_frequency", 2.6f);
		material.SetShaderParameter("flow_width", 0.22f);
		material.SetShaderParameter("flow_strength", 0.42f);

		return new Line2D
		{
			Name = name,
			Antialiased = false,
			BeginCapMode = Line2D.LineCapMode.Round,
			EndCapMode = Line2D.LineCapMode.None,
			JointMode = Line2D.LineJointMode.Round,
			RoundPrecision = 16,
			Texture = GD.Load<Texture2D>("res://assets/textures/target_beam_brush_fibers.png"),
			TextureMode = Line2D.LineTextureMode.Stretch,
			TextureRepeat = TextureRepeatEnum.Enabled,
			WidthCurve = widthCurve,
			Material = material,
			DefaultColor = Colors.White,
			ZIndex = zIndex
		};
	}

	private static Curve BuildWidthCurve()
	{
		var curve = new Curve
		{
			MinDomain = 0.0f,
			MaxDomain = 1.0f,
			MinValue = 0.0f,
			MaxValue = 1.08f,
			BakeResolution = 96
		};
		curve.AddPoint(new Vector2(0.0f, 1.0f));
		curve.AddPoint(new Vector2(0.16f, 0.98f));
		curve.AddPoint(new Vector2(0.70f, 0.52f));
		curve.AddPoint(new Vector2(1.0f, 0.15f));
		return curve;
	}

	private static Curve BuildArrowSpineWidthCurve()
	{
		var curve = new Curve
		{
			MinDomain = 0.0f,
			MaxDomain = 1.0f,
			MinValue = 0.0f,
			MaxValue = 1.0f,
			BakeResolution = 96
		};
		curve.AddPoint(new Vector2(0.0f, 0.70f));
		curve.AddPoint(new Vector2(0.46f, 0.95f));
		curve.AddPoint(new Vector2(0.82f, 0.34f));
		curve.AddPoint(new Vector2(1.0f, 0.04f));
		return curve;
	}

	private static Curve BuildArrowFinWidthCurve()
	{
		var curve = new Curve
		{
			MinDomain = 0.0f,
			MaxDomain = 1.0f,
			MinValue = 0.0f,
			MaxValue = 1.0f,
			BakeResolution = 96
		};
		curve.AddPoint(new Vector2(0.0f, 0.20f));
		curve.AddPoint(new Vector2(0.36f, 0.94f));
		curve.AddPoint(new Vector2(0.76f, 0.50f));
		curve.AddPoint(new Vector2(1.0f, 0.04f));
		return curve;
	}

	private void UpdateLinePoints()
	{
		var origin = _main.PendingCardAimOrigin();
		if (origin == null)
		{
			ClearLinePoints();
			return;
		}

		var toLocal = GetGlobalTransformWithCanvas().AffineInverse();
		var start = toLocal * origin.Value;
		var end = toLocal * _renderMouseGlobal;
		var vector = end - start;
		if (vector.LengthSquared() < 16.0f)
		{
			ClearLinePoints();
			return;
		}

		var distance = vector.Length();
		var distance01 = Mathf.Clamp(distance / PullStraightDistance, 0.0f, 1.0f);
		var points = BuildBezierPoints(start, end, distance, distance01);
		var pullEase = SmoothStep(0.0f, 1.0f, distance01);

		_targetLine.Width = Mathf.Lerp(180.0f, 100.0f, pullEase);
		_targetLine.Points = points;
		UpdateArrowStrokes(points, pullEase);
	}

	private void UpdateArrowStrokes(Vector2[] points, float pullEase)
	{
		if (points.Length < 3)
		{
			ClearArrowStrokes();
			return;
		}

		var direction = (points[^1] - points[^3]).Normalized();
		var side = new Vector2(-direction.Y, direction.X);
		var tipLead = Mathf.Lerp(ArrowTipLeadNear, ArrowTipLeadFar, pullEase);
		var finLength = Mathf.Lerp(ArrowFinLengthNear, ArrowFinLengthFar, pullEase);
		var finSpread = Mathf.Lerp(ArrowFinSpreadNear, ArrowFinSpreadFar, pullEase);
		var tip = points[^1] + direction * tipLead;
		var baseCenter = tip - direction * finLength;
		var leftRoot = baseCenter + side * finSpread;
		var rightRoot = baseCenter - side * finSpread;
		var leftControl = tip - direction * (finLength * 0.42f) + side * (finSpread * 0.20f);
		var rightControl = tip - direction * (finLength * 0.42f) - side * (finSpread * 0.20f);

		_arrowSpine.Width = Mathf.Lerp(58.0f, 42.0f, pullEase);
		_arrowLeftFin.Width = Mathf.Lerp(34.0f, 24.0f, pullEase);
		_arrowRightFin.Width = _arrowLeftFin.Width;
		_arrowSpine.Points = BuildArrowSpinePoints(points, tip);
		_arrowLeftFin.Points = BuildQuadraticPoints(leftRoot, leftControl, tip, ArrowFinSegmentCount);
		_arrowRightFin.Points = BuildQuadraticPoints(rightRoot, rightControl, tip, ArrowFinSegmentCount);
	}

	private Vector2[] BuildBezierPoints(Vector2 start, Vector2 end, float distance, float distance01)
	{
		var direction = (end - start).Normalized();
		var normal = new Vector2(-direction.Y, direction.X);
		var curveSign = end.X >= start.X ? -1.0f : 1.0f;
		if (Mathf.Abs(end.X - start.X) < 16.0f)
			curveSign = start.X < Size.X * 0.5f ? 1.0f : -1.0f;

		var curveAmount = Mathf.Lerp(235.0f, 58.0f, SmoothStep(0.0f, 1.0f, distance01));
		var pull = normal * curveAmount * curveSign;
		var control1 = start + direction * Mathf.Min(distance * 0.24f, 230.0f) + pull;
		var control2 = end - direction * Mathf.Min(distance * 0.20f, 190.0f) + pull * 0.42f;

		var segmentCount = Mathf.Clamp(Mathf.RoundToInt(distance / 14.0f), MinCurveSegments, MaxCurveSegments);
		var points = new Vector2[segmentCount + 1];
		for (var index = 0; index <= segmentCount; index++)
		{
			var t = index / (float)segmentCount;
			points[index] = CubicBezier(start, control1, control2, end, t);
		}

		return points;
	}

	private void ClearLinePoints()
	{
		_targetLine.Points = [];
		ClearArrowStrokes();
	}

	private void ClearArrowStrokes()
	{
		_arrowSpine.Points = [];
		_arrowLeftFin.Points = [];
		_arrowRightFin.Points = [];
	}

	private static Vector2[] BuildArrowSpinePoints(Vector2[] sourcePoints, Vector2 tip)
	{
		var sourceCount = Math.Min(ArrowSpineSampleCount, sourcePoints.Length);
		var points = new Vector2[sourceCount + 1];
		var sourceStart = sourcePoints.Length - sourceCount;
		for (var index = 0; index < sourceCount; index++)
			points[index] = sourcePoints[sourceStart + index];

		points[^1] = tip;
		return points;
	}

	private static Vector2[] BuildQuadraticPoints(Vector2 start, Vector2 control, Vector2 end, int segmentCount)
	{
		var points = new Vector2[segmentCount + 1];
		for (var index = 0; index <= segmentCount; index++)
		{
			var t = index / (float)segmentCount;
			points[index] = QuadraticBezier(start, control, end, t);
		}

		return points;
	}

	private static Vector2 QuadraticBezier(Vector2 p0, Vector2 p1, Vector2 p2, float t)
	{
		var u = 1.0f - t;
		return p0 * (u * u)
			+ p1 * (2.0f * u * t)
			+ p2 * (t * t);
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

	private static float SmoothStep(float edge0, float edge1, float value)
	{
		if (Mathf.IsEqualApprox(edge0, edge1))
			return value >= edge1 ? 1.0f : 0.0f;

		var t = Mathf.Clamp((value - edge0) / (edge1 - edge0), 0.0f, 1.0f);
		return t * t * (3.0f - 2.0f * t);
	}
}
