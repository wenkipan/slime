using Godot;
using System.Collections.Generic;
using SlimeBottle.Runtime;

public partial class CardUI : Control
{
	private const int SelectionCornerSegments = 14;
	private const float SelectionCornerRadius = 24.0f;
	private const float SelectionBorderWidth = 7.0f;
	private const float SelectionBorderPadding = 7.0f;
	private const float SelectionFlowSpeed = 0.6f;
	private const float SelectionNoiseStrength = 0.54f;
	private const float SelectionAlpha = 0.78f;
	private const float UsableGlowBorderWidth = 24.0f;
	private const float UsableGlowPadding = 12.0f;
	private const float UsableGlowBreathSpeed = 2.15f;
	private const float UsableGlowNoiseSpeed = 5.60f;
	private const float UsableGlowNoiseStrength = 0.78f;
	private const float UsableGlowAlpha = 0.34f;
	private const float UsableGlowUnevenAmplitude = 7.5f;

	private static readonly Color SelectionCoreColor = new(0.70f, 0.96f, 1.0f, 1.0f);
	private static readonly Color SelectionMistColor = new(0.08f, 0.42f, 1.0f, 1.0f);
	private static readonly Color UsableGlowCoreColor = new(0.42f, 1.0f, 0.48f, 1.0f);
	private static readonly Color UsableGlowMistColor = new(0.06f, 0.90f, 0.32f, 1.0f);

	private const string UsableGlowShader = """
shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec4 glow_color : source_color = vec4(0.42, 1.0, 0.48, 0.34);
uniform vec4 mist_color : source_color = vec4(0.06, 0.90, 0.32, 0.16);
uniform float breath_speed = 2.15;
uniform float noise_speed = 5.60;
uniform float noise_strength = 0.78;
uniform float alpha_scale = 0.34;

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
	float outer_bias = smoothstep(0.18, 0.92, v);
	float breath = 0.74 + sin(TIME * breath_speed) * 0.26;
	vec2 drift = vec2(sin(TIME * noise_speed * 0.31), cos(TIME * noise_speed * 0.27));
	float radius_cloud = fbm(vec2(u * 4.8 + 13.0, v * 1.7 + 5.0) + drift * 0.26);
	float perceived_reach = mix(0.78, 1.20, radius_cloud);
	float edge_basis = clamp((1.0 - lateral) * perceived_reach, 0.0, 1.0);
	float cloud = fbm(vec2(u * 8.0, v * 5.0) + drift * 0.42);
	float fine = fbm(vec2(u * 30.0 + cloud * 1.2, v * 12.0) - drift.yx * 0.55);
	float quick_noise = smoothstep(0.50, 0.94, fine) * noise_strength;

	float broad_glow = pow(edge_basis, 0.34) * (0.48 + outer_bias * 0.34);
	float hot_edge = pow(edge_basis, 1.55) * (0.12 + quick_noise * 0.18);
	float density = broad_glow * (0.48 + cloud * 0.18) * breath + hot_edge;
	float alpha = clamp(density * alpha_scale, 0.0, 0.40);
	vec3 rgb = mix(mist_color.rgb, glow_color.rgb, 0.36 + outer_bias * 0.20 + quick_noise * 0.12 + breath * 0.10);
	COLOR = vec4(rgb, alpha);
}
""";

	private const string SelectionBorderShader = """
shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec4 ring_color : source_color = vec4(0.70, 0.96, 1.0, 0.78);
uniform vec4 mist_color : source_color = vec4(0.08, 0.42, 1.0, 0.26);
uniform float flow_speed = 1.18;
uniform float noise_strength = 0.54;
uniform float alpha_scale = 0.78;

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

	float soft_line = pow(edge_basis, 0.52);
	float core_line = pow(edge_basis, 3.15);
	float flow_noise = fbm(vec2(u * 5.6 - TIME * flow_speed * 0.54, v * 4.2 + 11.0));
	float grain = fbm(vec2(u * 26.0 - TIME * flow_speed * 1.65 + flow_noise * 1.15, v * 8.0));

	float phase_a = fract(u * 1.18 - TIME * flow_speed * 0.72 + flow_noise * 0.10);
	float sweep_a = smoothstep(0.00, 0.16, phase_a) * (1.0 - smoothstep(0.27, 0.56, phase_a));
	float phase_b = fract(u * 2.65 - TIME * flow_speed * 0.48 + grain * 0.06 + 0.37);
	float sweep_b = smoothstep(0.00, 0.11, phase_b) * (1.0 - smoothstep(0.18, 0.40, phase_b));
	float electric = smoothstep(0.58, 0.94, grain) * noise_strength;
	float flow = sweep_a * 0.78 + sweep_b * 0.32 + electric * 0.20;

	float base_alpha = soft_line * 0.16 + core_line * 0.32;
	float flow_alpha = flow * (soft_line * 0.22 + core_line * 0.38);
	float alpha = clamp((base_alpha + flow_alpha) * alpha_scale, 0.0, 0.78);
	vec3 base_rgb = mix(mist_color.rgb, ring_color.rgb, 0.55 + core_line * 0.24);
	vec3 rgb = base_rgb + ring_color.rgb * flow * 0.34;
	COLOR = vec4(rgb, alpha);
}
""";

