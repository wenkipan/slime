# 卡牌边框流动特效实现步骤

## 目标

用一层独立的边框流光表现卡牌状态，例如“可打出”“选中”“待结算”。流光只覆盖卡牌边框，不遮挡卡名、类型和描述文本。

## 步骤

### 1. 新增边框流光节点

在卡牌 UI 中新增一个独立节点，例如 `CardBorderFlow`。

- 放在卡牌底色和文字之上。
- 放在点击遮罩之下。
- 不接收鼠标事件。
- 每张卡使用独立材质实例，避免参数互相影响。

### 2. 根据卡牌尺寸生成边框 Mesh

用脚本按当前卡牌实际尺寸生成圆角矩形边框网格。

需要的参数：

- 卡牌宽高。
- 圆角半径。
- 边框宽度。
- 圆角分段数，第一版可用每角 8-12 段。

网格由两圈顶点组成：

- 外圈：卡牌边框外边界。
- 内圈：向内收缩后的边框内边界。

如果边缘锯齿明显，再额外增加一圈透明过渡顶点做柔边。

### 3. 写入展开后的 UV

生成网格时同时写入 UV。

- `UV.x` 沿边框方向递增。
- `UV.y` 从边框内侧到外侧。
- `UV.x` 按真实弧长累计，不要四条边平均分配。
- 接缝放在卡牌底边或其他不显眼的位置。

这样流光会沿边框稳定移动，长边和短边不会出现明显速度不一致。

### 4. 编写流光 Shader

Shader 只负责根据 UV 滚动采样循环噪波或渐变。

```glsl
shader_type canvas_item;
render_mode unshaded, blend_add;

uniform sampler2D flow_noise : filter_linear, repeat_enable;
uniform vec4 glow_color : source_color = vec4(0.14, 0.90, 0.22, 1.0);
uniform vec4 hot_color : source_color = vec4(0.78, 1.0, 0.34, 1.0);
uniform float flow_speed = 0.32;
uniform float glow_intensity = 0.9;
uniform float opacity = 0.85;
uniform float time_offset = 0.0;

void fragment() {
	float u = fract(UV.x - TIME * flow_speed + time_offset);
	float mask = texture(flow_noise, vec2(u, UV.y)).r;
	float stream = smoothstep(0.35, 0.9, mask);
	vec3 rgb = mix(glow_color.rgb, hot_color.rgb, stream) * stream * glow_intensity;
	COLOR = vec4(rgb, stream * opacity);
}
```

第一版先保持简单，确认移动方向、速度、接缝和亮度都正常后，再增加多层噪波或脉冲细节。

### 5. 接入卡牌状态

根据卡牌状态设置 shader 参数和节点显隐。

- 可打出：显示弱流光，慢速。
- 选中：提高亮度和透明度。
- 待结算：提高速度或增加脉冲。
- 禁用：关闭流光。

每张卡设置不同的 `time_offset`，避免整排手牌同步闪烁。

### 6. 在尺寸变化时重建 Mesh

卡牌尺寸、圆角半径或边框宽度变化时，重新生成边框 mesh。

触发场景：

- 卡牌初始化。
- UI resize。
- 卡牌样式配置变化。
- 横版或特殊尺寸卡牌切换。

不要手工维护多套固定网格，避免卡牌视觉调整后边框错位。

### 7. 检查效果

完成后检查：

- 流光只出现在边框上。
- 卡牌文字没有被遮挡。
- hover、选中、缩放时边框不漂移。
- 圆角处没有断裂或闪烁。
- 接缝不明显。
- 禁用卡不会显示强流光。
- 多张手牌同时显示时没有明显卡顿。
