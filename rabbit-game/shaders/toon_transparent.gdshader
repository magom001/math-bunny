// Toon-шейдер с управляемой ПРОЗРАЧНОСТЬЮ — для интерактивных объектов
// (каменоломня «пульсирует», подсказывая, что в неё можно войти).
// Идентичен toon.gdshader по освещению, но пишет ALPHA → попадает в
// прозрачный конвейер. Вынесен отдельным шейдером, чтобы НЕ включать
// прозрачность для всех обычных toon-мешей (это било бы по сортировке/перфу).
shader_type spatial;
render_mode cull_back, diffuse_toon, specular_disabled;

uniform vec4 albedo : source_color = vec4(0.55, 0.57, 0.62, 1.0);
uniform float alpha : hint_range(0.0, 1.0) = 1.0;   // 1 = непрозрачно
uniform int steps : hint_range(2, 4) = 3;
uniform float shadow_tint : hint_range(0.0, 1.0) = 0.32;
uniform float band_smooth : hint_range(0.0, 0.2) = 0.02;

void fragment() {
	ALBEDO = albedo.rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = alpha;
}

void light() {
	float ndotl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float f = float(steps);
	float lo = floor(ndotl * f) / f;
	float hi = ceil(ndotl * f) / f;
	float frac = ndotl * f - floor(ndotl * f);
	float level = mix(lo, hi, smoothstep(0.5 - band_smooth * f, 0.5 + band_smooth * f, frac));
	float lit = mix(shadow_tint, 1.0, level);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * lit;
}
