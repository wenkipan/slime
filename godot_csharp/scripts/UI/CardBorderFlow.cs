using Godot;

public enum CardBorderFlowMode
{
	Off,
	Usable,
	Selected,
	Pending
}

public partial class CardBorderFlow : TextureRect
{
	[Export] public float CornerRadius { get; set; } = 24.0f;
	[Export] public float GlowPadding { get; set; } = 58.0f;

	private static readonly FlowPreset HiddenPreset = new(
		new Color(0.0f, 0.0f, 0.0f, 0.0f),
		new Color(0.0f, 0.0f, 0.0f, 0.0f),
		0.0f,
		0.0f,
		0.0f,
		0.0f,
		0.0f,
		0.0f,
		1.45f,
		1.25f,
		0.92f,
		0.018f,
		2.8f,
		0.18f,
		0.20f
	);

	private static readonly FlowPreset UsablePreset = new(
		new Color(0.13f, 1.0f, 0.38f, 1.0f),
		new Color(0.13f, 1.0f, 0.38f, 1.0f),
		0.62f,
		0.0f,
		0.68f,
		0.22f,
		0.42f,
		16.0f,
		1.45f,
		1.25f,
		0.92f,
		0.018f,
		2.8f,
		0.18f,
		0.20f
	);

	private static readonly FlowPreset SelectedPreset = new(
		new Color(0.13f, 1.0f, 0.38f, 1.0f),
		new Color(0.13f, 1.0f, 0.38f, 1.0f),
		0.72f,
		0.0f,
		0.78f,
		0.24f,
		0.48f,
		38.0f,
		1.36f,
		1.18f,
		0.86f,
		0.016f,
		2.55f,
		0.14f,
		0.24f
	);

	private static readonly FlowPreset PendingPreset = new(
		new Color(0.13f, 1.0f, 0.38f, 1.0f),
		new Color(0.13f, 1.0f, 0.38f, 1.0f),
		0.86f,
		0.0f,
		0.86f,
		0.28f,
		0.54f,
		40.0f,
		1.28f,
		1.05f,
		0.82f,
		0.014f,
		2.20f,
		0.12f,
		0.28f
	);

	private ShaderMaterial? _flowMaterial;
	private CardBorderFlowMode _mode = CardBorderFlowMode.Off;
	private static Texture2D? _fillTexture;
	private float _timeOffset;

	public override void _Ready()
	{
		MouseFilter = MouseFilterEnum.Ignore;
		ExpandMode = ExpandModeEnum.IgnoreSize;
		StretchMode = StretchModeEnum.Scale;

		if (Material is ShaderMaterial shaderMaterial)
		{
			_flowMaterial = shaderMaterial.Duplicate() as ShaderMaterial;
			Material = _flowMaterial;
		}

		SetShaderParameter("noise_texture", CreateNoiseTexture());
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

	public void RefreshLayout(Vector2 cardSize)
	{
		if (cardSize.X <= 1.0f || cardSize.Y <= 1.0f)
		{
			Texture = null;
			return;
		}

		var padding = Mathf.Max(0.0f, GlowPadding);
		Position = -Vector2.One * padding;
		Size = cardSize + Vector2.One * padding * 2.0f;
		CustomMinimumSize = Vector2.Zero;
		Texture = _fillTexture ??= CreateFillTexture();
		SetShaderParameter("rect_size_px", Size);
		SetShaderParameter("card_size_px", cardSize);
		SetShaderParameter("padding_px", padding);
		SetShaderParameter("corner_radius_px", CornerRadius);
	}

	private void ApplyPreset(FlowPreset preset)
	{
		SetShaderParameter("glow_color", preset.GlowColor);
		SetShaderParameter("hot_color", preset.HotColor);
		SetShaderParameter("flow_speed", preset.FlowSpeed);
		SetShaderParameter("glow_opacity", preset.GlowOpacity);
		SetShaderParameter("outline_opacity", preset.OutlineOpacity);
		SetShaderParameter("outline_flow_strength", preset.OutlineFlowStrength);
		SetShaderParameter("inner_edge_strength", preset.InnerEdgeStrength);
		SetShaderParameter("glow_radius_px", preset.GlowRadiusPx);
		SetShaderParameter("feather_power", preset.FeatherPower);
		SetShaderParameter("noise_scale", preset.NoiseScale);
		SetShaderParameter("noise_contrast", preset.NoiseContrast);
		SetShaderParameter("flow_warp", preset.FlowWarp);
		SetShaderParameter("wave_frequency", preset.WaveFrequency);
		SetShaderParameter("wave_noise_mix", preset.WaveNoiseMix);
		SetShaderParameter("wave_softness", preset.WaveSoftness);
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

	private static NoiseTexture2D CreateNoiseTexture()
	{
		var noise = new FastNoiseLite
		{
			Seed = 2407,
			NoiseType = FastNoiseLite.NoiseTypeEnum.Perlin,
			Frequency = 0.014f,
			FractalType = FastNoiseLite.FractalTypeEnum.Fbm,
			FractalOctaves = 2,
			FractalLacunarity = 2.08f,
			FractalGain = 0.35f
		};

		return new NoiseTexture2D
		{
			Width = 256,
			Height = 256,
			Seamless = true,
			Normalize = true,
			Noise = noise
		};
	}

	private static Texture2D CreateFillTexture()
	{
		var image = Image.CreateEmpty(1, 1, false, Image.Format.Rgba8);
		image.SetPixel(0, 0, Colors.White);
		return ImageTexture.CreateFromImage(image);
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

	private readonly struct FlowPreset
	{
		public readonly Color GlowColor;
		public readonly Color HotColor;
		public readonly float FlowSpeed;
		public readonly float GlowOpacity;
		public readonly float OutlineOpacity;
		public readonly float OutlineFlowStrength;
		public readonly float InnerEdgeStrength;
		public readonly float GlowRadiusPx;
		public readonly float FeatherPower;
		public readonly float NoiseScale;
		public readonly float NoiseContrast;
		public readonly float FlowWarp;
		public readonly float WaveFrequency;
		public readonly float WaveNoiseMix;
		public readonly float WaveSoftness;

		public FlowPreset(
			Color glowColor,
			Color hotColor,
			float flowSpeed,
			float glowOpacity,
			float outlineOpacity,
			float outlineFlowStrength,
			float innerEdgeStrength,
			float glowRadiusPx,
			float featherPower,
			float noiseScale,
			float noiseContrast,
			float flowWarp,
			float waveFrequency,
			float waveNoiseMix,
			float waveSoftness
		)
		{
			GlowColor = glowColor;
			HotColor = hotColor;
			FlowSpeed = flowSpeed;
			GlowOpacity = glowOpacity;
			OutlineOpacity = outlineOpacity;
			OutlineFlowStrength = outlineFlowStrength;
			InnerEdgeStrength = innerEdgeStrength;
			GlowRadiusPx = glowRadiusPx;
			FeatherPower = featherPower;
			NoiseScale = noiseScale;
			NoiseContrast = noiseContrast;
			FlowWarp = flowWarp;
			WaveFrequency = waveFrequency;
			WaveNoiseMix = waveNoiseMix;
			WaveSoftness = waveSoftness;
		}
	}
}
