shader_type spatial;
render_mode cull_disabled;
// 自分の画面のAR。スコープを真後ろからのぞいたとき、筒の穴の中に写り込む銃自身を描かない。
// 腰だめやリロード中は、目が筒の軸から外れるので、何も消えない。

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float hole = 0.0182;     // 接眼側の穴の半径(m)
uniform float hole_z = 0.084;    // 接眼側の穴の位置
uniform float on_axis = 0.02;    // 目が軸からこれ以内なら、のぞいているとみなす

varying vec3 at;
varying flat vec3 eye;

void vertex() {
	Z_CLIP_SCALE = 0.2;
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

void fragment() {
	if (length(eye.xy) < on_axis && eye.z > hole_z && at.z < hole_z - 0.012) {
		vec3 through = mix(eye, at, (eye.z - hole_z) / (eye.z - at.z));
		if (length(through.xy) < hole) {
			discard;
		}
	}
	ALBEDO = texture(paint, UV).rgb * tint.rgb;
	ROUGHNESS = 0.7;
}
