using Godot;
using System;
using SlimeBottle.Runtime;

public partial class TargetingLayer : Control, IUiPanel
{
	private const int RibbonSampleCount = 180;
	private const int TargetRingSegments = 84;
	private const float MouseFollowSpeed = 20.0f;
	private const float MinAimLengthSquared = 16.0f;
	private const float RibbonStartWidth = 92.0f;
	private const float RibbonEndWidth = 40.0f;
	private const float RibbonFlowSpeed = 0.62f;
	private const float RibbonStripAlpha = 0.30f;
	private const float RibbonBridgeAlpha = 0.0f;
	private const float RibbonStartAlphaScale = 0.22f;
	private const float RibbonEndAlphaScale = 1.0f;
	private const float RibbonMeshPadding = 1.9f;
	private const float RibbonNoiseStrength = 0.56f;
	private const float RibbonPulseStrength = 1.15f;
	private const float TargetRingRadius = 20.0f;
	private const float TargetRingWidth = 4.8f;
	private const float TargetRingGapDegrees = 84.0f;
	private const float TargetRingAlpha = 0.68f;
	private const float TargetRingTangentSample = 0.95f;
	private const float TargetRingNoiseStrength = 0.48f;
	private const float TargetRingFlowSpeedScale = 1.9f;
	private const float Tau = 6.28318530718f;

	private static readonly Color FogColor = new(0.078f, 0.369f, 0.918f, 0.333f);
	private static readonly Color TipColor = new(0.702f, 0.961f, 1.0f, 0.678f);
	private static readonly Color TargetRingColor = new(0.702f, 0.961f, 1.0f, 1.0f);
	private static readonly Color TargetRingMistColor = new(0.078f, 0.369f, 0.918f, 1.0f);

	private const string RibbonShader = """
shader_type canvas_item;
render_mode unshaded, blend_add;

const int FOG_STRIP_COUNT = 18;

uniform vec4 fog_color : source_color = vec4(0.08, 0.42, 1.0, 0.34);
uniform vec4 tip_color : source_color = vec4(0.70, 0.96, 1.0, 0.68);
uniform float flow_speed = 0.62;
uniform float strip_alpha = 0.16;
uniform float bridge_alpha = 0.0;
uniform float start_alpha_scale = 0.22;
uniform float end_alpha_scale = 1.0;
uniform float mesh_padding = 1.9;
uniform float noise_strength = 0.56;
uniform float pulse_strength = 1.15;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float result = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		result += value_noise(p) * amp;
		p = p * 2.04 + vec2(19.2, 7.7);
		amp *= 0.5;
	}
	return result;
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float end_focus = smoothstep(0.56, 1.0, u);
	float beam_half_uv = 0.5 / mesh_padding;
	float lane_spread = mix(1.0, 0.10, end_focus);
	float strip_sum = 0.0;

	for (int i = 0; i < FOG_STRIP_COUNT; i++) {
		float seed = float(i) + 1.0;
		float order = float(i) / float(FOG_STRIP_COUNT - 1);
		float lane_base = mix(-0.82, 0.82, order);
		lane_base += (hash21(vec2(seed, 8.2)) - 0.5) * 0.13;
		float lane = 0.5 + lane_base * beam_half_uv * 0.82 * lane_spread;

		float lane_noise = fbm(vec2(u * (2.0 + hash21(vec2(seed, 2.0)) * 4.0) - TIME * flow_speed * 0.44, seed * 5.1));
		lane += (lane_noise - 0.5) * beam_half_uv * noise_strength * 0.24 * lane_spread;

		float strip_width = beam_half_uv * mix(0.045, 0.105, hash21(vec2(seed, 5.4)));
		strip_width *= mix(1.0, 0.58, end_focus);
		float strip_distance = abs(v - lane) / max(strip_width, 0.0001);
		float strip_mask = exp(-strip_distance * strip_distance * 1.55);

		float cloud = fbm(vec2(u * 3.2 - TIME * flow_speed * 0.62 + seed * 3.0, v * 3.0 + seed));
		float flow = fbm(vec2(u * 12.0 - TIME * flow_speed * 1.7 + cloud * 0.8 + seed, v * 4.8));
		float pulse_count = mix(1.25, 2.85, hash21(vec2(seed, 16.6)));
		float pulse_speed = flow_speed * mix(0.72, 1.48, hash21(vec2(seed, 21.4)));
		float pulse_phase = fract(u * pulse_count - TIME * pulse_speed + hash21(vec2(seed, 31.9)));
		float pulse = smoothstep(0.02, 0.20, pulse_phase) * (1.0 - smoothstep(0.48, 0.92, pulse_phase));
		float strip = strip_mask * mix(0.55, 1.28, cloud) * mix(0.78, 1.20, flow);
		strip *= 0.58 + pulse * pulse_strength;
		strip_sum += strip * mix(0.72, 1.18, hash21(vec2(seed, 12.0)));
	}

	float lateral = abs(v * 2.0 - 1.0) * mesh_padding;
	float edge_guard = 1.0 - smoothstep(0.82, 1.0, lateral);
	float bridge = (1.0 - smoothstep(0.20, 1.0, lateral)) * bridge_alpha;
	float density = (strip_sum * strip_alpha + bridge) * edge_guard;

	float fade = smoothstep(0.0, 0.026, u) * (1.0 - smoothstep(0.965, 1.0, u));
	float along_alpha = mix(start_alpha_scale, end_alpha_scale, smoothstep(0.0, 1.0, u));
	float alpha = clamp(density, 0.0, 0.82) * fade * along_alpha;
	vec3 rgb = mix(fog_color.rgb, tip_color.rgb, end_focus * 0.36 + density * 0.10);
	COLOR = vec4(rgb, alpha);
}
""";

