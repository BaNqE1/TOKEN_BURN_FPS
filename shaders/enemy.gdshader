shader_type spatial;
render_mode unshaded, cull_disabled;
// 敵の服と髪。模様の青い所だけを赤くする。肌、白、線の濃さはそのまま。

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 color : source_color = vec3(0.95, 0.16, 0.14);
uniform float gain = 1.0;   // 淡い青(髪)でも、はっきり赤くするための強さ

void fragment() {
	vec3 c = texture(paint, UV).rgb;
	float light = max(c.g, c.b);
	float blue = clamp((c.b - c.r) / max(c.b, 0.001) * gain, 0.0, 1.0);
	ALBEDO = mix(c, color * light, blue);
}