	[Signal] public delegate void CardHoveredEventHandler(CardUI card, bool isHovered);
	[Signal] public delegate void CardButtonDownEventHandler(CardUI card);
	[Signal] public delegate void CardButtonUpEventHandler(CardUI card);
	[Signal] public delegate void CardPressedEventHandler(CardUI card);

	private PanelContainer _cardBackground = null!;
	private MeshInstance2D _usableGlow = null!;
	private MeshInstance2D _selectionBorder = null!;
	private Label _typeLabel = null!;
	private Label _nameLabel = null!;
	private RichTextLabel _descLabel = null!;
	private Button _clickShield = null!;
	private StyleBox? _normalPanelStyle;
	private Color _targetModulate = Colors.White;

	public Vector2 TargetPosition { get; set; }
	public float TargetRotation { get; set; }
	public Vector2 TargetScale { get; set; } = Vector2.One;
	public int HandIndex { get; set; }
	public string HoverTooltipText { get; private set; } = "";

	public int CardInstanceId { get; private set; } = -1;
	private bool _isDisabled;
	private bool _hasLayoutTarget;

	public override void _Ready()
	{
		_cardBackground = GetNode<PanelContainer>("%CardBackground");
		_typeLabel = GetNode<Label>("%TypeLabel");
		_nameLabel = GetNode<Label>("%NameLabel");
		_descLabel = GetNode<RichTextLabel>("%DescLabel");
		_clickShield = GetNode<Button>("%ClickShield");
		_normalPanelStyle = _cardBackground.GetThemeStylebox("panel");
		_usableGlow = CreateUsableGlow();
		AddChild(_usableGlow);
		MoveChild(_usableGlow, GetChildCount() - 2);
		_selectionBorder = CreateSelectionBorder();
		AddChild(_selectionBorder);
		MoveChild(_selectionBorder, GetChildCount() - 2);
		Resized += RefreshBorderMeshes;

		_clickShield.MouseEntered += () => EmitSignal(SignalName.CardHovered, this, true);
		_clickShield.MouseExited += () => EmitSignal(SignalName.CardHovered, this, false);
		_clickShield.ButtonDown += () =>
		{
			if (!_isDisabled)
				EmitSignal(SignalName.CardButtonDown, this);
		};
		_clickShield.ButtonUp += () =>
		{
			if (!_isDisabled)
				EmitSignal(SignalName.CardButtonUp, this);
		};
		_clickShield.Pressed += () =>
		{
			if (!_isDisabled)
				EmitSignal(SignalName.CardPressed, this);
		};

		// 设置 Pivot 为底部中央，让堆叠偏转和悬停拉直时卡牌底部相对稳定
		PivotOffset = new Vector2(Size.X / 2.0f, Size.Y);
		RefreshBorderMeshes();
	}

	public override void _Process(double delta)
	{
		// 使用 Lerp 插值进行平滑动效过渡，带来顺滑肉感
		Position = Position.Lerp(TargetPosition, (float)delta * 12.0f);
		Rotation = Mathf.Lerp(Rotation, TargetRotation, (float)delta * 12.0f);
		Scale = Scale.Lerp(TargetScale, (float)delta * 12.0f);
		Modulate = Modulate.Lerp(_targetModulate, (float)delta * 10.0f);
	}

	public void SetLayoutTarget(Vector2 position, float rotation, Vector2 scale)
	{
		TargetPosition = position;
		TargetRotation = rotation;
		TargetScale = scale;

		if (_hasLayoutTarget)
			return;

		Position = TargetPosition;
		Rotation = TargetRotation;
		Scale = TargetScale;
		_hasLayoutTarget = true;
	}