	private const string TargetRingShader = """
shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec4 ring_color : source_color = vec4(0.70, 0.96, 1.0, 0.58);
uniform vec4 mist_color : source_color = vec4(0.08, 0.42, 1.0, 0.24);
uniform float flow_speed = 1.65;
uniform float noise_strength = 0.48;
uniform float alpha_scale = 0.68;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float result = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		result += value_noise(p) * amp;
		p = p * 2.04 + vec2(19.2, 7.7);
		amp *= 0.5;
	}
	return result;
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float lateral = abs(v * 2.0 - 1.0);
	float edge_basis = clamp(1.0 - lateral, 0.0, 1.0);
	float end_fade = smoothstep(0.0, 0.045, u) * (1.0 - smoothstep(0.955, 1.0, u));

	float soft_line = pow(edge_basis, 0.58);
	float core_line = pow(edge_basis, 2.90);
	float flow_noise = fbm(vec2(u * 6.5 - TIME * flow_speed * 0.62, v * 3.8 + 11.0));
	float grain = fbm(vec2(u * 24.0 - TIME * flow_speed * 1.85 + flow_noise * 1.2, v * 8.0));

	float phase_a = fract(u * 1.35 - TIME * flow_speed * 0.82 + flow_noise * 0.10);
	float sweep_a = smoothstep(0.00, 0.18, phase_a) * (1.0 - smoothstep(0.28, 0.58, phase_a));
	float phase_b = fract(u * 2.80 - TIME * flow_speed * 0.54 + grain * 0.06 + 0.43);
	float sweep_b = smoothstep(0.00, 0.12, phase_b) * (1.0 - smoothstep(0.18, 0.38, phase_b));
	float electric = smoothstep(0.56, 0.94, grain) * noise_strength;
	float flow = sweep_a * 0.82 + sweep_b * 0.34 + electric * 0.18;

	float base_alpha = soft_line * 0.18 + core_line * 0.34;
	float flow_alpha = flow * (soft_line * 0.20 + core_line * 0.34);
	float alpha = clamp((base_alpha + flow_alpha) * alpha_scale * end_fade, 0.0, 0.74);
	vec3 base_rgb = mix(mist_color.rgb, ring_color.rgb, 0.58 + core_line * 0.22);
	vec3 rgb = base_rgb + ring_color.rgb * flow * 0.32;
	COLOR = vec4(rgb, alpha);
}
""";

	private Main _main = null!;
	private MeshInstance2D _beam = null!;
	private MeshInstance2D _targetRing = null!;
	private Vector2 _renderMouseGlobal;
	private Vector2 _startPoint;
	private Vector2 _endPoint;
	private float _arcHeight;
	private bool _hasRenderMouseGlobal;
	private bool _hasGuide;

	public override void _Ready()
	{
		MouseFilter = MouseFilterEnum.Ignore;
		Visible = false;
		CreateGuideNodes();
	}

	public override void _Process(double delta)
	{
		if (!Visible || _main.PendingCard() == null || _main.PendingCardAimOrigin() == null)
		{
			_hasRenderMouseGlobal = false;
			ClearGuide();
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

		UpdateGuide();
	}

	public override void _Draw()
	{
		if (!_hasGuide)
			return;

		var arc = TargetRingArcAngles();
		var baseColor = TargetRingColor;
		baseColor.A = TargetRingAlpha * 0.34f;
		DrawArc(
			_endPoint,
			TargetRingRadius,
			arc.X,
			arc.Y,
			96,
			baseColor,
			Mathf.Max(TargetRingWidth * 0.42f, 1.0f),
			true
		);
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
			ClearGuide();
		}
	}

