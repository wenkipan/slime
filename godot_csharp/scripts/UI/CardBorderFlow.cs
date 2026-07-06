using Godot;
using System;
using System.Collections.Generic;

public enum CardBorderFlowMode
{
	Off,
	Usable,
	Selected,
	Pending
}

public partial class CardBorderFlow : MeshInstance2D
{
	[Export] public float CornerRadius { get; set; } = 24.0f;
	[Export] public float BorderWidth { get; set; } = 24.0f;
	[Export] public float OuterPadding { get; set; } = 10.0f;
	[Export] public int CornerSegments { get; set; } = 18;

	private static readonly FlowPreset HiddenPreset = new(
		new Color(0.0f, 0.0f, 0.0f, 0.0f),
		new Color(0.0f, 0.0f, 0.0f, 0.0f),
		0.0f,
		0.0f,
		0.0f,
		0.0f,
		0.0f,
		0.045f,
		0.30f,
		0.0f,
		0.0f,
		0.0f
	);

	private static readonly FlowPreset UsablePreset = new(
		new Color(0.18f, 0.88f, 0.36f, 1.0f),
		new Color(0.76f, 1.0f, 0.34f, 1.0f),
		0.18f,
		1.05f,
		0.62f,
		0.09f,
		0.10f,
		0.045f,
		0.30f,
		0.30f,
		0.34f,
		0.18f
	);

	private static readonly FlowPreset SelectedPreset = new(
		new Color(0.30f, 0.82f, 1.0f, 1.0f),
		new Color(0.88f, 1.0f, 1.0f, 1.0f),
		0.24f,
		1.18f,
		0.82f,
		0.13f,
		0.18f,
		0.052f,
		0.32f,
		0.38f,
		0.48f,
		0.26f
	);

	private static readonly FlowPreset PendingPreset = new(
		new Color(0.36f, 0.88f, 1.0f, 1.0f),
		new Color(0.96f, 1.0f, 0.58f, 1.0f),
		0.34f,
		1.28f,
		0.92f,
		0.16f,
		0.28f,
		0.058f,
		0.34f,
		0.48f,
		0.56f,
		0.34f
	);

	private ShaderMaterial? _flowMaterial;
	private CardBorderFlowMode _mode = CardBorderFlowMode.Off;
	private Vector2 _lastMeshSize = new(-1.0f, -1.0f);
	private float _timeOffset;

	public override void _Ready()
	{
		if (Material is ShaderMaterial shaderMaterial)
		{
			_flowMaterial = shaderMaterial.Duplicate() as ShaderMaterial;
			Material = _flowMaterial;
		}

		SetMode(_mode);
		SetShaderParameter("time_offset", _timeOffset);
	}

	public void SetCardSeed(int cardInstanceId, int handIndex)
	{
		_timeOffset = StableTimeOffset(cardInstanceId, handIndex);
		SetShaderParameter("time_offset", _timeOffset);
	}

	public void SetMode(CardBorderFlowMode mode)
	{
		_mode = mode;
		Visible = mode != CardBorderFlowMode.Off;
		ApplyPreset(PresetFor(mode));
	}

	public void RefreshMesh(Vector2 cardSize)
	{
		if (cardSize.X <= 1.0f || cardSize.Y <= 1.0f)
		{
			Mesh = null;
			_lastMeshSize = new Vector2(-1.0f, -1.0f);
			return;
		}

		if (Mesh != null && _lastMeshSize.IsEqualApprox(cardSize))
			return;

		Mesh = BuildRoundedBorderMesh(cardSize, BorderWidth, OuterPadding, CornerRadius, Math.Max(3, CornerSegments));
		_lastMeshSize = cardSize;
	}

	private void ApplyPreset(FlowPreset preset)
	{
		SetShaderParameter("glow_color", preset.GlowColor);
		SetShaderParameter("hot_color", preset.HotColor);
		SetShaderParameter("flow_speed", preset.FlowSpeed);
		SetShaderParameter("glow_intensity", preset.GlowIntensity);
		SetShaderParameter("opacity", preset.Opacity);
		SetShaderParameter("base_alpha", preset.BaseAlpha);
		SetShaderParameter("pulse_strength", preset.PulseStrength);
		SetShaderParameter("primary_width", preset.PrimaryWidth);
		SetShaderParameter("primary_trail", preset.PrimaryTrail);
		SetShaderParameter("secondary_strength", preset.SecondaryStrength);
		SetShaderParameter("halo_strength", preset.HaloStrength);
		SetShaderParameter("line_strength", preset.LineStrength);
	}

	private void SetShaderParameter(string name, Variant value)
	{
		_flowMaterial?.SetShaderParameter(name, value);
	}

	private static FlowPreset PresetFor(CardBorderFlowMode mode)
	{
		return mode switch
		{
			CardBorderFlowMode.Usable => UsablePreset,
			CardBorderFlowMode.Selected => SelectedPreset,
			CardBorderFlowMode.Pending => PendingPreset,
			_ => HiddenPreset
		};
	}

	private static float StableTimeOffset(int cardInstanceId, int handIndex)
	{
		unchecked
		{
			var value = (uint)cardInstanceId * 747796405u + (uint)(handIndex + 1) * 2891336453u;
			value ^= value >> 16;
			value *= 2246822519u;
			value ^= value >> 13;
			value *= 3266489917u;
			value ^= value >> 16;
			return (value & 0x00ffffffu) / 16777215.0f;
		}
	}