	public void SetInteractiveHeight(float height)
	{
		var clampedHeight = Mathf.Clamp(height, 1.0f, Size.Y);
		_clickShield.AnchorLeft = 0.0f;
		_clickShield.AnchorTop = 0.0f;
		_clickShield.AnchorRight = 1.0f;
		_clickShield.AnchorBottom = 0.0f;
		_clickShield.OffsetLeft = 0.0f;
		_clickShield.OffsetTop = 0.0f;
		_clickShield.OffsetRight = 0.0f;
		_clickShield.OffsetBottom = clampedHeight;
	}

	public void Setup(CardInstance card, bool isPending, bool disabled, string tooltipText)
	{
		CardInstanceId = card.InstanceId;
		HoverTooltipText = tooltipText;

		_typeLabel.Text = Main.CardTypeName(card.Definition);
		_nameLabel.Text = card.Name;
		_descLabel.Text = card.Definition.Description;

		_isDisabled = disabled;
		_clickShield.Disabled = false;
		_clickShield.TooltipText = "";
		_clickShield.MouseDefaultCursorShape = disabled ? CursorShape.Arrow : CursorShape.PointingHand;
		ApplyVisualState(isPending, disabled);
	}

	public Vector2 AimOriginGlobalPosition()
	{
		return GetGlobalTransformWithCanvas() * new Vector2(Size.X * 0.5f, Size.Y * 0.30f);
	}

	private void ApplyVisualState(bool isPending, bool disabled)
	{
		_targetModulate = disabled && !isPending
			? new Color(0.62f, 0.66f, 0.68f, 0.50f)
			: Colors.White;

		if (_cardBackground == null)
			return;

		_cardBackground.AddThemeStyleboxOverride("panel", _normalPanelStyle);
		if (_usableGlow != null)
			_usableGlow.Visible = !disabled;
		if (_selectionBorder != null)
			_selectionBorder.Visible = isPending;
	}

	private static MeshInstance2D CreateUsableGlow()
	{
		var material = new ShaderMaterial
		{
			Shader = new Shader { Code = UsableGlowShader }
		};
		var core = UsableGlowCoreColor;
		core.A = UsableGlowAlpha;
		var mist = UsableGlowMistColor;
		mist.A = UsableGlowAlpha * 0.46f;
		material.SetShaderParameter("glow_color", core);
		material.SetShaderParameter("mist_color", mist);
		material.SetShaderParameter("breath_speed", UsableGlowBreathSpeed);
		material.SetShaderParameter("noise_speed", UsableGlowNoiseSpeed);
		material.SetShaderParameter("noise_strength", UsableGlowNoiseStrength);
		material.SetShaderParameter("alpha_scale", UsableGlowAlpha);

		return new MeshInstance2D
		{
			Name = "UsableGlow",
			Visible = false,
			ZIndex = 30,
			Material = material
		};
	}

	private static MeshInstance2D CreateSelectionBorder()
	{
		var material = new ShaderMaterial
		{
			Shader = new Shader { Code = SelectionBorderShader }
		};
		var core = SelectionCoreColor;
		core.A = SelectionAlpha;
		var mist = SelectionMistColor;
		mist.A = SelectionAlpha * 0.34f;
		material.SetShaderParameter("ring_color", core);
		material.SetShaderParameter("mist_color", mist);
		material.SetShaderParameter("flow_speed", SelectionFlowSpeed);
		material.SetShaderParameter("noise_strength", SelectionNoiseStrength);
		material.SetShaderParameter("alpha_scale", SelectionAlpha);

		return new MeshInstance2D
		{
			Name = "SelectionBorder",
			Visible = false,
			ZIndex = 40,
			Material = material
		};
	}

	private void RefreshBorderMeshes()
	{
		if (_usableGlow != null)
			_usableGlow.Mesh = BuildRoundedBorderMesh(UsableGlowBorderWidth, UsableGlowPadding, SelectionCornerRadius, UsableGlowUnevenAmplitude);
		if (_selectionBorder == null)
			return;
		_selectionBorder.Mesh = BuildSelectionBorderMesh();
	}

	private ArrayMesh BuildSelectionBorderMesh()
	{
		return BuildRoundedBorderMesh(SelectionBorderWidth, SelectionBorderPadding, SelectionCornerRadius);
	}