	private void CreateGuideNodes()
	{
		_beam = new MeshInstance2D
		{
			Name = "FogRibbon",
			ShowBehindParent = true,
			Material = CreateBeamMaterial()
		};
		AddChild(_beam);

		_targetRing = new MeshInstance2D
		{
			Name = "TargetRing",
			ZIndex = 12,
			Material = CreateTargetRingMaterial()
		};
		AddChild(_targetRing);

		Material = new CanvasItemMaterial
		{
			BlendMode = CanvasItemMaterial.BlendModeEnum.Add
		};
	}

	private static ShaderMaterial CreateBeamMaterial()
	{
		var material = new ShaderMaterial
		{
			Shader = new Shader { Code = RibbonShader }
		};
		material.SetShaderParameter("fog_color", FogColor);
		material.SetShaderParameter("tip_color", TipColor);
		material.SetShaderParameter("flow_speed", RibbonFlowSpeed);
		material.SetShaderParameter("strip_alpha", RibbonStripAlpha);
		material.SetShaderParameter("bridge_alpha", RibbonBridgeAlpha);
		material.SetShaderParameter("start_alpha_scale", RibbonStartAlphaScale);
		material.SetShaderParameter("end_alpha_scale", RibbonEndAlphaScale);
		material.SetShaderParameter("mesh_padding", RibbonMeshPadding);
		material.SetShaderParameter("noise_strength", RibbonNoiseStrength);
		material.SetShaderParameter("pulse_strength", RibbonPulseStrength);
		return material;
	}

	private static ShaderMaterial CreateTargetRingMaterial()
	{
		var material = new ShaderMaterial
		{
			Shader = new Shader { Code = TargetRingShader }
		};
		var mist = TargetRingMistColor;
		mist.A = TargetRingAlpha * 0.36f;
		var core = TargetRingColor;
		core.A = TargetRingAlpha;
		material.SetShaderParameter("ring_color", core);
		material.SetShaderParameter("mist_color", mist);
		material.SetShaderParameter("flow_speed", RibbonFlowSpeed * TargetRingFlowSpeedScale);
		material.SetShaderParameter("noise_strength", TargetRingNoiseStrength);
		material.SetShaderParameter("alpha_scale", TargetRingAlpha);
		return material;
	}

	private void UpdateGuide()
	{
		var origin = _main.PendingCardAimOrigin();
		if (origin == null)
		{
			ClearGuide();
			return;
		}

		var toLocal = GetGlobalTransformWithCanvas().AffineInverse();
		_startPoint = toLocal * origin.Value;
		_endPoint = toLocal * _renderMouseGlobal;

		if ((_endPoint - _startPoint).LengthSquared() < MinAimLengthSquared)
		{
			ClearGuide();
			return;
		}

		_arcHeight = Mathf.Clamp((_startPoint.Y - _endPoint.Y) * 0.14f + 46.0f, 28.0f, 118.0f);
		_hasGuide = true;
		_beam.Visible = true;
		_targetRing.Visible = true;
		_beam.Mesh = BuildRibbonMesh();
		_targetRing.Mesh = BuildTargetRingMesh();
		QueueRedraw();
	}

	private void ClearGuide()
	{
		if (!_hasGuide && _beam.Mesh == null && _targetRing.Mesh == null)
			return;

		_hasGuide = false;
		_beam.Mesh = null;
		_targetRing.Mesh = null;
		QueueRedraw();
	}

	private ArrayMesh BuildRibbonMesh()
	{
		var count = Math.Max(RibbonSampleCount, 8);
		var vertices = new Vector3[count * 2];
		var uvs = new Vector2[count * 2];
		var indices = new int[(count - 1) * 6];

		for (var index = 0; index < count; index++)
		{
			var t = index / (float)(count - 1);
			var frame = FrameAt(t);
			var halfWidth = BeamHalfWidth(t) * RibbonMeshPadding;
			var left = frame.Point - frame.Normal * halfWidth;
			var right = frame.Point + frame.Normal * halfWidth;
			var vertexBase = index * 2;
			vertices[vertexBase] = new Vector3(left.X, left.Y, 0.0f);
			vertices[vertexBase + 1] = new Vector3(right.X, right.Y, 0.0f);
			uvs[vertexBase] = new Vector2(t, 0.0f);
			uvs[vertexBase + 1] = new Vector2(t, 1.0f);

			if (index >= count - 1)
				continue;

			var triangleBase = index * 6;
			indices[triangleBase] = vertexBase;
			indices[triangleBase + 1] = vertexBase + 2;
			indices[triangleBase + 2] = vertexBase + 1;
			indices[triangleBase + 3] = vertexBase + 1;
			indices[triangleBase + 4] = vertexBase + 2;
			indices[triangleBase + 5] = vertexBase + 3;
		}

		return BuildMesh(vertices, uvs, indices);
	}

