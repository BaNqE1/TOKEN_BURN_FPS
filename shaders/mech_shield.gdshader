shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 乗り手を包む六角形のシールド。残りが減ると、割れ目が増えてちらつく。撃たれた所から光の輪が広がる。

uniform vec3 color : source_color = vec3(0.3, 0.65, 1.0);
uniform vec3 size = vec3(0.45, 0.62, 0.45);  // 中心から端まで(m)
uniform float left = 1.0;                    // 残りの割合
uniform float opening = 1.0;                 // 出てくるとき、下から上へ 0→1
uniform vec3 hit = vec3(0.0, 1.0, 0.0);      // 最後に撃たれた向き
uniform float age = 9.0;                     // それから何秒たったか
varying vec3 dir;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	dir = normalize(VERTEX);
}

void fragment() {
	vec3 d = normalize(dir);
	// 経度と高さで六角形を並べる。1周にちょうど入る数にして、つなぎ目を出さない
	vec2 p = vec2(atan(d.x, d.z) / TAU * 18.0, asin(clamp(d.y, -1.0, 1.0)) * 6.0);
	const vec2 GRID = vec2(1.0, 1.7320508);
	vec2 a = mod(p, GRID) - GRID * 0.5;
	vec2 b = mod(p + GRID * 0.5, GRID) - GRID * 0.5;
	bool first = dot(a, a) < dot(b, b);
	vec2 q = first ? a : b;
	vec2 cell = first ? floor(p / GRID) : floor((p + GRID * 0.5) / GRID) + 0.5;
	cell.x = mod(cell.x + 0.001, 18.0);
	vec2 r = abs(q);
	float edge = max(r.x, dot(r, normalize(GRID))) * 2.0;  // 真ん中が0、縁が1
	float line = smoothstep(0.86, 0.97, edge);
	float pole = 1.0 - smoothstep(0.75, 0.97, abs(d.y));   // てっぺんの、細くつぶれた形は隠す

	float luck = hash(cell);
	float hurt = 1.0 - left;
	float gone = step(luck, hurt * 0.75 - 0.08);                         // 消えた升目
	float blink = step(0.6, hurt) * step(hash(cell + floor(TIME * 9.0)), hurt * 0.5);
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);

	float away = length((d - normalize(hit)) * size);
	float wave = exp(-pow((away - age * 2.2) * 9.0, 2.0)) * exp(-age * 4.0);
	float spot = exp(-away * 7.0) * exp(-age * 6.0);

	float alpha = (0.05 + line * pole * 0.3 + rim * 0.42) * (1.0 - gone * 0.85) * (1.0 - blink * 0.8);
	alpha += (wave * (0.5 + line) + spot * 1.3) * 0.85;
	float top = (d.y + 1.0) * 0.5;
	alpha *= smoothstep(0.0, 0.05, opening - top);
	alpha += exp(-abs(opening - top) * 30.0) * step(opening, 0.999) * 0.8;
	vec3 weak = mix(color, vec3(1.0, 0.9, 0.55), smoothstep(0.5, 0.95, hurt) * 0.35);
	ALBEDO = mix(weak, vec3(1.0), clamp(spot * 1.4 + wave * 0.8 + line * 0.25, 0.0, 0.95));
	ALPHA = clamp(alpha, 0.0, 0.92);
}
