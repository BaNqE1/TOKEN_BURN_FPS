shader_type spatial;
// メカの塗装。敵のメカは、紺の装甲と水色の光を赤くする。

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float enemy = 0.0;
uniform float near = 1.0;   // 自分の画面では 0.2。壁に近づいてもめり込んで見えない
uniform float flash = 0.0;  // 撃たれた直後

void vertex() {
	Z_CLIP_SCALE = near;
}

void fragment() {
	vec3 c = texture(paint, UV).rgb;
	float light = max(c.g, c.b);
	float blue = clamp((c.b - c.r) / max(c.b, 0.001) * 1.6, 0.0, 1.0);
	c = mix(c, vec3(1.9, 0.22, 0.2) * light, blue * enemy);
	float lamp = smoothstep(0.55, 0.9, light) * blue;  // 水色の細い光
	ALBEDO = mix(c, vec3(1.0), flash * 0.5);
	ROUGHNESS = 0.55;
	METALLIC = 0.1;
	EMISSION = c * (0.12 + lamp * 1.5) + vec3(flash * 0.3);
}