	private ArrayMesh BuildTargetRingMesh()
	{
		var arc = TargetRingArcAngles();
		var startAngle = arc.X;
		var arcSpan = arc.Y - arc.X;
		var innerRadius = Mathf.Max(TargetRingRadius - TargetRingWidth * 0.5f, 1.0f);
		var outerRadius = TargetRingRadius + TargetRingWidth * 0.5f;
		var vertices = new Vector3[(TargetRingSegments + 1) * 2];
		var uvs = new Vector2[(TargetRingSegments + 1) * 2];
		var indices = new int[TargetRingSegments * 6];

		for (var index = 0; index <= TargetRingSegments; index++)
		{
			var u = index / (float)TargetRingSegments;
			var direction = Vector2.Right.Rotated(startAngle + arcSpan * u);
			var inner = _endPoint + direction * innerRadius;
			var outer = _endPoint + direction * outerRadius;
			var vertexBase = index * 2;
			vertices[vertexBase] = new Vector3(inner.X, inner.Y, 0.0f);
			vertices[vertexBase + 1] = new Vector3(outer.X, outer.Y, 0.0f);
			uvs[vertexBase] = new Vector2(u, 0.0f);
			uvs[vertexBase + 1] = new Vector2(u, 1.0f);

			if (index >= TargetRingSegments)
				continue;

			var triangleBase = index * 6;
			indices[triangleBase] = vertexBase;
			indices[triangleBase + 1] = vertexBase + 2;
			indices[triangleBase + 2] = vertexBase + 1;
			indices[triangleBase + 3] = vertexBase + 1;
			indices[triangleBase + 4] = vertexBase + 2;
			indices[triangleBase + 5] = vertexBase + 3;
		}

		return BuildMesh(vertices, uvs, indices);
	}

	private static ArrayMesh BuildMesh(Vector3[] vertices, Vector2[] uvs, int[] indices)
	{
		var arrays = new Godot.Collections.Array();
		arrays.Resize((int)Mesh.ArrayType.Max);
		arrays[(int)Mesh.ArrayType.Vertex] = vertices;
		arrays[(int)Mesh.ArrayType.TexUV] = uvs;
		arrays[(int)Mesh.ArrayType.Index] = indices;

		var mesh = new ArrayMesh();
		mesh.AddSurfaceFromArrays(Mesh.PrimitiveType.Triangles, arrays);
		return mesh;
	}

	private (Vector2 Point, Vector2 Tangent, Vector2 Normal) FrameAt(float t)
	{
		var distance = Mathf.Max(_startPoint.DistanceTo(_endPoint), 1.0f);
		var direction = (_endPoint - _startPoint) / distance;
		var lift = Vector2.Up * Mathf.Clamp(_arcHeight, 20.0f, 260.0f);
		var side = new Vector2(-direction.Y, direction.X) * Mathf.Clamp(distance * 0.4f, 16.0f, 96.0f);
		var control1 = _startPoint + direction * distance * 0.34f + lift * 0.72f + side * 0.16f;
		var control2 = _endPoint - direction * distance * 0.23f + lift * 0.26f - side * 0.08f;
		var point = CubicBezier(_startPoint, control1, control2, _endPoint, t);
		var tangent = CubicBezierDerivative(_startPoint, control1, control2, _endPoint, t).Normalized();
		if (tangent == Vector2.Zero)
			tangent = direction == Vector2.Zero ? Vector2.Right : direction;

		return (point, tangent, new Vector2(-tangent.Y, tangent.X));
	}

	private float BeamHalfWidth(float t)
	{
		var taper = SmoothStep(0.0f, 1.0f, t);
		return Mathf.Lerp(RibbonStartWidth, RibbonEndWidth, taper) * 0.5f;
	}

	private Vector2 TargetRingArcAngles()
	{
		var tangent = EndTangent();
		var gapCenter = (-tangent).Angle();
		var gapHalf = Mathf.DegToRad(TargetRingGapDegrees) * 0.5f;
		var startAngle = gapCenter + gapHalf;
		return new Vector2(startAngle, startAngle + Tau - gapHalf * 2.0f);
	}

	private Vector2 EndTangent()
	{
		var frame = FrameAt(Mathf.Clamp(TargetRingTangentSample, 0.0f, 0.99f));
		var tangent = (_endPoint - frame.Point).Normalized();
		return tangent == Vector2.Zero ? frame.Tangent : tangent;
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

	private static float SmoothStep(float edge0, float edge1, float value)
	{
		if (Mathf.IsEqualApprox(edge0, edge1))
			return value >= edge1 ? 1.0f : 0.0f;

		var t = Mathf.Clamp((value - edge0) / (edge1 - edge0), 0.0f, 1.0f);
		return t * t * (3.0f - 2.0f * t);
	}
}
