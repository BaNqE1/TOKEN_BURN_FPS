shader_type spatial;
render_mode unshaded, cull_disabled;
// 敵と味方の服と髪。gain は模様の青い所だけを染める。肌、白、線の濃さはそのまま。
// wash は、もとの色に関係なく全体を染める。暗い服でも色が分かるよう、少し明るくする。

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 color : source_color = vec3(0.95, 0.16, 0.14);
uniform float gain = 1.0;   // 淡い青(髪)でも、はっきり赤くするための強さ
uniform float wash = 0.0;

void fragment() {
	vec3 c = texture(paint, UV).rgb;
	float light = max(c.g, c.b);
	float blue = clamp((c.b - c.r) / max(c.b, 0.001) * gain, 0.0, 1.0);
	c = mix(c, color * light, blue);
	ALBEDO = mix(c, color * (0.28 + 0.72 * light), wash);
}