	private ArrayMesh BuildRoundedBorderMesh(float borderWidth, float padding, float cornerRadius, float outerUnevenAmplitude = 0.0f)
	{
		var size = Size;
		if (size.X <= 1.0f || size.Y <= 1.0f)
			size = CustomMinimumSize;

		var halfWidth = borderWidth * 0.5f;
		var outerRect = new Rect2(
			new Vector2(-padding, -padding),
			size + Vector2.One * padding * 2.0f
		);
		var innerRect = new Rect2(
			new Vector2(padding + halfWidth, padding + halfWidth),
			size - Vector2.One * (padding + halfWidth) * 2.0f
		);
		var outer = RoundedRectLoop(outerRect, cornerRadius + padding + halfWidth, SelectionCornerSegments);
		var inner = RoundedRectLoop(innerRect, Mathf.Max(cornerRadius - padding - halfWidth, 1.0f), SelectionCornerSegments);
		var count = outer.Count;
		var vertices = new Vector3[(count + 1) * 2];
		var uvs = new Vector2[(count + 1) * 2];
		var indices = new int[count * 6];

		for (var index = 0; index <= count; index++)
		{
			var sourceIndex = index % count;
			var u = index / (float)count;
			var vertexBase = index * 2;
			var innerPoint = inner[sourceIndex];
			var outerPoint = outer[sourceIndex];
			if (outerUnevenAmplitude > 0.0f)
			{
				var unevenU = sourceIndex / (float)count;
				var outward = (outerPoint - innerPoint).Normalized();
				if (outward.LengthSquared() <= 0.0001f)
					outward = (outerPoint - size * 0.5f).Normalized();
				var uneven = outerUnevenAmplitude * (
					Mathf.Sin(unevenU * Mathf.Pi * 6.0f + 0.7f) * 0.52f
					+ Mathf.Sin(unevenU * Mathf.Pi * 14.0f + 1.9f) * 0.31f
					+ Mathf.Sin(unevenU * Mathf.Pi * 26.0f + 2.4f) * 0.17f
				);
				outerPoint += outward * uneven;
			}
			vertices[vertexBase] = new Vector3(innerPoint.X, innerPoint.Y, 0.0f);
			vertices[vertexBase + 1] = new Vector3(outerPoint.X, outerPoint.Y, 0.0f);
			uvs[vertexBase] = new Vector2(u, 0.0f);
			uvs[vertexBase + 1] = new Vector2(u, 1.0f);

			if (index >= count)
				continue;

			var triangleBase = index * 6;
			indices[triangleBase] = vertexBase;
			indices[triangleBase + 1] = vertexBase + 2;
			indices[triangleBase + 2] = vertexBase + 1;
			indices[triangleBase + 3] = vertexBase + 1;
			indices[triangleBase + 4] = vertexBase + 2;
			indices[triangleBase + 5] = vertexBase + 3;
		}

		var arrays = new Godot.Collections.Array();
		arrays.Resize((int)Mesh.ArrayType.Max);
		arrays[(int)Mesh.ArrayType.Vertex] = vertices;
		arrays[(int)Mesh.ArrayType.TexUV] = uvs;
		arrays[(int)Mesh.ArrayType.Index] = indices;

		var mesh = new ArrayMesh();
		mesh.AddSurfaceFromArrays(Mesh.PrimitiveType.Triangles, arrays);
		return mesh;
	}

	private static List<Vector2> RoundedRectLoop(Rect2 rect, float radius, int cornerSegments)
	{
		var result = new List<Vector2>((cornerSegments + 1) * 4);
		var clampedRadius = Mathf.Clamp(radius, 1.0f, Mathf.Min(rect.Size.X, rect.Size.Y) * 0.5f);
		var left = rect.Position.X;
		var top = rect.Position.Y;
		var right = rect.Position.X + rect.Size.X;
		var bottom = rect.Position.Y + rect.Size.Y;

		AppendCorner(result, new Vector2(right - clampedRadius, bottom - clampedRadius), 0.0f, Mathf.Pi * 0.5f, clampedRadius, cornerSegments);
		AppendCorner(result, new Vector2(left + clampedRadius, bottom - clampedRadius), Mathf.Pi * 0.5f, Mathf.Pi, clampedRadius, cornerSegments);
		AppendCorner(result, new Vector2(left + clampedRadius, top + clampedRadius), Mathf.Pi, Mathf.Pi * 1.5f, clampedRadius, cornerSegments);
		AppendCorner(result, new Vector2(right - clampedRadius, top + clampedRadius), Mathf.Pi * 1.5f, Mathf.Pi * 2.0f, clampedRadius, cornerSegments);
		return result;
	}

	private static void AppendCorner(List<Vector2> points, Vector2 center, float startAngle, float endAngle, float radius, int segments)
	{
		for (var index = 0; index <= segments; index++)
		{
			if (points.Count > 0 && index == 0)
				continue;
			var t = index / (float)segments;
			var angle = Mathf.Lerp(startAngle, endAngle, t);
			points.Add(center + Vector2.Right.Rotated(angle) * radius);
		}
	}
}
