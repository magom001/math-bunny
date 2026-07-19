// Cel / toon шейдер: ступенчатое освещение вместо плавного градиента.
// Даёт «мультяшный» аниме-вид (свет / полутень / тень резкими зонами).
// Параметр albedo задаёт базовый цвет (мы выставляем его из материала кролика).
shader_type spatial;
render_mode cull_back, diffuse_toon, specular_disabled;

uniform vec4 albedo : source_color = vec4(0.8, 0.5, 0.3, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.48, 0.54, 0.62, 1.0);
// Сколько ступеней света (2 = свет/тень, 3 = +полутень).
uniform int steps : hint_range(2, 4) = 3;
// Насколько тёмная теневая зона (0 = чёрная, 1 = без затемнения).
uniform float shadow_tint : hint_range(0.0, 1.0) = 0.52;
// Мягкая граница сохраняет toon-форму без жёстких аниме-полос.
uniform float band_smooth : hint_range(0.0, 0.2) = 0.07;

void fragment() {
	// COLOR — вершинный цвет: у террейна это высотный градиент, у прочих мешей = белый.
	ALBEDO = albedo.rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	// Ламбертовское освещение: насколько грань повёрнута к свету (0..1).
	float ndotl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);

	// Квантуем в ступени: непрерывное ndotl -> дискретные уровни.
	float f = float(steps);
	float lo = floor(ndotl * f) / f;
	float hi = ceil(ndotl * f) / f;
	// Лёгкое сглаживание границы (иначе ступени дают алиасинг по краю).
	float frac = ndotl * f - floor(ndotl * f);
	float level = mix(lo, hi, smoothstep(0.5 - band_smooth * f, 0.5 + band_smooth * f, frac));

	// Холодноватая тень подчёркивает тёплый солнечный свет.
	float lit = mix(shadow_tint, 1.0, level);
	vec3 tint = mix(shadow_color.rgb, LIGHT_COLOR, level);
	DIFFUSE_LIGHT += ALBEDO * tint * ATTENUATION * lit;
}
