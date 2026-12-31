shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 照準は常に弾の飛ぶ方向に浮かび、窓を通してだけ見える(本物のホロサイトと同じ)
uniform vec4 reticle : source_color = vec4(1.0, 0.12, 0.08, 1.0);
uniform float ring_radius = 0.017;
uniform float ring_width = 0.0016;
uniform float dot_radius = 0.0017;

void vertex() {
	Z_CLIP_SCALE = 0.2;
}

void fragment() {
	float r = length(VERTEX.xy / -VERTEX.z);
	float aa = max(fwidth(r), 0.00001);
	float ring = 1.0 - smoothstep(ring_width * 0.5, ring_width * 0.5 + aa, abs(r - ring_radius));
	float point = 1.0 - smoothstep(dot_radius, dot_radius + aa, r);
	float lit = max(ring, point);
	ALBEDO = reticle.rgb;
	ALPHA = lit;
}
