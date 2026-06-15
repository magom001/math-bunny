// Toon-трава для MultiMesh: каждый «пучок» — низкополигональный треугольник-лист.
// Низ темнее, верх светлее; верхушки качаются на ветру (vertex). Фаза ветра
// берётся из мировой позиции (MODEL_MATRIX), поэтому травинки колышутся вразнобой.
shader_type spatial;
render_mode cull_disabled, diffuse_toon;

uniform vec4 base_color : source_color = vec4(0.16, 0.40, 0.18, 1.0); // у земли
uniform vec4 tip_color : source_color = vec4(0.42, 0.70, 0.30, 1.0);  // верхушка
uniform float blade_height = 0.5;
uniform float wind_amp = 0.12;
uniform float wind_speed = 1.6;

varying float v_up;   // 0 у земли .. 1 на верхушке

void vertex() {
	v_up = clamp(VERTEX.y / blade_height, 0.0, 1.0);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = wp.x * 0.6 + wp.z * 0.6;
	VERTEX.x += sin(TIME * wind_speed + phase) * wind_amp * v_up;
}

void fragment() {
	ALBEDO = mix(base_color.rgb, tip_color.rgb, v_up);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
