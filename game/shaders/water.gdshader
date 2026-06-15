// Toon-вода для пруда: лёгкие волны (vertex), цвет по «глубине» (радиально от
// центра диска), пенная кромка у берега и полупрозрачность. Стиль — под общий
// cel-вид (diffuse_toon). Диск строится центрированным в origin, поэтому
// «радиус» считается прямо из локальных координат вершины.
shader_type spatial;
render_mode cull_disabled, diffuse_toon;

uniform vec4 shallow_color : source_color = vec4(0.32, 0.72, 0.78, 1.0); // у берега
uniform vec4 deep_color : source_color = vec4(0.10, 0.34, 0.55, 1.0);    // в центре
uniform vec4 foam_color : source_color = vec4(0.92, 0.97, 1.0, 1.0);     // пена
uniform float radius = 7.0;
uniform float wave_amp = 0.06;
uniform float wave_freq = 1.6;
uniform float wave_speed = 1.2;
uniform float water_alpha : hint_range(0.0, 1.0) = 0.86;

varying float v_radial;   // 0 в центре .. 1 у кромки

void vertex() {
	v_radial = clamp(length(VERTEX.xz) / radius, 0.0, 1.0);
	float w = sin(VERTEX.x * wave_freq + TIME * wave_speed)
			+ cos(VERTEX.z * wave_freq * 1.3 + TIME * wave_speed * 0.9);
	VERTEX.y += w * wave_amp;
}

void fragment() {
	// Центр глубокий (тёмный), берег мелкий (светлый).
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, v_radial);
	// Пенный поясок у самой кромки.
	float foam = smoothstep(0.82, 0.97, v_radial) * (1.0 - smoothstep(0.985, 1.0, v_radial));
	col = mix(col, foam_color.rgb, foam);
	ALBEDO = col;
	ROUGHNESS = 0.85;
	METALLIC = 0.0;
	ALPHA = water_alpha;
}