	private static ArrayMesh BuildRoundedBorderMesh(Vector2 size, float borderWidth, float outerPadding, float cornerRadius, int cornerSegments)
	{
		var width = Mathf.Max(1.0f, borderWidth);
		var padding = Mathf.Clamp(outerPadding, 0.0f, Mathf.Max(0.0f, width - 1.0f));
		var maxInset = Mathf.Max(1.0f, Mathf.Min(size.X, size.Y) * 0.45f);
		var innerInset = Mathf.Clamp(width - padding, 1.0f, maxInset);
		var outerRect = new Rect2(
			new Vector2(-padding, -padding),
			size + Vector2.One * padding * 2.0f
		);
		var innerRect = new Rect2(
			new Vector2(innerInset, innerInset),
			size - Vector2.One * innerInset * 2.0f
		);
		var outer = RoundedRectPath(outerRect, cornerRadius + padding, cornerSegments);
		var inner = RoundedRectPath(innerRect, Mathf.Max(1.0f, cornerRadius - innerInset), cornerSegments);
		var count = Math.Min(outer.Count, inner.Count);
		var centerPath = new Vector2[count];
		var cumulativeLength = new float[count + 1];

		for (var index = 0; index < count; index++)
			centerPath[index] = (outer[index] + inner[index]) * 0.5f;
		for (var index = 1; index <= count; index++)
			cumulativeLength[index] = cumulativeLength[index - 1] + centerPath[index - 1].DistanceTo(centerPath[index % count]);

		var totalLength = Mathf.Max(0.001f, cumulativeLength[count]);
		var vertices = new Vector3[(count + 1) * 2];
		var uvs = new Vector2[(count + 1) * 2];
		var indices = new int[count * 6];

		for (var index = 0; index <= count; index++)
		{
			var sourceIndex = index % count;
			var vertexBase = index * 2;
			var u = cumulativeLength[index] / totalLength;

			vertices[vertexBase] = ToVector3(inner[sourceIndex]);
			vertices[vertexBase + 1] = ToVector3(outer[sourceIndex]);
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

	private static List<Vector2> RoundedRectPath(Rect2 rect, float radius, int cornerSegments)
	{
		var result = new List<Vector2>(cornerSegments * 4 + 5);
		var clampedRadius = Mathf.Clamp(radius, 1.0f, Mathf.Min(rect.Size.X, rect.Size.Y) * 0.5f);
		var left = rect.Position.X;
		var top = rect.Position.Y;
		var right = rect.Position.X + rect.Size.X;
		var bottom = rect.Position.Y + rect.Size.Y;
		var centerX = rect.Position.X + rect.Size.X * 0.5f;

		result.Add(new Vector2(centerX, bottom));
		result.Add(new Vector2(right - clampedRadius, bottom));
		AppendArc(result, new Vector2(right - clampedRadius, bottom - clampedRadius), Mathf.Pi * 0.5f, 0.0f, clampedRadius, cornerSegments, true);
		result.Add(new Vector2(right, top + clampedRadius));
		AppendArc(result, new Vector2(right - clampedRadius, top + clampedRadius), 0.0f, -Mathf.Pi * 0.5f, clampedRadius, cornerSegments, true);
		result.Add(new Vector2(left + clampedRadius, top));
		AppendArc(result, new Vector2(left + clampedRadius, top + clampedRadius), -Mathf.Pi * 0.5f, -Mathf.Pi, clampedRadius, cornerSegments, true);
		result.Add(new Vector2(left, bottom - clampedRadius));
		AppendArc(result, new Vector2(left + clampedRadius, bottom - clampedRadius), Mathf.Pi, Mathf.Pi * 0.5f, clampedRadius, cornerSegments, true);
		return result;
	}

	private static void AppendArc(List<Vector2> points, Vector2 center, float startAngle, float endAngle, float radius, int segments, bool skipFirst)
	{
		var startIndex = skipFirst ? 1 : 0;
		for (var index = startIndex; index <= segments; index++)
		{
			var t = index / (float)segments;
			var angle = Mathf.Lerp(startAngle, endAngle, t);
			points.Add(center + Vector2.Right.Rotated(angle) * radius);
		}
	}

	private static Vector3 ToVector3(Vector2 value)
	{
		return new Vector3(value.X, value.Y, 0.0f);
	}

	private readonly struct FlowPreset
	{
		public readonly Color GlowColor;
		public readonly Color HotColor;
		public readonly float FlowSpeed;
		public readonly float GlowIntensity;
		public readonly float Opacity;
		public readonly float BaseAlpha;
		public readonly float PulseStrength;
		public readonly float PrimaryWidth;
		public readonly float PrimaryTrail;
		public readonly float SecondaryStrength;
		public readonly float HaloStrength;
		public readonly float LineStrength;

		public FlowPreset(
			Color glowColor,
			Color hotColor,
			float flowSpeed,
			float glowIntensity,
			float opacity,
			float baseAlpha,
			float pulseStrength,
			float primaryWidth,
			float primaryTrail,
			float secondaryStrength,
			float haloStrength,
			float lineStrength
		)
		{
			GlowColor = glowColor;
			HotColor = hotColor;
			FlowSpeed = flowSpeed;
			GlowIntensity = glowIntensity;
			Opacity = opacity;
			BaseAlpha = baseAlpha;
			PulseStrength = pulseStrength;
			PrimaryWidth = primaryWidth;
			PrimaryTrail = primaryTrail;
			SecondaryStrength = secondaryStrength;
			HaloStrength = haloStrength;
			LineStrength = lineStrength;
		}
	}
}
