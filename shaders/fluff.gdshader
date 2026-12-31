shader_type spatial;
render_mode cull_back;
// 白いふわふわの毛。少しずつ大きい球を重ね、外側ほど毛先だけを残す。

uniform float layer = 0.0;   // 0=根元 1=毛先
uniform float near = 1.0;    // 自分の画面では 0.2。壁に近づいてもめり込んで見えない
varying vec3 dir;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void vertex() {
	Z_CLIP_SCALE = near;
	dir = normalize(VERTEX);
}

void fragment() {
	vec3 d = normalize(dir);
	d = normalize(d + 0.10 * layer * sin(d.yzx * 7.0 + 1.3));  // 毛先を寝かせて、綿のように見せる
	vec3 p = d * 34.0;
	vec3 cell = floor(p);
	// 毛の束: 大きなむらで長さを変え、輪郭をもこもこにする
	float clump = 0.5 + 0.5 * sin(d.x * 11.0 + 2.0 * sin(d.y * 9.0)) * sin(d.y * 12.0 + d.z * 8.0);
	float len = mix(0.45, 1.0, clump) * (0.75 + 0.25 * hash(cell));
	float width = length(fract(p) - 0.5) * 1.35;
	if (layer > 0.0 && (layer > len || width > 1.25 - 0.55 * layer / len)) {
		discard;
	}
	ALBEDO = mix(vec3(0.80, 0.84, 0.93), vec3(1.0, 0.985, 0.97), smoothstep(0.0, 0.7, layer));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = ALBEDO * 0.15;
}
